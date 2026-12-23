import {useEffect, useRef, useState, type ReactNode} from 'react';
import type {PresetSummary} from './api';
import {fetchFreshPicks, getCachedFresh} from './cache';
import PresetListItem from './PresetListItem';
import styles from './styles.module.css';

const MIN_FRESH = 3;
const SHOWN = 10;

function shuffled<T>(items: T[]): T[] {
  const out = [...items];
  for (let i = out.length - 1; i > 0; i--) {
    const j = Math.floor(Math.random() * (i + 1));
    [out[i], out[j]] = [out[j], out[i]];
  }
  return out;
}

function pickShown(list: PresetSummary[]): PresetSummary[] {
  return list.length >= MIN_FRESH ? shuffled(list).slice(0, SHOWN) : [];
}

export function useFreshPicks(base: string, enabled: boolean, initial: PresetSummary[] = []): PresetSummary[] {
  const [items, setItems] = useState<PresetSummary[]>(() => {
    if (initial.length > 0) return initial;
    if (!enabled) return [];
    const cached = getCachedFresh(base);
    return cached ? pickShown(cached) : [];
  });
  const restoredRef = useRef(initial.length > 0);
  useEffect(() => {
    if (!enabled) {
      restoredRef.current = false;
      return;
    }
    if (restoredRef.current) return;
    let cancelled = false;
    fetchFreshPicks(base)
      .then((list) => {
        if (!cancelled) setItems((current) => (current.length > 0 ? current : pickShown(list)));
      })
      .catch(() => {});
    return () => {
      cancelled = true;
    };
  }, [base, enabled]);
  return enabled ? items : [];
}

export default function FreshPicks({base, items}: {base: string; items: PresetSummary[]}): ReactNode {
  return (
    <aside className={styles.fresh} aria-labelledby="fresh-title">
      <h2 id="fresh-title" className={styles.freshTitle}>
        You may find these interesting
      </h2>
      <p className={styles.freshHint}>Newer and smaller presets that are starting to grow</p>
      <ul className={styles.freshList}>
        {items.map((preset, index) => (
          <li key={preset.id}>
            <PresetListItem base={base} preset={preset} eager={index < 5} />
          </li>
        ))}
      </ul>
    </aside>
  );
}
