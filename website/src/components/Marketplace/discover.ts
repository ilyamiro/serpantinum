import {exploreGap, withExplorePicks} from '@site/src/components/Presets/explore';
import {pickShown} from '@site/src/components/Presets/FreshPicks';
import {sortPlugins, type Plugin, type PluginStats} from './registry';

const DAY_MS = 86_400_000;
const TOP = 24;
const NEW_DAYS = 7;
const NEW_MAX_DOWNLOADS = 30;
const FRESH_DAYS = 14;
const FRESH_AGE_SCALE_DAYS = 30;
const FRESH_POOL = 12;
const FRESH_MIN_DOWNLOADS = 2;

interface Discovery {
  picks: Plugin[];
  fresh: Plugin[];
  gaps: number[];
}

let cached: Discovery | null = null;

function ageDays(plugin: Plugin): number {
  return plugin.addedAt ? (Date.now() - Date.parse(plugin.addedAt)) / DAY_MS : Infinity;
}

function discover(plugins: Plugin[], stats: PluginStats): Discovery {
  const downloads = ({id}: Plugin) => stats.downloads?.[id] ?? 0;
  const trending = ({id}: Plugin) => stats.trending?.[id] ?? 0;
  const rest = sortPlugins(plugins, stats, 'trending').slice(TOP);

  const growth = (plugin: Plugin) =>
    (trending(plugin) + 1) / (downloads(plugin) + 10) / (1 + ageDays(plugin) / FRESH_AGE_SCALE_DAYS);
  const fresh = pickShown(
    rest
      .filter((plugin) => downloads(plugin) >= FRESH_MIN_DOWNLOADS || (stats.bookmarks?.[plugin.id] ?? 0) > 0)
      .filter((plugin) => trending(plugin) > 0 || ageDays(plugin) < FRESH_DAYS)
      .sort((a, b) => growth(b) - growth(a))
      .slice(0, FRESH_POOL),
  );

  const picks = rest
    .filter((plugin) => ageDays(plugin) < NEW_DAYS && downloads(plugin) < NEW_MAX_DOWNLOADS && !fresh.includes(plugin))
    .map((plugin) => ({plugin, order: -Math.log(1 - Math.random()) / (NEW_MAX_DOWNLOADS - downloads(plugin)) ** 2}))
    .sort((a, b) => a.order - b.order)
    .map(({plugin}) => plugin);

  return {picks, fresh, gaps: []};
}

export function discoverPlugins(plugins: Plugin[], stats: PluginStats) {
  if (!cached && stats.downloads && stats.trending) cached = discover(plugins, stats);
  const {picks, fresh, gaps} = cached ?? {picks: [], fresh: [], gaps: []};
  const seen = new Set<string>();
  const cards = withExplorePicks(sortPlugins(plugins, stats, 'trending'), picks, new Set(), (slot) =>
    exploreGap(gaps, slot),
  ).filter(({preset}) => !seen.has(preset.id) && seen.add(preset.id));
  return {cards: cards.map(({preset, isNew}) => ({plugin: preset, isNew})), fresh};
}
