import type { Ctx } from "./http";
import { json } from "./http";
import { listVersion, PAGE_SIZE, SELECT_PRESET, snapshotBody, summaryOf } from "./presets";
import type { PresetRow } from "./presets";
import { ipPrefix } from "./util";

export const EXPLORE_DAYS = 7;
export const EXPLORE_BUDGET = 400;
export const EXPLORE_MAX_DOWNLOADS = 30;
export const EXPLORE_SAMPLE = 4;
export const EXPLORE_DEFAULT = 8;
export const EXPLORE_MAX = 12;
const EXCLUDE_MAX = 200;
const POOL_TTL = 60;
const POOL_MAX_AGE_MS = 10 * 60 * 1000;
const ID_RE = /^[a-z0-9]{6,32}$/;

export const EXPLORE_SQL = `${SELECT_PRESET} WHERE p.hidden = 0 AND p.created > ? AND p.exposure < ? AND p.downloads < ? AND p.id NOT IN (SELECT id FROM presets WHERE hidden = 0 ORDER BY trending DESC, created DESC, id DESC LIMIT ?)`;

export interface PoolEntry {
  id: string;
  exposure: number;
  summary: ReturnType<typeof summaryOf>;
}

export function pickExplore(pool: PoolEntry[], count: number, exclude: Set<string>, random = Math.random): PoolEntry[] {
  const candidates = pool.filter((entry) => !exclude.has(entry.id));
  const weight = (entry: PoolEntry) => Math.max(1, EXPLORE_BUDGET - entry.exposure) ** 2;
  const picks: PoolEntry[] = [];
  while (picks.length < count && candidates.length > 0) {
    let target = random() * candidates.reduce((sum, entry) => sum + weight(entry), 0);
    let index = 0;
    while (index < candidates.length - 1) {
      target -= weight(candidates[index]);
      if (target < 0) break;
      index++;
    }
    picks.push(candidates.splice(index, 1)[0]);
  }
  return picks;
}

async function loadPool(ctx: Ctx): Promise<PoolEntry[]> {
  const version = await listVersion(ctx.env);
  const key = new Request(`https://list-cache.invalid/v1/explore-pool?v=${version}`);
  const cache = caches.default;
  const hit = await cache.match(key);
  if (hit) return hit.json<PoolEntry[]>();
  const body = await snapshotBody(ctx.env, "explore", version, POOL_MAX_AGE_MS, async () => {
    const result = await ctx.env.DB.prepare(EXPLORE_SQL)
      .bind(Date.now() - EXPLORE_DAYS * 86_400_000, EXPLORE_BUDGET, EXPLORE_MAX_DOWNLOADS, PAGE_SIZE)
      .all<PresetRow & { exposure: number }>();
    return JSON.stringify(result.results.map((row) => ({ id: row.id, exposure: row.exposure, summary: summaryOf(row) })));
  });
  const headers = { "Content-Type": "application/json; charset=utf-8", "Cache-Control": `public, max-age=${POOL_TTL}` };
  ctx.ec.waitUntil(cache.put(key, new Response(body, { headers })));
  return JSON.parse(body) as PoolEntry[];
}

export async function listExplore(ctx: Ctx): Promise<Response> {
  const requested = Number.parseInt(ctx.url.searchParams.get("n") ?? "", 10);
  const count = Number.isFinite(requested) ? Math.min(EXPLORE_MAX, Math.max(1, requested)) : EXPLORE_DEFAULT;
  const exclude = new Set(
    (ctx.url.searchParams.get("exclude") ?? "")
      .split(",")
      .filter((id) => ID_RE.test(id))
      .slice(0, EXCLUDE_MAX),
  );
  const picks = pickExplore(await loadPool(ctx), count, exclude);
  if (picks.length > 0 && Math.random() < 1 / EXPLORE_SAMPLE) {
    const ip = ipPrefix(ctx.req.headers.get("CF-Connecting-IP") ?? "unknown");
    const { success } = await ctx.env.EXPLORE_LIMITER.limit({ key: ip });
    if (success) {
      const ids = picks.map((entry) => entry.id);
      ctx.ec.waitUntil(
        ctx.env.DB.prepare(`UPDATE presets SET exposure = exposure + ? WHERE id IN (${ids.map(() => "?").join(",")})`)
          .bind(EXPLORE_SAMPLE, ...ids)
          .run(),
      );
    }
  }
  return json({ presets: picks.map((entry) => entry.summary) }, 200, { "Cache-Control": "no-store" });
}
