import { DatabaseSync } from "node:sqlite";
import { describe, expect, it } from "vitest";
import {
  checkCommentQuota,
  COMMENT_COOLDOWN_MS,
  COMMENT_MAX_LENGTH,
  LIST_COMMENTS_SQL,
  MAX_COMMENTS_PER_DAY,
  MAX_COMMENTS_PER_PRESET,
  normalizeComment,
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
});

describe("comment listing", () => {
  const db = new DatabaseSync(":memory:");
  db.exec("CREATE TABLE users (id INTEGER, login TEXT, avatar TEXT, banned INTEGER)");
  db.exec("CREATE TABLE comments (id INTEGER PRIMARY KEY, preset_id TEXT, user_id INTEGER, body TEXT, created INTEGER)");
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
