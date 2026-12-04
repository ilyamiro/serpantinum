import {useEffect, useRef, useState} from 'react';
import {apiFetch, type PresetSummary} from './api';

export const EXPLORE_EVERY = 4;
const MAX_PER_REQUEST = 12;

export function useExplorePicks(base: string, enabled: boolean, shown: number): PresetSummary[] {
  const [picks, setPicks] = useState<PresetSummary[]>([]);
  const picksRef = useRef<PresetSummary[]>([]);

  useEffect(() => {
    if (enabled && shown > 0) return;
    picksRef.current = [];
    setPicks([]);
  }, [enabled, shown]);

  useEffect(() => {
    const wanted = Math.min(MAX_PER_REQUEST, Math.floor(shown / (EXPLORE_EVERY - 1)) - picksRef.current.length);
    if (!enabled || wanted <= 0) return;
    let cancelled = false;
    const params = new URLSearchParams({n: String(wanted)});
    if (picksRef.current.length > 0) params.set('exclude', picksRef.current.map((preset) => preset.id).join(','));
    apiFetch<{presets: PresetSummary[]}>(base, `/v1/explore?${params.toString()}`, {auth: false})
      .then((data) => {
        if (cancelled) return;
        const seen = new Set(picksRef.current.map((preset) => preset.id));
        picksRef.current = [...picksRef.current, ...data.presets.filter((preset) => !seen.has(preset.id))];
        setPicks(picksRef.current);
      })
      .catch(() => {});
    return () => {
      cancelled = true;
    };
  }, [base, enabled, shown]);

  return enabled ? picks : [];
}

export function withExplorePicks(items: PresetSummary[], picks: PresetSummary[], taken: Set<string>) {
  const queue = picks.filter((preset) => !taken.has(preset.id));
  const out: {preset: PresetSummary; isNew: boolean}[] = [];
  items.forEach((preset, index) => {
    out.push({preset, isNew: false});
    if ((index + 1) % (EXPLORE_EVERY - 1) === 0 && queue.length > 0) out.push({preset: queue.shift()!, isNew: true});
  });
  return out;
}
