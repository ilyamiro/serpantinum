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

export function useTopTags(base: string): TagCount[] {
  const [tags, setTags] = useState<TagCount[]>([]);
  useEffect(() => {
    let cancelled = false;
    apiFetch<{tags: TagCount[]}>(base, '/v1/tags', {auth: false})
      .then((data) => {
        if (!cancelled) setTags(data.tags);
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
  presetUrl: string;
  wallpaperUrl: string;
  wallpaperSha256: string;
  wallpaperWidth: number;
  wallpaperHeight: number;
  videoUrl?: string | null;
  overlayUrl?: string | null;
  lockPreviewUrls?: string[];
  shellVersion: string;
  likedByMe: boolean;
  mine: boolean;
}

export interface Me {
  login: string;
  avatar: string;
  isAdmin: boolean;
  banned: boolean;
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
  banned: 'This account is not allowed to use the preset store.',
  account_too_new: 'Your GitHub account must be at least 30 days old to upload presets.',
  quota_live: 'You have reached the limit of published presets. Delete one to upload another.',
  quota_daily: 'You have reached the daily upload limit. Try again tomorrow.',
  quota_video: 'You have reached the daily limit for video presets. Try again tomorrow or use a smaller video.',
  duplicate: 'A preset with this wallpaper and these widgets already exists.',
  invalid_preset: 'The preset file is not valid.',
  invalid_image: 'One of the images could not be accepted.',
  invalid_font: 'The font in this preset could not be accepted.',
  too_large: 'The upload is too large.',
  not_found: 'This preset was not found. It may have been removed.',
  rate_limited: 'Too many requests. Wait a moment and try again.',
  invalid_comment: 'Comments must be 1 to 200 characters long.',
  comment_cooldown: 'You are commenting too often. Wait a minute and try again.',
  comment_limit: 'You have reached the comment limit for this preset or for today.',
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

export function useSession(): SessionState {
  const base = usePresetsApi();
  const [ready, setReady] = useState(false);
  const [signedIn, setSignedIn] = useState(false);
  const [me, setMe] = useState<Me | null>(null);

  const refresh = useCallback(async () => {
    if (!getSession()) {
      setSignedIn(false);
      setMe(null);
      return;
    }
    try {
      const data = await apiFetch<Me>(base, '/v1/me');
      setMe(data);
      setSignedIn(true);
    } catch (error) {
      if (error instanceof ApiError && error.status === 401) {
        setSession(null);
        setSignedIn(false);
        setMe(null);
      }
    }
  }, [base]);

  useEffect(() => {
    consumeSessionHash();
    refresh().finally(() => setReady(true));
  }, [refresh]);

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
    setSession(null);
    setSignedIn(false);
    setMe(null);
  }, [base]);

  return {ready, signedIn, me, signIn, signOut, refresh};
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
