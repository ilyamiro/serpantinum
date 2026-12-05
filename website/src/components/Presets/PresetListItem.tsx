import {memo, useEffect, useRef, type ReactNode} from 'react';
import Link from '@docusaurus/Link';
import {formatCount, type PresetSummary} from './api';
import {prefetchPreset, rememberActiveSummary} from './cache';
import PresetImage from './PresetImage';
import styles from './styles.module.css';

interface Props {
  base?: string;
  preset: PresetSummary;
  eager?: boolean;
}

const HOVER_PREFETCH_DELAY_MS = 60;

export default memo(function PresetListItem({base = '', preset, eager = false}: Props): ReactNode {
  const [a, b] = preset.accent ?? [];
  const hoverTimer = useRef<ReturnType<typeof setTimeout> | null>(null);

  useEffect(
    () => () => {
      if (hoverTimer.current) clearTimeout(hoverTimer.current);
    },
    [],
  );

  const schedulePrefetch = () => {
    if (!base || hoverTimer.current) return;
    hoverTimer.current = setTimeout(() => {
      hoverTimer.current = null;
      prefetchPreset(base, preset);
    }, HOVER_PREFETCH_DELAY_MS);
  };

  const cancelPrefetch = () => {
    if (hoverTimer.current) {
      clearTimeout(hoverTimer.current);
      hoverTimer.current = null;
    }
  };

  const immediatePrefetch = () => {
    cancelPrefetch();
    if (base) prefetchPreset(base, preset);
  };

  const onNavigate = () => {
    rememberActiveSummary(preset);
    immediatePrefetch();
  };

  return (
    <Link
      to={`/presets/view?id=${preset.id}`}
      className={styles.freshItem}
      onPointerEnter={schedulePrefetch}
      onPointerLeave={cancelPrefetch}
      onFocus={immediatePrefetch}
      onPointerDown={immediatePrefetch}
      onTouchStart={immediatePrefetch}
      onClick={onNavigate}>
      <span
        className={styles.freshThumb}
        style={{backgroundImage: a && b ? `linear-gradient(135deg, ${a}, ${b})` : undefined}}>
        <PresetImage
          src={preset.previewUrl}
          variant="thumb"
          alt=""
          loading={eager ? 'eager' : 'lazy'}
          fetchPriority={eager ? 'high' : 'low'}
        />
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
  );
});
