import type {ReactNode} from 'react';
import Link from '@docusaurus/Link';
import {formatCount, type PresetSummary} from './api';
import styles from './styles.module.css';

interface Props {
  preset: PresetSummary;
  isNew?: boolean;
  onAuthor: (login: string) => void;
}

export default function PresetCard({preset, isNew = false, onAuthor}: Props): ReactNode {
  const [a, b] = preset.accent ?? [];
  const placeholder = a && b ? `linear-gradient(135deg, ${a}, ${b})` : undefined;
  return (
    <article className={styles.card}>
      <Link to={`/presets/view?id=${preset.id}`} className={styles.cardMedia} style={{backgroundImage: placeholder}}>
        <img src={preset.previewUrl} alt={preset.name} loading="lazy" className={styles.cardImage} />
        {preset.video && (
          <span className={styles.liveBadge}>
            <svg viewBox="0 0 24 24" aria-hidden="true">
              <path d="M8 5.5v13l10.5-6.5z" />
            </svg>
            Live
          </span>
        )}
        {isNew && <span className={styles.newBadge}>New</span>}
      </Link>
      <div className={styles.cardBody}>
        <Link to={`/presets/view?id=${preset.id}`} className={styles.cardTitle}>
          {preset.name}
        </Link>
        <div className={styles.cardMeta}>
          <button type="button" className={styles.authorButton} onClick={() => onAuthor(preset.author.login)}>
            <img src={preset.author.avatar} alt="" className={styles.avatar} />
            <span>{preset.author.login}</span>
          </button>
          <span className={styles.stats}>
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
        </div>
        {preset.tags.length > 0 && (
          <div className={styles.tagRow}>
            {preset.tags.map((tag) => (
              <span key={tag} className={styles.tag}>
                {tag}
              </span>
            ))}
          </div>
        )}
      </div>
    </article>
  );
}
