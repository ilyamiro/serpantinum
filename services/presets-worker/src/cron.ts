import type { Env } from "./env";
import { computeTrending, TRENDING_DAYS } from "./trending";
import type { DailyRow } from "./trending";
import { utcDay } from "./util";

const DAY_MS = 86_400_000;
const WRITE_CHUNK = 50;

export async function runCron(env: Env, now = Date.now()): Promise<void> {
  const today = utcDay(now);
  const since = utcDay(now - (TRENDING_DAYS - 1) * DAY_MS);

  const daily = await env.DB.prepare("SELECT preset_id, day, count FROM downloads_daily WHERE day >= ?")
    .bind(since)
    .all<DailyRow>();
  const likes = await env.DB.prepare(
    "SELECT l.preset_id, strftime('%Y-%m-%d', l.created / 1000, 'unixepoch') AS day, COUNT(*) AS count FROM likes l JOIN presets p ON p.id = l.preset_id WHERE l.created >= ? AND l.user_id <> p.author_id GROUP BY l.preset_id, day",
  )
    .bind(Date.parse(`${since}T00:00:00Z`))
    .all<DailyRow>();
  const scores = computeTrending(daily.results, likes.results, now);
  const current = await env.DB.prepare("SELECT id, trending FROM presets WHERE trending <> 0").all<{ id: string; trending: number }>();

  const changes = new Map<string, number>();
  for (const row of current.results) if (!scores.has(row.id)) changes.set(row.id, 0);
  const currentMap = new Map(current.results.map((r) => [r.id, r.trending]));
  for (const [id, score] of scores) {
    const previous = currentMap.get(id) ?? 0;
    if (Math.abs(previous - score) > 1e-9) changes.set(id, score);
  }
  const statements = [...changes].map(([id, score]) =>
    env.DB.prepare("UPDATE presets SET trending = ? WHERE id = ?").bind(score, id),
  );
  for (let i = 0; i < statements.length; i += WRITE_CHUNK) {
    await env.DB.batch(statements.slice(i, i + WRITE_CHUNK));
  }

  await env.DB.batch([
    env.DB.prepare("DELETE FROM download_seen WHERE day < ?").bind(today),
    env.DB.prepare("DELETE FROM sessions WHERE expires < ?").bind(now),
    env.DB.prepare("DELETE FROM downloads_daily WHERE day < ?").bind(utcDay(now - (TRENDING_DAYS + 15) * DAY_MS)),
    env.DB.prepare("DELETE FROM uploads WHERE created < ?").bind(now - 2 * DAY_MS),
  ]);
}
