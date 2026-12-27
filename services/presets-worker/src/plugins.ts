import { ApiError } from "./errors";
import type { Env } from "./env";
import type { Ctx } from "./http";
import { json, noContent } from "./http";
import { ipPrefix, sha256Hex, utcDay } from "./util";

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

export async function ownsPlugin(env: Env, id: string, login: string): Promise<boolean> {
  const repo = await withRegistry(env, (registry) => registry.plugins.find((plugin: any) => plugin.id === id)?.repo);
  return typeof repo === "string" && repo.split("/")[0].toLowerCase() === login.toLowerCase();
}

export async function recordPluginDownload(ctx: Ctx): Promise<Response> {
  const id = ctx.params.id;
  await assertListed(ctx.env, id);
  const day = utcDay(Date.now());
  const ip = ipPrefix(ctx.req.headers.get("CF-Connecting-IP") ?? "unknown");
  const key = await sha256Hex(`${ctx.env.IP_SALT}|${ip}|${id}|${day}`);
  const seen = await ctx.env.DB.prepare("INSERT OR IGNORE INTO download_seen(key, day) VALUES (?, ?)").bind(key, day).run();
  if (seen.meta.changes > 0) {
    await ctx.env.DB.prepare("INSERT INTO plugin_downloads(plugin_id, count) VALUES (?, 1) ON CONFLICT(plugin_id) DO UPDATE SET count = count + 1")
      .bind(id)
      .run();
  }
  return noContent();
}

export async function listPluginStats(ctx: Ctx): Promise<Response> {
  const [downloads, comments] = await ctx.env.DB.batch<{ plugin_id: string; count: number }>([
    ctx.env.DB.prepare("SELECT plugin_id, count FROM plugin_downloads"),
    ctx.env.DB.prepare(
      "SELECT c.preset_id AS plugin_id, COUNT(*) AS count FROM comments c JOIN users u ON u.id = c.user_id WHERE instr(c.preset_id, '.') > 0 AND u.banned = 0 GROUP BY c.preset_id",
    ),
  ]);
  const counts = (result: typeof downloads) => Object.fromEntries(result.results.map((row) => [row.plugin_id, row.count]));
  return json({ downloads: counts(downloads), comments: counts(comments) }, 200, { "Cache-Control": "public, max-age=60" });
}
