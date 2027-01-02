import {useCallback, useEffect, useState} from 'react';
import useDocusaurusContext from '@docusaurus/useDocusaurusContext';
import {
  apiFetch,
  rememberBookmark,
  usePresetsApi,
  type AuthorLeaderboardEntry,
  type AuthorSort,
} from '@site/src/components/Presets/api';

export interface Plugin {
  id: string;
  repo: string;
  commit: string;
  version: string;
  name: string;
  description?: string;
  authors?: string[];
  tags?: string[];
  permissions?: string[];
  contributes?: string[];
  serpantinum?: string;
  homepage?: string;
  license?: string;
  preview?: string;
  addedAt?: string;
  approvedAt?: string;
}

interface Revoked {
  id: string;
  commit?: string | null;
  reason?: string;
}

export interface Registry {
  plugins: Plugin[];
  revoked: Revoked[];
}

export const PERMISSIONS: Record<string, [string, string]> = {
  media: ['Media', "Read what's playing and control media players"],
  audio: ['Audio', 'Read and change the volume and see audio devices'],
  brightness: ['Brightness', 'See and change the screen brightness'],
  system: ['System info', 'Read CPU, memory, temperature, disk and battery state'],
  network: ['Network', 'See network state and make internet requests'],
  weather: ['Weather', 'Read the current weather'],
  location: ['Location', 'Read your approximate location'],
  compositor: ['Windows and workspaces', 'See windows and workspaces and switch between them'],
  notifications: ['Notifications', 'Read, clear and mute notifications'],
  clipboard: ['Clipboard', 'Read the clipboard history and copy text'],
  wallpaper: ['Wallpaper', 'See and change the wallpaper'],
  'theme-control': ['Theme control', 'Switch theme presets, the Matugen colors and the icons in the shell'],
  power: ['Power actions', 'Lock, suspend, restart, power off and log out'],
  'shell-settings': ['Shell settings', 'Read and change the global shell settings'],
  ipc: ['Shell IPC', 'Call other IPC targets of the shell'],
  exec: ['Run commands', 'Run any program with your user rights'],
};

const KINDS: Record<string, string> = {
  barModules: 'Bar module',
  widgets: 'Desktop widget',
  popups: 'Popup',
  windows: 'Window',
  launcher: 'Launcher',
  quickActions: 'Quick action tab',
  settingsTabs: 'Settings tab',
  settingsCards: 'Settings card',
  menuItems: 'Menu button',
  additions: 'Window addition',
  ipc: 'Commands',
};

export function kindsOf(plugin: Plugin): string[] {
  return (plugin.contributes ?? []).flatMap((key) => KINDS[key] ?? []);
}

export function webUrl(url?: string): string | undefined {
  return url && /^https?:\/\//i.test(url) ? url : undefined;
}

let cached: Registry | null = null;

async function load(url: string): Promise<Registry> {
  const response = await fetch(url);
  if (!response.ok) throw new Error(`HTTP ${response.status}`);
  const data = await response.json();
  const revoked: Revoked[] = data.revoked ?? [];
  const plugins = (data.plugins as Plugin[]).filter(
    (plugin) => !revoked.some((item) => item.id === plugin.id && (!item.commit || item.commit === plugin.commit)),
  );
  plugins.sort((a, b) => (b.addedAt ?? '').localeCompare(a.addedAt ?? '') || a.name.localeCompare(b.name));
  return {plugins, revoked};
}

export function useRegistry(): {registry: Registry | null; failed: boolean; retry: () => void} {
  const {siteConfig} = useDocusaurusContext();
  const url = String(siteConfig.customFields?.pluginRegistry);
  const [registry, setRegistry] = useState(cached);
  const [failed, setFailed] = useState(false);

  const retry = useCallback(() => {
    setFailed(false);
    load(url).then(
      (result) => {
        cached = result;
        setRegistry(result);
      },
      () => setFailed(true),
    );
  }, [url]);

  useEffect(() => {
    if (!cached) retry();
  }, [retry]);

  return {registry, failed, retry};
}

export interface PluginStats {
  downloads?: Record<string, number>;
  bookmarks?: Record<string, number>;
  comments?: Record<string, number>;
  trending?: Record<string, number>;
}

let cachedStats: PluginStats | null = null;
let statsChanged = false;

export function usePluginStats(): PluginStats | null {
  const base = usePresetsApi();
  const [stats, setStats] = useState(cachedStats);

  useEffect(() => {
    const cache = statsChanged ? 'reload' : 'default';
    statsChanged = false;
    apiFetch<PluginStats>(base, '/v1/plugins', {auth: false, cache}).then(
      (result) => {
        cachedStats = result;
        setStats(result);
      },
      () => setStats((current) => current ?? {}),
    );
  }, [base]);

  return stats;
}

export async function setBookmark(base: string, id: string, bookmarked: boolean): Promise<number> {
  const {bookmarks} = await apiFetch<{bookmarks: number}>(base, `/v1/plugins/${encodeURIComponent(id)}/bookmark`, {
    method: bookmarked ? 'PUT' : 'DELETE',
  });
  rememberBookmark(id, bookmarked);
  if (cachedStats) cachedStats = {...cachedStats, bookmarks: {...cachedStats.bookmarks, [id]: bookmarks}};
  statsChanged = true;
  return bookmarks;
}

export function ownerOf(plugin: Plugin): string {
  return plugin.repo.split('/')[0];
}

export function ownerAvatar(owner: string, size: number): string {
  return `https://github.com/${owner}.png?size=${size}`;
}

export type PluginSort = 'trending' | 'popular' | 'new';

const BOOKMARK_WEIGHT = 3;

export function sortPlugins(plugins: Plugin[], stats: PluginStats, sort: PluginSort): Plugin[] {
  if (sort === 'new') return plugins;
  const score = ({id}: Plugin) =>
    sort === 'trending'
      ? (stats.trending?.[id] ?? 0)
      : (stats.downloads?.[id] ?? 0) + BOOKMARK_WEIGHT * (stats.bookmarks?.[id] ?? 0);
  return [...plugins].sort((a, b) => score(b) - score(a));
}

export function rankAuthors(plugins: Plugin[], stats: PluginStats, sort: AuthorSort): AuthorLeaderboardEntry[] {
  const authors = new Map<string, AuthorLeaderboardEntry>();
  for (const plugin of sortPlugins(plugins, stats, 'popular')) {
    const login = ownerOf(plugin);
    const key = login.toLowerCase();
    const entry = authors.get(key) ?? {
      login,
      avatar: ownerAvatar(login, 128),
      presets: 0,
      downloads: 0,
      likes: 0,
      trending: 0,
      previews: [],
    };
    entry.presets += 1;
    entry.downloads += stats.downloads?.[plugin.id] ?? 0;
    entry.likes += stats.bookmarks?.[plugin.id] ?? 0;
    entry.trending += stats.trending?.[plugin.id] ?? 0;
    if (plugin.preview && entry.previews.length < 3) {
      entry.previews.push({id: plugin.id, name: plugin.name, previewUrl: plugin.preview, accent: []});
    }
    authors.set(key, entry);
  }
  return [...authors.values()].sort(
    (a, b) =>
      b[sort] - a[sort] ||
      b.downloads - a.downloads ||
      b.likes - a.likes ||
      b.presets - a.presets ||
      a.login.localeCompare(b.login),
  );
}
