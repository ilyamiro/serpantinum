import {useCallback, useEffect, useRef, useState, type ReactNode} from 'react';
import Layout from '@theme/Layout';
import BrowserOnly from '@docusaurus/BrowserOnly';
import AuthBar from '@site/src/components/Presets/AuthBar';
import PresetCard from '@site/src/components/Presets/PresetCard';
import {
  apiFetch,
  errorText,
  usePresetsApi,
  useTopTags,
  useSession,
  type PresetSummary,
} from '@site/src/components/Presets/api';
import styles from '@site/src/components/Presets/styles.module.css';

type Sort = 'trending' | 'popular' | 'new';

const SORTS: {id: Sort; label: string}[] = [
  {id: 'trending', label: 'Trending'},
  {id: 'popular', label: 'Popular'},
  {id: 'new', label: 'New'},
];

interface ListResponse {
  presets: PresetSummary[];
  next: string | null;
}

function Browse(): ReactNode {
  const base = usePresetsApi();
  const session = useSession();
  const [sort, setSort] = useState<Sort>('trending');
  const [query, setQuery] = useState('');
  const [debounced, setDebounced] = useState('');
  const [tag, setTag] = useState(() => new URLSearchParams(window.location.search).get('tag') ?? '');
  const topTags = useTopTags(base);
  const [author, setAuthor] = useState(() => new URLSearchParams(window.location.search).get('author') ?? '');
  const [items, setItems] = useState<PresetSummary[]>([]);
  const [next, setNext] = useState<string | null>(null);
  const [loading, setLoading] = useState(true);
  const [loadingMore, setLoadingMore] = useState(false);
  const [error, setError] = useState('');
  const [reloadKey, setReloadKey] = useState(0);
  const requestRef = useRef(0);

  useEffect(() => {
    const timer = setTimeout(() => setDebounced(query.trim()), 300);
    return () => clearTimeout(timer);
  }, [query]);

  const buildPath = useCallback(
    (cursor?: string) => {
      const params = new URLSearchParams({sort});
      if (debounced) params.set('q', debounced);
      if (tag) params.set('tag', tag);
      if (author) params.set('author', author);
      if (cursor) params.set('cursor', cursor);
      return `/v1/presets?${params.toString()}`;
    },
    [sort, debounced, tag, author],
  );

  useEffect(() => {
    const id = ++requestRef.current;
    setLoading(true);
    setError('');
    apiFetch<ListResponse>(base, buildPath(), {auth: false})
      .then((data) => {
        if (id !== requestRef.current) return;
        setItems(data.presets);
        setNext(data.next);
        setLoading(false);
      })
      .catch((err) => {
        if (id !== requestRef.current) return;
        setItems([]);
        setNext(null);
        setError(errorText(err));
        setLoading(false);
      });
  }, [base, buildPath, reloadKey]);

  const loadMore = useCallback(() => {
    if (!next || loadingMore) return;
    const id = requestRef.current;
    setLoadingMore(true);
    apiFetch<ListResponse>(base, buildPath(next), {auth: false})
      .then((data) => {
        if (id !== requestRef.current) return;
        setItems((current) => {
          const seen = new Set(current.map((item) => item.id));
          return [...current, ...data.presets.filter((item) => !seen.has(item.id))];
        });
        setNext(data.next);
      })
      .catch((err) => {
        if (id === requestRef.current) setError(errorText(err));
      })
      .finally(() => setLoadingMore(false));
  }, [base, buildPath, next, loadingMore]);

  const selectTag = useCallback((nextTag: string) => {
    setTag(nextTag);
    const url = new URL(window.location.href);
    if (nextTag) {
      url.searchParams.set('tag', nextTag);
    } else {
      url.searchParams.delete('tag');
    }
    window.history.replaceState(null, '', url.pathname + url.search + url.hash);
  }, []);

  const chipTags = tag && !topTags.some((entry) => entry.tag === tag) ? [{tag, count: 0}, ...topTags] : topTags;

  return (
    <div className={styles.page}>
      <div className={styles.header}>
        <div>
          <h1 className={styles.title}>Community presets</h1>
          <p className={styles.subtitle}>Settings, widgets and wallpapers shared by the Serpantinum community.</p>
        </div>
        <AuthBar session={session} />
      </div>

      <div className={styles.toolbar}>
        <div className={styles.tabs} role="tablist">
          {SORTS.map((entry) => (
            <button
              key={entry.id}
              type="button"
              role="tab"
              aria-selected={sort === entry.id}
              className={`${styles.tab} ${sort === entry.id ? styles.tabActive : ''}`}
              onClick={() => setSort(entry.id)}>
              {entry.label}
            </button>
          ))}
        </div>
        <input
          type="search"
          className={styles.search}
          placeholder="Search presets"
          aria-label="Search presets"
          value={query}
          onChange={(event) => setQuery(event.target.value)}
        />
      </div>

      {chipTags.length > 0 && (
        <div className={styles.chips}>
          {chipTags.map((entry) => (
            <button
              key={entry.tag}
              type="button"
              className={`${styles.chip} ${tag === entry.tag ? styles.chipActive : ''}`}
              onClick={() => selectTag(tag === entry.tag ? '' : entry.tag)}>
              {entry.tag}
              {entry.count > 0 && <span className={styles.chipCount}>{entry.count}</span>}
            </button>
          ))}
        </div>
      )}

      {author && (
        <div className={styles.filterNote}>
          <span>Showing presets by {author}</span>
          <button type="button" className={styles.button} onClick={() => setAuthor('')}>
            Clear
          </button>
        </div>
      )}

      <div className={styles.grid}>
        {loading &&
          Array.from({length: 8}, (_, index) => <div key={index} className={styles.skeleton} />)}
        {!loading && error && (
          <div className={styles.state}>
            <p className={styles.stateTitle}>Could not load presets</p>
            <p>{error}</p>
            <button type="button" className={styles.button} onClick={() => setReloadKey((key) => key + 1)}>
              Try again
            </button>
          </div>
        )}
        {!loading && !error && items.length === 0 && (
          <div className={styles.state}>
            <p className={styles.stateTitle}>No presets found</p>
            <p>Try another search or filter.</p>
          </div>
        )}
        {!loading &&
          items.map((preset) => (
            <PresetCard key={preset.id} preset={preset} onAuthor={setAuthor} />
          ))}
      </div>

      {!loading && next && (
        <div className={styles.loadMore}>
          <button type="button" className={styles.button} disabled={loadingMore} onClick={loadMore}>
            {loadingMore ? 'Loading' : 'Load more'}
          </button>
        </div>
      )}
    </div>
  );
}

export default function PresetsPage(): ReactNode {
  return (
    <Layout title="Community presets" description="Browse and install Serpantinum presets shared by the community">
      <BrowserOnly>{() => <Browse />}</BrowserOnly>
    </Layout>
  );
}
