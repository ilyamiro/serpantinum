export const TRENDING_DAYS = 21;
export const TRENDING_DECAY = 0.85;
export const LIKE_WEIGHT = 3;
export const RECENT_DAYS = 3;
export const BASELINE_DAYS = 11;
export const GROWTH_PRIOR = 3;
export const MIN_BOOST = 0.75;
export const MAX_BOOST = 2;
export const RISING_DECAY = 0.5;

const DAY_MS = 86_400_000;

export interface DailyRow {
  preset_id: string;
  day: string;
  count: number;
}

function dayNumber(day: string): number {
  return Math.floor(Date.parse(`${day}T00:00:00Z`) / DAY_MS);
}

export interface Scores {
  trending: number;
  rising: number;
}

export function computeScores(downloads: DailyRow[], likes: DailyRow[], now: number): Map<string, Scores> {
  const base = Math.floor(now / DAY_MS);
  const activity = new Map<string, number[]>();
  const add = (rows: DailyRow[], weight: number) => {
    for (const row of rows) {
      const age = base - dayNumber(row.day);
      if (age < 0 || age >= TRENDING_DAYS) continue;
      let days = activity.get(row.preset_id);
      if (!days) {
        days = new Array<number>(TRENDING_DAYS).fill(0);
        activity.set(row.preset_id, days);
      }
      days[age] += row.count * weight;
    }
  };
  add(downloads, 1);
  add(likes, LIKE_WEIGHT);

  const recentSpan = RECENT_DAYS - 1 + (now - base * DAY_MS) / DAY_MS;
  const scores = new Map<string, Scores>();
  for (const [id, days] of activity) {
    let momentum = 0;
    let rising = 0;
    let recent = 0;
    let baseline = 0;
    days.forEach((value, age) => {
      momentum += value * Math.pow(TRENDING_DECAY, age);
      rising += value * Math.pow(RISING_DECAY, age);
      if (age < RECENT_DAYS) recent += value;
      else if (age < RECENT_DAYS + BASELINE_DAYS) baseline += value;
    });
    const expected = (baseline / BASELINE_DAYS) * recentSpan;
    const boost = Math.min(MAX_BOOST, Math.max(MIN_BOOST, (recent + GROWTH_PRIOR) / (expected + GROWTH_PRIOR)));
    if (momentum > 0) scores.set(id, { trending: momentum * boost, rising });
  }
  return scores;
}
