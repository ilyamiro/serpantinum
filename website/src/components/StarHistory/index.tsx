import {useState, useEffect, useRef, useMemo, type ReactNode} from 'react';
import Heading from '@theme/Heading';
import Link from '@docusaurus/Link';

import styles from './styles.module.css';

interface TimelinePoint {
  label: string;
  date: string;
  stars: number;
}

interface RepoStats {
  totalStars: number;
  totalCommits: number;
  mergedPRs: number;
  unmergedPRs: number;
  totalForks: number;
}

const STATS_CACHE_KEY = 'serpantinum_gh_stats_v1';
const STATS_CACHE_TTL = 10 * 60 * 1000;

const INITIAL_POINTS: TimelinePoint[] = [
  {label: 'Mid Apr', date: 'Apr 15', stars: 280},
  {label: 'Late Apr', date: 'Apr 30', stars: 420},
  {label: 'Early May', date: 'May 10', stars: 750},
  {label: 'Mid May', date: 'May 20', stars: 1180},
  {label: 'Late May', date: 'May 31', stars: 1690},
  {label: 'Early Jun', date: 'Jun 10', stars: 2150},
  {label: 'Mid Jun', date: 'Jun 20', stars: 2620},
  {label: 'Late Jun', date: 'Jun 30', stars: 3120},
  {label: 'Early Jul', date: 'Jul 10', stars: 3680},
  {label: 'Mid Jul', date: 'Jul 20', stars: 4250},
  {label: 'Late Jul', date: 'Jul 31', stars: 4810},
  {label: 'Early Aug', date: 'Aug 10', stars: 5290},
  {label: 'Mid Aug', date: 'Aug 20', stars: 5740},
  {label: 'Late Aug', date: 'Aug 30', stars: 6150},
  {label: 'Early Sep', date: 'Sep 10', stars: 6510},
  {label: 'Mid Sep', date: 'Sep 20', stars: 6830},
  {label: 'Late Sep', date: 'Sep 30', stars: 7080},
  {label: 'Early Oct', date: 'Oct 08', stars: 7210},
  {label: 'Current', date: 'Oct 12', stars: 7289},
];

const INITIAL_STATS: RepoStats = {
  totalStars: 7289,
  totalCommits: 1400,
  mergedPRs: 65,
  unmergedPRs: 60,
  totalForks: 312,
};

const MONTH_LABELS = ['Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct'];
const COUNT_DURATION = 1400;

function readCachedStats(): RepoStats | null {
  try {
    const raw = sessionStorage.getItem(STATS_CACHE_KEY);
    if (!raw) return null;
    const parsed = JSON.parse(raw) as {ts: number; data: RepoStats};
    if (Date.now() - parsed.ts < STATS_CACHE_TTL && parsed.data) {
      return parsed.data;
    }
  } catch {}
  return null;
}

export default function StarHistory(): ReactNode {
  const sectionRef = useRef<HTMLElement | null>(null);
  const starsRef = useRef<HTMLSpanElement | null>(null);
  const commitsRef = useRef<HTMLSpanElement | null>(null);
  const prsRef = useRef<HTMLSpanElement | null>(null);
  const forksRef = useRef<HTMLSpanElement | null>(null);

  const [stats, setStats] = useState<RepoStats>(INITIAL_STATS);
  const [hasScrolledIntoView, setHasScrolledIntoView] = useState<boolean>(false);
  const [shouldFetchStats, setShouldFetchStats] = useState<boolean>(false);

  const points = useMemo<TimelinePoint[]>(
    () =>
      stats.totalStars === INITIAL_STATS.totalStars
        ? INITIAL_POINTS
        : INITIAL_POINTS.map((item, index) =>
            index === INITIAL_POINTS.length - 1 ? {...item, stars: stats.totalStars} : item,
          ),
    [stats.totalStars],
  );

  useEffect(() => {
    const el = sectionRef.current;
    if (!el) return;

    const revealObserver = new IntersectionObserver(
      ([entry]) => {
        if (entry.isIntersecting) {
          setHasScrolledIntoView(true);
          revealObserver.disconnect();
        }
      },
      {threshold: 0.2},
    );

    const prefetchObserver = new IntersectionObserver(
      ([entry]) => {
        if (entry.isIntersecting) {
          setShouldFetchStats(true);
          prefetchObserver.disconnect();
        }
      },
      {rootMargin: '400px 0px'},
    );

    revealObserver.observe(el);
    prefetchObserver.observe(el);
    return () => {
      revealObserver.disconnect();
      prefetchObserver.disconnect();
    };
  }, []);

  useEffect(() => {
    if (!shouldFetchStats) return;
    const cached = readCachedStats();
    if (cached) {
      setStats(cached);
      return;
    }

    const controller = new AbortController();
    const {signal} = controller;

    Promise.allSettled([
      fetch('https://api.github.com/repos/ilyamiro/serpantinum', {signal}).then((res) =>
        res.ok ? res.json() : Promise.reject(),
      ),
      fetch(
        'https://api.github.com/search/issues?q=repo:ilyamiro/serpantinum+type:pr+is:merged',
        {signal},
      ).then((res) => (res.ok ? res.json() : Promise.reject())),
      fetch(
        'https://api.github.com/search/issues?q=repo:ilyamiro/serpantinum+type:pr+is:unmerged',
        {signal},
      ).then((res) => (res.ok ? res.json() : Promise.reject())),
      fetch('https://api.github.com/repos/ilyamiro/serpantinum/commits?per_page=1', {signal}).then(
        (res) => {
          if (!res.ok) return null;
          const link = res.headers.get('link');
          const match = link?.match(/[?&]page=(\d+)>;\s*rel="last"/);
          if (!match) return null;
          const parsed = Number(match[1]);
          return Number.isFinite(parsed) && parsed > 0 ? parsed : null;
        },
      ),
    ]).then(([repoRes, mergedRes, unmergedRes, commitsRes]) => {
      if (signal.aborted) return;
      const next: RepoStats = {...INITIAL_STATS};
      let changed = false;

      if (repoRes.status === 'fulfilled' && repoRes.value) {
        if (typeof repoRes.value.stargazers_count === 'number') {
          next.totalStars = repoRes.value.stargazers_count;
          changed = true;
        }
        if (typeof repoRes.value.forks_count === 'number') {
          next.totalForks = repoRes.value.forks_count;
          changed = true;
        }
      }
      if (mergedRes.status === 'fulfilled' && typeof mergedRes.value?.total_count === 'number') {
        next.mergedPRs = mergedRes.value.total_count;
        changed = true;
      }
      if (
        unmergedRes.status === 'fulfilled' &&
        typeof unmergedRes.value?.total_count === 'number'
      ) {
        next.unmergedPRs = unmergedRes.value.total_count;
        changed = true;
      }
      if (commitsRes.status === 'fulfilled' && typeof commitsRes.value === 'number') {
        next.totalCommits = commitsRes.value;
        changed = true;
      }

      if (changed) {
        setStats(next);
        try {
          sessionStorage.setItem(STATS_CACHE_KEY, JSON.stringify({ts: Date.now(), data: next}));
        } catch {}
      }
    });

    return () => controller.abort();
  }, [shouldFetchStats]);

  const totalPRs = stats.mergedPRs + stats.unmergedPRs;

  useEffect(() => {
    if (!hasScrolledIntoView) return;
    const targets = [stats.totalStars, stats.totalCommits, totalPRs, stats.totalForks];
    const refs = [starsRef.current, commitsRef.current, prsRef.current, forksRef.current];

    if (window.matchMedia('(prefers-reduced-motion: reduce)').matches) {
      for (let i = 0; i < refs.length; i++) {
        if (refs[i]) refs[i]!.textContent = targets[i].toLocaleString();
      }
      return;
    }

    let startTimestamp: number | null = null;
    let animFrame = 0;

    const step = (timestamp: number) => {
      if (startTimestamp === null) startTimestamp = timestamp;
      const progress = Math.min((timestamp - startTimestamp) / COUNT_DURATION, 1);
      const ease = progress === 1 ? 1 : 1 - Math.pow(2, -10 * progress);
      for (let i = 0; i < refs.length; i++) {
        const el = refs[i];
        if (el) el.textContent = Math.round(targets[i] * ease).toLocaleString();
      }
      if (progress < 1) {
        animFrame = requestAnimationFrame(step);
      }
    };

    animFrame = requestAnimationFrame(step);
    return () => cancelAnimationFrame(animFrame);
  }, [hasScrolledIntoView, stats.totalStars, stats.totalCommits, totalPRs, stats.totalForks]);

  const maxStars = Math.max(8000, Math.ceil(stats.totalStars / 1000) * 1000);
  const yTicks = [
    `${Math.round(maxStars / 1000)}k`,
    `${Math.round((maxStars * 0.75) / 1000)}k`,
    `${Math.round((maxStars * 0.5) / 1000)}k`,
    `${Math.round((maxStars * 0.25) / 1000)}k`,
    '0',
  ];

  return (
    <section
      ref={sectionRef}
      className={styles.starSection}
      aria-label="GitHub Star History">
      <div className={styles.header}>
        <Heading as="h2" className={styles.title}>
          ilyamiro/serpantinum stars
        </Heading>
        <p className={styles.subtitle}>
          The growing community of{' '}
          <span className={styles.serpantinumGlow}>Serpantinum</span>
        </p>
      </div>

      <div className={styles.chartCard}>
        <div className={styles.metaRow}>
          <div className={styles.statGroup}>
            <div className={styles.statItem}>
              <span ref={starsRef} className={styles.statValue}>
                {stats.totalStars.toLocaleString()}
              </span>
              <span className={styles.statLabel}>GitHub Stars</span>
            </div>
            <div className={styles.statItem}>
              <span ref={commitsRef} className={styles.statValue}>
                {stats.totalCommits.toLocaleString()}
              </span>
              <span className={styles.statLabel}>Commits</span>
            </div>
            <div className={styles.statItem}>
              <span ref={prsRef} className={styles.statValue}>
                {totalPRs.toLocaleString()}
              </span>
              <span className={styles.statLabel}>Pull Requests</span>
            </div>
            <div className={styles.statItem}>
              <span ref={forksRef} className={styles.statValue}>
                {stats.totalForks.toLocaleString()}
              </span>
              <span className={styles.statLabel}>Forks</span>
            </div>
          </div>

          <Link
            className={styles.githubButton}
            href="https://github.com/ilyamiro/serpantinum/stargazers">
            <svg
              className={styles.starIcon}
              width="16"
              height="16"
              viewBox="0 0 24 24"
              fill="currentColor">
              <path d="M12 17.27L18.18 21l-1.64-7.03L22 9.24l-7.19-.61L12 2 9.19 8.63 2 9.24l5.46 4.73L5.82 21z" />
            </svg>
            <span>Star on GitHub</span>
          </Link>
        </div>

        <div className={styles.chartContainer}>
          <div className={styles.yAxis}>
            {yTicks.map((tick, i) => (
              <span key={i} className={styles.yLabel}>
                {tick}
              </span>
            ))}
          </div>

          <div className={styles.plotArea}>
            <div className={styles.gridLines}>
              <div className={styles.gridLine} />
              <div className={styles.gridLine} />
              <div className={styles.gridLine} />
              <div className={styles.gridLine} />
              <div className={styles.gridLine} />
            </div>

            <div className={styles.barsTrack}>
              {points.map((item, index) => {
                const heightPercent = Math.min(
                  100,
                  Math.max(3, (item.stars / maxStars) * 100),
                );
                return (
                  <div key={index} className={styles.barCol}>
                    <div
                      className={styles.barPillar}
                      style={{height: `${heightPercent}%`}}>
                      <div className={styles.tooltip}>
                        {item.stars.toLocaleString()} stars ({item.date}, 2026)
                      </div>
                    </div>
                  </div>
                );
              })}
            </div>
          </div>

          <div className={styles.xAxis}>
            {MONTH_LABELS.map((month, index) => (
              <span key={index} className={styles.xLabel}>
                {month}
              </span>
            ))}
          </div>
        </div>
      </div>
    </section>
  );
}
