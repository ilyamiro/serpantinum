import {useCallback, useEffect, useRef, useState, type MutableRefObject} from 'react';
import {apiFetch, type PresetSummary} from './api';
import {rememberSummaries} from './cache';

const MIN_GAP = 2;
const MAX_GAP = 5;
const MAX_PER_REQUEST = 12;

export function useExplorePicks(
  base: string,
  enabled: boolean,
  shown: number,
  initial: PresetSummary[] = [],
): PresetSummary[] {
  const [picks, setPicks] = useState<PresetSummary[]>(initial);
  const picksRef = useRef<PresetSummary[]>(initial);

  useEffect(() => {
    if (enabled && shown > 0) return;
    picksRef.current = [];
    setPicks([]);
  }, [enabled, shown]);

  useEffect(() => {
    const wanted = Math.min(MAX_PER_REQUEST, Math.floor(shown / MIN_GAP) - picksRef.current.length);
    if (!enabled || wanted <= 0) return;
    let cancelled = false;
    const params = new URLSearchParams({n: String(wanted)});
    if (picksRef.current.length > 0) params.set('exclude', picksRef.current.map((preset) => preset.id).join(','));
    apiFetch<{presets: PresetSummary[]}>(base, `/v1/explore?${params.toString()}`, {auth: false})
      .then((data) => {
        if (cancelled) return;
        rememberSummaries(data.presets);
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

export function exploreGap(gaps: number[], slot: number): number {
  while (gaps.length <= slot) gaps.push(MIN_GAP + Math.floor(Math.random() * (MAX_GAP - MIN_GAP + 1)));
  return gaps[slot];
}

export function useExploreGaps(gaps: MutableRefObject<number[]>): (slot: number) => number {
  return useCallback((slot: number) => exploreGap(gaps.current, slot), [gaps]);
}

export function withExplorePicks<T extends {id: string}>(
  items: T[],
  picks: T[],
  taken: Set<string>,
  gap: (slot: number) => number,
) {
  const queue = picks.filter((preset) => !taken.has(preset.id));
  const out: {preset: T; isNew: boolean}[] = [];
  let slot = 0;
  let next = gap(0);
  items.forEach((preset, index) => {
    out.push({preset, isNew: false});
    if (index + 1 === next && queue.length > 0) {
      out.push({preset: queue.shift()!, isNew: true});
      slot += 1;
      next += gap(slot);
    }
  });
  return out;
}
