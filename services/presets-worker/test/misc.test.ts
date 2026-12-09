import { describe, expect, it } from "vitest";
import {
  checkAccountAge,
  checkClipQuota,
  checkImageQuota,
  checkUploadQuota,
  checkVideoQuota,
  MAX_CLIP_BYTES_PER_DAY,
  MAX_LIVE,
  MAX_LIVE_VIDEO,
  MAX_PER_DAY,
  MAX_VIDEO_BYTES_PER_DAY,
  MAX_VIDEOS_PER_DAY,
} from "../src/quota";
import type { Usage } from "../src/quota";
import { signState, STATE_MAX_AGE_MS, verifyState } from "../src/state";
import { computeScores, LIKE_WEIGHT, MAX_BOOST, RISING_DECAY, TRENDING_DAYS, TRENDING_DECAY } from "../src/trending";
import { canonicalJson, expandIpv6, ipPrefix, randomId, utcDay } from "../src/util";
import { DatabaseSync } from "node:sqlite";
import { readdirSync, readFileSync } from "node:fs";
import { join } from "node:path";
import { fileURLToPath } from "node:url";

const MIGRATIONS = fileURLToPath(new URL("../migrations/", import.meta.url).href);
import { EXPLORE_BUDGET, EXPLORE_MAX_DOWNLOADS, EXPLORE_SQL, pickExplore } from "../src/explore";
import { COLOR_FILTER_SQL, FRESH_SQL, parseListQuery, TAG_FILTER_SQL, TOP_TAGS_SQL } from "../src/presets";

describe("quota", () => {
  const usage = (u: Partial<Usage> = {}): Usage => ({ live: 0, liveVideo: 0, today: 0, videosToday: 0, videoBytesToday: 0, clipBytesToday: 0, ...u });
  it("allows under the limits", () => {
    expect(checkUploadQuota(usage())).toBeNull();
    expect(checkUploadQuota(usage({ live: MAX_LIVE - 1, today: MAX_PER_DAY - 1 }))).toBeNull();
    expect(checkImageQuota(usage({ live: MAX_LIVE - 1 }))).toBeNull();
  });
  it("blocks at the limits", () => {
    expect(checkImageQuota(usage({ today: MAX_PER_DAY }))).toBe("quota_daily");
    expect(checkImageQuota(usage({ live: MAX_LIVE }))).toBe("quota_live");
    expect(checkUploadQuota(usage({ live: MAX_LIVE, liveVideo: MAX_LIVE_VIDEO }))).toBe("quota_live");
    expect(checkUploadQuota(usage({ today: MAX_PER_DAY, videosToday: MAX_VIDEOS_PER_DAY }))).toBe("quota_daily");
  });
  it("counts image and video presets separately", () => {
    expect(checkUploadQuota(usage({ live: MAX_LIVE }))).toBeNull();
    expect(checkVideoQuota(usage({ live: MAX_LIVE }), 1)).toBeNull();
    expect(checkImageQuota(usage({ liveVideo: MAX_LIVE_VIDEO }))).toBeNull();
    expect(checkUploadQuota(usage({ today: MAX_PER_DAY }))).toBeNull();
    expect(checkVideoQuota(usage({ today: MAX_PER_DAY }), 1)).toBeNull();
    expect(checkImageQuota(usage({ videosToday: MAX_VIDEOS_PER_DAY }))).toBeNull();
    expect(checkVideoQuota(usage({ liveVideo: MAX_LIVE_VIDEO }), 1)).toBe("quota_live");
  });
  it("limits video presets and bytes per day", () => {
    expect(checkVideoQuota(usage(), MAX_VIDEO_BYTES_PER_DAY)).toBeNull();
    expect(checkVideoQuota(usage({ videoBytesToday: MAX_VIDEO_BYTES_PER_DAY - 10 }), 10)).toBeNull();
    expect(checkVideoQuota(usage({ videoBytesToday: MAX_VIDEO_BYTES_PER_DAY - 10 }), 11)).toBe("quota_video");
    expect(checkVideoQuota(usage({ videosToday: MAX_VIDEOS_PER_DAY - 1 }), 1)).toBeNull();
    expect(checkVideoQuota(usage({ videosToday: MAX_VIDEOS_PER_DAY }), 1)).toBe("quota_video");
  });
  it("limits video widget bytes per day separately", () => {
    expect(checkClipQuota(usage({ videoBytesToday: MAX_VIDEO_BYTES_PER_DAY }), MAX_CLIP_BYTES_PER_DAY)).toBeNull();
    expect(checkClipQuota(usage({ clipBytesToday: MAX_CLIP_BYTES_PER_DAY - 10 }), 10)).toBeNull();
    expect(checkClipQuota(usage({ clipBytesToday: MAX_CLIP_BYTES_PER_DAY - 10 }), 11)).toBe("quota_clip");
    expect(checkClipQuota(usage({ clipBytesToday: MAX_CLIP_BYTES_PER_DAY }), 0)).toBeNull();
    expect(checkVideoQuota(usage({ clipBytesToday: MAX_CLIP_BYTES_PER_DAY }), 1)).toBeNull();
  });
  it("requires accounts older than 30 days", () => {
    const now = Date.now();
    expect(checkAccountAge(now - 29 * 86_400_000, now)).toBe("account_too_new");
    expect(checkAccountAge(now - 31 * 86_400_000, now)).toBeNull();
  });
});

describe("signed state", () => {
  const secret = "test-secret";
  const now = 1_800_000_000_000;

  it("round-trips", async () => {
    const state = await signState(secret, "https://serpantinum.dev/presets", now);
    const payload = await verifyState(secret, state, now + 1000);
    expect(payload?.return).toBe("https://serpantinum.dev/presets");
    expect(payload?.ts).toBe(now);
  });

  it("rejects tampering, wrong secrets and malformed input", async () => {
    const state = await signState(secret, "https://serpantinum.dev/", now);
    const [body, sig] = state.split(".");
    const forged = Buffer.from(JSON.stringify({ return: "https://evil.example/", ts: now, nonce: "x" })).toString("base64url");
    expect(await verifyState(secret, `${forged}.${sig}`, now)).toBeNull();
    expect(await verifyState("other", state, now)).toBeNull();
    expect(await verifyState(secret, `${body}.`, now)).toBeNull();
    expect(await verifyState(secret, "garbage", now)).toBeNull();
    expect(await verifyState(secret, `${body}.${sig}x`, now)).toBeNull();
  });

  it("expires", async () => {
    const state = await signState(secret, "https://serpantinum.dev/", now);
    expect(await verifyState(secret, state, now + STATE_MAX_AGE_MS + 1)).toBeNull();
    expect(await verifyState(secret, state, now + STATE_MAX_AGE_MS - 1)).not.toBeNull();
  });

  it("uses a fresh nonce each time", async () => {
    expect(await signState(secret, "https://serpantinum.dev/", now)).not.toBe(await signState(secret, "https://serpantinum.dev/", now));
  });
});

describe("trending", () => {
  const endOfDay = Date.parse("2026-11-30T23:59:59Z");
  const steady = (id: string, perDay: number, days: number) =>
    Array.from({ length: days }, (_, age) => ({ preset_id: id, day: utcDay(endOfDay - age * 86_400_000), count: perDay }));

  it("ignores old and future days", () => {
    const scores = computeScores(
      [
        { preset_id: "c", day: "2026-10-01", count: 999 },
        { preset_id: "d", day: "2026-12-05", count: 999 },
      ],
      [],
      endOfDay,
    );
    expect(scores.size).toBe(0);
  });

  it("keeps a steadily popular preset at its decayed sum", () => {
    const score = computeScores(steady("a", 20, 40), [], endOfDay).get("a")!.trending;
    let momentum = 0;
    for (let age = 0; age < TRENDING_DAYS; age++) momentum += 20 * Math.pow(TRENDING_DECAY, age);
    expect(score).toBeCloseTo(momentum, 1);
  });

  it("boosts a fast riser up to the cap and counts likes", () => {
    const rows = [
      { preset_id: "n", day: "2026-11-30", count: 10 },
      { preset_id: "n", day: "2026-11-29", count: 10 },
    ];
    const plain = computeScores(rows, [], endOfDay).get("n")!.trending;
    expect(plain).toBeCloseTo((10 + 10 * TRENDING_DECAY) * MAX_BOOST, 6);
    const liked = computeScores(rows, [{ preset_id: "n", day: "2026-11-30", count: 2 }], endOfDay).get("n")!.trending;
    expect(liked).toBeCloseTo((10 + 2 * LIKE_WEIGHT + 10 * TRENDING_DECAY) * MAX_BOOST, 6);
  });

  it("lets a declining preset fade gradually, not at once", () => {
    const rows = [...steady("a", 20, 40).slice(3), ...steady("a", 5, 3)];
    const score = computeScores(rows, [], endOfDay).get("a")!.trending;
    const steadyScore = computeScores(steady("a", 20, 40), [], endOfDay).get("a")!.trending;
    expect(score / steadyScore).toBeGreaterThan(0.4);
    expect(score / steadyScore).toBeLessThan(0.75);
  });

  it("makes old downloads worth less than a few recent ones in the rising score", () => {
    const old = Array.from({ length: 10 }, (_, i) => ({ preset_id: "old", day: utcDay(endOfDay - (3 + (i % 5)) * 86_400_000), count: 1 }));
    const scores = computeScores([...old, { preset_id: "new", day: "2026-11-30", count: 3 }], [], endOfDay);
    expect(scores.get("new")!.rising).toBeCloseTo(3, 6);
    expect(scores.get("old")!.rising).toBeLessThan(2);
    expect(scores.get("old")!.rising).toBeCloseTo(2 * [3, 4, 5, 6, 7].reduce((sum, age) => sum + Math.pow(RISING_DECAY, age), 0), 6);
  });

  it("does not punish the partial current day", () => {
    const morning = Date.parse("2026-11-30T01:00:00Z");
    const rows = [...steady("a", 20, 40).slice(1), { preset_id: "a", day: "2026-11-30", count: 1 }];
    let momentum = 1;
    for (let age = 1; age < TRENDING_DAYS; age++) momentum += 20 * Math.pow(TRENDING_DECAY, age);
    expect(computeScores(rows, [], morning).get("a")!.trending / momentum).toBeGreaterThan(0.95);
  });
});

describe("helpers", () => {
  it("expands IPv6 and uses the /64 prefix", () => {
    expect(expandIpv6("2001:db8::1")).toEqual(["2001", "0db8", "0000", "0000", "0000", "0000", "0000", "0001"]);
    expect(ipPrefix("2001:db8:1:2:aaaa:bbbb:cccc:dddd")).toBe("2001:0db8:0001:0002");
    expect(ipPrefix("2001:db8:1:2::9")).toBe(ipPrefix("2001:db8:1:2:1:2:3:4"));
    expect(ipPrefix("203.0.113.9")).toBe("203.0.113.9");
    expect(ipPrefix("::ffff:203.0.113.9")).toBe("203.0.113.9");
  });

  it("generates 10 char ids", () => {
    for (let i = 0; i < 50; i++) expect(randomId(10)).toMatch(/^[a-z0-9]{10}$/);
  });

  it("parses list queries defensively", () => {
    const q = parseListQuery(new URLSearchParams("sort=bogus&q=%20Hello%20&tag=%20Nope%20&author=x"));
    expect(q).toEqual({ sort: "trending", q: "hello", tag: "nope", color: "", author: "x", liked: false, likedBy: 0, cursor: "" });
    expect(parseListQuery(new URLSearchParams("liked=1")).liked).toBe(true);
    expect(parseListQuery(new URLSearchParams("tag=bad%22tag")).tag).toBe("");
    expect(parseListQuery(new URLSearchParams("tag=%D0%B7%D0%B8%D0%BC%D0%B0")).tag).toBe("зима");
    expect(parseListQuery(new URLSearchParams("sort=new&tag=dark")).sort).toBe("new");
    expect(parseListQuery(new URLSearchParams("sort=new&tag=dark")).tag).toBe("dark");
    expect(parseListQuery(new URLSearchParams("color=%20Purple")).color).toBe("purple");
    expect(parseListQuery(new URLSearchParams("color=magenta")).color).toBe("");
  });
});

function migratedDb(): DatabaseSync {
  const db = new DatabaseSync(":memory:");
  for (const name of readdirSync(MIGRATIONS).sort()) db.exec(readFileSync(join(MIGRATIONS, name), "utf8"));
  return db;
}

function addPreset(db: DatabaseSync, id: string, tags: string[], colors: string[] | null, hidden = 0) {
  db.prepare(
    "INSERT INTO presets(id, author_id, name, name_lower, tags, colors, created, palette_json, accent_json, wallpaper_sha256, wallpaper_url, wallpaper_w, wallpaper_h, preview_url, preset_url, hidden) VALUES (?, 1, ?, ?, ?, ?, 0, '{}', '[]', '', '', 1, 1, '', '', ?)",
  ).run(id, id, id, JSON.stringify(tags), colors ? JSON.stringify(colors) : null, hidden);
}

describe("tag queries", () => {
  const db = migratedDb();
  addPreset(db, "a", ["dark", "зима"], null);
  addPreset(db, "b", ["dark", "dark-blue"], null);
  addPreset(db, "c", ["dark", "secret"], null, 1);
  addPreset(db, "d", [], null);
  const ids = (tag: string) =>
    db
      .prepare(`SELECT p.id FROM presets p WHERE ${TAG_FILTER_SQL} ORDER BY p.id`)
      .all(tag)
      .map((r) => r.id);

  it("counts tags of visible presets by count then name", () => {
    expect(db.prepare(TOP_TAGS_SQL).all(30)).toEqual([
      { tag: "dark", count: 2 },
      { tag: "dark-blue", count: 1 },
      { tag: "зима", count: 1 },
    ]);
    expect(db.prepare(TOP_TAGS_SQL).all(1)).toEqual([{ tag: "dark", count: 2 }]);
  });

  it("filters by exact tag", () => {
    expect(ids("dark")).toEqual(["a", "b", "c"]);
    expect(ids("dar")).toEqual([]);
    expect(ids("зима")).toEqual(["a"]);
  });

  it("keeps the tag table in step with updates and deletes", () => {
    db.prepare("UPDATE presets SET tags = ? WHERE id = 'b'").run(JSON.stringify(["light"]));
    expect(ids("dark")).toEqual(["a", "c"]);
    expect(ids("light")).toEqual(["b"]);
    db.prepare("DELETE FROM presets WHERE id = 'a'").run();
    expect(ids("зима")).toEqual([]);
    expect(db.prepare("SELECT COUNT(*) AS n FROM preset_tags").get()).toEqual({ n: 3 });
  });
});

describe("color queries", () => {
  const db = migratedDb();
  addPreset(db, "a", [], ["purple", "blue"]);
  addPreset(db, "b", [], ["green", "monochrome"]);
  addPreset(db, "c", [], null);

  it("filters by color and skips presets without colors", () => {
    const ids = (color: string) =>
      db
        .prepare(`SELECT p.id FROM presets p WHERE ${COLOR_FILTER_SQL} ORDER BY p.id`)
        .all(color)
        .map((r) => r.id);
    expect(ids("purple")).toEqual(["a"]);
    expect(ids("monochrome")).toEqual(["b"]);
    expect(ids("red")).toEqual([]);
  });
});

describe("label backfill", () => {
  it("fills the tag and color tables from presets that already exist", () => {
    const db = new DatabaseSync(":memory:");
    const names = readdirSync(MIGRATIONS).sort();
    for (const name of names.filter((n) => n < "0013")) db.exec(readFileSync(join(MIGRATIONS, name), "utf8"));
    addPreset(db, "old", ["dark", "cozy"], ["blue"]);
    addPreset(db, "plain", [], null);
    for (const name of names.filter((n) => n >= "0013")) db.exec(readFileSync(join(MIGRATIONS, name), "utf8"));
    expect(db.prepare("SELECT tag, preset_id FROM preset_tags ORDER BY tag").all()).toEqual([
      { tag: "cozy", preset_id: "old" },
      { tag: "dark", preset_id: "old" },
    ]);
    expect(db.prepare("SELECT color, preset_id FROM preset_colors").all()).toEqual([{ color: "blue", preset_id: "old" }]);
  });
});

describe("canonicalJson", () => {
  it("ignores key order but keeps array order and values", () => {
    expect(canonicalJson({ b: 1, a: [{ y: 2, x: 1 }] })).toBe(canonicalJson({ a: [{ x: 1, y: 2 }], b: 1 }));
    expect(canonicalJson([1, 2])).not.toBe(canonicalJson([2, 1]));
    expect(canonicalJson({ x: 10 })).not.toBe(canonicalJson({ x: 11 }));
  });
});

describe("fresh sql", () => {
  const db = new DatabaseSync(":memory:");
  db.exec("CREATE TABLE users (id INTEGER, login TEXT, avatar TEXT)");
  db.exec("CREATE TABLE presets (id TEXT, author_id INTEGER, created INTEGER, downloads INTEGER, trending REAL, rising REAL, hidden INTEGER)");
  db.exec("CREATE TABLE likes (preset_id TEXT, user_id INTEGER)");
  db.exec("INSERT INTO users VALUES (1, 'alice', ''), (2, 'bob', '')");
  const add = db.prepare("INSERT INTO presets VALUES (?, 1, ?, ?, ?, ?, ?)");
  const now = 1000 * 86_400_000;
  const day = 86_400_000;
  add.run("top1", now - 5 * day, 400, 300, 50, 0);
  add.run("top2", now - 5 * day, 300, 200, 40, 0);
  add.run("oldtwenty", now - 5 * day, 20, 12, 0.3, 0);
  add.run("newsmall", now - day, 3, 6, 3, 0);
  add.run("oldgrowing", now - 90 * day, 20, 30, 8, 0);
  add.run("newliked", now - day, 0, 3, 3, 0);
  add.run("stale", now - 90 * day, 50, 0, 0, 0);
  add.run("selfliked", now - day, 1, 3, 1, 0);
  add.run("hidden", now - day, 50, 50, 50, 1);
  db.exec("INSERT INTO likes VALUES ('newliked', 2), ('selfliked', 1)");

  it("skips the trending page and ranks by recent activity over size, favoring newer presets", () => {
    const ids = db
      .prepare(FRESH_SQL)
      .all(2, now - 14 * day, 2, now, 30 * day, 12)
      .map((r) => r.id);
    expect(ids).toEqual(["newliked", "newsmall", "oldgrowing", "oldtwenty"]);
  });
});

describe("explore", () => {
  const db = new DatabaseSync(":memory:");
  db.exec("CREATE TABLE users (id INTEGER, login TEXT, avatar TEXT)");
  db.exec("CREATE TABLE presets (id TEXT, author_id INTEGER, created INTEGER, downloads INTEGER, trending REAL, exposure INTEGER, hidden INTEGER)");
  db.exec("INSERT INTO users VALUES (1, 'alice', '')");
  const add = db.prepare("INSERT INTO presets VALUES (?, 1, ?, ?, ?, ?, ?)");
  const now = 1000 * 86_400_000;
  const day = 86_400_000;
  add.run("top", now - day, 5, 50, 0, 0);
  add.run("fresh", now - day, 0, 0, 0, 0);
  add.run("halfway", now - 2 * day, 3, 1, 200, 0);
  add.run("spent", now - day, 1, 0, EXPLORE_BUDGET, 0);
  add.run("old", now - 8 * day, 0, 0, 0, 0);
  add.run("grown", now - day, EXPLORE_MAX_DOWNLOADS, 2, 0, 0);
  add.run("hidden", now - day, 0, 0, 0, 1);

  it("pools new, small presets with budget left outside the trending page", () => {
    const ids = db
      .prepare(`${EXPLORE_SQL} ORDER BY p.id`)
      .all(now - 7 * day, EXPLORE_BUDGET, EXPLORE_MAX_DOWNLOADS, 1)
      .map((r) => r.id);
    expect(ids).toEqual(["fresh", "halfway"]);
  });

  const entry = (id: string, exposure: number) => ({ id, exposure, summary: {} as never });

  it("picks distinct entries, skips excluded ones and stops when the pool runs out", () => {
    const pool = [entry("a", 0), entry("b", 0), entry("c", 0)];
    const picks = pickExplore(pool, 5, new Set(["b"])).map((e) => e.id);
    expect(picks.sort()).toEqual(["a", "c"]);
    expect(pool).toHaveLength(3);
  });

  it("favors presets that have been shown less", () => {
    const pool = [entry("new", 0), entry("seen", 300)];
    let newFirst = 0;
    for (let i = 0; i < 2000; i++) if (pickExplore(pool, 1, new Set())[0].id === "new") newFirst++;
    expect(newFirst / 2000).toBeGreaterThan(0.9);
  });
});
