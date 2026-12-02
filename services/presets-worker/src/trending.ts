export const TRENDING_DAYS = 30;
export const TRENDING_DECAY = 0.95;

export interface DailyRow {
  preset_id: string;
  day: string;
  count: number;
}

function dayNumber(day: string): number {
  return Math.floor(Date.parse(`${day}T00:00:00Z`) / 86_400_000);
}

export function computeTrending(rows: DailyRow[], today: string): Map<string, number> {
  const base = dayNumber(today);
  const scores = new Map<string, number>();
  for (const row of rows) {
    const age = base - dayNumber(row.day);
    if (age < 0 || age >= TRENDING_DAYS) continue;
    scores.set(row.preset_id, (scores.get(row.preset_id) ?? 0) + row.count * Math.pow(TRENDING_DECAY, age));
  }
  return scores;
}
