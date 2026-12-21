import {useCallback, useEffect, useLayoutEffect, useMemo, useRef, useState, type ReactNode} from 'react';
import Head from '@docusaurus/Head';
import Layout from '@theme/Layout';
import BrowserOnly from '@docusaurus/BrowserOnly';
import AuthBar from '@site/src/components/Presets/AuthBar';
import AuthorLeaderboard from '@site/src/components/Presets/AuthorLeaderboard';
import FreshPicks, {useFreshPicks} from '@site/src/components/Presets/FreshPicks';
import Modal from '@site/src/components/Presets/Modal';
import PresetCard from '@site/src/components/Presets/PresetCard';
import {useExploreGaps, useExplorePicks, withExplorePicks} from '@site/src/components/Presets/explore';
import {
  apiFetch,
  banUser,
  errorText,
  usePresetsApi,
  useTopTags,
  useSession,
  type AuthorSort,
  type PresetSummary,
} from '@site/src/components/Presets/api';
import {
  fetchBrowsePage,
  getCachedBrowsePage,
  invalidateBrowseCaches,
  preloadViewRoute,
  rememberSummaries,
} from '@site/src/components/Presets/cache';
import styles from '@site/src/components/Presets/styles.module.css';

type Sort = 'trending' | 'popular' | 'new' | 'authors';

const SORTS: {id: Sort; label: string}[] = [
  {id: 'trending', label: 'Trending'},
  {id: 'popular', label: 'Popular'},
  {id: 'new', label: 'New'},
  {id: 'authors', label: 'Authors'},
];

const AUTHOR_SORTS: AuthorSort[] = ['downloads', 'likes', 'trending'];

const COLORS: {id: string; label: string; swatch: string}[] = [
  {id: 'red', label: 'Red', swatch: '#ff4500'},
  {id: 'orange', label: 'Orange', swatch: '#ffa500'},
  {id: 'yellow', label: 'Yellow', swatch: '#ffd700'},
  {id: 'green', label: 'Green', swatch: '#32cd32'},
  {id: 'blue', label: 'Blue', swatch: '#1e90ff'},
  {id: 'purple', label: 'Purple', swatch: '#8a2be2'},
  {id: 'pink', label: 'Pink', swatch: '#ff69b4'},
  {id: 'monochrome', label: 'Monochrome', swatch: '#a9a9a9'},
];

const VISIBLE_TAGS = 10;

function syncParam(name: string, value: string): void {
  const url = new URL(window.location.href);
  if (value) {
    url.searchParams.set(name, value);
  } else {
    url.searchParams.delete(name);
  }
  window.history.replaceState(null, '', url.pathname + url.search + url.hash);
}

interface ListResponse {
  presets: PresetSummary[];
  next: string | null;
}

const SNAPSHOT_KEY = 'presets:browse';

interface Snapshot {
  search: string;
  items: PresetSummary[];
  next: string | null;
  picks: PresetSummary[];
  gaps: number[];
  fresh: PresetSummary[];
  scroll: number;
}

function readSnapshot(): Snapshot | null {
  try {
    const snapshot = JSON.parse(sessionStorage.getItem(SNAPSHOT_KEY) ?? 'null') as Snapshot | null;
    return snapshot?.search === window.location.search ? snapshot : null;
  } catch {
    return null;
  }
}

function Browse(): ReactNode {
  const base = usePresetsApi();
  const session = useSession();
  const [sort, setSort] = useState<Sort>(() => {
    const value = new URLSearchParams(window.location.search).get('sort');
    return SORTS.find((entry) => entry.id === value)?.id ?? 'trending';
  });
  const [authorSort, setAuthorSort] = useState<AuthorSort>(() => {
    const value = new URLSearchParams(window.location.search).get('by') as AuthorSort | null;
    return value && AUTHOR_SORTS.includes(value) ? value : 'downloads';
  });
  const [query, setQuery] = useState(() => new URLSearchParams(window.location.search).get('q') ?? '');
  const [debounced, setDebounced] = useState(query.trim());
  const [tag, setTag] = useState(() => new URLSearchParams(window.location.search).get('tag') ?? '');
  const topTags = useTopTags(base);
  const [tagsOpen, setTagsOpen] = useState(false);
  const [tagQuery, setTagQuery] = useState('');
  const tagPanelRef = useRef<HTMLDivElement>(null);
  const [color, setColor] = useState(() => new URLSearchParams(window.location.search).get('color') ?? '');
  const [author, setAuthor] = useState(() => new URLSearchParams(window.location.search).get('author') ?? '');
  const [liked, setLiked] = useState(() => new URLSearchParams(window.location.search).get('liked') === '1');
  const [restored] = useState(() => {
    const snap = readSnapshot();
    if (snap) rememberSummaries([...snap.items, ...snap.picks, ...snap.fresh]);
    return snap;
  });
  const [items, setItems] = useState<PresetSummary[]>(restored?.items ?? []);
  const [next, setNext] = useState<string | null>(restored?.next ?? null);
  const [loading, setLoading] = useState(!restored);
  const [loadingMore, setLoadingMore] = useState(false);
  const [error, setError] = useState('');
  const [notice, setNotice] = useState('');
  const [banTarget, setBanTarget] = useState<string | null>(null);
  const [banning, setBanning] = useState(false);
  const [reloadKey, setReloadKey] = useState(0);
  const requestRef = useRef(0);
  const skipFetchRef = useRef<string | null>(null);
  const gapsRef = useRef<number[]>(restored?.gaps ?? []);

  useEffect(() => {
    const timer = setTimeout(preloadViewRoute, 120);
    return () => clearTimeout(timer);
  }, []);

  useEffect(() => {
    const timer = setTimeout(() => {
      setDebounced(query.trim());
      syncParam('q', query.trim());
    }, 300);
    return () => clearTimeout(timer);
  }, [query]);

  const buildPath = useCallback(
    (cursor?: string) => {
      const params = new URLSearchParams({sort});
      if (debounced) params.set('q', debounced);
      if (tag) params.set('tag', tag);
      if (color) params.set('color', color);
      if (author) params.set('author', author);
      if (liked) params.set('liked', '1');
      if (cursor) params.set('cursor', cursor);
      return `/v1/presets?${params.toString()}`;
    },
    [sort, debounced, tag, color, author, liked],
  );

  const searchRef = useRef(window.location.search);

  useEffect(() => {
    searchRef.current = window.location.search;
    sessionStorage.setItem('presets:search', window.location.search);
  }, [sort, authorSort, debounced, tag, color, author, liked]);

  useEffect(() => {
    if (liked && session.ready && !session.signedIn) {
      setLiked(false);
      syncParam('liked', '');
    }
  }, [liked, session.ready, session.signedIn]);

  const listReady = !liked || session.ready;

  if (restored && skipFetchRef.current === null) skipFetchRef.current = `${buildPath()}#0`;

  useEffect(() => {
    if (!listReady || sort === 'authors') return;
    const path = buildPath();
    const key = `${path}#${reloadKey}`;
    if (key === skipFetchRef.current) return;
    skipFetchRef.current = '';
    const id = ++requestRef.current;
    const cached = reloadKey === 0 ? getCachedBrowsePage(base, path, liked) : null;
    if (cached) {
      setItems(cached.presets);
      setNext(cached.next);
      setError('');
      setLoading(false);
      return;
    }
    setLoading(true);
    setError('');
    fetchBrowsePage(base, path, liked, reloadKey > 0)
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
  }, [base, buildPath, reloadKey, liked, listReady]);

  const loadMore = useCallback(() => {
    if (!next || loadingMore) return;
    const id = requestRef.current;
    setLoadingMore(true);
    apiFetch<ListResponse>(base, buildPath(next), {auth: liked})
      .then((data) => {
        if (id !== requestRef.current) return;
        rememberSummaries(data.presets);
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
  }, [base, buildPath, next, loadingMore, liked]);

  const selectTag = useCallback((nextTag: string) => {
    setTag(nextTag);
    syncParam('tag', nextTag);
  }, []);

  const selectColor = useCallback((nextColor: string) => {
    setColor(nextColor);
    syncParam('color', nextColor);
  }, []);

  const toggleLiked = () => {
    if (!session.signedIn) {
      session.signIn();
      return;
    }
    if (sort === 'authors') {
      setSort('trending');
      syncParam('sort', '');
      syncParam('by', '');
    }
    setLiked(!liked);
    syncParam('liked', liked ? '' : '1');
  };

  const selectAuthor = useCallback((nextAuthor: string) => {
    setAuthor(nextAuthor);
    syncParam('author', nextAuthor);
  }, []);

  const selectAuthorFromLeaderboard = useCallback((nextAuthor: string) => {
    setQuery('');
    setDebounced('');
    syncParam('q', '');
    setSort('popular');
    syncParam('sort', 'popular');
    syncParam('by', '');
    setAuthor(nextAuthor);
    syncParam('author', nextAuthor);
  }, []);

  const selectAuthorSort = useCallback((nextSort: AuthorSort) => {
    setAuthorSort(nextSort);
    syncParam('by', nextSort === 'downloads' ? '' : nextSort);
  }, []);

  const mine = Boolean(session.me && author.toLowerCase() === session.me.login.toLowerCase());

  const submitBan = async () => {
    if (!banTarget) return;
    setBanning(true);
    setNotice('');
    setError('');
    try {
      const result = await banUser(base, banTarget);
      invalidateBrowseCaches();
      setNotice(
        result.deleted > 0
          ? `Banned ${banTarget} and deleted ${result.deleted} ${result.deleted === 1 ? 'preset' : 'presets'}.`
          : `Banned ${banTarget}.`,
      );
      setReloadKey((key) => key + 1);
    } catch (err) {
      setError(errorText(err));
    }
    setBanTarget(null);
    setBanning(false);
  };

  const toggleMine = () => {
    if (!session.signedIn || !session.me) {
      session.signIn();
      return;
    }
    if (sort === 'authors') {
      setSort('trending');
      syncParam('sort', '');
      syncParam('by', '');
    }
    selectAuthor(mine ? '' : session.me.login);
  };

  const browsingTrending = sort === 'trending' && !debounced && !tag && !color && !author && !liked;
  const fresh = useFreshPicks(base, browsingTrending, restored?.fresh);
  const explorePicks = useExplorePicks(base, browsingTrending, loading || error ? 0 : items.length, restored?.picks);
  const exploreGap = useExploreGaps(gapsRef);
  const cards = useMemo(
    () => withExplorePicks(items, explorePicks, new Set([...items, ...fresh].map((preset) => preset.id)), exploreGap),
    [items, explorePicks, fresh, exploreGap],
  );

  const gridRef = useRef<HTMLDivElement>(null);
  const [columns, setColumns] = useState(1);

  useLayoutEffect(() => {
    const grid = gridRef.current;
    if (!grid) return undefined;
    const measure = () => setColumns(getComputedStyle(grid).gridTemplateColumns.split(' ').length || 1);
    measure();
    const observer = new ResizeObserver(measure);
    observer.observe(grid);
    return () => observer.disconnect();
  }, []);

  const fullRows = next && cards.length >= columns ? cards.length - (cards.length % columns) : cards.length;
  const visibleCards = cards.slice(0, fullRows);

  const snapshotRef = useRef<Omit<Snapshot, 'gaps' | 'scroll'> | null>(null);

  useEffect(() => {
    snapshotRef.current =
      loading || error ? null : {search: searchRef.current, items, next, picks: explorePicks, fresh};
  });

  useLayoutEffect(() => {
    sessionStorage.removeItem(SNAPSHOT_KEY);
    if (restored) queueMicrotask(() => window.scrollTo(0, restored.scroll));
    return () => {
      const snapshot = snapshotRef.current;
      if (snapshot && /\/presets\/view\/?$/.test(window.location.pathname)) {
        sessionStorage.setItem(
          SNAPSHOT_KEY,
          JSON.stringify({...snapshot, gaps: gapsRef.current, scroll: window.scrollY}),
        );
      } else {
        sessionStorage.removeItem(SNAPSHOT_KEY);
      }
    };
  }, [restored]);

  const chipTags = tag && !topTags.some((entry) => entry.tag === tag) ? [{tag, count: 0}, ...topTags] : topTags;
  const visibleTags = chipTags.filter((entry, index) => index < VISIBLE_TAGS || entry.tag === tag);
  const hasMoreTags = chipTags.length > VISIBLE_TAGS;
  const needle = tagQuery.trim().toLowerCase();
  const matchingTags = needle ? topTags.filter((entry) => entry.tag.includes(needle)) : topTags;

  useEffect(() => {
    if (!tagsOpen) return;
    const onPointer = (event: PointerEvent) => {
      if (tagPanelRef.current && !tagPanelRef.current.contains(event.target as Node)) setTagsOpen(false);
    };
    const onKey = (event: KeyboardEvent) => {
      if (event.key === 'Escape') setTagsOpen(false);
    };
    document.addEventListener('pointerdown', onPointer);
    document.addEventListener('keydown', onKey);
    return () => {
      document.removeEventListener('pointerdown', onPointer);
      document.removeEventListener('keydown', onKey);
    };
  }, [tagsOpen]);

  return (
    <div className={`${styles.page} ${styles.pageBrowse}`}>
      <div className={styles.header}>
        <div>
          <h1 className={styles.title}>Community presets</h1>
          <p className={styles.subtitle}>Settings, widgets and wallpapers shared by the Serpantinum community.</p>
        </div>
        <AuthBar session={session} />
      </div>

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
                onClick={() => {
                  setSort(entry.id);
                  syncParam('sort', entry.id === 'trending' ? '' : entry.id);
                  if (entry.id !== 'authors') {
                    syncParam('by', '');
                  } else if (authorSort !== 'downloads') {
                    syncParam('by', authorSort);
                  }
                }}>
                {entry.label}
              </button>
            ))}
          </div>
          <div className={styles.tabs}>
            <button
              type="button"
              aria-pressed={liked}
              title={session.signedIn ? undefined : 'Sign in to see presets you liked'}
              className={`${styles.tab} ${styles.tabWithIcon} ${liked ? styles.tabActive : ''}`}
              onClick={toggleLiked}>
              <svg viewBox="0 0 24 24" className={styles.tabHeart} aria-hidden="true">
                <path d="M12 20.5s-7.5-4.6-9.3-9.3C1.5 8 3.3 4.8 6.6 4.8c1.9 0 3.7 1 5.4 3 1.7-2 3.5-3 5.4-3 3.3 0 5.1 3.2 3.9 6.4-1.8 4.7-9.3 9.3-9.3 9.3z" />
              </svg>
              Liked
            </button>
            <button
              type="button"
              aria-pressed={mine}
              title={session.signedIn ? undefined : 'Sign in to see your presets'}
              className={`${styles.tab} ${styles.tabWithIcon} ${mine ? styles.tabActive : ''}`}
              onClick={toggleMine}>
              <svg viewBox="0 0 24 24" className={styles.tabHeart} aria-hidden="true">
                <circle cx="12" cy="8" r="4" />
                <path d="M4 20.5c0-4 3.6-6.5 8-6.5s8 2.5 8 6.5z" />
              </svg>
              My presets
            </button>
          </div>
          {sort !== 'authors' && (
            <div className={styles.colorFilter} role="group" aria-label="Filter by color">
              {COLORS.map((entry) => (
                <button
                  key={entry.id}
                  type="button"
                  title={entry.label}
                  aria-label={entry.label}
                  aria-pressed={color === entry.id}
                  className={`${styles.colorSwatch} ${color === entry.id ? styles.colorSwatchActive : ''}`}
                  style={{background: entry.swatch}}
                  onClick={() => selectColor(color === entry.id ? '' : entry.id)}
                />
              ))}
            </div>
          )}
        </div>
        <input
          type="search"
          className={styles.search}
          placeholder={sort === 'authors' ? 'Search authors' : 'Search presets'}
          aria-label={sort === 'authors' ? 'Search authors' : 'Search presets'}
          value={query}
          onChange={(event) => setQuery(event.target.value)}
        />
      </div>

      {sort !== 'authors' && chipTags.length > 0 && (
        <div className={styles.chips}>
          {visibleTags.map((entry) => (
            <button
              key={entry.tag}
              type="button"
              className={`${styles.chip} ${tag === entry.tag ? styles.chipActive : ''}`}
              onClick={() => selectTag(tag === entry.tag ? '' : entry.tag)}>
              {entry.tag}
              {entry.count > 0 && <span className={styles.chipCount}>{entry.count}</span>}
            </button>
          ))}
          {hasMoreTags && (
            <div ref={tagPanelRef}>
              <button
                type="button"
                className={`${styles.chip} ${styles.chipMore}`}
                aria-expanded={tagsOpen}
                onClick={() => {
                  setTagQuery('');
                  setTagsOpen((value) => !value);
                }}>
                All tags
              </button>
              {tagsOpen && (
                <div className={styles.tagPanel}>
                  <input
                    type="search"
                    className={styles.tagPanelSearch}
                    placeholder="Search tags"
                    aria-label="Search tags"
                    autoFocus
                    value={tagQuery}
                    onChange={(event) => setTagQuery(event.target.value)}
                  />
                  <div className={styles.tagPanelList}>
                    {matchingTags.map((entry) => (
                      <button
                        key={entry.tag}
                        type="button"
                        className={`${styles.tagPanelItem} ${tag === entry.tag ? styles.tagPanelItemActive : ''}`}
                        onClick={() => {
                          selectTag(tag === entry.tag ? '' : entry.tag);
                          setTagsOpen(false);
                        }}>
                        <span>{entry.tag}</span>
                        <span className={styles.chipCount}>{entry.count}</span>
                      </button>
                    ))}
                    {matchingTags.length === 0 && <p className={styles.tagPanelEmpty}>No tags found</p>}
                  </div>
                </div>
              )}
            </div>
          )}
        </div>
      )}

      {sort === 'authors' ? (
        <AuthorLeaderboard
          base={base}
          sort={authorSort}
          onSortChange={selectAuthorSort}
          query={query}
          onAuthor={selectAuthorFromLeaderboard}
        />
      ) : (
        <>
          {notice && <div className={`${styles.notice} ${styles.noticeOk}`}>{notice}</div>}

          {author && !mine && (
            <div className={styles.filterNote}>
              <span>Showing presets by {author}</span>
              <button type="button" className={styles.button} onClick={() => selectAuthor('')}>
                Clear
              </button>
              {session.me?.isAdmin && (
                <button type="button" className={styles.buttonDanger} onClick={() => setBanTarget(author)}>
                  Ban user
                </button>
              )}
            </div>
          )}

          <div className={fresh.length > 0 ? styles.browseWithFresh : undefined}>
            <div>
              <div ref={gridRef} className={styles.grid}>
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
                    <p>{liked ? 'Presets you like will show up here.' : 'Try another search or filter.'}</p>
                  </div>
                )}
                {!loading &&
                  visibleCards.map(({preset, isNew}, index) => (
                    <PresetCard
                      key={preset.id}
                      base={base}
                      preset={preset}
                      isNew={isNew}
                      priority={index < 8 ? 'high' : 'lazy'}
                      onAuthor={selectAuthor}
                    />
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
            {fresh.length > 0 && <FreshPicks base={base} items={fresh} />}
          </div>
        </>
      )}
      {banTarget && (
        <Modal title={`Ban ${banTarget}?`} onClose={() => setBanTarget(null)}>
          <p className={styles.meta}>
            {banTarget} will be blocked from posting new presets, liking, and commenting, and all of their existing
            presets will be deleted permanently. They will still be able to browse and download presets.
          </p>
          <div className={styles.modalActions}>
            <button type="button" className={styles.button} onClick={() => setBanTarget(null)}>
              Cancel
            </button>
            <button type="button" className={styles.buttonDanger} disabled={banning} onClick={submitBan}>
              Ban user
            </button>
          </div>
        </Modal>
      )}
    </div>
  );
}

function browseBootScript(apiBase: string): string {
  return `(function(){try{if(document.readyState!=='loading'||window.__serpBooted)return;window.__serpBooted=1;var b=${JSON.stringify(apiBase)};if(!b)return;var sp=new URLSearchParams(location.search);if(sp.get('liked')==='1')return;var st=window.__serpPrefetch=window.__serpPrefetch||{};var grab=function(u){return st[u]=st[u]||fetch(u).then(function(r){return r.ok?r.json():null}).catch(function(){return null})};var s=sp.get('sort');if(s==='authors'){var by=sp.get('by');by=(by==='likes'||by==='trending')?by:'downloads';grab(b+'/v1/authors?sort='+by);return;}s=(s==='popular'||s==='new')?s:'trending';var q=(sp.get('q')||'').trim(),t=sp.get('tag')||'',c=sp.get('color')||'',a=sp.get('author')||'';var p=new URLSearchParams({sort:s});if(q)p.set('q',q);if(t)p.set('tag',t);if(c)p.set('color',c);if(a)p.set('author',a);var rx=/^https:\\/\\/(raw\\.githubusercontent\\.com|github\\.com)\\//i;var pre=function(u,ws,defW,qVal,sz){if(!u)return;var img=new Image();img.decoding='async';if(rx.test(u)){var raw=encodeURIComponent(u.replace(/^https?:\\/\\//i,''));img.sizes=sz;img.srcset=ws.map(function(w){return 'https://wsrv.nl/?url='+raw+'&w='+w+'&output=webp&q='+qVal+'&we '+w+'w'}).join(', ');img.src='https://wsrv.nl/?url='+raw+'&w='+defW+'&output=webp&q='+qVal+'&we'}else{img.src=u}};var listUrl=b+'/v1/presets?'+p.toString();var cw=window.devicePixelRatio>1.4?640:420;var tw=window.devicePixelRatio>1.4?256:160;grab(listUrl).then(function(d){if(!d||!d.presets)return;for(var i=0;i<8&&i<d.presets.length;i++)pre(d.presets[i].previewUrl,[420,640,960],cw,84,'(max-width: 640px) 95vw, (max-width: 1100px) 46vw, (max-width: 1340px) 30vw, 24vw')});grab(b+'/v1/tags');if(s==='trending'&&!q&&!t&&!c&&!a){grab(b+'/v1/fresh').then(function(d){if(!d||!d.presets)return;for(var i=0;i<d.presets.length;i++)pre(d.presets[i].previewUrl,[160,256,384],tw,82,'128px')});}}catch(e){}})();`;
}

export default function PresetsPage(): ReactNode {
  const apiBase = usePresetsApi();
  return (
    <Layout title="Community presets" description="Browse and install Serpantinum presets shared by the community">
      <Head>
        {apiBase && <link rel="preconnect" href={apiBase} crossOrigin="anonymous" />}
        <link rel="preconnect" href="https://wsrv.nl" crossOrigin="anonymous" />
        <link rel="dns-prefetch" href="https://avatars.githubusercontent.com" />
        <link rel="dns-prefetch" href="https://raw.githubusercontent.com" />
        {apiBase && <script>{browseBootScript(apiBase)}</script>}
      </Head>
      <BrowserOnly>{() => <Browse />}</BrowserOnly>
    </Layout>
  );
}
