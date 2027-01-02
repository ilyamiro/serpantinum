import type {ReactNode} from 'react';
import Link from '@docusaurus/Link';
import PresetImage from '@site/src/components/Presets/PresetImage';
import {useRegistry} from './registry';
import styles from './styles.module.css';

export default function UsedPlugins({plugins}: {plugins: {id: string; name: string}[]}): ReactNode {
  const {registry} = useRegistry();
  return (
    <div className={styles.used}>
      {plugins.map(({id, name}) => {
        const preview = registry?.plugins.find((plugin) => plugin.id === id)?.preview;
        return (
          <Link key={id} to={`/marketplace/view?id=${encodeURIComponent(id)}`} className={styles.usedCard}>
            <span className={styles.usedMedia}>
              {preview ? (
                <PresetImage src={preview} variant="card" alt="" />
              ) : (
                <svg viewBox="0 0 24 24" aria-hidden="true">
                  <path d="M20.5 11H19V7a2 2 0 0 0-2-2h-4V3.5a2.5 2.5 0 0 0-5 0V5H4a2 2 0 0 0-2 2v3.8h1.5a2.7 2.7 0 0 1 0 5.4H2V20a2 2 0 0 0 2 2h3.8v-1.5a2.7 2.7 0 0 1 5.4 0V22H17a2 2 0 0 0 2-2v-4h1.5a2.5 2.5 0 0 0 0-5z" />
                </svg>
              )}
            </span>
            <span className={styles.usedName}>{name}</span>
          </Link>
        );
      })}
    </div>
  );
}
