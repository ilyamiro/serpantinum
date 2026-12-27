import { requireActive } from "./auth";
import { ApiError } from "./errors";
import type { Env } from "./env";
import type { Ctx } from "./http";
import { json, noContent } from "./http";
import { snapshotBody } from "./presets";
import { computeScores, TRENDING_DAYS } from "./trending";
import type { DailyRow } from "./trending";
import { ipPrefix, sha256Hex, utcDay } from "./util";

const DAY_MS = 86_400_000;
const TRENDING_MAX_AGE_MS = 60 * 60 * 1000;

export interface UsedPlugin {
  id: string;
  name: string;
}

export function usedPlugins(declared: unknown, registry: any): UsedPlugin[] {
  if (!Array.isArray(declared)) return [];
  const ids = new Set(declared.map((plugin) => plugin?.id));
  const revoked = new Set((registry.revoked ?? []).filter((item: any) => !item.commit).map((item: any) => item.id));
  return registry.plugins.filter((plugin: any) => ids.has(plugin.id) && !revoked.has(plugin.id)).map((plugin: any) => ({ id: plugin.id, name: plugin.name }));
}

async function withRegistry<T>(env: Env, read: (registry: any) => T): Promise<T> {
  try {
    const response = await fetch(env.PLUGIN_REGISTRY);
    if (!response.ok) throw new Error(`HTTP ${response.status}`);
    return read(await response.json());
  } catch (error) {
    console.error("plugin registry", error);
    throw new ApiError(502, "registry_failed", "Could not reach the plugin registry. Try again later.");
  }
}

export async function pluginsOf(env: Env, declared: unknown): Promise<UsedPlugin[]> {
  if (!Array.isArray(declared) || declared.length === 0) return [];
  return withRegistry(env, (registry) => usedPlugins(declared, registry));
}

export async function assertListed(env: Env, id: string): Promise<void> {
  if ((await pluginsOf(env, [{ id }])).length === 0) throw new ApiError(404, "not_found", "Plugin not found.");
}

function isOwner(registry: any, id: string, login: string): boolean {
  const repo = registry.plugins.find((plugin: any) => plugin.id === id)?.repo;
  return typeof repo === "string" && repo.split("/")[0].toLowerCase() === login.toLowerCase();
}

export async function ownsPlugin(env: Env, id: string, login: string): Promise<boolean> {
  return withRegistry(env, (registry) => isOwner(registry, id, login));
}

export async function recordPluginDownload(ctx: Ctx): Promise<Response> {
  const id = ctx.params.id;
  await assertListed(ctx.env, id);
  const day = utcDay(Date.now());
  const ip = ipPrefix(ctx.req.headers.get("CF-Connecting-IP") ?? "unknown");
  const key = await sha256Hex(`${ctx.env.IP_SALT}|${ip}|${id}|${day}`);
  const seen = await ctx.env.DB.prepare("INSERT OR IGNORE INTO download_seen(key, day) VALUES (?, ?)").bind(key, day).run();
  if (seen.meta.changes > 0) {
    await ctx.env.DB.batch([
      ctx.env.DB.prepare("INSERT INTO plugin_downloads(plugin_id, count) VALUES (?, 1) ON CONFLICT(plugin_id) DO UPDATE SET count = count + 1").bind(id),
      ctx.env.DB.prepare(
        "INSERT INTO plugin_downloads_daily(day, plugin_id, count) VALUES (?, ?, 1) ON CONFLICT(day, plugin_id) DO UPDATE SET count = count + 1",
      ).bind(day, id),
    ]);
  }
  return noContent();
}

async function bookmarkCount(env: Env, id: string): Promise<number> {
  const row = await env.DB.prepare("SELECT bookmarks FROM plugin_downloads WHERE plugin_id = ?").bind(id).first<{ bookmarks: number }>();
  return row?.bookmarks ?? 0;
}

export async function bookmark(ctx: Ctx): Promise<Response> {
  const user = await requireActive(ctx);
  const id = ctx.params.id;
  const [listed, own] = await withRegistry(ctx.env, (registry) => [usedPlugins([{ id }], registry).length > 0, isOwner(registry, id, user.login)]);
  if (!listed) throw new ApiError(404, "not_found", "Plugin not found.");
  const result = await ctx.env.DB.prepare("INSERT OR IGNORE INTO plugin_bookmarks(user_id, plugin_id, created, own) VALUES (?, ?, ?, ?)")
    .bind(user.id, id, Date.now(), own ? 1 : 0)
    .run();
  if (result.meta.changes > 0) {
    await ctx.env.DB.prepare(
      "INSERT INTO plugin_downloads(plugin_id, count, bookmarks) VALUES (?, 0, 1) ON CONFLICT(plugin_id) DO UPDATE SET bookmarks = bookmarks + 1",
    )
      .bind(id)
      .run();
  }
  return json({ bookmarks: await bookmarkCount(ctx.env, id) });
}

export async function unbookmark(ctx: Ctx): Promise<Response> {
  const user = await requireActive(ctx);
  const id = ctx.params.id;
  const result = await ctx.env.DB.prepare("DELETE FROM plugin_bookmarks WHERE user_id = ? AND plugin_id = ?").bind(user.id, id).run();
  if (result.meta.changes > 0) {
    await ctx.env.DB.prepare("UPDATE plugin_downloads SET bookmarks = MAX(bookmarks - 1, 0) WHERE plugin_id = ?").bind(id).run();
  }
  return json({ bookmarks: await bookmarkCount(ctx.env, id) });
}

async function pluginTrending(env: Env): Promise<Record<string, number>> {
  const body = await snapshotBody(env, "plugins:trending", 0, TRENDING_MAX_AGE_MS, async () => {
    const now = Date.now();
    const since = utcDay(now - (TRENDING_DAYS - 1) * DAY_MS);
    const [downloads, bookmarks] = await env.DB.batch<DailyRow>([
      env.DB.prepare("SELECT plugin_id AS preset_id, day, count FROM plugin_downloads_daily WHERE day >= ?").bind(since),
      env.DB.prepare(
        "SELECT plugin_id AS preset_id, strftime('%Y-%m-%d', created / 1000, 'unixepoch') AS day, COUNT(*) AS count FROM plugin_bookmarks WHERE created >= ? AND own = 0 GROUP BY plugin_id, day",
      ).bind(Date.parse(`${since}T00:00:00Z`)),
    ]);
    const scores = computeScores(downloads.results, bookmarks.results, now);
    return JSON.stringify(Object.fromEntries([...scores].map(([id, score]) => [id, Math.round(score.trending * 10) / 10])));
  });
  return JSON.parse(body);
}

export async function listPluginStats(ctx: Ctx): Promise<Response> {
  const [[totals, comments], trending] = await Promise.all([
    ctx.env.DB.batch<{ plugin_id: string; count: number; bookmarks: number }>([
      ctx.env.DB.prepare("SELECT plugin_id, count, bookmarks FROM plugin_downloads"),
      ctx.env.DB.prepare(
        "SELECT c.preset_id AS plugin_id, COUNT(*) AS count FROM comments c JOIN users u ON u.id = c.user_id WHERE instr(c.preset_id, '.') > 0 AND u.banned = 0 GROUP BY c.preset_id",
      ),
    ]),
    pluginTrending(ctx.env),
  ]);
  const counts = (result: typeof totals, column: "count" | "bookmarks" = "count") =>
    Object.fromEntries(result.results.map((row) => [row.plugin_id, row[column]]));
  return json(
    { downloads: counts(totals), bookmarks: counts(totals, "bookmarks"), comments: counts(comments), trending },
    200,
    { "Cache-Control": "public, max-age=60" },
  );
}
