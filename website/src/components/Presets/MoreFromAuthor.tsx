import {useEffect, useState, type ReactNode} from 'react';
import Link from '@docusaurus/Link';
import type {PresetSummary} from './api';
import {fetchAuthorPresets} from './cache';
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
    fetchAuthorPresets(base, login)
      .then((all) => {
        if (!cancelled) setItems(all.filter((preset) => preset.id !== excludeId).reverse().slice(0, SHOWN));
      })
      .catch(() => {});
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
            <PresetListItem base={base} preset={preset} />
          </li>
        ))}
      </ul>
    </aside>
  );
}
