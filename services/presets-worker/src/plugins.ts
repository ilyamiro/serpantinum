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

export async function pluginsOf(env: Env, declared: unknown): Promise<UsedPlugin[]> {
  if (!Array.isArray(declared) || declared.length === 0) return [];
  try {
    const response = await fetch(env.PLUGIN_REGISTRY);
    if (!response.ok) throw new Error(`HTTP ${response.status}`);
    return usedPlugins(declared, await response.json());
  } catch (error) {
    console.error("plugin registry", error);
    throw new ApiError(502, "registry_failed", "Could not check the plugins of this preset. Try again later.");
  }
}

export async function recordPluginDownload(ctx: Ctx): Promise<Response> {
  const id = ctx.params.id;
  if ((await pluginsOf(ctx.env, [{ id }])).length === 0) throw new ApiError(404, "not_found", "Plugin not found.");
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

export async function listPluginDownloads(ctx: Ctx): Promise<Response> {
  const result = await ctx.env.DB.prepare("SELECT plugin_id, count FROM plugin_downloads").all<{ plugin_id: string; count: number }>();
  const downloads = Object.fromEntries(result.results.map((row) => [row.plugin_id, row.count]));
  return json({ downloads }, 200, { "Cache-Control": "public, max-age=60" });
}
