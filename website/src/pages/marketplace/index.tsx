import {useEffect, useMemo, useState, type ReactNode} from 'react';
import BrowserOnly from '@docusaurus/BrowserOnly';
import Link from '@docusaurus/Link';
import Layout from '@theme/Layout';
import LoadFailed from '@site/src/components/Marketplace/LoadFailed';
import {kindsOf, usePluginStats, useRegistry, type Plugin} from '@site/src/components/Marketplace/registry';
import own from '@site/src/components/Marketplace/styles.module.css';
import {formatCount} from '@site/src/components/Presets/api';
import PresetImage from '@site/src/components/Presets/PresetImage';
import styles from '@site/src/components/Presets/styles.module.css';

const VISIBLE_TAGS = 10;

function topTags(plugins: Plugin[]): string[] {
  const counts = new Map<string, number>();
  for (const tag of plugins.flatMap((plugin) => plugin.tags ?? [])) counts.set(tag, (counts.get(tag) ?? 0) + 1);
  return [...counts.keys()].sort((a, b) => counts.get(b)! - counts.get(a)! || a.localeCompare(b)).slice(0, VISIBLE_TAGS);
}

function matches(plugin: Plugin, words: string[]): boolean {
  const text = [plugin.name, plugin.id, plugin.description, ...(plugin.authors ?? []), ...(plugin.tags ?? []), ...kindsOf(plugin)]
    .join(' ')
    .toLowerCase();
  return words.every((word) => text.includes(word));
}

function Card({plugin, downloads, comments}: {plugin: Plugin; downloads?: number; comments?: number}): ReactNode {
  const target = `/marketplace/view?id=${encodeURIComponent(plugin.id)}`;
  return (
    <article className={styles.card}>
      <Link to={target} className={styles.cardMedia} aria-label={plugin.name}>
        {plugin.preview && (
          <PresetImage src={plugin.preview} variant="card" alt="" loading="lazy" className={styles.cardImage} />
        )}
      </Link>
      <div className={`${styles.cardBody} ${own.cardBody}`}>
        <Link to={target} className={styles.cardTitle}>
          {plugin.name}
        </Link>
        {plugin.description && <p className={own.summary}>{plugin.description}</p>}
        <div className={styles.tagRow}>
          {kindsOf(plugin)
            .slice(0, 3)
            .map((kind) => (
              <span key={kind} className={styles.tag}>
                {kind}
              </span>
            ))}
        </div>
        <div className={`${styles.cardMeta} ${own.cardFooter}`}>
          <span>{plugin.authors?.[0] ?? plugin.repo.split('/')[0]}</span>
          <span className={styles.stats}>
            {downloads !== undefined && (
              <span title="Installs">
                <svg viewBox="0 0 24 24" className={styles.statIcon} aria-hidden="true">
                  <path d="M12 3v12m0 0l-4.5-4.5M12 15l4.5-4.5M5 19h14" />
                </svg>
                {formatCount(downloads)}
              </span>
            )}
            {comments !== undefined && (
              <span title="Comments">
                <svg viewBox="0 0 24 24" className={styles.statIcon} aria-hidden="true">
                  <path d="M5 5h14a1 1 0 011 1v9a1 1 0 01-1 1h-8l-4 3.5V16H5a1 1 0 01-1-1V6a1 1 0 011-1z" />
                </svg>
                {formatCount(comments)}
              </span>
            )}
            <span>v{plugin.version}</span>
          </span>
        </div>
      </div>
    </article>
  );
}

function Browse(): ReactNode {
  const {registry, failed, retry} = useRegistry();
  const stats = usePluginStats();
  const [params] = useState(() => new URLSearchParams(window.location.search));
  const [query, setQuery] = useState(params.get('q') ?? '');
  const [tag, setTag] = useState(params.get('tag') ?? '');

  useEffect(() => {
    const url = new URL(window.location.href);
    for (const [name, value] of [['q', query.trim()], ['tag', tag]]) {
      if (value) url.searchParams.set(name, value);
      else url.searchParams.delete(name);
    }
    window.history.replaceState(window.history.state, '', url.pathname + url.search + url.hash);
  }, [query, tag]);

  const plugins = registry?.plugins ?? [];
  const tags = useMemo(() => {
    const top = topTags(plugins);
    return tag && !top.includes(tag) ? [tag, ...top] : top;
  }, [plugins, tag]);
  const words = query.toLowerCase().split(/\s+/).filter(Boolean);
  const shown = plugins.filter((plugin) => (!tag || plugin.tags?.includes(tag)) && matches(plugin, words));

  return (
    <>
      {plugins.length > 0 && (
        <div className={styles.toolbar}>
          <div className={styles.chips} style={{margin: 0}}>
            {['', ...tags].map((name) => (
              <button
                key={name}
                type="button"
                className={`${styles.chip} ${tag === name ? styles.chipActive : ''}`}
                aria-pressed={tag === name}
                onClick={() => setTag(name)}>
                {name || 'all'}
              </button>
            ))}
          </div>
          <input
            type="search"
            className={styles.search}
            placeholder="Search plugins"
            aria-label="Search plugins"
            value={query}
            onChange={(event) => setQuery(event.target.value)}
          />
        </div>
      )}
      <div className={styles.grid}>
        {!registry && !failed && Array.from({length: 8}, (_, i) => <div key={i} className={styles.skeleton} />)}
        {failed && <LoadFailed retry={retry} />}
        {registry && plugins.length === 0 && (
          <div className={styles.state}>
            <p className={styles.stateTitle}>No plugins yet</p>
            <p>
              New plugins show up here once they have been checked. <Link to="/plugins/publishing">Publish yours</Link>
            </p>
          </div>
        )}
        {plugins.length > 0 && shown.length === 0 && (
          <div className={styles.state}>
            <p className={styles.stateTitle}>Nothing found</p>
            <p>Try another word or tag.</p>
          </div>
        )}
        {shown.map((plugin) => (
          <Card
            key={plugin.id}
            plugin={plugin}
            downloads={stats ? (stats.downloads[plugin.id] ?? 0) : undefined}
            comments={stats?.comments ? (stats.comments[plugin.id] ?? 0) : undefined}
          />
        ))}
      </div>
    </>
  );
}

export default function Marketplace(): ReactNode {
  return (
    <Layout title="Plugins" description="Browse and install plugins for Serpantinum">
      <div className={`${styles.page} ${styles.pageBrowse}`}>
        <div className={styles.header}>
          <div>
            <h1 className={styles.title}>Plugins</h1>
          </div>
          <Link to="/plugins/getting-started" className={styles.button}>
            Make a plugin
          </Link>
        </div>
        <BrowserOnly>{() => <Browse />}</BrowserOnly>
      </div>
    </Layout>
  );
}
