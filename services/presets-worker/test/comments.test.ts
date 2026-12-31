import { DatabaseSync } from "node:sqlite";
import { describe, expect, it } from "vitest";
import {
  checkCommentQuota,
  COMMENT_COOLDOWN_MS,
  COMMENT_MAX_LENGTH,
  COMMENT_PAGE_SIZE,
  commentPage,
  LIST_COMMENTS_SQL,
  MAX_COMMENTS_PER_DAY,
  MAX_COMMENTS_PER_PRESET,
  normalizeComment,
  COUNT_COMMENTS_SQL,
  REPLY_COOLDOWN_MS,
} from "../src/comments";

describe("normalizeComment", () => {
  it("trims, collapses whitespace and strips control characters", () => {
    expect(normalizeComment("  cool \n\n preset\t!  ")).toBe("cool preset !");
    expect(normalizeComment("nice\u202e\u200bone")).toBe("nice one");
  });
  it("rejects empty, non-string and overlong bodies", () => {
    expect(normalizeComment("   ")).toBe("");
    expect(normalizeComment(42)).toBe("");
    expect(normalizeComment(undefined)).toBe("");
    expect(normalizeComment("a".repeat(COMMENT_MAX_LENGTH))).toHaveLength(COMMENT_MAX_LENGTH);
    expect(normalizeComment("a".repeat(COMMENT_MAX_LENGTH + 1))).toBe("");
    expect(normalizeComment("😀".repeat(COMMENT_MAX_LENGTH))).not.toBe("");
  });
});

describe("checkCommentQuota", () => {
  const now = 1_800_000_000_000;
  const usage = { lastCreated: 0, today: 0, onPreset: 0 };
  it("allows a first comment", () => {
    expect(checkCommentQuota(usage, now)).toBeNull();
  });
  it("enforces the cooldown", () => {
    expect(checkCommentQuota({ ...usage, lastCreated: now - COMMENT_COOLDOWN_MS + 1 }, now)).toBe("comment_cooldown");
    expect(checkCommentQuota({ ...usage, lastCreated: now - COMMENT_COOLDOWN_MS }, now)).toBeNull();
  });
  it("limits comments per preset and per day", () => {
    expect(checkCommentQuota({ ...usage, onPreset: MAX_COMMENTS_PER_PRESET }, now)).toBe("comment_limit");
    expect(checkCommentQuota({ ...usage, today: MAX_COMMENTS_PER_DAY }, now)).toBe("comment_limit");
    expect(checkCommentQuota({ ...usage, onPreset: MAX_COMMENTS_PER_PRESET - 1, today: MAX_COMMENTS_PER_DAY - 1 }, now)).toBeNull();
  });
  it("gives replies a short cooldown and only the daily limit", () => {
    expect(checkCommentQuota({ ...usage, onPreset: MAX_COMMENTS_PER_PRESET, lastCreated: now - REPLY_COOLDOWN_MS }, now, true)).toBeNull();
    expect(checkCommentQuota({ ...usage, lastCreated: now - REPLY_COOLDOWN_MS + 1 }, now, true)).toBe("comment_cooldown");
    expect(checkCommentQuota({ ...usage, today: MAX_COMMENTS_PER_DAY }, now, true)).toBe("comment_limit");
  });
});

describe("comment listing", () => {
  const db = new DatabaseSync(":memory:");
  db.exec("CREATE TABLE users (id INTEGER, login TEXT, avatar TEXT, banned INTEGER)");
  db.exec("CREATE TABLE comments (id INTEGER PRIMARY KEY, preset_id TEXT, user_id INTEGER, body TEXT, created INTEGER, parent_id INTEGER)");
  db.exec("INSERT INTO users VALUES (1, 'alice', 'a.png', 0), (2, 'mallory', 'm.png', 1)");
  const add = db.prepare("INSERT INTO comments(preset_id, user_id, body, created) VALUES (?, ?, ?, ?)");
  add.run("p1", 1, "first", 1);
  add.run("p1", 2, "spam", 2);
  add.run("p2", 1, "other preset", 3);
  add.run("p1", 1, "second", 4);
  add.run("p1", 1, "third", 5);

  const bodies = (before: number, limit: number) =>
    db
      .prepare(LIST_COMMENTS_SQL)
      .all("p1", before, limit)
      .map((r) => r.body);

  it("returns newest first, skips banned users and other presets", () => {
    expect(bodies(Number.MAX_SAFE_INTEGER, 10)).toEqual(["third", "second", "first"]);
  });
  it("pages by id", () => {
    expect(bodies(Number.MAX_SAFE_INTEGER, 2)).toEqual(["third", "second"]);
    expect(bodies(4, 2)).toEqual(["first"]);
  });
});

describe("commentPage", () => {
  const db = new DatabaseSync(":memory:");
  db.exec("CREATE TABLE users (id INTEGER, login TEXT, avatar TEXT, banned INTEGER)");
  db.exec("CREATE TABLE comments (id INTEGER PRIMARY KEY, preset_id TEXT, user_id INTEGER, body TEXT, created INTEGER, parent_id INTEGER)");
  db.exec("INSERT INTO users VALUES (1, 'alice', 'a.png', 0)");
  const add = db.prepare("INSERT INTO comments(preset_id, user_id, body, created) VALUES (?, ?, ?, ?)");
  for (let i = 1; i <= COMMENT_PAGE_SIZE + 2; i++) add.run("many", 1, `c${i}`, i);
  add.run("few", 1, "only", 100);
  const env = {
    DB: {
      prepare: (sql: string) => ({
        bind: (...args: unknown[]) => ({
          all: async () => ({ results: db.prepare(sql).all(...(args as (string | number)[])) }),
        }),
      }),
    },
  } as unknown as Parameters<typeof commentPage>[0];

  it("returns a full first page with a cursor to the rest", async () => {
    const first = await commentPage(env, "many", Number.MAX_SAFE_INTEGER);
    expect(first.comments).toHaveLength(COMMENT_PAGE_SIZE);
    expect(first.comments[0]).toEqual({ id: COMMENT_PAGE_SIZE + 2, body: `c${COMMENT_PAGE_SIZE + 2}`, created: COMMENT_PAGE_SIZE + 2, author: { login: "alice", avatar: "a.png" }, replies: [] });
    expect(first.next).toBe(3);
    const rest = await commentPage(env, "many", first.next!);
    expect(rest.comments.map((c) => c.body)).toEqual(["c2", "c1"]);
    expect(rest.next).toBeNull();
  });
  it("has no cursor when everything fits", async () => {
    expect(await commentPage(env, "few", Number.MAX_SAFE_INTEGER)).toEqual({
      comments: [{ id: COMMENT_PAGE_SIZE + 3, body: "only", created: 100, author: { login: "alice", avatar: "a.png" }, replies: [] }],
      next: null,
    });
  });
  it("puts replies under their comment, oldest first, without banned people", async () => {
    db.exec("INSERT INTO users VALUES (2, 'mallory', 'm.png', 1)");
    db.exec(
      "INSERT INTO comments(id, preset_id, user_id, body, created, parent_id) VALUES (200, 'thread', 1, 'root', 1, NULL), (201, 'thread', 1, 'one', 2, 200), (202, 'thread', 2, 'spam', 3, 200), (203, 'thread', 1, 'two', 4, 200), (204, 'thread', 2, 'hidden root', 5, NULL), (205, 'thread', 1, 'reply to hidden', 6, 204)",
    );
    const page = await commentPage(env, "thread", Number.MAX_SAFE_INTEGER);
    expect(page.comments.map((c) => [c.body, c.replies.map((r) => r.body)])).toEqual([["root", ["one", "two"]]]);
    expect(db.prepare(COUNT_COMMENTS_SQL).get("thread")).toEqual({ n: 3 });
  });
});
