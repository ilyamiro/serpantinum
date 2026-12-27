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
export const MAX_COMMENTS_PER_DAY = 50;
export const MAX_COMMENTS_PER_PRESET = 5;
const CACHE_TTL = 300;

interface CommentRow {
  id: number;
  body: string;
  created: number;
  login: string;
  avatar: string;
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

export function checkCommentQuota(usage: CommentUsage, now: number): ErrorCode | null {
  if (usage.onPreset >= MAX_COMMENTS_PER_PRESET || usage.today >= MAX_COMMENTS_PER_DAY) return "comment_limit";
  if (now - usage.lastCreated < COMMENT_COOLDOWN_MS) return "comment_cooldown";
  return null;
}

function commentOf(row: CommentRow) {
  return { id: row.id, body: row.body, created: row.created, author: { login: row.login, avatar: row.avatar } };
}

export const LIST_COMMENTS_SQL =
  "SELECT c.id, c.body, c.created, u.login, u.avatar FROM comments c JOIN users u ON u.id = c.user_id WHERE c.preset_id = ? AND c.id < ? AND u.banned = 0 ORDER BY c.id DESC LIMIT ?";

export async function commentPage(env: Env, presetId: string, cursor: number): Promise<{ comments: ReturnType<typeof commentOf>[]; next: number | null }> {
  const result = await env.DB.prepare(LIST_COMMENTS_SQL).bind(presetId, cursor, COMMENT_PAGE_SIZE + 1).all<CommentRow>();
  const page = result.results.slice(0, COMMENT_PAGE_SIZE);
  const next = result.results.length > COMMENT_PAGE_SIZE ? page[page.length - 1].id : null;
  return { comments: page.map(commentOf), next };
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

const COUNT_COMMENTS_SQL =
  "SELECT COUNT(*) AS n FROM comments c JOIN users u ON u.id = c.user_id WHERE c.preset_id = ? AND u.banned = 0";

export async function listPluginComments(ctx: Ctx): Promise<Response> {
  const before = Number(ctx.url.searchParams.get("before"));
  const cursor = Number.isSafeInteger(before) && before > 0 ? before : Number.MAX_SAFE_INTEGER;
  const [page, count] = await Promise.all([
    commentPage(ctx.env, ctx.params.id, cursor),
    ctx.env.DB.prepare(COUNT_COMMENTS_SQL).bind(ctx.params.id).first<{ n: number }>(),
  ]);
  return json({ ...page, total: count?.n ?? 0 }, 200, { "Cache-Control": "no-cache" });
}

function bumpComments(env: Env, presetId: string, delta: number): D1PreparedStatement {
  return env.DB.prepare("UPDATE presets SET comment_version = comment_version + 1, comments = MAX(comments + ?, 0) WHERE id = ?").bind(
    delta,
    presetId,
  );
}

async function commentUsage(env: Env, userId: number, presetId: string, now: number): Promise<CommentUsage> {
  const row = await env.DB.prepare(
    "SELECT COALESCE(MAX(created), 0) AS last, COUNT(*) AS today, (SELECT COUNT(*) FROM comments WHERE user_id = ? AND preset_id = ?) AS onPreset FROM comments WHERE user_id = ? AND created > ?",
  )
    .bind(userId, presetId, userId, now - 24 * 60 * 60 * 1000)
    .first<{ last: number; today: number; onPreset: number }>();
  return { lastCreated: row?.last ?? 0, today: row?.today ?? 0, onPreset: row?.onPreset ?? 0 };
}

const QUOTA_MESSAGES: Partial<Record<ErrorCode, string>> = {
  comment_limit: "Comment limit reached.",
  comment_cooldown: "Wait a minute before posting another comment.",
};

async function addComment(ctx: Ctx, assertTarget: (user: User) => Promise<unknown>, updates: D1PreparedStatement[]): Promise<Response> {
  const user = await requireActive(ctx);
  const now = Date.now();
  if (checkAccountAge(user.github_created, now)) {
    throw new ApiError(403, "account_too_new", "GitHub account is too new.");
  }
  let body = "";
  try {
    body = normalizeComment(((await ctx.req.json()) as { body?: unknown }).body);
  } catch {}
  if (!body) throw new ApiError(400, "invalid_comment", `Comments must be 1 to ${COMMENT_MAX_LENGTH} characters.`);
  const { success } = await ctx.env.COMMENT_LIMITER.limit({ key: String(user.id) });
  if (!success) throw new ApiError(429, "comment_cooldown", "Wait a minute before posting another comment.");
  await assertTarget(user);
  const quota = checkCommentQuota(await commentUsage(ctx.env, user.id, ctx.params.id, now), now);
  if (quota) throw new ApiError(429, quota, QUOTA_MESSAGES[quota] ?? "Too many comments.");
  const [inserted] = await ctx.env.DB.batch<{ id: number }>([
    ctx.env.DB.prepare("INSERT INTO comments(preset_id, user_id, body, created) VALUES (?, ?, ?, ?) RETURNING id").bind(
      ctx.params.id,
      user.id,
      body,
      now,
    ),
    ...updates,
  ]);
  return json(commentOf({ id: inserted.results[0]?.id ?? 0, body, created: now, login: user.login, avatar: user.avatar }), 201);
}

export async function postComment(ctx: Ctx): Promise<Response> {
  const response = await addComment(ctx, (user) => visibleRow(ctx.env, ctx.params.id, user), [
    bumpComments(ctx.env, ctx.params.id, 1),
    bumpCountsVersionStatement(ctx.env),
  ]);
  evictDetailCache(ctx, ctx.params.id);
  return response;
}

export async function postPluginComment(ctx: Ctx): Promise<Response> {
  return addComment(ctx, () => assertListed(ctx.env, ctx.params.id), []);
}

async function loadComment(ctx: Ctx): Promise<{ user_id: number; banned: number }> {
  const comment = await ctx.env.DB.prepare(
    "SELECT c.user_id, u.banned FROM comments c JOIN users u ON u.id = c.user_id WHERE c.id = ? AND c.preset_id = ?",
  )
    .bind(Number(ctx.params.comment), ctx.params.id)
    .first<{ user_id: number; banned: number }>();
  if (!comment) throw new ApiError(404, "not_found", "Comment not found.");
  return comment;
}

export async function deleteComment(ctx: Ctx): Promise<Response> {
  const user = await requireActive(ctx);
  const preset = await visibleRow(ctx.env, ctx.params.id, user);
  const comment = await loadComment(ctx);
  if (!user.isAdmin && user.id !== comment.user_id && user.id !== preset.author_id) {
    throw new ApiError(403, "forbidden", "You cannot delete this comment.");
  }
  await ctx.env.DB.batch([
    ctx.env.DB.prepare("DELETE FROM comments WHERE id = ?").bind(Number(ctx.params.comment)),
    bumpComments(ctx.env, ctx.params.id, comment.banned ? 0 : -1),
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
  await ctx.env.DB.prepare("DELETE FROM comments WHERE id = ?").bind(Number(ctx.params.comment)).run();
  return noContent();
}
