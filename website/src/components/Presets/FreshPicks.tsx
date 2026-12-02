import {useEffect, useState, type ReactNode} from 'react';
import Link from '@docusaurus/Link';
import {apiFetch, formatCount, type PresetSummary} from './api';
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

export function useFreshPicks(base: string, enabled: boolean): PresetSummary[] {
  const [items, setItems] = useState<PresetSummary[]>([]);
  useEffect(() => {
    if (!enabled) return;
    let cancelled = false;
    apiFetch<{presets: PresetSummary[]}>(base, '/v1/fresh', {auth: false})
      .then((data) => {
        if (!cancelled) setItems(data.presets.length >= MIN_FRESH ? shuffled(data.presets).slice(0, SHOWN) : []);
      })
      .catch(() => {});
    return () => {
      cancelled = true;
    };
  }, [base, enabled]);
  return enabled ? items : [];
}

export default function FreshPicks({items}: {items: PresetSummary[]}): ReactNode {
  return (
    <aside className={styles.fresh} aria-labelledby="fresh-title">
      <h2 id="fresh-title" className={styles.freshTitle}>
        You may find these interesting
      </h2>
      <p className={styles.freshHint}>Newer and smaller presets that are starting to grow</p>
      <ul className={styles.freshList}>
        {items.map((preset) => {
          const [a, b] = preset.accent ?? [];
          return (
            <li key={preset.id}>
              <Link to={`/presets/view?id=${preset.id}`} className={styles.freshItem}>
                <span
                  className={styles.freshThumb}
                  style={{backgroundImage: a && b ? `linear-gradient(135deg, ${a}, ${b})` : undefined}}>
                  <img src={preset.previewUrl} alt="" loading="lazy" />
                </span>
                <span className={styles.freshText}>
                  <span className={styles.freshName}>{preset.name}</span>
                  <span className={styles.freshMeta}>{preset.author.login}</span>
                  <span className={`${styles.stats} ${styles.freshStats}`}>
                    <span title="Installs">
                      <svg viewBox="0 0 24 24" className={styles.statIcon} aria-hidden="true">
                        <path d="M12 3v12m0 0l-4.5-4.5M12 15l4.5-4.5M5 19h14" />
                      </svg>
                      {formatCount(preset.downloads)}
                    </span>
                    <span title="Likes">
                      <svg viewBox="0 0 24 24" className={styles.statIcon} aria-hidden="true">
                        <path d="M12 20s-7-4.4-7-10a4 4 0 017-2.6A4 4 0 0119 10c0 5.6-7 10-7 10z" />
                      </svg>
                      {formatCount(preset.likes)}
                    </span>
                    <span title="Comments">
                      <svg viewBox="0 0 24 24" className={styles.statIcon} aria-hidden="true">
                        <path d="M5 5h14a1 1 0 011 1v9a1 1 0 01-1 1h-8l-4 3.5V16H5a1 1 0 01-1-1V6a1 1 0 011-1z" />
                      </svg>
                      {formatCount(preset.comments ?? 0)}
                    </span>
                  </span>
                </span>
              </Link>
            </li>
          );
        })}
      </ul>
    </aside>
  );
}
