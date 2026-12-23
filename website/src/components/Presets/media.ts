const WSRV_HOST = 'https://wsrv.nl/';

const PROXYABLE_RE = /^https:\/\/(raw\.githubusercontent\.com|github\.com)\//i;
const GITHUB_AVATAR_RE = /^https:\/\/avatars\.githubusercontent\.com\//i;

export type ImageVariant = 'card' | 'thumb' | 'detail';

const VARIANT_CONFIG: Record<
  ImageVariant,
  {widths: readonly number[]; defaultWidth: number; quality: number; sizes: string}
> = {
  card: {
    widths: [420, 640, 960],
    defaultWidth: 640,
    quality: 84,
    sizes: '(max-width: 640px) 95vw, (max-width: 1100px) 46vw, (max-width: 1340px) 30vw, 24vw',
  },
  thumb: {
    widths: [160, 256, 384],
    defaultWidth: 256,
    quality: 82,
    sizes: '128px',
  },
  detail: {
    widths: [960, 1280, 1600],
    defaultWidth: 1600,
    quality: 86,
    sizes: '(max-width: 960px) 100vw, 70vw',
  },
};

const failedProxyUrls = new Set<string>();
let consecutiveProxyFailures = 0;
const MAX_CONSECUTIVE_FAILURES = 3;

const ratioCache = new Map<string, number>();
const loadedThumbSrc = new Map<string, string>();
const preloadedUrls = new Set<string>();

export function isProxyable(url: string): boolean {
  return consecutiveProxyFailures < MAX_CONSECUTIVE_FAILURES && PROXYABLE_RE.test(url) && !failedProxyUrls.has(url);
}

export function markProxyFailed(url: string): void {
  failedProxyUrls.add(url);
  consecutiveProxyFailures += 1;
}

export function markProxySuccess(): void {
  consecutiveProxyFailures = 0;
}

export function optimizedUrl(url: string, width: number, quality: number): string {
  if (!url || !isProxyable(url)) return url;
  const stripped = url.replace(/^https?:\/\//i, '');
  return `${WSRV_HOST}?url=${encodeURIComponent(stripped)}&w=${width}&output=webp&q=${quality}&we`;
}

export function imageAttrs(url: string, variant: ImageVariant): {src: string; srcSet?: string; sizes?: string} {
  if (!url || !isProxyable(url)) return {src: url};
  const cfg = VARIANT_CONFIG[variant];
  return {
    src: optimizedUrl(url, cfg.defaultWidth, cfg.quality),
    srcSet: cfg.widths.map((w) => `${optimizedUrl(url, w, cfg.quality)} ${w}w`).join(', '),
    sizes: cfg.sizes,
  };
}

export function avatarUrl(url: string, size = 48): string {
  if (!url || !GITHUB_AVATAR_RE.test(url)) return url;
  try {
    const parsed = new URL(url);
    parsed.searchParams.set('s', String(size));
    return parsed.toString();
  } catch {
    return url;
  }
}

export function rememberImageRatio(url: string, width: number, height: number): void {
  if (url && width > 0 && height > 0) {
    ratioCache.set(url, width / height);
  }
}

export function getCachedRatio(url: string): number | null {
  return ratioCache.get(url) ?? null;
}

export function rememberLoadedThumb(rawUrl: string, renderedSrc: string): void {
  if (rawUrl && renderedSrc) {
    loadedThumbSrc.set(rawUrl, renderedSrc);
  }
}

export function getLoadedThumb(rawUrl: string): string | null {
  return loadedThumbSrc.get(rawUrl) ?? null;
}

export function preloadImage(url: string, variant: ImageVariant): void {
  if (!url || typeof Image === 'undefined') return;
  const key = `${variant}:${url}`;
  if (preloadedUrls.has(key)) return;
  preloadedUrls.add(key);
  const attrs = imageAttrs(url, variant);
  const img = new Image();
  img.decoding = 'async';
  if (attrs.sizes) img.sizes = attrs.sizes;
  if (attrs.srcSet) img.srcset = attrs.srcSet;
  img.src = attrs.src;
  img.onload = () => {
    if (attrs.src !== url) markProxySuccess();
    rememberImageRatio(url, img.naturalWidth, img.naturalHeight);
  };
  img.onerror = () => {
    preloadedUrls.delete(key);
  };
}
