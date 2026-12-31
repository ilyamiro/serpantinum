import { authenticate, requireActive } from "./auth";
import type { User } from "./auth";
import type { Env } from "./env";
import { ApiError } from "./errors";
import type { ErrorCode } from "./errors";
import type { Ctx } from "./http";
import { json, noContent } from "./http";
import { assertListed, ownsPlugin } from "./plugins";
import { assertVisible, bumpCountsVersionStatement, evictDetailCache, loadRow, visibleRow } from "./presets";
import { checkAccountAge } from "./quota";

export const COMMENT_MAX_LENGTH = 200;
export const COMMENT_PAGE_SIZE = 20;
export const COMMENT_COOLDOWN_MS = 60 * 1000;
export const REPLY_COOLDOWN_MS = 10 * 1000;
export const MAX_COMMENTS_PER_DAY = 50;
export const MAX_COMMENTS_PER_PRESET = 5;
const CACHE_TTL = 300;

interface CommentRow {
  id: number;
  body: string;
  created: number;
  login: string;
  avatar: string;
  parent_id: number | null;
}

export interface CommentUsage {
  lastCreated: number;
  today: number;
  onPreset: number;
}

export function normalizeComment(raw: unknown): string {
  if (typeof raw !== "string") return "";
  const text = raw.replace(/[\u0000-\u001f\u007f\u200b-\u200f\u2028-\u202e\u2060-\u206f\ufeff]/g, " ").replace(/\s+/g, " ").trim();
  return [...text].length <= COMMENT_MAX_LENGTH ? text : "";
}

export function checkCommentQuota(usage: CommentUsage, now: number, reply = false): ErrorCode | null {
  if ((!reply && usage.onPreset >= MAX_COMMENTS_PER_PRESET) || usage.today >= MAX_COMMENTS_PER_DAY) return "comment_limit";
  if (now - usage.lastCreated < (reply ? REPLY_COOLDOWN_MS : COMMENT_COOLDOWN_MS)) return "comment_cooldown";
  return null;
}

function commentOf(row: Omit<CommentRow, "parent_id">) {
  return { id: row.id, body: row.body, created: row.created, author: { login: row.login, avatar: row.avatar } };
}

export const LIST_COMMENTS_SQL =
  "SELECT c.id, c.body, c.created, u.login, u.avatar FROM comments c JOIN users u ON u.id = c.user_id WHERE c.preset_id = ? AND c.id < ? AND c.parent_id IS NULL AND u.banned = 0 ORDER BY c.id DESC LIMIT ?";

const VISIBLE_COMMENTS_FROM =
  "FROM comments c JOIN users u ON u.id = c.user_id LEFT JOIN comments p ON p.id = c.parent_id LEFT JOIN users pu ON pu.id = p.user_id WHERE u.banned = 0 AND (c.parent_id IS NULL OR pu.banned = 0)";

export const COUNT_COMMENTS_SQL = `SELECT COUNT(*) AS n ${VISIBLE_COMMENTS_FROM} AND c.preset_id = ?`;
export const PLUGIN_COMMENT_COUNTS_SQL = `SELECT c.preset_id AS plugin_id, COUNT(*) AS count ${VISIBLE_COMMENTS_FROM} AND instr(c.preset_id, '.') > 0 GROUP BY c.preset_id`;
export const RECOUNT_COMMENTS_SQL = `UPDATE presets SET comment_version = comment_version + 1, comments = (SELECT COUNT(*) ${VISIBLE_COMMENTS_FROM} AND c.preset_id = presets.id)`;

type Comment = ReturnType<typeof commentOf>;

async function repliesTo(env: Env, ids: number[]): Promise<Map<number, Comment[]>> {
  const replies = new Map<number, Comment[]>(ids.map((id) => [id, []]));
  if (ids.length === 0) return replies;
  const result = await env.DB.prepare(
    `SELECT c.id, c.body, c.created, c.parent_id, u.login, u.avatar FROM comments c JOIN users u ON u.id = c.user_id WHERE c.parent_id IN (${ids.map(() => "?").join(", ")}) AND u.banned = 0 ORDER BY c.id`,
  )
    .bind(...ids)
    .all<CommentRow>();
  for (const row of result.results) replies.get(row.parent_id!)?.push(commentOf(row));
  return replies;
}

export async function commentPage(env: Env, presetId: string, cursor: number): Promise<{ comments: (Comment & { replies: Comment[] })[]; next: number | null }> {
  const result = await env.DB.prepare(LIST_COMMENTS_SQL).bind(presetId, cursor, COMMENT_PAGE_SIZE + 1).all<CommentRow>();
  const page = result.results.slice(0, COMMENT_PAGE_SIZE);
  const next = result.results.length > COMMENT_PAGE_SIZE ? page[page.length - 1].id : null;
  const replies = await repliesTo(env, page.map((row) => row.id));
  return { comments: page.map((row) => ({ ...commentOf(row), replies: replies.get(row.id) ?? [] })), next };
}

export async function listComments(ctx: Ctx): Promise<Response> {
  const [user, row] = await Promise.all([authenticate(ctx), loadRow(ctx.env, ctx.params.id)]);
  const preset = assertVisible(row, user);
  const before = Number(ctx.url.searchParams.get("before"));
  const cursor = Number.isSafeInteger(before) && before > 0 ? before : Number.MAX_SAFE_INTEGER;
  const publicCache = !preset.hidden && !ctx.req.headers.get("Authorization");
  const headers: Record<string, string> = {
    "Content-Type": "application/json; charset=utf-8",
    "Cache-Control": publicCache ? "public, max-age=30, stale-while-revalidate=120" : "private, no-store",
    Vary: "Authorization",
  };
  const key = new Request(`https://comment-cache.invalid/v1/presets/${preset.id}/comments?v=${preset.comment_version}&before=${cursor}`);
  const cache = caches.default;
  const hit = await cache.match(key);
  if (hit) return new Response(hit.body, { headers });
  const body = JSON.stringify(await commentPage(ctx.env, preset.id, cursor));
  ctx.ec.waitUntil(cache.put(key, new Response(body, { headers: { ...headers, "Cache-Control": `public, max-age=${CACHE_TTL}` } })));
  return new Response(body, { headers });
}

export async function listPluginComments(ctx: Ctx): Promise<Response> {
  const before = Number(ctx.url.searchParams.get("before"));
  const cursor = Number.isSafeInteger(before) && before > 0 ? before : Number.MAX_SAFE_INTEGER;
  const [page, count] = await Promise.all([
    commentPage(ctx.env, ctx.params.id, cursor),
    ctx.env.DB.prepare(COUNT_COMMENTS_SQL).bind(ctx.params.id).first<{ n: number }>(),
  ]);
  return json({ ...page, total: count?.n ?? 0 }, 200, { "Cache-Control": "no-cache" });
}

async function commentUsage(env: Env, userId: number, presetId: string, now: number, reply: boolean): Promise<CommentUsage> {
  const row = await env.DB.prepare(
    "SELECT COALESCE(MAX(CASE WHEN (parent_id IS NOT NULL) = ? THEN created END), 0) AS last, COUNT(*) AS today, (SELECT COUNT(*) FROM comments WHERE user_id = ? AND preset_id = ? AND parent_id IS NULL) AS onPreset FROM comments WHERE user_id = ? AND created > ?",
  )
    .bind(reply ? 1 : 0, userId, presetId, userId, now - 24 * 60 * 60 * 1000)
    .first<{ last: number; today: number; onPreset: number }>();
  return { lastCreated: row?.last ?? 0, today: row?.today ?? 0, onPreset: row?.onPreset ?? 0 };
}

const QUOTA_MESSAGES: Partial<Record<ErrorCode, string>> = {
  comment_limit: "Comment limit reached.",
  comment_cooldown: "Wait a moment before posting again.",
};

async function threadOf(env: Env, targetId: string, parent: number): Promise<number> {
  const row = await env.DB.prepare(
    "SELECT COALESCE(p.id, c.id) AS id FROM comments c JOIN users u ON u.id = c.user_id LEFT JOIN comments p ON p.id = c.parent_id LEFT JOIN users pu ON pu.id = p.user_id WHERE c.id = ? AND c.preset_id = ? AND u.banned = 0 AND (c.parent_id IS NULL OR pu.banned = 0)",
  )
    .bind(parent, targetId)
    .first<{ id: number }>();
  if (!row) throw new ApiError(404, "comment_gone", "The comment you are replying to was deleted.");
  return row.id;
}

async function addComment(ctx: Ctx, assertTarget: (user: User) => Promise<unknown>, updates: D1PreparedStatement[]): Promise<Response> {
  const user = await requireActive(ctx);
  const now = Date.now();
  if (checkAccountAge(user.github_created, now)) {
    throw new ApiError(403, "account_too_new", "GitHub account is too new.");
  }
  let body = "";
  let parent: unknown;
  try {
    const input = (await ctx.req.json()) as { body?: unknown; parent?: unknown };
    body = normalizeComment(input.body);
    parent = input.parent ?? undefined;
  } catch {}
  if (!body) throw new ApiError(400, "invalid_comment", `Comments must be 1 to ${COMMENT_MAX_LENGTH} characters.`);
  const reply = parent !== undefined;
  if (reply && !Number.isSafeInteger(parent)) throw new ApiError(400, "invalid_comment", "The comment to reply to is not valid.");
  const { success } = await (reply ? ctx.env.REPLY_LIMITER : ctx.env.COMMENT_LIMITER).limit({ key: String(user.id) });
  if (!success) throw new ApiError(429, "comment_cooldown", QUOTA_MESSAGES.comment_cooldown!);
  await assertTarget(user);
  const thread = reply ? await threadOf(ctx.env, ctx.params.id, parent as number) : null;
  const quota = checkCommentQuota(await commentUsage(ctx.env, user.id, ctx.params.id, now, reply), now, reply);
  if (quota) throw new ApiError(429, quota, QUOTA_MESSAGES[quota] ?? "Too many comments.");
  const [inserted] = await ctx.env.DB.batch<{ id: number }>([
    ctx.env.DB.prepare("INSERT INTO comments(preset_id, user_id, body, created, parent_id) VALUES (?, ?, ?, ?, ?) RETURNING id").bind(
      ctx.params.id,
      user.id,
      body,
      now,
      thread,
    ),
    ...updates,
  ]);
  return json(commentOf({ id: inserted.results[0]?.id ?? 0, body, created: now, login: user.login, avatar: user.avatar }), 201);
}

export async function postComment(ctx: Ctx): Promise<Response> {
  const response = await addComment(ctx, (user) => visibleRow(ctx.env, ctx.params.id, user), [
    ctx.env.DB.prepare("UPDATE presets SET comment_version = comment_version + 1, comments = comments + 1 WHERE id = ?").bind(ctx.params.id),
    bumpCountsVersionStatement(ctx.env),
  ]);
  evictDetailCache(ctx, ctx.params.id);
  return response;
}

export async function postPluginComment(ctx: Ctx): Promise<Response> {
  return addComment(ctx, () => assertListed(ctx.env, ctx.params.id), []);
}

async function loadComment(ctx: Ctx): Promise<{ user_id: number }> {
  const comment = await ctx.env.DB.prepare("SELECT user_id FROM comments WHERE id = ? AND preset_id = ?")
    .bind(Number(ctx.params.comment), ctx.params.id)
    .first<{ user_id: number }>();
  if (!comment) throw new ApiError(404, "not_found", "Comment not found.");
  return comment;
}

function deleteThread(ctx: Ctx): D1PreparedStatement {
  const id = Number(ctx.params.comment);
  return ctx.env.DB.prepare("DELETE FROM comments WHERE id = ? OR parent_id = ?").bind(id, id);
}

export async function deleteComment(ctx: Ctx): Promise<Response> {
  const user = await requireActive(ctx);
  const preset = await visibleRow(ctx.env, ctx.params.id, user);
  const comment = await loadComment(ctx);
  if (!user.isAdmin && user.id !== comment.user_id && user.id !== preset.author_id) {
    throw new ApiError(403, "forbidden", "You cannot delete this comment.");
  }
  await ctx.env.DB.batch([
    deleteThread(ctx),
    ctx.env.DB.prepare(`${RECOUNT_COMMENTS_SQL} WHERE id = ?`).bind(ctx.params.id),
    bumpCountsVersionStatement(ctx.env),
  ]);
  evictDetailCache(ctx, ctx.params.id);
  return noContent();
}

export async function deletePluginComment(ctx: Ctx): Promise<Response> {
  const user = await requireActive(ctx);
  const comment = await loadComment(ctx);
  if (!user.isAdmin && user.id !== comment.user_id && !(await ownsPlugin(ctx.env, ctx.params.id, user.login))) {
    throw new ApiError(403, "forbidden", "You cannot delete this comment.");
  }
  await deleteThread(ctx).run();
  return noContent();
}
