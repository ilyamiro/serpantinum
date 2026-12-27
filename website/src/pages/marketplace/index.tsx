import {useEffect, useMemo, useState, type ReactNode} from 'react';
import BrowserOnly from '@docusaurus/BrowserOnly';
import Link from '@docusaurus/Link';
import Layout from '@theme/Layout';
import LoadFailed from '@site/src/components/Marketplace/LoadFailed';
import BookmarkIcon from '@site/src/components/Marketplace/BookmarkIcon';
import {
  kindsOf,
  ownerAvatar,
  ownerOf,
  rankAuthors,
  sortPlugins,
  usePluginStats,
  useRegistry,
  type Plugin,
  type PluginSort,
  type PluginStats,
} from '@site/src/components/Marketplace/registry';
import own from '@site/src/components/Marketplace/styles.module.css';
import {formatCount, useSession, type AuthorSort} from '@site/src/components/Presets/api';
import AuthBar from '@site/src/components/Presets/AuthBar';
import {AuthorRanking} from '@site/src/components/Presets/AuthorLeaderboard';
import PresetImage from '@site/src/components/Presets/PresetImage';
import styles from '@site/src/components/Presets/styles.module.css';

const VISIBLE_TAGS = 10;

type Sort = PluginSort | 'authors';

const SORTS: {id: Sort; label: string}[] = [
  {id: 'trending', label: 'Trending'},
  {id: 'popular', label: 'Popular'},
  {id: 'new', label: 'New'},
  {id: 'authors', label: 'Authors'},
];

const AUTHOR_SORTS: Record<string, AuthorSort> = {bookmarks: 'likes', trending: 'trending'};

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

interface CardProps {
  plugin: Plugin;
  stats: PluginStats;
  onAuthor: (login: string) => void;
}

function Card({plugin, stats, onAuthor}: CardProps): ReactNode {
  const owner = ownerOf(plugin);
  const downloads = stats.downloads && (stats.downloads[plugin.id] ?? 0);
  const bookmarks = stats.bookmarks && (stats.bookmarks[plugin.id] ?? 0);
  const comments = stats.comments && (stats.comments[plugin.id] ?? 0);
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
          <button type="button" className={styles.authorButton} onClick={() => onAuthor(owner)}>
            <img
              src={ownerAvatar(owner, 48)}
              alt=""
              width={20}
              height={20}
              loading="lazy"
              decoding="async"
              className={styles.avatar}
            />
            <span>{plugin.authors?.[0] ?? owner}</span>
          </button>
          <span className={styles.stats}>
            {downloads !== undefined && (
              <span title="Installs">
                <svg viewBox="0 0 24 24" className={styles.statIcon} aria-hidden="true">
                  <path d="M12 3v12m0 0l-4.5-4.5M12 15l4.5-4.5M5 19h14" />
                </svg>
                {formatCount(downloads)}
              </span>
            )}
            {bookmarks !== undefined && (
              <span title="Bookmarks">
                <BookmarkIcon className={styles.statIcon} />
                {formatCount(bookmarks)}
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

function Header({children}: {children?: ReactNode}): ReactNode {
  return (
    <div className={styles.header}>
      <div>
        <h1 className={styles.title}>Plugins</h1>
      </div>
      <div className={styles.authBar}>
        <Link to="/plugins/getting-started" className={styles.button}>
          Make a plugin
        </Link>
        {children}
      </div>
    </div>
  );
}

function Browse(): ReactNode {
  const session = useSession();
  const {registry, failed, retry} = useRegistry();
  const stats = usePluginStats();
  const [params] = useState(() => new URLSearchParams(window.location.search));
  const [sort, setSort] = useState<Sort>(SORTS.find((entry) => entry.id === params.get('sort'))?.id ?? 'trending');
  const [authorSort, setAuthorSort] = useState<AuthorSort>(AUTHOR_SORTS[params.get('by') ?? ''] ?? 'downloads');
  const [query, setQuery] = useState(params.get('q') ?? '');
  const [tag, setTag] = useState(params.get('tag') ?? '');
  const [author, setAuthor] = useState(params.get('author') ?? '');
  const [bookmarked, setBookmarked] = useState(params.get('bookmarked') === '1');

  useEffect(() => {
    const url = new URL(window.location.href);
    const by = Object.keys(AUTHOR_SORTS).find((name) => AUTHOR_SORTS[name] === authorSort);
    for (const [name, value] of [
      ['sort', sort === 'trending' ? '' : sort],
      ['by', sort === 'authors' ? by : ''],
      ['q', query.trim()],
      ['tag', tag],
      ['author', author],
      ['bookmarked', bookmarked ? '1' : ''],
    ] as const) {
      if (value) url.searchParams.set(name, value);
      else url.searchParams.delete(name);
    }
    window.history.replaceState(window.history.state, '', url.pathname + url.search + url.hash);
    sessionStorage.setItem('marketplace:search', url.search);
  }, [sort, authorSort, query, tag, author, bookmarked]);

  useEffect(() => {
    if (bookmarked && session.ready && !session.signedIn) setBookmarked(false);
  }, [bookmarked, session.ready, session.signedIn]);

  const plugins = registry?.plugins ?? [];
  const tags = useMemo(() => {
    const top = topTags(plugins);
    return tag && !top.includes(tag) ? [tag, ...top] : top;
  }, [plugins, tag]);
  const loading = !registry || !stats || (bookmarked && !session.ready);
  const mine = Boolean(session.me && author.toLowerCase() === session.me.login.toLowerCase());
  const words = query.toLowerCase().split(/\s+/).filter(Boolean);
  const shown =
    loading || sort === 'authors'
      ? []
      : sortPlugins(plugins, stats, sort).filter(
          (plugin) =>
            (!tag || plugin.tags?.includes(tag)) &&
            (!author || ownerOf(plugin).toLowerCase() === author.toLowerCase()) &&
            (!bookmarked || session.me?.bookmarks?.includes(plugin.id)) &&
            matches(plugin, words),
        );
  const authors = useMemo(
    () => (registry && stats && sort === 'authors' ? rankAuthors(registry.plugins, stats, authorSort) : []),
    [registry, stats, sort, authorSort],
  );

  const toggle = (change: (login: string) => void) => {
    if (!session.me) {
      session.signIn();
      return;
    }
    if (sort === 'authors') setSort('trending');
    change(session.me.login);
  };

  const openAuthor = (login: string) => {
    setQuery('');
    setTag('');
    setBookmarked(false);
    setSort('popular');
    setAuthor(login);
  };

  const searchLabel = sort === 'authors' ? 'Search authors' : 'Search plugins';

  return (
    <>
      <Header>
        <AuthBar session={session} showUpload={false} />
      </Header>
      <div className={`${styles.toolbar} ${sort === 'authors' ? styles.toolbarTight : ''}`}>
        <div className={styles.filters}>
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
          <div className={styles.tabs}>
            <button
              type="button"
              aria-pressed={bookmarked}
              title={session.signedIn ? undefined : 'Sign in to see plugins you bookmarked'}
              className={`${styles.tab} ${styles.tabWithIcon} ${bookmarked ? styles.tabActive : ''}`}
              onClick={() => toggle(() => setBookmarked(!bookmarked))}>
              <BookmarkIcon className={styles.tabHeart} />
              Bookmarks
            </button>
            <button
              type="button"
              aria-pressed={mine}
              title={session.signedIn ? undefined : 'Sign in to see your plugins'}
              className={`${styles.tab} ${styles.tabWithIcon} ${mine ? styles.tabActive : ''}`}
              onClick={() => toggle((login) => setAuthor(mine ? '' : login))}>
              <svg viewBox="0 0 24 24" className={styles.tabHeart} aria-hidden="true">
                <circle cx="12" cy="8" r="4" />
                <path d="M4 20.5c0-4 3.6-6.5 8-6.5s8 2.5 8 6.5z" />
              </svg>
              My plugins
            </button>
          </div>
        </div>
        <input
          type="search"
          className={styles.search}
          placeholder={searchLabel}
          aria-label={searchLabel}
          value={query}
          onChange={(event) => setQuery(event.target.value)}
        />
      </div>
      {failed && <LoadFailed retry={retry} />}
      {!failed && sort === 'authors' && (
        <AuthorRanking
          kind="plugin"
          authors={authors}
          loading={loading}
          sort={authorSort}
          onSortChange={setAuthorSort}
          query={query}
          onAuthor={openAuthor}
        />
      )}
      {!failed && sort !== 'authors' && (
        <>
          {tags.length > 0 && (
            <div className={styles.chips}>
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
          )}
          {author && !mine && (
            <div className={styles.filterNote}>
              <span>Showing plugins by {author}</span>
              <button type="button" className={styles.button} onClick={() => setAuthor('')}>
                Clear
              </button>
            </div>
          )}
          <div className={styles.grid}>
            {loading && Array.from({length: 8}, (_, i) => <div key={i} className={styles.skeleton} />)}
            {!loading && plugins.length === 0 && (
              <div className={styles.state}>
                <p className={styles.stateTitle}>No plugins yet</p>
                <p>
                  New plugins show up here once they have been checked. <Link to="/plugins/publishing">Publish yours</Link>
                </p>
              </div>
            )}
            {!loading && plugins.length > 0 && shown.length === 0 && (
              <div className={styles.state}>
                <p className={styles.stateTitle}>Nothing found</p>
                <p>{bookmarked ? 'Plugins you bookmark will show up here.' : 'Try another search or filter.'}</p>
              </div>
            )}
            {shown.map((plugin) => (
              <Card key={plugin.id} plugin={plugin} stats={stats ?? {}} onAuthor={setAuthor} />
            ))}
          </div>
        </>
      )}
    </>
  );
}

export default function Marketplace(): ReactNode {
  return (
    <Layout title="Plugins" description="Browse and install plugins for Serpantinum">
      <div className={`${styles.page} ${styles.pageBrowse}`}>
        <BrowserOnly fallback={<Header />}>{() => <Browse />}</BrowserOnly>
      </div>
    </Layout>
  );
}
