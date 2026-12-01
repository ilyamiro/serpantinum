import { describe, expect, it } from "vitest";
import { AuthorCollapser } from "../src/collapse";
import { checkAccountAge, checkUploadQuota, MAX_LIVE, MAX_PER_DAY } from "../src/quota";
import { signState, STATE_MAX_AGE_MS, verifyState } from "../src/state";
import { computeTrending } from "../src/trending";
import { canonicalJson, expandIpv6, ipPrefix, randomId } from "../src/util";
import { DatabaseSync } from "node:sqlite";
import { COLOR_FILTER_SQL, parseListQuery, TAG_FILTER_SQL, TOP_TAGS_SQL } from "../src/presets";

describe("quota", () => {
  it("allows under the limits", () => {
    expect(checkUploadQuota(0, 0)).toBeNull();
    expect(checkUploadQuota(MAX_LIVE - 1, MAX_PER_DAY - 1)).toBeNull();
  });
  it("blocks at the limits", () => {
    expect(checkUploadQuota(MAX_LIVE, 0)).toBe("quota_live");
    expect(checkUploadQuota(0, MAX_PER_DAY)).toBe("quota_daily");
    expect(checkUploadQuota(MAX_LIVE, MAX_PER_DAY)).toBe("quota_live");
  });
  it("requires accounts older than 30 days", () => {
    const now = Date.now();
    expect(checkAccountAge(now - 29 * 86_400_000, now)).toBe("account_too_new");
    expect(checkAccountAge(now - 31 * 86_400_000, now)).toBeNull();
  });
});

describe("AuthorCollapser", () => {
  type TestRow = { authorId: number; n: number; authorMore?: number };
  const row = (authorId: number, n: number): TestRow => ({ authorId, n });

  it("keeps at most 2 per author and counts hidden ones on the second", () => {
    const collapser = new AuthorCollapser<TestRow>(24, 2);
    const rows = [row(1, 1), row(1, 2), row(1, 3), row(2, 4), row(1, 5), row(2, 6)];
    for (const r of rows) collapser.add(r);
    const items = collapser.finish();
    expect(items.map((i) => i.n)).toEqual([1, 2, 4, 6]);
    expect(items[0].authorMore).toBeUndefined();
    expect(items[1].authorMore).toBe(2);
    expect(items[2].authorMore).toBeUndefined();
    expect(items[3].authorMore).toBeUndefined();
  });

  it("reports full once the page is filled and stops consuming", () => {
    const collapser = new AuthorCollapser<TestRow>(3, 2);
    expect(collapser.add(row(1, 1))).toBe("added");
    expect(collapser.add(row(2, 2))).toBe("added");
    expect(collapser.add(row(3, 3))).toBe("added");
    expect(collapser.add(row(4, 4))).toBe("full");
    expect(collapser.finish()).toHaveLength(3);
  });

  it("does not collapse when the limit is unbounded", () => {
    const collapser = new AuthorCollapser<TestRow>(10, Number.POSITIVE_INFINITY);
    for (let i = 0; i < 6; i++) collapser.add(row(1, i));
    expect(collapser.finish()).toHaveLength(6);
  });

  it("does not count hidden rows toward the page size", () => {
    const collapser = new AuthorCollapser<TestRow>(3, 2);
    const outcomes = [row(1, 1), row(1, 2), row(1, 3), row(1, 4), row(2, 5), row(3, 6), row(4, 7)].map((r) => collapser.add(r));
    expect(outcomes).toEqual(["added", "added", "hidden", "hidden", "added", "full", "full"]);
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
  it("weights downloads by 0.85^age and ignores old or future days", () => {
    const scores = computeTrending(
      [
        { preset_id: "a", day: "2026-11-30", count: 10 },
        { preset_id: "a", day: "2026-11-29", count: 10 },
        { preset_id: "b", day: "2026-11-20", count: 100 },
        { preset_id: "c", day: "2026-10-01", count: 999 },
        { preset_id: "d", day: "2026-12-05", count: 999 },
      ],
      "2026-11-30",
    );
    expect(scores.get("a")).toBeCloseTo(10 + 10 * 0.85, 6);
    expect(scores.get("b")).toBeCloseTo(100 * Math.pow(0.85, 10), 6);
    expect(scores.has("c")).toBe(false);
    expect(scores.has("d")).toBe(false);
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

describe("tag queries", () => {
  const db = new DatabaseSync(":memory:");
  db.exec("CREATE TABLE presets (id TEXT, tags TEXT, hidden INTEGER)");
  const add = db.prepare("INSERT INTO presets VALUES (?, ?, ?)");
  add.run("a", JSON.stringify(["dark", "зима"]), 0);
  add.run("b", JSON.stringify(["dark", "dark-blue"]), 0);
  add.run("c", JSON.stringify(["dark", "secret"]), 1);
  add.run("d", JSON.stringify([]), 0);

  it("counts tags of visible presets by count then name", () => {
    expect(db.prepare(TOP_TAGS_SQL).all(30)).toEqual([
      { tag: "dark", count: 2 },
      { tag: "dark-blue", count: 1 },
      { tag: "зима", count: 1 },
    ]);
    expect(db.prepare(TOP_TAGS_SQL).all(1)).toEqual([{ tag: "dark", count: 2 }]);
  });

  it("filters by exact tag", () => {
    const ids = (tag: string) =>
      db
        .prepare(`SELECT p.id FROM presets p WHERE ${TAG_FILTER_SQL} ORDER BY p.id`)
        .all(tag)
        .map((r) => r.id);
    expect(ids("dark")).toEqual(["a", "b", "c"]);
    expect(ids("dar")).toEqual([]);
    expect(ids("зима")).toEqual(["a"]);
  });
});

describe("color queries", () => {
  const db = new DatabaseSync(":memory:");
  db.exec("CREATE TABLE presets (id TEXT, colors TEXT)");
  const add = db.prepare("INSERT INTO presets VALUES (?, ?)");
  add.run("a", JSON.stringify(["purple", "blue"]));
  add.run("b", JSON.stringify(["green", "monochrome"]));
  add.run("c", null);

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

describe("canonicalJson", () => {
  it("ignores key order but keeps array order and values", () => {
    expect(canonicalJson({ b: 1, a: [{ y: 2, x: 1 }] })).toBe(canonicalJson({ a: [{ x: 1, y: 2 }], b: 1 }));
    expect(canonicalJson([1, 2])).not.toBe(canonicalJson([2, 1]));
    expect(canonicalJson({ x: 10 })).not.toBe(canonicalJson({ x: 11 }));
  });
});
