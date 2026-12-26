import { ApiError } from "./errors";
import type { Env } from "./env";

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
