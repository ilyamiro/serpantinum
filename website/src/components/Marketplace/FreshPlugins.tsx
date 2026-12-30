import type {ReactNode} from 'react';
import Link from '@docusaurus/Link';
import PresetImage from '@site/src/components/Presets/PresetImage';
import styles from '@site/src/components/Presets/styles.module.css';
import PluginCounts from './PluginCounts';
import {ownerOf, type Plugin, type PluginStats} from './registry';

export default function FreshPlugins({plugins, stats}: {plugins: Plugin[]; stats: PluginStats}): ReactNode {
  return (
    <aside className={styles.fresh} aria-labelledby="fresh-title">
      <h2 id="fresh-title" className={styles.freshTitle}>
        You may find these interesting
      </h2>
      <p className={styles.freshHint}>Newer and smaller plugins that are starting to grow</p>
      <ul className={styles.freshList}>
        {plugins.map((plugin) => (
          <li key={plugin.id}>
            <Link to={`/marketplace/view?id=${encodeURIComponent(plugin.id)}`} className={styles.freshItem}>
              <span className={styles.freshThumb}>
                {plugin.preview && <PresetImage src={plugin.preview} variant="thumb" alt="" loading="lazy" />}
              </span>
              <span className={styles.freshText}>
                <span className={styles.freshName}>{plugin.name}</span>
                <span className={styles.freshMeta}>{plugin.authors?.[0] ?? ownerOf(plugin)}</span>
                <span className={`${styles.stats} ${styles.freshStats}`}>
                  <PluginCounts id={plugin.id} stats={stats} />
                </span>
              </span>
            </Link>
          </li>
        ))}
      </ul>
    </aside>
  );
}
