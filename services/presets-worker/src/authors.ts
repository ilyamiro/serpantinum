import type { Env } from "./env";
import type { Ctx } from "./http";
import { listCacheVersion, listVersion, snapshotBody } from "./presets";

export type AuthorSort = "downloads" | "likes" | "trending";

const AUTHORS_LIMIT = 50;
const AUTHORS_TTL = 300;
const AUTHORS_MAX_AGE_MS = 15 * 60 * 1000;
const PREVIEWS_PER_AUTHOR = 3;

interface AuthorRow {
  author_id: number;
  login: string;
  avatar: string;
  presets: number;
  downloads: number;
  likes: number;
  trending: number;
}

interface PreviewRow {
  author_id: number;
  id: string;
  name: string;
  preview_url: string;
  accent_json: string;
}

export interface AuthorLeaderboardPreview {
  id: string;
  name: string;
  previewUrl: string;
  accent: string[];
}

export interface AuthorLeaderboardEntry {
  login: string;
  avatar: string;
  presets: number;
  downloads: number;
  likes: number;
  trending: number;
  previews: AuthorLeaderboardPreview[];
}

function parseAuthorSort(raw: string | null): AuthorSort {
  if (raw === "likes" || raw === "trending") return raw;
  return "downloads";
}

function orderClause(sort: AuthorSort): string {
  if (sort === "likes") return "likes DESC, downloads DESC, presets DESC, u.login ASC";
  if (sort === "trending") return "trending DESC, downloads DESC, likes DESC, u.login ASC";
  return "downloads DESC, likes DESC, presets DESC, u.login ASC";
}

async function buildAuthors(env: Env, sort: AuthorSort): Promise<{ authors: AuthorLeaderboardEntry[] }> {
  const sql = `SELECT p.author_id, u.login, u.avatar, COUNT(*) AS presets, SUM(p.downloads) AS downloads, SUM(p.likes) AS likes, SUM(p.trending) AS trending FROM presets p JOIN users u ON u.id = p.author_id WHERE p.hidden = 0 AND u.banned = 0 GROUP BY p.author_id ORDER BY ${orderClause(sort)} LIMIT ?`;
  const rows = (await env.DB.prepare(sql).bind(AUTHORS_LIMIT).all<AuthorRow>()).results;
  if (rows.length === 0) return { authors: [] };

  const ids = rows.map((row) => row.author_id);
  const placeholders = ids.map(() => "?").join(",");
  const previewOrder = sort === "likes" ? "likes DESC, downloads DESC" : sort === "trending" ? "trending DESC, popular DESC" : "downloads DESC, likes DESC";
  const previewSql = `SELECT author_id, id, name, preview_url, accent_json FROM (SELECT author_id, id, name, preview_url, accent_json, ROW_NUMBER() OVER (PARTITION BY author_id ORDER BY ${previewOrder}, created DESC) AS rn FROM presets WHERE hidden = 0 AND author_id IN (${placeholders})) WHERE rn <= ?`;
  const previewRows = (
    await env.DB.prepare(previewSql)
      .bind(...ids, PREVIEWS_PER_AUTHOR)
      .all<PreviewRow>()
  ).results;

  const previewsByAuthor = new Map<number, AuthorLeaderboardPreview[]>();
  for (const row of previewRows) {
    let list = previewsByAuthor.get(row.author_id);
    if (!list) {
      list = [];
      previewsByAuthor.set(row.author_id, list);
    }
    list.push({
      id: row.id,
      name: row.name,
      previewUrl: row.preview_url,
      accent: JSON.parse(row.accent_json),
    });
  }

  return {
    authors: rows.map((row) => ({
      login: row.login,
      avatar: row.avatar,
      presets: row.presets,
      downloads: row.downloads,
      likes: row.likes,
      trending: Math.round(row.trending * 10) / 10,
      previews: previewsByAuthor.get(row.author_id) ?? [],
    })),
  };
}

export async function listAuthors(ctx: Ctx): Promise<Response> {
  const sort = parseAuthorSort(ctx.url.searchParams.get("sort"));
  const [cacheVersion, snapVersion] = await Promise.all([listCacheVersion(ctx.env), listVersion(ctx.env)]);
  const key = new Request(`https://list-cache.invalid/v1/authors?v=${cacheVersion}&sort=${sort}`);
  const cache = caches.default;
  const hit = await cache.match(key);
  if (hit) return new Response(hit.body, { status: hit.status, headers: hit.headers });
  const body = await snapshotBody(ctx.env, `authors:${sort}`, snapVersion, AUTHORS_MAX_AGE_MS, async () =>
    JSON.stringify(await buildAuthors(ctx.env, sort)),
  );
  const headers = { "Content-Type": "application/json; charset=utf-8", "Cache-Control": `public, max-age=${AUTHORS_TTL}` };
  ctx.ec.waitUntil(cache.put(key, new Response(body, { headers })));
  return new Response(body, { headers });
}
