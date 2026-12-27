import {useEffect, useMemo, useRef, useState, type ReactNode} from 'react';
import {
  errorText,
  formatCount,
  type AuthorLeaderboardEntry,
  type AuthorSort,
} from './api';
import {fetchAuthorsLeaderboard, getCachedAuthorsLeaderboard} from './cache';
import BookmarkIcon from '../Marketplace/BookmarkIcon';
import {avatarUrl} from './media';
import PresetImage from './PresetImage';
import styles from './styles.module.css';

interface Props {
  base: string;
  sort: AuthorSort;
  onSortChange: (sort: AuthorSort) => void;
  query: string;
  onAuthor: (login: string) => void;
}

interface RankingProps extends Omit<Props, 'base'> {
  kind: 'preset' | 'plugin';
  authors: AuthorLeaderboardEntry[];
  loading: boolean;
  error?: string;
  onRetry?: () => void;
}

const LIKE_WORD = {preset: 'like', plugin: 'bookmark'};

function plural(count: number, word: string): string {
  return count === 1 ? word : `${word}s`;
}

type MedalTier = 'gold' | 'silver' | 'bronze';

const MEDAL_META: Record<1 | 2 | 3, {tier: MedalTier; label: string; primary: string; secondary: string; ribbon: string}> = {
  1: {tier: 'gold', label: '1st', primary: '#f5c542', secondary: '#c88a12', ribbon: '#d97706'},
  2: {tier: 'silver', label: '2nd', primary: '#d8e0ea', secondary: '#8b96a6', ribbon: '#64748b'},
  3: {tier: 'bronze', label: '3rd', primary: '#e29a64', secondary: '#9f5727', ribbon: '#b45309'},
};

function MedalIcon({rank, size = 28}: {rank: 1 | 2 | 3; size?: number}): ReactNode {
  const medal = MEDAL_META[rank];
  return (
    <svg
      viewBox="0 0 32 32"
      width={size}
      height={size}
      className={styles.medalIcon}
      aria-hidden="true">
      <path d="M9 3h5l2 8h-5z" fill={medal.ribbon} opacity="0.9" />
      <path d="M23 3h-5l-2 8h5z" fill={medal.ribbon} opacity="0.72" />
      <circle cx="16" cy="19" r="10" fill={medal.secondary} />
      <circle cx="16" cy="18.2" r="8.8" fill={medal.primary} />
      <circle cx="16" cy="18.2" r="6.6" fill="none" stroke="rgba(255,255,255,0.45)" strokeWidth="1.2" />
      <text
        x="16"
        y="22.1"
        textAnchor="middle"
        fontSize="10.5"
        fontWeight="800"
        fill="#1c1917"
        fontFamily="var(--ifm-font-family-base)">
        {rank}
      </text>
    </svg>
  );
}

function formatTrending(value: number): string {
  if (value >= 1000) return formatCount(Math.round(value));
  if (value >= 100) return String(Math.round(value));
  return value.toFixed(1).replace(/\.0$/, '');
}

function primaryMetric(entry: AuthorLeaderboardEntry, sort: AuthorSort, likeWord: string): {value: string; unit: string} {
  if (sort === 'likes') {
    return {value: formatCount(entry.likes), unit: plural(entry.likes, likeWord)};
  }
  if (sort === 'trending') {
    return {value: formatTrending(entry.trending), unit: 'momentum'};
  }
  return {value: formatCount(entry.downloads), unit: plural(entry.downloads, 'download')};
}

function DownloadIcon(): ReactNode {
  return (
    <svg viewBox="0 0 24 24" className={styles.statIcon} aria-hidden="true">
      <path d="M12 3v12m0 0l-4.5-4.5M12 15l4.5-4.5M5 19h14" />
    </svg>
  );
}

function HeartIcon(): ReactNode {
  return (
    <svg viewBox="0 0 24 24" className={styles.statIcon} aria-hidden="true">
      <path d="M12 20s-7-4.4-7-10a4 4 0 017-2.6A4 4 0 0119 10c0 5.6-7 10-7 10z" />
    </svg>
  );
}

function TrendIcon(): ReactNode {
  return (
    <svg viewBox="0 0 24 24" className={styles.statIcon} aria-hidden="true">
      <path d="M3 17l6-6 4 4 8-8m0 0h-6m6 0v6" />
    </svg>
  );
}

function LayersIcon(): ReactNode {
  return (
    <svg viewBox="0 0 24 24" className={styles.statIcon} aria-hidden="true">
      <path d="M12 3l9 5-9 5-9-5 9-5zm-9 9l9 5 9-5m-18 4l9 5 9-5" />
    </svg>
  );
}

export function AuthorRanking({
  kind,
  authors,
  loading,
  error = '',
  onRetry,
  sort,
  onSortChange,
  query,
  onAuthor,
}: RankingProps): ReactNode {
  const likeWord = LIKE_WORD[kind];
  const likeIcon = kind === 'plugin' ? <BookmarkIcon className={styles.statIcon} /> : <HeartIcon />;
  const sorts: {id: AuthorSort; label: string}[] = [
    {id: 'downloads', label: 'Most downloads'},
    {id: 'likes', label: `Most ${likeWord}s`},
    {id: 'trending', label: 'Trending authors'},
  ];

  const ranked = useMemo(
    () => authors.map((entry, index) => ({entry, rank: index + 1})),
    [authors],
  );

  const needle = query.trim().toLowerCase();
  const filtered = useMemo(
    () => (needle ? ranked.filter(({entry}) => entry.login.toLowerCase().includes(needle)) : ranked),
    [ranked, needle],
  );

  const podium = !needle ? filtered.slice(0, 3) : [];
  const rest = !needle ? filtered.slice(3) : filtered;

  return (
    <section className={styles.leaderboard} aria-label="Author leaderboard">
      <div className={styles.leaderboardHeader}>
        <div className={styles.tabs} role="tablist" aria-label="Sort authors">
          {sorts.map((entry) => (
            <button
              key={entry.id}
              type="button"
              role="tab"
              aria-selected={sort === entry.id}
              className={`${styles.tab} ${sort === entry.id ? styles.tabActive : ''}`}
              onClick={() => onSortChange(entry.id)}>
              {entry.label}
            </button>
          ))}
        </div>
      </div>

      <div className={styles.leaderboardContent}>
      {loading && (
        <>
          <div className={styles.podium}>
            <div className={`${styles.skeleton} ${styles.podiumSkeleton}`} />
            <div className={`${styles.skeleton} ${styles.podiumSkeleton} ${styles.podiumSkeletonFirst}`} />
            <div className={`${styles.skeleton} ${styles.podiumSkeleton}`} />
          </div>
          <div className={styles.leaderboardList}>
            {Array.from({length: 6}, (_, index) => (
              <div key={index} className={`${styles.skeleton} ${styles.leaderboardRowSkeleton}`} />
            ))}
          </div>
        </>
      )}

      {!loading && error && (
        <div className={styles.state}>
          <p className={styles.stateTitle}>Could not load authors</p>
          <p>{error}</p>
          <button type="button" className={styles.button} onClick={onRetry}>
            Try again
          </button>
        </div>
      )}

      {!loading && !error && filtered.length === 0 && (
        <div className={styles.state}>
          <p className={styles.stateTitle}>No authors found</p>
          <p>{needle ? 'Try a different username.' : `Published ${kind} creators will appear here.`}</p>
        </div>
      )}

      {!loading && !error && podium.length > 0 && (
        <div className={styles.podium}>
          {podium.map(({entry, rank}) => {
            const place = rank as 1 | 2 | 3;
            const medal = MEDAL_META[place];
            const highlight = primaryMetric(entry, sort, likeWord);
            const tierClass =
              place === 1 ? styles.podiumGold : place === 2 ? styles.podiumSilver : styles.podiumBronze;
            return (
              <button
                key={entry.login}
                type="button"
                className={`${styles.podiumCard} ${tierClass}`}
                onClick={() => onAuthor(entry.login)}>
                <div className={styles.podiumTop}>
                  <span className={styles.podiumMedalBadge}>
                    <MedalIcon rank={place} size={30} />
                    <span>{medal.label}</span>
                  </span>
                  <span className={styles.podiumPresetCount}>
                    <LayersIcon />
                    {entry.presets} {plural(entry.presets, kind)}
                  </span>
                </div>

                <div className={styles.podiumIdentity}>
                  <img
                    src={avatarUrl(entry.avatar, 128)}
                    alt=""
                    width={place === 1 ? 72 : 60}
                    height={place === 1 ? 72 : 60}
                    loading="eager"
                    decoding="async"
                    className={styles.podiumAvatar}
                  />
                  <span className={styles.podiumName}>{entry.login}</span>
                  <span className={styles.podiumHighlight}>
                    <strong>{highlight.value}</strong> {highlight.unit}
                  </span>
                </div>

                <div className={styles.podiumStats}>
                  <span className={sort === 'downloads' ? styles.leaderboardStatActive : undefined} title="Total downloads">
                    <DownloadIcon />
                    {formatCount(entry.downloads)}
                  </span>
                  <span className={sort === 'likes' ? styles.leaderboardStatActive : undefined} title={`Total ${likeWord}s`}>
                    {likeIcon}
                    {formatCount(entry.likes)}
                  </span>
                  {sort === 'trending' && (
                    <span className={styles.leaderboardStatActive} title="Trending score">
                      <TrendIcon />
                      {formatTrending(entry.trending)}
                    </span>
                  )}
                </div>

                {entry.previews.length > 0 && (
                  <div className={styles.podiumPreviews} aria-hidden="true">
                    {entry.previews.slice(0, 3).map((preview) => {
                      const [a, b] = preview.accent ?? [];
                      const bg = a && b ? `linear-gradient(135deg, ${a}, ${b})` : undefined;
                      return (
                        <span key={preview.id} className={styles.podiumThumb} style={{backgroundImage: bg}}>
                          <PresetImage
                            src={preview.previewUrl}
                            variant="thumb"
                            alt=""
                            loading="eager"
                            className={styles.podiumThumbImg}
                          />
                        </span>
                      );
                    })}
                  </div>
                )}
              </button>
            );
          })}
        </div>
      )}

      {!loading && !error && rest.length > 0 && (
        <div className={styles.leaderboardList}>
          {rest.map(({entry, rank}) => {
            const isMedal = rank === 1 || rank === 2 || rank === 3;
            return (
              <button
                key={entry.login}
                type="button"
                className={styles.leaderboardRow}
                onClick={() => onAuthor(entry.login)}>
                <span className={styles.leaderboardRank}>
                  {isMedal ? <MedalIcon rank={rank as 1 | 2 | 3} size={24} /> : `#${rank}`}
                </span>
                <span className={styles.leaderboardAuthor}>
                  <img
                    src={avatarUrl(entry.avatar, 72)}
                    alt=""
                    width={38}
                    height={38}
                    loading="lazy"
                    decoding="async"
                    className={styles.leaderboardAvatar}
                  />
                  <span className={styles.leaderboardAuthorText}>
                    <span className={styles.leaderboardName}>{entry.login}</span>
                    <span className={styles.leaderboardSub}>
                      {entry.presets} {plural(entry.presets, kind)}
                    </span>
                  </span>
                </span>
                <span className={styles.leaderboardThumbs} aria-hidden="true">
                  {entry.previews.slice(0, 3).map((preview) => {
                    const [a, b] = preview.accent ?? [];
                    const bg = a && b ? `linear-gradient(135deg, ${a}, ${b})` : undefined;
                    return (
                      <span key={preview.id} className={styles.leaderboardThumb} style={{backgroundImage: bg}}>
                        <PresetImage
                          src={preview.previewUrl}
                          variant="thumb"
                          alt=""
                          loading="lazy"
                          className={styles.leaderboardThumbImg}
                        />
                      </span>
                    );
                  })}
                </span>
                <span className={styles.leaderboardMetrics}>
                  <span
                    className={`${styles.leaderboardMetric} ${sort === 'downloads' ? styles.leaderboardStatActive : ''}`}
                    title="Total downloads">
                    <DownloadIcon />
                    {formatCount(entry.downloads)}
                  </span>
                  <span
                    className={`${styles.leaderboardMetric} ${sort === 'likes' ? styles.leaderboardStatActive : ''}`}
                    title={`Total ${likeWord}s`}>
                    {likeIcon}
                    {formatCount(entry.likes)}
                  </span>
                  {sort === 'trending' && (
                    <span
                      className={`${styles.leaderboardMetric} ${styles.leaderboardStatActive}`}
                      title="Trending score">
                      <TrendIcon />
                      {formatTrending(entry.trending)}
                    </span>
                  )}
                </span>
                <svg viewBox="0 0 24 24" className={styles.leaderboardArrow} aria-hidden="true">
                  <path d="M9 6l6 6-6 6" />
                </svg>
              </button>
            );
          })}
        </div>
      )}
      </div>
    </section>
  );
}

export default function AuthorLeaderboard({
  base,
  sort,
  onSortChange,
  query,
  onAuthor,
}: Props): ReactNode {
  const [authors, setAuthors] = useState<AuthorLeaderboardEntry[]>(() => getCachedAuthorsLeaderboard(base, sort) ?? []);
  const [loading, setLoading] = useState(() => !getCachedAuthorsLeaderboard(base, sort));
  const [error, setError] = useState('');
  const [reloadKey, setReloadKey] = useState(0);
  const requestRef = useRef(0);

  useEffect(() => {
    const id = ++requestRef.current;
    const cached = reloadKey === 0 ? getCachedAuthorsLeaderboard(base, sort) : null;
    if (cached) {
      setAuthors(cached);
      setError('');
      setLoading(false);
      return;
    }
    setLoading(true);
    setError('');
    fetchAuthorsLeaderboard(base, sort, reloadKey > 0)
      .then((list) => {
        if (id !== requestRef.current) return;
        setAuthors(list);
        setLoading(false);
      })
      .catch((err) => {
        if (id !== requestRef.current) return;
        setAuthors([]);
        setError(errorText(err));
        setLoading(false);
      });
  }, [base, sort, reloadKey]);

  return (
    <AuthorRanking
      kind="preset"
      authors={authors}
      loading={loading}
      error={error}
      onRetry={() => setReloadKey((key) => key + 1)}
      sort={sort}
      onSortChange={onSortChange}
      query={query}
      onAuthor={onAuthor}
    />
  );
}
