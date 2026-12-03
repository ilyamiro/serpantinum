import {useEffect, useState, type ReactNode} from 'react';
import Link from '@docusaurus/Link';
import {apiFetch, type PresetSummary} from './api';
import PresetListItem from './PresetListItem';
import styles from './styles.module.css';

const SHOWN = 3;

interface Props {
  base: string;
  login: string;
  excludeId: string;
}

export default function MoreFromAuthor({base, login, excludeId}: Props): ReactNode {
  const [items, setItems] = useState<PresetSummary[]>([]);

  useEffect(() => {
    let cancelled = false;
    setItems([]);
    (async () => {
      const all: PresetSummary[] = [];
      let cursor: string | null = null;
      do {
        const params = new URLSearchParams({sort: 'popular', author: login});
        if (cursor) params.set('cursor', cursor);
        const data = await apiFetch<{presets: PresetSummary[]; next: string | null}>(
          base,
          `/v1/presets?${params.toString()}`,
          {auth: false},
        );
        all.push(...data.presets);
        cursor = data.next;
      } while (cursor && !cancelled);
      if (!cancelled) setItems(all.filter((preset) => preset.id !== excludeId).reverse().slice(0, SHOWN));
    })().catch(() => {});
    return () => {
      cancelled = true;
    };
  }, [base, login, excludeId]);

  if (items.length === 0) return null;

  return (
    <aside className={`${styles.panel} ${styles.moreFromAuthor}`}>
      <div className={styles.moreFromAuthorHeader}>
        <h2 className={styles.panelTitle}>More from this author</h2>
        <Link to={`/presets?author=${encodeURIComponent(login)}`} className={styles.moreFromAuthorLink}>
          See all
        </Link>
      </div>
      <ul className={styles.freshList}>
        {items.map((preset) => (
          <li key={preset.id}>
            <PresetListItem preset={preset} />
          </li>
        ))}
      </ul>
    </aside>
  );
}
