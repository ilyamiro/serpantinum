import {
  ApiError,
  apiFetch,
  consumeBootPrefetch,
  getSession,
  type AuthorLeaderboardEntry,
  type AuthorLeaderboardPreview,
  type AuthorSort,
  type PresetDetail,
  type PresetSummary,
} from './api';
import {preloadImage} from './media';

interface CacheEntry<T> {
  value: T;
  expires: number;
}

export interface CanvasSize {
  width: number;
  height: number;
}

export interface CommentItem {
  id: number;
  body: string;
  created: number;
  author: {login: string; avatar: string};
  replies?: CommentItem[];
}

export interface CommentPage {
  comments: CommentItem[];
  next: number | null;
  total?: number;
}

interface DetailResponse extends PresetDetail {
  commentPage?: CommentPage;
}

export interface BrowsePage {
  presets: PresetSummary[];
  next: string | null;
}

const LIST_TTL_MS = 60_000;
const AUTHORS_TTL_MS = 300_000;
const DETAIL_TTL_MS = 60_000;
const COMMENTS_TTL_MS = 30_000;
const SUMMARY_SESSION_KEY = 'presets:lastSummary';
const AUTHOR_PREVIEWS_STORAGE_KEY = 'serpantinum.presets.authorPreviews';

interface StoredAuthorPreviews {
  base: string;
  version: number;
  previews: Record<string, AuthorLeaderboardPreview[]>;
}

interface AuthorsResponse {
  version?: number;
  authors: AuthorLeaderboardEntry[];
}

function readStoredAuthorPreviews(base: string): StoredAuthorPreviews | null {
  try {
    const raw = window.localStorage.getItem(AUTHOR_PREVIEWS_STORAGE_KEY);
    if (!raw) return null;
    const parsed = JSON.parse(raw) as StoredAuthorPreviews | null;
    if (parsed && parsed.base === base && typeof parsed.version === 'number' && parsed.previews) {
      return parsed;
    }
  } catch {}
  return null;
}

function syncAuthorPreviews(
  base: string,
  version: number | undefined,
  authors: AuthorLeaderboardEntry[],
): AuthorLeaderboardEntry[] {
  const stored = readStoredAuthorPreviews(base);
  const sameVersion = typeof version === 'number' && stored?.version === version;
  const nextPreviews: Record<string, AuthorLeaderboardPreview[]> = sameVersion ? {...stored.previews} : {};
  let dirty = !sameVersion;

  const merged = authors.map((author) => {
    const cached = sameVersion ? stored?.previews[author.login] : undefined;
    const previews = cached ?? author.previews;
    if (!cached) {
      nextPreviews[author.login] = author.previews;
      dirty = true;
    }
    return previews === author.previews ? author : {...author, previews};
  });

  if (typeof version === 'number' && dirty) {
    try {
      const payload: StoredAuthorPreviews = {base, version, previews: nextPreviews};
      window.localStorage.setItem(AUTHOR_PREVIEWS_STORAGE_KEY, JSON.stringify(payload));
    } catch {}
  }

  for (const author of merged.slice(0, 12)) {
    for (const preview of author.previews) {
      if (preview.previewUrl) preloadImage(preview.previewUrl, 'thumb');
    }
  }

  return merged;
}

const summaryMap = new Map<string, PresetSummary>();
const detailCache = new Map<string, CacheEntry<PresetDetail>>();
const detailInflight = new Map<string, Promise<PresetDetail>>();
const canvasCache = new Map<string, CanvasSize | null>();
const canvasInflight = new Map<string, Promise<CanvasSize | null>>();
const listCache = new Map<string, CacheEntry<BrowsePage>>();
const listInflight = new Map<string, Promise<BrowsePage>>();
const freshCache = new Map<string, CacheEntry<PresetSummary[]>>();
const freshInflight = new Map<string, Promise<PresetSummary[]>>();
const commentsCache = new Map<string, CacheEntry<CommentPage>>();
const commentsInflight = new Map<string, Promise<CommentPage>>();
const authorCache = new Map<string, CacheEntry<PresetSummary[]>>();
const authorInflight = new Map<string, Promise<PresetSummary[]>>();
const leaderboardCache = new Map<string, CacheEntry<AuthorLeaderboardEntry[]>>();
const leaderboardInflight = new Map<string, Promise<AuthorLeaderboardEntry[]>>();

function authScope(useAuth: boolean): string {
  if (!useAuth) return 'anon';
  const token = getSession();
  return token ? `u:${token.slice(0, 12)}` : 'anon';
}

export function rememberSummaries(presets: readonly PresetSummary[]): void {
  for (const preset of presets) {
    if (preset?.id) summaryMap.set(preset.id, preset);
  }
}

export function rememberActiveSummary(preset: PresetSummary): void {
  summaryMap.set(preset.id, preset);
  try {
    sessionStorage.setItem(SUMMARY_SESSION_KEY, JSON.stringify(preset));
  } catch {}
}

export function getCachedSummary(id: string): PresetSummary | null {
  const hit = summaryMap.get(id);
  if (hit) return hit;
  try {
    const raw = sessionStorage.getItem(SUMMARY_SESSION_KEY);
    if (!raw) return null;
    const parsed = JSON.parse(raw) as PresetSummary | null;
    if (parsed?.id === id) {
      summaryMap.set(id, parsed);
      return parsed;
    }
  } catch {}
  return null;
}

export function getCachedDetail(id: string): PresetDetail | null {
  const key = `${authScope(true)}:${id}`;
  const entry = detailCache.get(key);
  if (!entry) return null;
  if (Date.now() > entry.expires) {
    detailCache.delete(key);
    return null;
  }
  return entry.value;
}

export function setCachedDetail(detail: PresetDetail): void {
  const key = `${authScope(true)}:${detail.id}`;
  detailCache.set(key, {value: detail, expires: Date.now() + DETAIL_TTL_MS});
  summaryMap.set(detail.id, detail);
}

export function invalidatePresetDetail(id: string): void {
  for (const key of detailCache.keys()) {
    if (key.endsWith(`:${id}`)) detailCache.delete(key);
  }
  for (const key of detailInflight.keys()) {
    if (key.endsWith(`:${id}`)) detailInflight.delete(key);
  }
}

export function invalidateBrowseCaches(): void {
  listCache.clear();
  freshCache.clear();
  authorCache.clear();
  leaderboardCache.clear();
}

export function fetchPresetDetail(base: string, id: string, force = false): Promise<PresetDetail> {
  const key = `${authScope(true)}:${id}`;
  if (!force) {
    const cached = getCachedDetail(id);
    if (cached) return Promise.resolve(cached);
    const inflight = detailInflight.get(key);
    if (inflight) return inflight;
  }
  const path = `/v1/presets/${encodeURIComponent(id)}`;
  const publicPath = `${path}?comments=1`;
  const load = () =>
    apiFetch<DetailResponse>(base, publicPath, {auth: false}).catch((error) => {
      if (error instanceof ApiError && error.status === 404 && getSession()) return apiFetch<DetailResponse>(base, path);
      throw error;
    });
  const boot = !force ? consumeBootPrefetch<DetailResponse | null>(`${base}${publicPath}`) : null;
  const loader = boot ? boot.then((val) => val ?? load()) : load();
  const promise = loader
    .then(({commentPage, ...data}) => {
      if (commentPage) commentsCache.set(id, {value: commentPage, expires: Date.now() + COMMENTS_TTL_MS});
      detailCache.set(key, {value: data, expires: Date.now() + DETAIL_TTL_MS});
      summaryMap.set(data.id, data);
      if (data.previewUrl) preloadImage(data.previewUrl, 'detail');
      if (data.lockPreviewUrls) {
        for (const lockUrl of data.lockPreviewUrls) preloadImage(lockUrl, 'detail');
      }
      if (data.presetUrl) void fetchPresetCanvas(data.presetUrl);
      return data;
    })
    .finally(() => {
      detailInflight.delete(key);
    });
  detailInflight.set(key, promise);
  return promise;
}

function validSize(value: unknown): number {
  const n = Number(value);
  return Number.isFinite(n) && n >= 320 && n <= 16384 ? Math.round(n) : 0;
}

function readCanvas(data: any): CanvasSize | null {
  for (const c of [data?.canvas, data?.snapshot]) {
    if (!c || typeof c !== 'object') continue;
    const width = validSize(c.width);
    const height = validSize(c.height);
    if (width && height) return {width, height};
  }
  return null;
}

export function getCachedCanvas(presetUrl: string): CanvasSize | null | undefined {
  return canvasCache.has(presetUrl) ? canvasCache.get(presetUrl) : undefined;
}

export function fetchPresetCanvas(presetUrl: string): Promise<CanvasSize | null> {
  if (!presetUrl) return Promise.resolve(null);
  if (canvasCache.has(presetUrl)) return Promise.resolve(canvasCache.get(presetUrl) ?? null);
  const inflight = canvasInflight.get(presetUrl);
  if (inflight) return inflight;
  const promise = fetch(presetUrl)
    .then((response) => (response.ok ? response.json() : null))
    .then((data) => {
      const canvas = readCanvas(data);
      canvasCache.set(presetUrl, canvas);
      return canvas;
    })
    .catch(() => null)
    .finally(() => {
      canvasInflight.delete(presetUrl);
    });
  canvasInflight.set(presetUrl, promise);
  return promise;
}

export function getCachedBrowsePage(base: string, path: string, auth: boolean): BrowsePage | null {
  const key = `${authScope(auth)}:${base}${path}`;
  const entry = listCache.get(key);
  if (!entry) return null;
  if (Date.now() > entry.expires) {
    listCache.delete(key);
    return null;
  }
  return entry.value;
}

export function fetchBrowsePage(base: string, path: string, auth: boolean, force = false): Promise<BrowsePage> {
  const key = `${authScope(auth)}:${base}${path}`;
  if (!force) {
    const cached = getCachedBrowsePage(base, path, auth);
    if (cached) return Promise.resolve(cached);
    const inflight = listInflight.get(key);
    if (inflight) return inflight;
  }
  const boot = !force && !auth ? consumeBootPrefetch<BrowsePage | null>(`${base}${path}`) : null;
  const loader = boot
    ? boot.then((val) => val ?? apiFetch<BrowsePage>(base, path, {auth}))
    : apiFetch<BrowsePage>(base, path, {auth});
  const promise = loader
    .then((data) => {
      rememberSummaries(data.presets);
      listCache.set(key, {value: data, expires: Date.now() + LIST_TTL_MS});
      return data;
    })
    .finally(() => {
      listInflight.delete(key);
    });
  listInflight.set(key, promise);
  return promise;
}

export function getCachedFresh(base: string): PresetSummary[] | null {
  const entry = freshCache.get(base);
  if (!entry) return null;
  if (Date.now() > entry.expires) {
    freshCache.delete(base);
    return null;
  }
  return entry.value;
}

export function fetchFreshPicks(base: string): Promise<PresetSummary[]> {
  const cached = getCachedFresh(base);
  if (cached) return Promise.resolve(cached);
  const inflight = freshInflight.get(base);
  if (inflight) return inflight;
  const boot = consumeBootPrefetch<{presets: PresetSummary[]} | null>(`${base}/v1/fresh`);
  const loader = boot
    ? boot.then((val) => val ?? apiFetch<{presets: PresetSummary[]}>(base, '/v1/fresh', {auth: false}))
    : apiFetch<{presets: PresetSummary[]}>(base, '/v1/fresh', {auth: false});
  const promise = loader
    .then((data) => {
      rememberSummaries(data.presets);
      freshCache.set(base, {value: data.presets, expires: Date.now() + LIST_TTL_MS});
      return data.presets;
    })
    .finally(() => {
      freshInflight.delete(base);
    });
  freshInflight.set(base, promise);
  return promise;
}

export function isPluginId(id: string): boolean {
  return id.includes('.');
}

export function commentsPath(id: string): string {
  return `/v1/${isPluginId(id) ? 'plugins' : 'presets'}/${encodeURIComponent(id)}/comments`;
}

export function getCachedComments(id: string): CommentPage | null {
  const entry = commentsCache.get(id);
  if (!entry) return null;
  if (Date.now() > entry.expires) {
    commentsCache.delete(id);
    return null;
  }
  return entry.value;
}

export function invalidateComments(id: string): void {
  commentsCache.delete(id);
}

export function fetchCommentsPage(
  base: string,
  id: string,
  before: number | null,
  useAuth = false,
): Promise<CommentPage> {
  if (before === null) {
    const cached = getCachedComments(id);
    if (cached) return Promise.resolve(cached);
    const inflight = commentsInflight.get(id);
    if (inflight) return inflight;
  }
  const query = before ? `?before=${before}` : '';
  const path = `${commentsPath(id)}${query}`;
  const request = () => apiFetch<CommentPage>(base, path, {auth: useAuth});
  const loader =
    before === null && !useAuth && !isPluginId(id)
      ? fetchPresetDetail(base, id)
          .catch(() => null)
          .then(() => getCachedComments(id) ?? request())
      : request();
  const promise = loader
    .then((page) => {
      if (before === null) {
        commentsCache.set(id, {value: page, expires: Date.now() + COMMENTS_TTL_MS});
      }
      return page;
    })
    .finally(() => {
      if (before === null) commentsInflight.delete(id);
    });
  if (before === null) commentsInflight.set(id, promise);
  return promise;
}

export function fetchAuthorPresets(base: string, login: string): Promise<PresetSummary[]> {
  const key = `${base}:${login.toLowerCase()}`;
  const entry = authorCache.get(key);
  if (entry && Date.now() <= entry.expires) return Promise.resolve(entry.value);
  const inflight = authorInflight.get(key);
  if (inflight) return inflight;
  const promise = (async () => {
    const all: PresetSummary[] = [];
    let cursor: string | null = null;
    do {
      const params = new URLSearchParams({sort: 'popular', author: login});
      if (cursor) params.set('cursor', cursor);
      const data = await apiFetch<BrowsePage>(base, `/v1/presets?${params.toString()}`, {auth: false});
      all.push(...data.presets);
      cursor = data.next;
    } while (cursor);
    rememberSummaries(all);
    authorCache.set(key, {value: all, expires: Date.now() + LIST_TTL_MS});
    return all;
  })().finally(() => {
    authorInflight.delete(key);
  });
  authorInflight.set(key, promise);
  return promise;
}

export function getCachedAuthorsLeaderboard(base: string, sort: AuthorSort): AuthorLeaderboardEntry[] | null {
  const key = `${base}:${sort}`;
  const entry = leaderboardCache.get(key);
  if (!entry) return null;
  if (Date.now() > entry.expires) {
    leaderboardCache.delete(key);
    return null;
  }
  return entry.value;
}

export function fetchAuthorsLeaderboard(
  base: string,
  sort: AuthorSort,
  force = false,
): Promise<AuthorLeaderboardEntry[]> {
  const key = `${base}:${sort}`;
  if (!force) {
    const cached = getCachedAuthorsLeaderboard(base, sort);
    if (cached) return Promise.resolve(cached);
    const inflight = leaderboardInflight.get(key);
    if (inflight) return inflight;
  }
  const path = `/v1/authors?sort=${sort}`;
  const boot = !force ? consumeBootPrefetch<AuthorsResponse | null>(`${base}${path}`) : null;
  const loader = boot
    ? boot.then((val) => val ?? apiFetch<AuthorsResponse>(base, path, {auth: false}))
    : apiFetch<AuthorsResponse>(base, path, {auth: false});
  const promise = loader
    .then((data) => {
      const authors = syncAuthorPreviews(base, data.version, data.authors);
      leaderboardCache.set(key, {value: authors, expires: Date.now() + AUTHORS_TTL_MS});
      return authors;
    })
    .finally(() => {
      leaderboardInflight.delete(key);
    });
  leaderboardInflight.set(key, promise);
  return promise;
}

let routePreloaded = false;

export function preloadViewRoute(): void {
  if (routePreloaded || typeof window === 'undefined') return;
  routePreloaded = true;
  const docusaurus = (window as unknown as {docusaurus?: {preload?: (path: string) => unknown}}).docusaurus;
  try {
    docusaurus?.preload?.('/presets/view');
  } catch {}
}

export function prefetchPreset(base: string, preset: PresetSummary): void {
  if (!base || !preset?.id) return;
  preloadViewRoute();
  rememberSummaries([preset]);
  if (preset.previewUrl) preloadImage(preset.previewUrl, 'detail');
  void fetchPresetDetail(base, preset.id).catch(() => {});
}
