import {useCallback, useEffect, useState} from 'react';
import useDocusaurusContext from '@docusaurus/useDocusaurusContext';

export const MAX_TAGS = 5;

export interface TagCount {
  tag: string;
  count: number;
}

export function normalizeTag(raw: string): string {
  const tag = raw
    .trim()
    .toLowerCase()
    .replace(/\s+/g, '-')
    .replace(/[^\p{L}0-9-]/gu, '')
    .replace(/-+/g, '-')
    .replace(/^-|-$/g, '');
  const length = [...tag].length;
  return length >= 2 && length <= 24 ? tag : '';
}

const SESSION_CACHE_TTL_MS = 60_000;
const TAGS_CACHE_TTL_MS = 300_000;

let cachedSession: {token: string; me: Me; expires: number} | null = null;
let likedIds: Set<string> | null = null;
let inflightSession: {token: string; promise: Promise<Me>} | null = null;
const tagsMemoryCache = new Map<string, {tags: TagCount[]; expires: number}>();
const tagsInflightMap = new Map<string, Promise<TagCount[]>>();

export function rememberLike(id: string, liked: boolean): void {
  if (!likedIds) likedIds = new Set();
  if (liked) likedIds.add(id);
  else likedIds.delete(id);
}

export function rememberBookmark(id: string, bookmarked: boolean): void {
  if (!cachedSession) return;
  const others = (cachedSession.me.bookmarks ?? []).filter((entry) => entry !== id);
  cachedSession.me = {...cachedSession.me, bookmarks: bookmarked ? [...others, id] : others};
}

export function personalizeDetail(detail: PresetDetail, me: Me | null): PresetDetail {
  if (!me || !likedIds) return detail;
  const likedByMe = likedIds.has(detail.id);
  const mine = me.login.toLowerCase() === detail.author.login.toLowerCase();
  return detail.likedByMe === likedByMe && detail.mine === mine ? detail : {...detail, likedByMe, mine};
}

export function consumeBootPrefetch<T>(url: string): Promise<T> | null {
  if (typeof window === 'undefined') return null;
  const store = (window as unknown as {__serpPrefetch?: Record<string, Promise<unknown>>}).__serpPrefetch;
  if (!store || !store[url]) return null;
  const promise = store[url] as Promise<T>;
  delete store[url];
  return promise;
}

export function useTopTags(base: string): TagCount[] {
  const [tags, setTags] = useState<TagCount[]>(() => {
    const entry = tagsMemoryCache.get(base);
    return entry && Date.now() <= entry.expires ? entry.tags : [];
  });
  useEffect(() => {
    const entry = tagsMemoryCache.get(base);
    if (entry && Date.now() <= entry.expires) {
      setTags(entry.tags);
      return;
    }
    let cancelled = false;
    let promise = tagsInflightMap.get(base);
    if (!promise) {
      const boot = consumeBootPrefetch<{tags: TagCount[]} | null>(`${base}/v1/tags`);
      const loader = boot
        ? boot.then((val) => val ?? apiFetch<{tags: TagCount[]}>(base, '/v1/tags', {auth: false}))
        : apiFetch<{tags: TagCount[]}>(base, '/v1/tags', {auth: false});
      promise = loader
        .then((data) => {
          tagsMemoryCache.set(base, {tags: data.tags, expires: Date.now() + TAGS_CACHE_TTL_MS});
          return data.tags;
        })
        .finally(() => {
          tagsInflightMap.delete(base);
        });
      tagsInflightMap.set(base, promise);
    }
    promise
      .then((list) => {
        if (!cancelled) setTags(list);
      })
      .catch(() => {});
    return () => {
      cancelled = true;
    };
  }, [base]);
  return tags;
}

export interface PresetAuthor {
  login: string;
  avatar: string;
}

export type AuthorSort = 'downloads' | 'likes' | 'trending';

export interface AuthorLeaderboardPreview {
  id: string;
  name: string;
  previewUrl: string;
  accent: string[];
}

export interface AuthorLeaderboardEntry {
  login: string;
  avatar: string;
  presets: number;
  downloads: number;
  likes: number;
  trending: number;
  previews: AuthorLeaderboardPreview[];
}

export interface PresetSummary {
  id: string;
  name: string;
  description: string;
  tags: string[];
  author: PresetAuthor;
  created: number;
  downloads: number;
  likes: number;
  comments?: number;
  previewUrl: string;
  accent: string[];
  video?: boolean;
}

export interface PresetDetail extends PresetSummary {
  palette?: Record<string, string>;
  presetUrl: string;
  wallpaperUrl: string;
  wallpaperSha256: string;
  wallpaperWidth: number;
  wallpaperHeight: number;
  videoUrl?: string | null;
  overlayUrl?: string | null;
  lockPreviewUrls?: string[];
  plugins?: {id: string; name: string}[];
  shellVersion: string;
  hidden?: boolean;
  likedByMe: boolean;
  mine: boolean;
}

export interface Me {
  login: string;
  avatar: string;
  isAdmin: boolean;
  banned: boolean;
  liked?: string[];
  bookmarks?: string[];
  quota: {
    live: number;
    maxLive: number;
    today: number;
    maxPerDay: number;
    liveVideo?: number;
    maxLiveVideo?: number;
    videosToday?: number;
    maxVideosPerDay?: number;
    videoToday?: number;
    maxVideoPerDay?: number;
    clipToday?: number;
    maxClipPerDay?: number;
  };
}

export class ApiError extends Error {
  code: string;
  status: number;

  constructor(code: string, message: string, status: number) {
    super(message);
    this.code = code;
    this.status = status;
  }
}

const SESSION_KEY = 'serpantinum.presets.session';

const ERROR_TEXT: Record<string, string> = {
  unauthorized: 'Your session has expired. Sign in again.',
  forbidden: 'You are not allowed to do that.',
  banned: 'Your account is banned from posting presets. You can still browse and download presets.',
  account_too_new: 'Your GitHub account must be at least 30 days old to upload presets.',
  quota_live: 'You have reached the limit of published presets. Delete one to upload another.',
  quota_daily: 'You have reached the daily upload limit. Try again tomorrow.',
  quota_video: 'You have reached the daily limit for video presets. Try again tomorrow or use a smaller video.',
  quota_clip: 'You have reached the daily limit for video widgets. Try again tomorrow or use smaller videos.',
  duplicate: 'A preset with this wallpaper and these widgets already exists.',
  invalid_preset: 'The preset file is not valid.',
  invalid_image: 'One of the images could not be accepted.',
  invalid_font: 'The font in this preset could not be accepted.',
  too_large: 'The upload is too large.',
  not_found: 'This preset was not found. It may have been removed.',
  rate_limited: 'Too many requests. Wait a moment and try again.',
  invalid_comment: 'Comments must be 1 to 200 characters long.',
  comment_cooldown: 'You are commenting too often. Wait a moment and try again.',
  comment_gone: 'The comment you are replying to was deleted.',
  comment_limit: 'You have reached the comment limit for this page or for today.',
  github_failed: 'Storing the preset failed. Try again in a few minutes.',
  network: 'Could not reach the preset server. Check your connection and try again.',
};

export function errorText(error: unknown): string {
  if (error instanceof ApiError) {
    return ERROR_TEXT[error.code] ?? error.message ?? 'Something went wrong.';
  }
  return ERROR_TEXT.network;
}

export function usePresetsApi(): string {
  const {siteConfig} = useDocusaurusContext();
  return String(siteConfig.customFields?.presetsApi ?? '').replace(/\/+$/, '');
}

export function getSession(): string | null {
  try {
    return window.localStorage.getItem(SESSION_KEY);
  } catch {
    return null;
  }
}

function setSession(token: string | null): void {
  try {
    if (token) {
      window.localStorage.setItem(SESSION_KEY, token);
    } else {
      window.localStorage.removeItem(SESSION_KEY);
    }
  } catch {
    return;
  }
}

function consumeSessionHash(): string | null {
  const match = /(?:^|[#&])session=([^&]+)/.exec(window.location.hash);
  if (!match) {
    return null;
  }
  const token = decodeURIComponent(match[1]);
  setSession(token);
  window.history.replaceState(null, '', window.location.pathname + window.location.search);
  return token;
}

export async function apiFetch<T>(
  base: string,
  path: string,
  init: RequestInit & {auth?: boolean} = {},
): Promise<T> {
  const {auth, ...rest} = init;
  const headers = new Headers(rest.headers);
  const token = getSession();
  if (token && auth !== false) {
    headers.set('Authorization', `Bearer ${token}`);
  }
  let response: Response;
  try {
    response = await fetch(`${base}${path}`, {...rest, headers});
  } catch (error) {
    if (error instanceof DOMException && error.name === 'AbortError') {
      throw error;
    }
    throw new ApiError('network', ERROR_TEXT.network, 0);
  }
  if (response.status === 204) {
    return undefined as T;
  }
  let body: any = null;
  try {
    body = await response.json();
  } catch {
    body = null;
  }
  if (!response.ok) {
    throw new ApiError(
      body?.error ?? 'unknown',
      body?.message ?? `Request failed (${response.status})`,
      response.status,
    );
  }
  return body as T;
}

export interface SessionState {
  ready: boolean;
  signedIn: boolean;
  me: Me | null;
  signIn: () => void;
  signOut: () => Promise<void>;
  refresh: () => Promise<void>;
}

function hasSessionHash(): boolean {
  if (typeof window === 'undefined') return false;
  return /(?:^|[#&])session=([^&]+)/.test(window.location.hash);
}

export function useSession(): SessionState {
  const base = usePresetsApi();
  const initialToken = typeof window !== 'undefined' && !hasSessionHash() ? getSession() : null;
  const initialHit =
    initialToken && cachedSession && cachedSession.token === initialToken && Date.now() <= cachedSession.expires
      ? cachedSession.me
      : null;
  const [ready, setReady] = useState(() => !hasSessionHash() && (!initialToken || !!initialHit));
  const [signedIn, setSignedIn] = useState(() => !!initialHit);
  const [me, setMe] = useState<Me | null>(() => initialHit);

  const loadMe = useCallback(
    async (force: boolean) => {
      const token = getSession();
      if (!token) {
        cachedSession = null;
        likedIds = null;
        setSignedIn(false);
        setMe(null);
        return;
      }
      if (!force && cachedSession && cachedSession.token === token && Date.now() <= cachedSession.expires) {
        setMe(cachedSession.me);
        setSignedIn(true);
        return;
      }
      try {
        let promise: Promise<Me>;
        if (!force && inflightSession && inflightSession.token === token) {
          promise = inflightSession.promise;
        } else {
          promise = apiFetch<Me>(base, '/v1/me');
          inflightSession = {token, promise};
          promise.finally(() => {
            if (inflightSession?.promise === promise) inflightSession = null;
          });
        }
        const data = await promise;
        cachedSession = {token, me: data, expires: Date.now() + SESSION_CACHE_TTL_MS};
        likedIds = new Set(data.liked ?? []);
        setMe(data);
        setSignedIn(true);
      } catch (error) {
        if (error instanceof ApiError && error.status === 401) {
          cachedSession = null;
          likedIds = null;
          setSession(null);
          setSignedIn(false);
          setMe(null);
        }
      }
    },
    [base],
  );

  const refresh = useCallback(() => loadMe(true), [loadMe]);

  useEffect(() => {
    const consumed = consumeSessionHash();
    loadMe(!!consumed).finally(() => setReady(true));
  }, [loadMe]);

  const signIn = useCallback(() => {
    const target = window.location.href.split('#')[0];
    window.location.href = `${base}/v1/auth/login?return=${encodeURIComponent(target)}`;
  }, [base]);

  const signOut = useCallback(async () => {
    try {
      await apiFetch<void>(base, '/v1/auth/logout', {method: 'POST'});
    } catch {
      setSession(null);
    }
    cachedSession = null;
    likedIds = null;
    setSession(null);
    setSignedIn(false);
    setMe(null);
  }, [base]);

  return {ready, signedIn, me, signIn, signOut, refresh};
}

export interface BanResult {
  banned: boolean;
  deleted: number;
  remaining: number;
}

export async function banUser(base: string, login: string): Promise<BanResult> {
  const path = `/v1/admin/users/${encodeURIComponent(login)}/ban`;
  let deleted = 0;
  let remaining = 0;
  do {
    const result = await apiFetch<BanResult>(base, path, {method: 'POST'});
    deleted += result.deleted;
    remaining = result.remaining;
    if (remaining > 0 && result.deleted === 0) break;
  } while (remaining > 0);
  return {banned: true, deleted, remaining};
}

export function formatCount(value: number): string {
  if (value >= 1_000_000) {
    return `${(value / 1_000_000).toFixed(1).replace(/\.0$/, '')}M`;
  }
  if (value >= 1000) {
    return `${(value / 1000).toFixed(1).replace(/\.0$/, '')}k`;
  }
  return String(value);
}
