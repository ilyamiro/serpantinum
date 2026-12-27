import {useCallback, useEffect, useState} from 'react';
import useDocusaurusContext from '@docusaurus/useDocusaurusContext';
import {apiFetch, usePresetsApi} from '@site/src/components/Presets/api';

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
  system: ['System info', 'Read CPU, memory, temperature, disk and battery state'],
  network: ['Network', 'See network state and make internet requests'],
  weather: ['Weather', 'Read the current weather'],
  location: ['Location', 'Read your approximate location'],
  compositor: ['Windows and workspaces', 'See windows and workspaces and switch between them'],
  notifications: ['Notifications', 'Read, clear and mute notifications'],
  clipboard: ['Clipboard', 'Read the clipboard history and copy text'],
  wallpaper: ['Wallpaper', 'See and change the wallpaper'],
  'theme-control': ['Theme control', 'Switch theme presets and the Matugen colors'],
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
  menuItems: 'Menu button',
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
  downloads: Record<string, number>;
  comments?: Record<string, number>;
}

export function usePluginStats(): PluginStats | null {
  const base = usePresetsApi();
  const [stats, setStats] = useState<PluginStats | null>(null);

  useEffect(() => {
    apiFetch<PluginStats>(base, '/v1/plugins', {auth: false}).then(setStats, () => {});
  }, [base]);

  return stats;
}
