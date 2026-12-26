import { adminLogins, authenticate, bearerToken, requireActive, requireAdmin, requireUser } from "./auth";
import type { User } from "./auth";
import { commentPage } from "./comments";
import type { Env } from "./env";
import { ApiError, GitHubError } from "./errors";
import type { Ctx } from "./http";
import { json, noContent } from "./http";
import { COLOR_FILTERS } from "./palette";
import type { ColorFilter } from "./palette";
import { storageFor } from "./storage";
import { isValidTag, TAG_LIMIT } from "./tags";
import { ipPrefix, sha256Hex, utcDay } from "./util";

export const PAGE_SIZE = 24;
export const BAN_DELETE_BATCH = 6;
const LIST_TTL = 300;
const DETAIL_TTL = 60;
const AUTO_HIDE_REPORTS = 3;
const MAX_REPORTS_PER_DAY = 20;

export function detailCacheKey(id: string, withComments = false): Request {
  return new Request(`https://detail-cache.invalid/v1/presets/${encodeURIComponent(id)}${withComments ? "?comments=1" : ""}`);
}

export function evictDetailCache(ctx: Ctx, id: string): void {
  ctx.ec.waitUntil(Promise.all([caches.default.delete(detailCacheKey(id)), caches.default.delete(detailCacheKey(id, true))]));
}

export interface PresetRow {
  id: string;
  author_id: number;
  name: string;
  description: string;
  tags: string;
  created: number;
  palette_json: string;
  accent_json: string;
  wallpaper_sha256: string;
  wallpaper_url: string;
  wallpaper_w: number;
  wallpaper_h: number;
  preview_url: string;
  preset_url: string;
  video_url: string | null;
  video_sha256: string | null;
  overlay_url: string | null;
  lock_preview_urls: string | null;
  plugins: string | null;
  shell_version: string;
  downloads: number;
  likes: number;
  comments: number;
  reports: number;
  trending: number;
  rising: number;
  popular: number;
  hidden: number;
  comment_version: number;
  login: string;
  avatar: string;
}

export const SELECT_PRESET = "SELECT p.*, u.login, u.avatar FROM presets p JOIN users u ON u.id = p.author_id";

export function summaryOf(row: PresetRow) {
  return {
    id: row.id,
    name: row.name,
    description: row.description,
    tags: JSON.parse(row.tags),
    author: { login: row.login, avatar: row.avatar },
    created: row.created,
    downloads: row.downloads,
    likes: row.likes,
    comments: row.comments,
    previewUrl: row.preview_url,
    accent: JSON.parse(row.accent_json),
    video: !!row.video_url,
  };
}

function formatDetail(row: PresetRow, user: User | null, likedByMe: boolean) {
  return {
    ...summaryOf(row),
    palette: JSON.parse(row.palette_json),
    presetUrl: row.preset_url,
    wallpaperUrl: row.wallpaper_url,
    wallpaperSha256: row.wallpaper_sha256,
    wallpaperWidth: row.wallpaper_w,
    wallpaperHeight: row.wallpaper_h,
    videoUrl: row.video_url ?? null,
    videoSha256: row.video_sha256 ?? null,
    overlayUrl: row.overlay_url ?? null,
    lockPreviewUrls: row.lock_preview_urls ? (JSON.parse(row.lock_preview_urls) as string[]) : [],
    plugins: row.plugins ? JSON.parse(row.plugins) : [],
    shellVersion: row.shell_version,
    hidden: !!row.hidden,
    likedByMe,
    mine: !!user && user.id === row.author_id,
  };
}

export async function detailOf(env: Env, row: PresetRow, user: User | null) {
  let likedByMe = false;
  if (user) {
    likedByMe = !!(await env.DB.prepare("SELECT 1 AS x FROM likes WHERE preset_id = ? AND user_id = ?")
      .bind(row.id, user.id)
      .first());
  }
  return formatDetail(row, user, likedByMe);
}

export async function listVersion(env: Env): Promise<number> {
  const row = await env.DB.prepare("SELECT value FROM meta WHERE key = 'list_version'").first<{ value: number }>();
  return row?.value ?? 0;
}

export function bumpListVersionStatement(env: Env): D1PreparedStatement {
  return env.DB.prepare("UPDATE meta SET value = value + 1 WHERE key = 'list_version'");
}

export async function bumpListVersion(env: Env): Promise<void> {
  await bumpListVersionStatement(env).run();
}

export async function listCacheVersion(env: Env): Promise<string> {
  const rows = await env.DB.prepare("SELECT key, value FROM meta WHERE key IN ('list_version', 'counts_version')").all<{ key: string; value: number }>();
  const value = (key: string) => rows.results.find((row) => row.key === key)?.value ?? 0;
  return `${value("list_version")}.${value("counts_version")}`;
}

export function bumpCountsVersionStatement(env: Env): D1PreparedStatement {
  return env.DB.prepare("UPDATE meta SET value = value + 1 WHERE key = 'counts_version'");
}

type SortKey = "trending" | "popular" | "new";
const SORT_COLUMN: Record<SortKey, string> = { trending: "p.trending", popular: "p.popular", new: "p.created" };

function encodeCursor(row: PresetRow, sort: SortKey): string {
  const value = sort === "trending" ? row.trending : sort === "popular" ? row.popular : row.created;
  return Buffer.from(JSON.stringify([value, row.created, row.id])).toString("base64url");
}

function decodeCursor(text: string): [number, number, string] | null {
  try {
    const parsed = JSON.parse(Buffer.from(text, "base64url").toString("utf8"));
    if (Array.isArray(parsed) && typeof parsed[0] === "number" && typeof parsed[1] === "number" && typeof parsed[2] === "string") {
      return [parsed[0], parsed[1], parsed[2]];
    }
  } catch {}
  return null;
}

function escapeLike(text: string): string {
  return text.replace(/[\\%_]/g, (c) => `\\${c}`);
}

export interface ListQuery {
  sort: SortKey;
  q: string;
  tag: string;
  color: ColorFilter | "";
  author: string;
  liked: boolean;
  likedBy: number;
  cursor: string;
}

export function parseListQuery(params: URLSearchParams): ListQuery {
  const sortParam = params.get("sort") ?? "trending";
  const sort: SortKey = sortParam === "popular" || sortParam === "new" ? sortParam : "trending";
  const tagParam = (params.get("tag") ?? "").trim().toLowerCase();
  const colorParam = (params.get("color") ?? "").trim().toLowerCase();
  return {
    sort,
    q: (params.get("q") ?? "").trim().toLowerCase().slice(0, 60),
    tag: isValidTag(tagParam) ? tagParam : "",
    color: (COLOR_FILTERS as readonly string[]).includes(colorParam) ? (colorParam as ColorFilter) : "",
    author: (params.get("author") ?? "").trim().slice(0, 39),
    liked: params.get("liked") === "1",
    likedBy: 0,
    cursor: (params.get("cursor") ?? "").slice(0, 300),
  };
}

async function queryChunk(env: Env, query: ListQuery, after: [number, number, string] | null): Promise<PresetRow[]> {
  const column = SORT_COLUMN[query.sort];
  const where: string[] = ["p.hidden = 0"];
  const binds: unknown[] = [];
  if (query.q) {
    where.push("(p.name_lower LIKE ? ESCAPE '\\' OR LOWER(p.description) LIKE ? ESCAPE '\\')");
    const like = `%${escapeLike(query.q)}%`;
    binds.push(like, like);
  }
  if (query.tag) {
    where.push(TAG_FILTER_SQL);
    binds.push(query.tag);
  }
  if (query.color) {
    where.push(COLOR_FILTER_SQL);
    binds.push(query.color);
  }
  if (query.author) {
    where.push("p.author_id = (SELECT id FROM users WHERE login = ? COLLATE NOCASE)");
    binds.push(query.author);
  }
  if (query.likedBy) {
    where.push("EXISTS (SELECT 1 FROM likes l WHERE l.preset_id = p.id AND l.user_id = ?)");
    binds.push(query.likedBy);
  }
  if (after) {
    where.push(`(${column}, p.created, p.id) < (?, ?, ?)`);
    binds.push(after[0], after[1], after[2]);
  }
  const sql = `${SELECT_PRESET} WHERE ${where.join(" AND ")} ORDER BY ${column} DESC, p.created DESC, p.id DESC LIMIT ${PAGE_SIZE + 1}`;
  const result = await env.DB.prepare(sql)
    .bind(...binds)
    .all<PresetRow>();
  return result.results;
}

export async function buildList(env: Env, query: ListQuery) {
  const rows = await queryChunk(env, query, query.cursor ? decodeCursor(query.cursor) : null);
  const page = rows.slice(0, PAGE_SIZE);
  const last = page[page.length - 1];
  return { presets: page.map(summaryOf), next: rows.length > PAGE_SIZE && last ? encodeCursor(last, query.sort) : null };
}

export async function listPresets(ctx: Ctx): Promise<Response> {
  const query = parseListQuery(ctx.url.searchParams);
  if (query.liked) {
    query.likedBy = (await requireUser(ctx)).id;
    return json(await buildList(ctx.env, query), 200, { "Cache-Control": "no-store" });
  }
  const version = await listCacheVersion(ctx.env);
  const key = new Request(
    `https://list-cache.invalid/v1/presets?v=${version}&sort=${query.sort}&q=${encodeURIComponent(query.q)}&tag=${query.tag}&color=${query.color}&author=${encodeURIComponent(query.author.toLowerCase())}&cursor=${query.cursor}`,
  );
  const cache = caches.default;
  const hit = await cache.match(key);
  if (hit) return new Response(hit.body, { status: hit.status, headers: hit.headers });
  const body = JSON.stringify(await buildList(ctx.env, query));
  const headers = { "Content-Type": "application/json; charset=utf-8", "Cache-Control": `public, max-age=${LIST_TTL}` };
  ctx.ec.waitUntil(cache.put(key, new Response(body, { headers })));
  return new Response(body, { headers });
}

export const TOP_TAGS_SQL =
  "SELECT j.value AS tag, COUNT(*) AS count FROM presets p, json_each(p.tags) j WHERE p.hidden = 0 GROUP BY j.value ORDER BY count DESC, tag ASC LIMIT ?";
export const TAG_FILTER_SQL = "p.id IN (SELECT preset_id FROM preset_tags WHERE tag = ?)";
export const COLOR_FILTER_SQL = "p.id IN (SELECT preset_id FROM preset_colors WHERE color = ?)";

export async function listTags(ctx: Ctx): Promise<Response> {
  const version = await listVersion(ctx.env);
  const key = new Request(`https://list-cache.invalid/v1/tags?v=${version}`);
  const cache = caches.default;
  const hit = await cache.match(key);
  if (hit) return new Response(hit.body, { status: hit.status, headers: hit.headers });
  const snapshot = await ctx.env.DB.prepare("SELECT version, body FROM snapshots WHERE key = 'tags'").first<{ version: number; body: string }>();
  let body = snapshot?.version === version ? snapshot.body : "";
  if (!body) {
    const result = await ctx.env.DB.prepare(TOP_TAGS_SQL)
      .bind(TAG_LIMIT)
      .all<{ tag: string; count: number }>();
    body = JSON.stringify({ tags: result.results });
    await ctx.env.DB.prepare(
      "INSERT INTO snapshots(key, version, body) VALUES ('tags', ?, ?) ON CONFLICT(key) DO UPDATE SET version = excluded.version, body = excluded.body",
    )
      .bind(version, body)
      .run();
  }
  const headers = { "Content-Type": "application/json; charset=utf-8", "Cache-Control": `public, max-age=${LIST_TTL}` };
  ctx.ec.waitUntil(cache.put(key, new Response(body, { headers })));
  return new Response(body, { headers });
}

export async function snapshotBody(env: Env, key: string, version: number, maxAgeMs: number, build: () => Promise<string>): Promise<string> {
  const now = Date.now();
  const row = await env.DB.prepare("SELECT version, body, updated FROM snapshots WHERE key = ?")
    .bind(key)
    .first<{ version: number; body: string; updated: number }>();
  if (row && row.version === version && now - row.updated < maxAgeMs) return row.body;
  const body = await build();
  await env.DB.prepare(
    "INSERT INTO snapshots(key, version, body, updated) VALUES (?, ?, ?, ?) ON CONFLICT(key) DO UPDATE SET version = excluded.version, body = excluded.body, updated = excluded.updated",
  )
    .bind(key, version, body, now)
    .run();
  return body;
}

export const FRESH_MAX_AGE_MS = 60 * 60 * 1000;
export const FRESH_DAYS = 14;
export const FRESH_AGE_SCALE_DAYS = 30;
export const FRESH_LIMIT = 12;
export const FRESH_MIN_DOWNLOADS = 2;
export const FRESH_SQL = `${SELECT_PRESET} WHERE p.hidden = 0 AND (p.downloads >= ? OR EXISTS (SELECT 1 FROM likes l WHERE l.preset_id = p.id AND l.user_id <> p.author_id)) AND (p.rising > 0 OR p.created > ?) AND p.id NOT IN (SELECT id FROM presets WHERE hidden = 0 ORDER BY trending DESC, created DESC, id DESC LIMIT ?) ORDER BY (p.rising + 1.0) / (p.downloads + 10.0) / (1.0 + (? - p.created) / ?) DESC, p.created DESC, p.id DESC LIMIT ?`;

export async function listFresh(ctx: Ctx): Promise<Response> {
  const version = await listVersion(ctx.env);
  const key = new Request(`https://list-cache.invalid/v1/fresh?v=${version}`);
  const cache = caches.default;
  const hit = await cache.match(key);
  if (hit) return new Response(hit.body, { status: hit.status, headers: hit.headers });
  const body = await snapshotBody(ctx.env, "fresh", version, FRESH_MAX_AGE_MS, async () => {
    const now = Date.now();
    const result = await ctx.env.DB.prepare(FRESH_SQL)
      .bind(FRESH_MIN_DOWNLOADS, now - FRESH_DAYS * 86_400_000, PAGE_SIZE, now, FRESH_AGE_SCALE_DAYS * 86_400_000, FRESH_LIMIT)
      .all<PresetRow>();
    return JSON.stringify({ presets: result.results.map(summaryOf) });
  });
  const headers = { "Content-Type": "application/json; charset=utf-8", "Cache-Control": `public, max-age=${LIST_TTL}` };
  ctx.ec.waitUntil(cache.put(key, new Response(body, { headers })));
  return new Response(body, { headers });
}

export async function loadRow(env: Env, id: string): Promise<PresetRow | null> {
  return env.DB.prepare(`${SELECT_PRESET} WHERE p.id = ?`).bind(id).first<PresetRow>();
}

export function assertVisible(row: PresetRow | null, user: User | null): PresetRow {
  if (!row || (row.hidden && !(user && (user.isAdmin || user.id === row.author_id)))) {
    throw new ApiError(404, "not_found", "Preset not found.");
  }
  return row;
}

export async function visibleRow(env: Env, id: string, user: User | null): Promise<PresetRow> {
  return assertVisible(await loadRow(env, id), user);
}

export async function getPreset(ctx: Ctx): Promise<Response> {
  const token = bearerToken(ctx);
  if (!token) {
    const withComments = ctx.url.searchParams.get("comments") === "1";
    const key = detailCacheKey(ctx.params.id, withComments);
    const cache = caches.default;
    const headers = {
      "Content-Type": "application/json; charset=utf-8",
      "Cache-Control": withComments ? "no-cache" : `public, max-age=${DETAIL_TTL}, stale-while-revalidate=300`,
      Vary: "Authorization",
    };
    const hit = await cache.match(key);
    if (hit) return new Response(hit.body, { status: hit.status, headers: withComments ? headers : hit.headers });
    const row = assertVisible(await loadRow(ctx.env, ctx.params.id), null);
    const detail = formatDetail(row, null, false);
    const body = JSON.stringify(withComments ? { ...detail, commentPage: await commentPage(ctx.env, row.id, Number.MAX_SAFE_INTEGER) } : detail);
    const stored = { ...headers, "Cache-Control": `public, max-age=${DETAIL_TTL}` };
    ctx.ec.waitUntil(cache.put(key, new Response(body, { headers: withComments ? stored : headers })));
    return new Response(body, { headers });
  }
  const hash = await sha256Hex(token);
  const now = Date.now();
  const [userRes, presetRes, likeRes] = await ctx.env.DB.batch([
    ctx.env.DB.prepare(
      "SELECT u.id, u.login, u.avatar, u.github_created, u.banned FROM sessions s JOIN users u ON u.id = s.user_id WHERE s.hash = ? AND s.expires > ?",
    ).bind(hash, now),
    ctx.env.DB.prepare(`${SELECT_PRESET} WHERE p.id = ?`).bind(ctx.params.id),
    ctx.env.DB.prepare(
      "SELECT 1 AS x FROM likes l JOIN sessions s ON s.user_id = l.user_id WHERE l.preset_id = ? AND s.hash = ? AND s.expires > ?",
    ).bind(ctx.params.id, hash, now),
  ]);
  const rawUser = (userRes.results[0] as Omit<User, "isAdmin"> | undefined) ?? null;
  const user: User | null = rawUser ? { ...rawUser, isAdmin: adminLogins(ctx).includes(rawUser.login.toLowerCase()) } : null;
  const row = assertVisible((presetRes.results[0] as PresetRow | undefined) ?? null, user);
  const likedByMe = !!user && likeRes.results.length > 0;
  return json(formatDetail(row, user, likedByMe), 200, { "Cache-Control": "private, no-store", Vary: "Authorization" });
}

export async function recordDownload(ctx: Ctx): Promise<Response> {
  const id = ctx.params.id;
  const exists = await ctx.env.DB.prepare("SELECT 1 AS x FROM presets WHERE id = ? AND hidden = 0").bind(id).first();
  if (!exists) throw new ApiError(404, "not_found", "Preset not found.");
  const now = Date.now();
  const day = utcDay(now);
  const ip = ipPrefix(ctx.req.headers.get("CF-Connecting-IP") ?? "unknown");
  const key = await sha256Hex(`${ctx.env.IP_SALT}|${ip}|${id}|${day}`);
  const seen = await ctx.env.DB.prepare("INSERT OR IGNORE INTO download_seen(key, day) VALUES (?, ?)").bind(key, day).run();
  if (seen.meta.changes > 0) {
    await ctx.env.DB.batch([
      ctx.env.DB.prepare("UPDATE presets SET downloads = downloads + 1, popular = popular + 1 WHERE id = ?").bind(id),
      ctx.env.DB.prepare(
        "INSERT INTO downloads_daily(preset_id, day, count) VALUES (?, ?, 1) ON CONFLICT(preset_id, day) DO UPDATE SET count = count + 1",
      ).bind(id, day),
    ]);
    evictDetailCache(ctx, id);
  }
  return noContent();
}

async function likeCount(env: Env, id: string): Promise<number> {
  const row = await env.DB.prepare("SELECT likes FROM presets WHERE id = ?").bind(id).first<{ likes: number }>();
  return row?.likes ?? 0;
}

export async function like(ctx: Ctx): Promise<Response> {
  const user = await requireActive(ctx);
  await visibleRow(ctx.env, ctx.params.id, user);
  const result = await ctx.env.DB.prepare("INSERT OR IGNORE INTO likes(preset_id, user_id, created) VALUES (?, ?, ?)")
    .bind(ctx.params.id, user.id, Date.now())
    .run();
  if (result.meta.changes > 0) {
    await ctx.env.DB.batch([
      ctx.env.DB.prepare("UPDATE presets SET likes = likes + 1, popular = popular + 3 WHERE id = ?").bind(ctx.params.id),
      bumpCountsVersionStatement(ctx.env),
    ]);
    evictDetailCache(ctx, ctx.params.id);
  }
  return json({ likes: await likeCount(ctx.env, ctx.params.id) });
}

export async function unlike(ctx: Ctx): Promise<Response> {
  const user = await requireActive(ctx);
  await visibleRow(ctx.env, ctx.params.id, user);
  const result = await ctx.env.DB.prepare("DELETE FROM likes WHERE preset_id = ? AND user_id = ?")
    .bind(ctx.params.id, user.id)
    .run();
  if (result.meta.changes > 0) {
    await ctx.env.DB.batch([
      ctx.env.DB.prepare("UPDATE presets SET likes = MAX(likes - 1, 0), popular = MAX(popular - 3, 0) WHERE id = ?").bind(ctx.params.id),
      bumpCountsVersionStatement(ctx.env),
    ]);
    evictDetailCache(ctx, ctx.params.id);
  }
  return json({ likes: await likeCount(ctx.env, ctx.params.id) });
}

export async function report(ctx: Ctx): Promise<Response> {
  const user = await requireActive(ctx);
  await visibleRow(ctx.env, ctx.params.id, user);
  let reason = "";
  try {
    const body = (await ctx.req.json()) as { reason?: unknown };
    if (typeof body.reason === "string") reason = body.reason.trim().slice(0, 300);
  } catch {}
  const recent = await ctx.env.DB.prepare("SELECT COUNT(*) AS n FROM reports WHERE user_id = ? AND created > ?")
    .bind(user.id, Date.now() - 24 * 60 * 60 * 1000)
    .first<{ n: number }>();
  if ((recent?.n ?? 0) >= MAX_REPORTS_PER_DAY) throw new ApiError(429, "rate_limited", "Too many reports today.");
  const inserted = await ctx.env.DB.prepare("INSERT OR IGNORE INTO reports(preset_id, user_id, reason, created) VALUES (?, ?, ?, ?)")
    .bind(ctx.params.id, user.id, reason, Date.now())
    .run();
  if (inserted.meta.changes > 0) {
    await ctx.env.DB.prepare("UPDATE presets SET reports = reports + 1, hidden = CASE WHEN reports + 1 >= ? THEN 1 ELSE hidden END WHERE id = ?")
      .bind(AUTO_HIDE_REPORTS, ctx.params.id)
      .run();
    await bumpListVersion(ctx.env);
    evictDetailCache(ctx, ctx.params.id);
  }
  return noContent();
}

export async function deletePreset(ctx: Ctx): Promise<Response> {
  const user = await requireActive(ctx);
  const row = await visibleRow(ctx.env, ctx.params.id, user);
  if (!user.isAdmin && user.id !== row.author_id) throw new ApiError(403, "forbidden", "Only the author can delete this preset.");
  try {
    await storageFor(ctx.env, ctx.url).remove(row.id);
  } catch (error) {
    if (error instanceof GitHubError) throw new ApiError(502, "github_failed", "Could not delete the preset files.");
    throw error;
  }
  await ctx.env.DB.batch([
    ctx.env.DB.prepare("DELETE FROM presets WHERE id = ?").bind(row.id),
    ctx.env.DB.prepare("DELETE FROM likes WHERE preset_id = ?").bind(row.id),
    ctx.env.DB.prepare("DELETE FROM reports WHERE preset_id = ?").bind(row.id),
    ctx.env.DB.prepare("DELETE FROM comments WHERE preset_id = ?").bind(row.id),
    ctx.env.DB.prepare("DELETE FROM downloads_daily WHERE preset_id = ?").bind(row.id),
    bumpListVersionStatement(ctx.env),
  ]);
  evictDetailCache(ctx, row.id);
  return noContent();
}

export async function setHidden(ctx: Ctx, hidden: boolean): Promise<Response> {
  await requireAdmin(ctx);
  const result = await ctx.env.DB.prepare("UPDATE presets SET hidden = ? WHERE id = ?")
    .bind(hidden ? 1 : 0, ctx.params.id)
    .run();
  if (result.meta.changes === 0) throw new ApiError(404, "not_found", "Preset not found.");
  await bumpListVersion(ctx.env);
  evictDetailCache(ctx, ctx.params.id);
  return noContent();
}

export async function setBanned(ctx: Ctx, banned: boolean): Promise<Response> {
  await requireAdmin(ctx);
  const target = await ctx.env.DB.prepare("SELECT id, login FROM users WHERE login = ? COLLATE NOCASE")
    .bind(ctx.params.login)
    .first<{ id: number; login: string }>();
  if (!target) throw new ApiError(404, "not_found", "User not found.");
  if (banned && adminLogins(ctx).includes(target.login.toLowerCase())) {
    throw new ApiError(403, "forbidden", "Admins cannot be banned.");
  }
  if (!banned) {
    await ctx.env.DB.batch([
      ctx.env.DB.prepare("UPDATE users SET banned = 0 WHERE id = ?").bind(target.id),
      ctx.env.DB.prepare(
        "UPDATE presets SET comment_version = comment_version + 1, comments = (SELECT COUNT(*) FROM comments c JOIN users u ON u.id = c.user_id WHERE c.preset_id = presets.id AND u.banned = 0) WHERE id IN (SELECT DISTINCT preset_id FROM comments WHERE user_id = ?)",
      ).bind(target.id),
      bumpCountsVersionStatement(ctx.env),
    ]);
    return noContent();
  }
  await ctx.env.DB.batch([
    ctx.env.DB.prepare("UPDATE users SET banned = 1 WHERE id = ?").bind(target.id),
    ctx.env.DB.prepare("UPDATE presets SET hidden = 1 WHERE author_id = ?").bind(target.id),
    ctx.env.DB.prepare(
      "UPDATE presets SET comment_version = comment_version + 1, comments = (SELECT COUNT(*) FROM comments c JOIN users u ON u.id = c.user_id WHERE c.preset_id = presets.id AND u.banned = 0) WHERE id IN (SELECT DISTINCT preset_id FROM comments WHERE user_id = ?)",
    ).bind(target.id),
    bumpListVersionStatement(ctx.env),
    bumpCountsVersionStatement(ctx.env),
  ]);
  const rows = await ctx.env.DB.prepare("SELECT id FROM presets WHERE author_id = ? ORDER BY created DESC")
    .bind(target.id)
    .all<{ id: string }>();
  const allIds = rows.results.map((row) => row.id);
  const batchIds = allIds.slice(0, BAN_DELETE_BATCH);
  if (batchIds.length > 0) {
    try {
      await storageFor(ctx.env, ctx.url).removeMany(batchIds);
    } catch (error) {
      if (error instanceof GitHubError) throw new ApiError(502, "github_failed", "Could not delete the preset files.");
      throw error;
    }
    const placeholders = batchIds.map(() => "?").join(", ");
    await ctx.env.DB.batch([
      ctx.env.DB.prepare(`DELETE FROM presets WHERE id IN (${placeholders})`).bind(...batchIds),
      ctx.env.DB.prepare(`DELETE FROM likes WHERE preset_id IN (${placeholders})`).bind(...batchIds),
      ctx.env.DB.prepare(`DELETE FROM reports WHERE preset_id IN (${placeholders})`).bind(...batchIds),
      ctx.env.DB.prepare(`DELETE FROM comments WHERE preset_id IN (${placeholders})`).bind(...batchIds),
      ctx.env.DB.prepare(`DELETE FROM downloads_daily WHERE preset_id IN (${placeholders})`).bind(...batchIds),
      bumpListVersionStatement(ctx.env),
    ]);
    for (const id of batchIds) evictDetailCache(ctx, id);
  }
  return json({ banned: true, deleted: batchIds.length, remaining: Math.max(0, allIds.length - batchIds.length) });
}
