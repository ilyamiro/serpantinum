import {useCallback, useEffect, useRef, useState, type DragEvent, type ReactNode} from 'react';
import Layout from '@theme/Layout';
import BrowserOnly from '@docusaurus/BrowserOnly';
import Link from '@docusaurus/Link';
import {unzipSync} from 'fflate';
import TagInput from '@site/src/components/Presets/TagInput';
import AuthBar from '@site/src/components/Presets/AuthBar';
import {
  apiFetch,
  errorText,
  usePresetsApi,
  useTopTags,
  useSession,
  type PresetDetail,
} from '@site/src/components/Presets/api';
import {invalidateBrowseCaches, setCachedDetail} from '@site/src/components/Presets/cache';
import styles from '@site/src/components/Presets/styles.module.css';

const MAX_VIDEO_BYTES = 50 * 1024 * 1024;
const MAX_BUNDLE_BYTES = 40 * 1024 * 1024 + MAX_VIDEO_BYTES;
const MAX_ENTRY_BYTES = 40 * 1024 * 1024;
const MAX_UNPACKED_BYTES = 80 * 1024 * 1024 + MAX_VIDEO_BYTES;
const BUNDLE_ENTRY = /^(preset\.json|bar\.png|dock\.png|widgets\.png|lock-[01]\.png|wallpaper\.(jpe?g|png|webp|mp4|webm|mkv|mov)|wallpaper-still\.jpg|images\/image-[0-9]\.(jpe?g|png|webp)|clips\/clip-[0-9]\.(mp4|webm|mkv|mov)|fonts\/font\.(ttf|otf|ttc))$/i;
const WALLPAPER_STILL = 'wallpaper-still.jpg';
const VIDEO_NAME = /\.(mp4|webm|mkv|mov)$/i;
const MAX_OVERLAY_BYTES = 1536 * 1024;
const IMAGE_NAME = /^image-[0-9]$/;
const CLIP_NAME = /^clip-[0-9]$/;
const CLIP_ENTRY = /^clips\//i;
const MAX_CLIP_BYTES = 10 * 1024 * 1024;
const MAX_IMAGE_BYTES = 2 * 1024 * 1024;
const MAX_IMAGE_EDGE = 2048;
const MAX_WALLPAPER_BYTES = 10 * 1024 * 1024;
const MAX_PREVIEW_BYTES = 600 * 1024;
const MAX_FONT_BYTES = 10 * 1024 * 1024;
const FONT_NAME = /^fonts\/font\.(ttf|otf|ttc)$/;
const MAX_EDGE = 3840;
const PREVIEW_WIDTH = 1600;
const PREVIEW_MAX_HEIGHT = 1200;
const PALETTE_KEYS = 22;
const LOCAL_PARAM = /^(\d{1,5})\.([A-Za-z0-9_-]{20,64})$/;

interface Rect {
  file: string;
  x: number;
  y: number;
  w: number;
  h: number;
}

interface Snapshot {
  width: number;
  height: number;
  bar?: Rect;
  dock?: Rect;
  widgets?: Rect;
}

interface Bundle {
  text: string;
  manifest: {name?: string; snapshot: Snapshot; palette: Record<string, string>; wallpaper?: string; widgets?: unknown; settings?: unknown; lockscreen?: unknown; plugins?: {name: string}[]};
  files: Record<string, Uint8Array>;
}

const MIME: Record<string, string> = {
  jpg: 'image/jpeg',
  jpeg: 'image/jpeg',
  png: 'image/png',
  webp: 'image/webp',
  mp4: 'video/mp4',
  webm: 'video/webm',
  mkv: 'video/x-matroska',
  mov: 'video/quicktime',
};

function megabytes(bytes: number): string {
  return `${Math.ceil(bytes / 1024 / 1024)} MB`;
}

function videoTooLarge(bytes: number): string {
  return `The video wallpaper is ${megabytes(bytes)}. Video wallpapers can be at most ${megabytes(MAX_VIDEO_BYTES)}.`;
}

function clipTooLarge(bytes: number): string {
  return `A video widget is ${megabytes(bytes)}. Video widgets can be at most ${megabytes(MAX_CLIP_BYTES)}.`;
}

function isVideoFile(file: File): boolean {
  return file.type.startsWith('video/') || VIDEO_NAME.test(file.name);
}

async function bundleVideoSize(file: File): Promise<number> {
  try {
    const tailStart = Math.max(0, file.size - 66 * 1024);
    const tail = new DataView(await file.slice(tailStart).arrayBuffer());
    let eocd = -1;
    for (let i = tail.byteLength - 22; i >= 0; i--) {
      if (tail.getUint32(i, true) === 0x06054b50) {
        eocd = i;
        break;
      }
    }
    if (eocd < 0) return 0;
    const size = tail.getUint32(eocd + 12, true);
    const offset = tail.getUint32(eocd + 16, true);
    if (size > 1024 * 1024 || offset + size > file.size) return 0;
    const dir = new DataView(await file.slice(offset, offset + size).arrayBuffer());
    const decoder = new TextDecoder();
    for (let i = 0; i + 46 <= dir.byteLength && dir.getUint32(i, true) === 0x02014b50; ) {
      const nameLength = dir.getUint16(i + 28, true);
      const name = decoder.decode(new Uint8Array(dir.buffer, i + 46, nameLength));
      if (/^wallpaper\./i.test(name) && VIDEO_NAME.test(name)) return dir.getUint32(i + 24, true);
      i += 46 + nameLength + dir.getUint16(i + 30, true) + dir.getUint16(i + 32, true);
    }
  } catch {}
  return 0;
}

async function videoFrame(blob: Blob): Promise<ImageBitmap> {
  const url = URL.createObjectURL(blob);
  const video = document.createElement('video');
  video.muted = true;
  video.playsInline = true;
  video.preload = 'auto';
  const wait = (event: 'loadeddata' | 'seeked') =>
    new Promise<void>((resolve, reject) => {
      const timer = window.setTimeout(() => reject(new Error('video')), 20000);
      video.addEventListener(event, () => {
        window.clearTimeout(timer);
        resolve();
      }, {once: true});
      video.addEventListener('error', () => {
        window.clearTimeout(timer);
        reject(new Error('video'));
      }, {once: true});
    });
  try {
    const loaded = wait('loadeddata');
    video.src = url;
    await loaded;
    const target = Math.min(0.5, (Number.isFinite(video.duration) ? video.duration : 0) / 2);
    if (target > 0) {
      const seeked = wait('seeked');
      video.currentTime = target;
      await seeked;
    }
    return await createImageBitmap(video);
  } finally {
    video.removeAttribute('src');
    video.load();
    URL.revokeObjectURL(url);
  }
}

function mimeOf(name: string): string {
  return MIME[name.split('.').pop()?.toLowerCase() ?? ''] ?? 'application/octet-stream';
}

function toBlob(bytes: Uint8Array, name: string): Blob {
  return new Blob([bytes as BlobPart], {type: mimeOf(name)});
}

async function loadBitmap(blob: Blob): Promise<ImageBitmap> {
  return createImageBitmap(blob);
}

async function wallpaperFrame(bundle: Bundle, source: Blob, video: boolean, replaced: boolean): Promise<ImageBitmap> {
  if (!video) return loadBitmap(source);
  const still = replaced ? undefined : bundle.files[WALLPAPER_STILL];
  const image = still ? await loadBitmap(toBlob(still, WALLPAPER_STILL)).catch(() => null) : null;
  return image ?? videoFrame(source);
}

function canvasBlob(canvas: HTMLCanvasElement, quality: number): Promise<Blob> {
  return new Promise((resolve, reject) => {
    canvas.toBlob(
      (blob) => (blob ? resolve(blob) : reject(new Error('encode'))),
      'image/jpeg',
      quality,
    );
  });
}

function drawCover(ctx: CanvasRenderingContext2D, image: ImageBitmap, width: number, height: number): void {
  const scale = Math.max(width / image.width, height / image.height);
  const w = image.width * scale;
  const h = image.height * scale;
  ctx.drawImage(image, (width - w) / 2, (height - h) / 2, w, h);
}

async function encodeWithin(canvas: HTMLCanvasElement, startQuality: number, limit: number): Promise<Blob> {
  let quality = startQuality;
  let blob = await canvasBlob(canvas, quality);
  while (blob.size > limit && quality > 0.4) {
    quality -= 0.1;
    blob = await canvasBlob(canvas, quality);
  }
  return blob;
}

interface LockSettings {
  wallpaperBlur?: unknown;
  promptBackdropMode?: unknown;
}

function lockSettings(bundle: Bundle): LockSettings {
  const settings = bundle.manifest.settings as {lockscreen?: LockSettings} | undefined;
  return settings?.lockscreen && typeof settings.lockscreen === 'object' ? settings.lockscreen : {};
}

function lockBlurSigma(settings: LockSettings, prompt: boolean, scale: number): number {
  const value = Number(settings.wallpaperBlur ?? 50);
  const strength = Number.isFinite(value) ? Math.max(0, Math.min(100, value)) / 100 : 0.5;
  const amount = (prompt ? 1 : 0.72) * strength * 2;
  return (64 * Math.min(1, amount) * (1 + Math.max(0, amount - 1)) * scale) / 2;
}

async function composeLockPreview(
  bundle: Bundle,
  index: number,
  wallpaper: ImageBitmap,
  desktop: HTMLCanvasElement,
): Promise<Blob | null> {
  const file = `lock-${index}.png`;
  const bytes = bundle.files[file];
  if (!bytes || !bundle.manifest.lockscreen) return null;
  const prompt = index === 1;
  const settings = lockSettings(bundle);
  const {width, height} = desktop;
  const background = document.createElement('canvas');
  background.width = width;
  background.height = height;
  const backgroundCtx = background.getContext('2d');
  if (!backgroundCtx) throw new Error('canvas');
  if (prompt && settings.promptBackdropMode !== 'wallpaper') backgroundCtx.drawImage(desktop, 0, 0);
  else drawCover(backgroundCtx, wallpaper, width, height);
  const canvas = document.createElement('canvas');
  canvas.width = width;
  canvas.height = height;
  const ctx = canvas.getContext('2d');
  if (!ctx) throw new Error('canvas');
  const crust = bundle.manifest.palette.crust ?? '#000';
  ctx.fillStyle = crust;
  ctx.fillRect(0, 0, width, height);
  const sigma = lockBlurSigma(settings, prompt, width / bundle.manifest.snapshot.width);
  const pad = sigma * 2;
  ctx.filter = `blur(${sigma}px) saturate(1.25) contrast(1.06) brightness(1.02)`;
  ctx.drawImage(background, -pad, -pad, width + pad * 2, height + pad * 2);
  ctx.filter = 'none';
  ctx.globalAlpha = prompt ? 0.14 : 0.38;
  ctx.fillRect(0, 0, width, height);
  ctx.globalAlpha = 1;
  const layer = await loadBitmap(toBlob(bytes, file));
  ctx.drawImage(layer, 0, 0, width, height);
  const blob = await encodeWithin(canvas, 0.85, MAX_PREVIEW_BYTES);
  return blob.size <= MAX_PREVIEW_BYTES ? blob : null;
}

async function encodeJpeg(image: ImageBitmap, maxEdge: number, maxBytes: number): Promise<{blob: Blob; width: number; height: number}> {
  let scale = Math.min(1, maxEdge / Math.max(image.width, image.height));
  for (let attempt = 0; attempt < 4; attempt++) {
    const width = Math.max(1, Math.round(image.width * scale));
    const height = Math.max(1, Math.round(image.height * scale));
    const canvas = document.createElement('canvas');
    canvas.width = width;
    canvas.height = height;
    const ctx = canvas.getContext('2d');
    if (!ctx) throw new Error('canvas');
    ctx.fillStyle = '#000';
    ctx.fillRect(0, 0, width, height);
    ctx.drawImage(image, 0, 0, width, height);
    const blob = await encodeWithin(canvas, 0.92, maxBytes);
    if (blob.size <= maxBytes) return {blob, width, height};
    scale *= 0.8;
  }
  throw new Error('too_large');
}

async function encodePng(image: ImageBitmap, maxEdge: number, maxBytes: number): Promise<Blob> {
  let scale = Math.min(1, maxEdge / Math.max(image.width, image.height));
  for (let attempt = 0; attempt < 6; attempt++) {
    const canvas = document.createElement('canvas');
    canvas.width = Math.max(1, Math.round(image.width * scale));
    canvas.height = Math.max(1, Math.round(image.height * scale));
    const ctx = canvas.getContext('2d');
    if (!ctx) throw new Error('canvas');
    ctx.drawImage(image, 0, 0, canvas.width, canvas.height);
    const blob = await new Promise<Blob>((resolve, reject) => {
      canvas.toBlob((value) => (value ? resolve(value) : reject(new Error('encode'))), 'image/png');
    });
    if (blob.size <= maxBytes) return blob;
    scale *= 0.75;
  }
  throw new Error('too_large');
}

function widgetImages(bundle: Bundle): Record<string, string> {
  const widgets = Array.isArray(bundle.manifest.widgets) ? bundle.manifest.widgets : [];
  const lock = (bundle.manifest.lockscreen && typeof bundle.manifest.lockscreen === 'object' ? bundle.manifest.lockscreen : {}) as {screen?: unknown; items?: unknown};
  const lockItems = [lock.screen, lock.items].flatMap((list) => (Array.isArray(list) ? list : []));
  const names = [
    ...widgets.map((widget) => (widget && typeof widget === 'object' ? (widget as {wImage?: unknown}).wImage : undefined)),
    ...lockItems.map((item) => (item && typeof item === 'object' ? (item as {iimage?: unknown}).iimage : undefined)),
  ];
  const found: Record<string, string> = {};
  for (const name of names) {
    if (typeof name !== 'string' || !IMAGE_NAME.test(name) || found[name]) continue;
    const file = Object.keys(bundle.files).find((key) => key.toLowerCase().startsWith(`images/${name}.`));
    if (file) found[name] = file;
  }
  return found;
}

function widgetClips(bundle: Bundle): Record<string, string> {
  const widgets = Array.isArray(bundle.manifest.widgets) ? bundle.manifest.widgets : [];
  const found: Record<string, string> = {};
  for (const widget of widgets) {
    const name = widget && typeof widget === 'object' ? (widget as {wClip?: unknown}).wClip : undefined;
    if (typeof name !== 'string' || !CLIP_NAME.test(name) || found[name]) continue;
    const file = Object.keys(bundle.files).find((key) => key.toLowerCase().startsWith(`clips/${name}.`));
    if (file) found[name] = file;
  }
  return found;
}

async function sha256Hex(blob: Blob): Promise<string> {
  const digest = await crypto.subtle.digest('SHA-256', await blob.arrayBuffer());
  return Array.from(new Uint8Array(digest), (byte) => byte.toString(16).padStart(2, '0')).join('');
}

function parseBundle(buffer: Uint8Array): Bundle {
  let files: Record<string, Uint8Array>;
  let oversizedVideo = 0;
  let oversizedClip = 0;
  try {
    let total = 0;
    files = unzipSync(buffer, {
      filter: (entry) => {
        if (CLIP_ENTRY.test(entry.name) && entry.originalSize > MAX_CLIP_BYTES) {
          oversizedClip = entry.originalSize;
          return false;
        }
        const video = VIDEO_NAME.test(entry.name);
        if (video && entry.originalSize > MAX_VIDEO_BYTES) {
          oversizedVideo = entry.originalSize;
          return false;
        }
        if (!BUNDLE_ENTRY.test(entry.name) || (!video && entry.originalSize > MAX_ENTRY_BYTES)) return false;
        total += entry.originalSize;
        return total <= MAX_UNPACKED_BYTES;
      },
    });
  } catch {
    throw new Error('This file is not a valid preset bundle.');
  }
  if (oversizedClip > 0) throw new Error(`${clipTooLarge(oversizedClip)} Choose a shorter or smaller video and share the preset again.`);
  if (oversizedVideo > 0) throw new Error(`${videoTooLarge(oversizedVideo)} Choose a shorter or smaller video and share the preset again.`);
  const raw = files['preset.json'];
  if (!raw) throw new Error('The bundle has no preset.json.');
  const text = new TextDecoder().decode(raw);
  let manifest: Bundle['manifest'];
  try {
    manifest = JSON.parse(text);
  } catch {
    throw new Error('The bundle has an unreadable preset.json.');
  }
  const meta = manifest as unknown as {kind?: string; format?: number};
  if (meta.kind !== 'serpantinum-preset' || meta.format !== 1) {
    throw new Error('This bundle is not a Serpantinum preset or uses an unsupported format.');
  }
  const snap = manifest.snapshot;
  if (!snap || !(snap.width > 0) || !(snap.height > 0)) {
    throw new Error('The bundle has no desktop snapshot.');
  }
  const palette = manifest.palette;
  const valid =
    palette &&
    typeof palette === 'object' &&
    Object.keys(palette).length === PALETTE_KEYS &&
    Object.values(palette).every((value) => /^#[0-9a-fA-F]{6}$/.test(String(value)));
  if (!valid) throw new Error('The bundle has an invalid color palette.');
  return {text, manifest, files};
}

function localTarget(): {port: string; token: string} | null {
  const match = LOCAL_PARAM.exec(new URLSearchParams(window.location.search).get('local') ?? '');
  return match ? {port: match[1], token: match[2]} : null;
}

function dispositionName(header: string | null): string {
  const match = /filename\*=UTF-8''([^;]+)/i.exec(header ?? '');
  if (match) {
    try {
      const decoded = decodeURIComponent(match[1]).replace(/[\\/]/g, '');
      if (decoded) return decoded;
    } catch {}
  }
  return 'preset.serp.zip';
}

function Upload(): ReactNode {
  const base = usePresetsApi();
  const session = useSession();
  const [bundle, setBundle] = useState<Bundle | null>(null);
  const [fileName, setFileName] = useState('');
  const [replacement, setReplacement] = useState<File | null>(null);
  const [name, setName] = useState('');
  const [description, setDescription] = useState('');
  const [tags, setTags] = useState<string[]>([]);
  const knownTags = useTopTags(base);
  const [error, setError] = useState('');
  const [dragging, setDragging] = useState(false);
  const [composing, setComposing] = useState(false);
  const [composed, setComposed] = useState(false);
  const [fetching, setFetching] = useState(false);
  const [submitting, setSubmitting] = useState(false);
  const [result, setResult] = useState<PresetDetail | null>(null);
  const canvasRef = useRef<HTMLCanvasElement>(null);
  const overlayRef = useRef<HTMLCanvasElement | null>(null);

  const bundleWallpaper = bundle?.manifest.wallpaper && bundle.files[bundle.manifest.wallpaper] ? bundle.manifest.wallpaper : '';
  const hasWallpaper = !!bundleWallpaper || !!replacement;
  const wallpaperBlob = (): Blob | null =>
    replacement ?? (bundle && bundleWallpaper ? toBlob(bundle.files[bundleWallpaper], bundleWallpaper) : null);
  const isVideo = replacement ? isVideoFile(replacement) : VIDEO_NAME.test(bundleWallpaper);
  const settings = bundle?.manifest.settings;
  const incomplete = !!bundle && !(settings && typeof settings === 'object' && Object.keys(settings).length > 0);
  const themeFont = (settings as {theme?: {fontFamily?: unknown}} | undefined)?.theme?.fontFamily;
  const fontFamily = typeof themeFont === 'string' ? themeFont : '';
  const bundleFont =
    bundle && fontFamily ? (Object.keys(bundle.files).find((key) => FONT_NAME.test(key) && bundle.files[key].length <= MAX_FONT_BYTES) ?? '') : '';

  const readBundle = useCallback(async (file: File) => {
    setError('');
    setResult(null);
    if (!/\.serp\.zip$/i.test(file.name)) {
      setError('Only .serp.zip preset files are accepted. Export one with Share in Serpantinum.');
      return;
    }
    if (file.size > MAX_BUNDLE_BYTES) {
      const video = await bundleVideoSize(file);
      setError(
        video > MAX_VIDEO_BYTES
          ? `${videoTooLarge(video)} Choose a shorter or smaller video and share the preset again.`
          : `This file is too large. Preset bundles must be under ${megabytes(MAX_BUNDLE_BYTES)}.`,
      );
      return;
    }
    try {
      const parsed = parseBundle(new Uint8Array(await file.arrayBuffer()));
      setBundle(parsed);
      setFileName(file.name);
      setReplacement(null);
      setName((parsed.manifest.name ?? '').slice(0, 40));
    } catch (err) {
      setBundle(null);
      setError(err instanceof Error ? err.message : 'This file could not be read.');
    }
  }, []);

  const handoffStarted = useRef(false);

  useEffect(() => {
    if (!session.ready || !session.signedIn || handoffStarted.current) return;
    const target = localTarget();
    if (!target) return;
    handoffStarted.current = true;
    const run = async () => {
      setFetching(true);
      try {
        const response = await fetch(`http://127.0.0.1:${target.port}/${target.token}`, {cache: 'no-store'});
        if (!response.ok) throw new Error('status');
        const blob = await response.blob();
        const name = dispositionName(response.headers.get('Content-Disposition'));
        await readBundle(new File([blob], name, {type: 'application/zip'}));
      } catch {
        setError("Couldn't load the preset from Serpantinum. Drop the .serp.zip from your Downloads folder instead.");
      } finally {
        const url = new URL(window.location.href);
        url.searchParams.delete('local');
        window.history.replaceState(null, '', url.pathname + url.search + url.hash);
        setFetching(false);
      }
    };
    void run();
  }, [session.ready, session.signedIn, readBundle]);

  useEffect(() => {
    if (!bundle) return;
    let cancelled = false;
    const run = async () => {
      setComposing(true);
      setComposed(false);
      try {
        const canvas = canvasRef.current;
        if (!canvas) return;
        const snap = bundle.manifest.snapshot;
        const scale = Math.min(PREVIEW_WIDTH / snap.width, PREVIEW_MAX_HEIGHT / snap.height);
        canvas.width = Math.round(snap.width * scale);
        canvas.height = Math.round(snap.height * scale);
        const ctx = canvas.getContext('2d');
        if (!ctx) return;
        const overlay = document.createElement('canvas');
        overlay.width = canvas.width;
        overlay.height = canvas.height;
        const overlayCtx = overlay.getContext('2d');
        if (!overlayCtx) return;
        ctx.fillStyle = bundle.manifest.palette.base ?? '#000';
        ctx.fillRect(0, 0, canvas.width, canvas.height);
        const source = replacement
          ? replacement
          : bundleWallpaper
            ? toBlob(bundle.files[bundleWallpaper], bundleWallpaper)
            : null;
        if (source) {
          const video = replacement ? isVideoFile(replacement) : VIDEO_NAME.test(bundleWallpaper);
          let image: ImageBitmap;
          try {
            image = await wallpaperFrame(bundle, source, video, !!replacement);
          } catch (err) {
            if (!cancelled && video) {
              setError("This browser can't read the video wallpaper, so no preview can be made. Use an MP4 or WebM video.");
              return;
            }
            throw err;
          }
          if (cancelled) return;
          drawCover(ctx, image, canvas.width, canvas.height);
        }
        for (const key of ['bar', 'dock', 'widgets'] as const) {
          const rect = snap[key];
          const bytes = rect ? bundle.files[rect.file] : undefined;
          if (!rect || !bytes) continue;
          const layer = await loadBitmap(toBlob(bytes, rect.file));
          if (cancelled) return;
          overlayCtx.drawImage(layer, rect.x * scale, rect.y * scale, rect.w * scale, rect.h * scale);
        }
        ctx.drawImage(overlay, 0, 0);
        overlayRef.current = overlay;
        if (!cancelled) setComposed(true);
      } catch {
        if (!cancelled) setError('The images in this bundle could not be read.');
      } finally {
        if (!cancelled) setComposing(false);
      }
    };
    void run();
    return () => {
      cancelled = true;
    };
  }, [bundle, bundleWallpaper, replacement]);

  const onDrop = (event: DragEvent) => {
    event.preventDefault();
    setDragging(false);
    const file = event.dataTransfer.files?.[0];
    if (file) void readBundle(file);
  };

  const pickReplacement = (file: File | undefined) => {
    if (!file) return;
    if (!file.type.startsWith('image/') && !isVideoFile(file)) {
      setError('The replacement wallpaper must be an image or a video.');
      return;
    }
    if (isVideoFile(file) && file.size > MAX_VIDEO_BYTES) {
      setError(videoTooLarge(file.size));
      return;
    }
    setError('');
    setReplacement(file);
  };

  const quota = session.me?.quota;
  const videoLeft = quota?.maxVideoPerDay ? Math.max(0, quota.maxVideoPerDay - (quota.videoToday ?? 0)) : MAX_VIDEO_BYTES;
  const clipLeft = quota?.maxClipPerDay ? Math.max(0, quota.maxClipPerDay - (quota.clipToday ?? 0)) : Infinity;
  const quotaFull =
    !!quota &&
    (isVideo
      ? (!!quota.maxLiveVideo && (quota.liveVideo ?? 0) >= quota.maxLiveVideo) ||
        (!!quota.maxVideosPerDay && (quota.videosToday ?? 0) >= quota.maxVideosPerDay)
      : quota.live >= quota.maxLive || quota.today >= quota.maxPerDay);
  const trimmedName = name.trim();
  const canSubmit =
    session.signedIn &&
    !session.me?.banned &&
    !!bundle &&
    composed &&
    hasWallpaper &&
    !incomplete &&
    trimmedName.length >= 1 &&
    trimmedName.length <= 40 &&
    description.length <= 280 &&
    !quotaFull &&
    !submitting;

  const submit = async () => {
    const canvas = canvasRef.current;
    if (!bundle || !canvas) return;
    setSubmitting(true);
    setError('');
    try {
      const wallpaperSource = wallpaperBlob();
      if (!wallpaperSource) return;
      const video = isVideo ? wallpaperSource : null;
      if (video && video.size > MAX_VIDEO_BYTES) {
        setError(videoTooLarge(video.size));
        setSubmitting(false);
        return;
      }
      if (video && video.size > videoLeft) {
        setError(
          `You can upload ${megabytes(quota?.maxVideoPerDay ?? MAX_VIDEO_BYTES)} of video per day and have ${Math.floor(videoLeft / 1024 / 1024)} MB left today. This video is ${megabytes(video.size)}.`,
        );
        setSubmitting(false);
        return;
      }
      const clips = Object.entries(widgetClips(bundle));
      const clipBytes = clips.reduce((n, [, file]) => n + bundle.files[file].length, 0);
      if (clipBytes > clipLeft) {
        setError(
          `You can upload ${megabytes(quota?.maxClipPerDay ?? 0)} of video widgets per day and have ${Math.floor(clipLeft / 1024 / 1024)} MB left today. The video widgets in this preset are ${megabytes(clipBytes)}.`,
        );
        setSubmitting(false);
        return;
      }
      const frame = await wallpaperFrame(bundle, wallpaperSource, isVideo, !!replacement);
      const encoded = await encodeJpeg(frame, MAX_EDGE, MAX_WALLPAPER_BYTES);
      let overlay: Blob | null = null;
      if (video && overlayRef.current) {
        try {
          overlay = await encodePng(await createImageBitmap(overlayRef.current), PREVIEW_WIDTH, MAX_OVERLAY_BYTES);
        } catch {
          overlay = null;
        }
      }
      const images: [string, Blob][] = [];
      for (const [name, file] of Object.entries(widgetImages(bundle))) {
        try {
          const bitmap = await loadBitmap(toBlob(bundle.files[file], file));
          const blob = /\.jpe?g$/i.test(file)
            ? (await encodeJpeg(bitmap, MAX_IMAGE_EDGE, MAX_IMAGE_BYTES)).blob
            : await encodePng(bitmap, MAX_IMAGE_EDGE, MAX_IMAGE_BYTES);
          images.push([name, blob]);
        } catch {
          continue;
        }
      }
      const lockPreviews: Blob[] = [];
      for (let index = 0; index < 2; index++) {
        const blob = await composeLockPreview(bundle, index, frame, canvas).catch(() => null);
        if (!blob) break;
        lockPreviews.push(blob);
      }
      const preview = await encodeWithin(canvas, 0.85, MAX_PREVIEW_BYTES);
      if (preview.size > MAX_PREVIEW_BYTES) {
        setError('The preview image is too large.');
        setSubmitting(false);
        return;
      }
      const form = new FormData();
      form.set('preset', bundle.text);
      form.set('name', trimmedName);
      form.set('description', description.trim());
      form.set('tags', tags.join(','));
      form.set('preview', preview, 'preview.jpg');
      form.set('wallpaper', encoded.blob, 'wallpaper.jpg');
      form.set('wallpaperSha256', await sha256Hex(encoded.blob));
      if (video) {
        form.set('video', video, 'video');
        form.set('videoSha256', await sha256Hex(video));
        if (overlay) form.set('overlay', overlay, 'overlay.png');
      }
      lockPreviews.forEach((blob, index) => form.set(`lockPreview${index}`, blob, `lock-${index}.jpg`));
      for (const [name, blob] of images) form.set(name, blob, `${name}.${blob.type === 'image/png' ? 'png' : 'jpg'}`);
      for (const [name, file] of clips) form.set(name, toBlob(bundle.files[file], file), file.slice(6));
      if (bundleFont) form.set('font', new Blob([bundle.files[bundleFont] as BlobPart], {type: 'application/octet-stream'}), bundleFont.slice(6));
      const created = await apiFetch<PresetDetail>(base, '/v1/presets', {method: 'POST', body: form});
      setCachedDetail(created);
      invalidateBrowseCaches();
      setResult(created);
      setBundle(null);
      void session.refresh();
    } catch (err) {
      if (err instanceof Error && err.message === 'too_large') {
        setError('The wallpaper is too large even after compression. Choose a smaller image.');
      } else if (err instanceof Error && !('code' in err)) {
        setError('The images could not be processed in this browser.');
      } else {
        setError(errorText(err));
        void session.refresh();
      }
    }
    setSubmitting(false);
  };

  return (
    <div className={styles.page}>
      <div className={styles.header}>
        <div>
          <h1 className={styles.title}>Share a preset</h1>
          <p className={styles.subtitle}>
            In Serpantinum open General, Presets, and use Share on one of your presets to export a .serp.zip file.
          </p>
        </div>
        <AuthBar session={session} showUpload={false} />
      </div>

      {error && <div className={styles.notice}>{error}</div>}
      {fetching && <p className={styles.meta}>Loading your preset from Serpantinum</p>}

      {result && (
        <div className={`${styles.notice} ${styles.noticeOk}`}>
          Your preset is published.{' '}
          <Link to={`/presets/view?id=${result.id}`}>View {result.name}</Link>
        </div>
      )}

      {session.ready && !session.signedIn && (
        <div className={styles.panel} style={{marginBottom: '1rem'}}>
          <p style={{margin: '0 0 0.7rem'}}>Sign in with GitHub to publish presets. GitHub accounts must be at least 30 days old.</p>
          <button type="button" className={styles.buttonPrimary} onClick={session.signIn}>
            Sign in with GitHub
          </button>
        </div>
      )}

      {quota && (
        <p className={styles.meta}>
          Image presets {quota.live} of {quota.maxLive}, {quota.today} of {quota.maxPerDay} today
          {quota.maxLiveVideo
            ? ` · Video presets ${quota.liveVideo ?? 0} of ${quota.maxLiveVideo}, ${quota.videosToday ?? 0} of ${quota.maxVideosPerDay ?? 0} today (${Math.ceil((quota.videoToday ?? 0) / 1024 / 1024)} of ${megabytes(quota.maxVideoPerDay ?? 0)})`
            : ''}
          {quota.maxClipPerDay
            ? ` · Video widgets ${Math.ceil((quota.clipToday ?? 0) / 1024 / 1024)} of ${megabytes(quota.maxClipPerDay)} today`
            : ''}
        </p>
      )}

      {session.me?.banned && (
        <div className={styles.notice}>
          Your account is banned from posting presets. You can still browse and download presets.
        </div>
      )}

      <label
        className={`${styles.dropZone} ${dragging ? styles.dropZoneActive : ''}`}
        onDragOver={(event) => {
          event.preventDefault();
          setDragging(true);
        }}
        onDragLeave={() => setDragging(false)}
        onDrop={onDrop}>
        <strong>{bundle ? fileName : 'Drop a .serp.zip preset here'}</strong>
        <span>{bundle ? 'Choose another file' : 'or click to choose one'}</span>
        <input
          type="file"
          accept=".zip,application/zip"
          className={styles.visuallyHidden}
          onChange={(event) => {
            const file = event.target.files?.[0];
            if (file) void readBundle(file);
            event.target.value = '';
          }}
        />
      </label>

      {incomplete && (
        <div className={styles.notice} style={{marginTop: '1.4rem'}}>
          This preset is incomplete: it has no settings, so applying it would only change the wallpaper. Update Serpantinum with{' '}
          <code>serpantinum update</code> (or see the <a href="/installation">installation guide</a>), then share the preset again.
        </div>
      )}

      {bundle && (
        <div className={styles.viewLayout} style={{marginTop: '1.4rem'}}>
          <div>
            <canvas ref={canvasRef} className={styles.canvas} />
            {composing && <p className={styles.meta}>Composing preview</p>}
            {!!bundle.manifest.plugins?.length && (
              <p className={styles.meta}>
                Made with {bundle.manifest.plugins.map((plugin) => plugin.name).join(', ')}. The preset page will tell people to install
                these first.
              </p>
            )}
          </div>

          <div className={styles.form}>
            <div className={styles.field}>
              <label className={styles.label} htmlFor="preset-name">
                Name
              </label>
              <input
                id="preset-name"
                className={styles.input}
                maxLength={40}
                value={name}
                onChange={(event) => setName(event.target.value)}
              />
            </div>

            <div className={styles.field}>
              <label className={styles.label} htmlFor="preset-description">
                Description <span className={styles.labelHint}>({description.length}/280)</span>
              </label>
              <textarea
                id="preset-description"
                className={styles.textarea}
                maxLength={280}
                value={description}
                onChange={(event) => setDescription(event.target.value)}
              />
            </div>

            <div className={styles.field}>
              <span className={styles.label}>
                Tags <span className={styles.labelHint}>(up to 5, press Enter to add)</span>
              </span>
              <TagInput tags={tags} onChange={setTags} known={knownTags} />
            </div>

            <div className={styles.field}>
              <span className={styles.label}>
                Wallpaper{' '}
                <span className={styles.labelHint}>
                  {bundleWallpaper
                    ? VIDEO_NAME.test(bundleWallpaper)
                      ? '(video included in the bundle)'
                      : '(included in the bundle)'
                    : '(required, the bundle has none)'}
                </span>
              </span>
              <div className={styles.row}>
                <label className={styles.button}>
                  {bundleWallpaper ? 'Replace wallpaper' : 'Choose wallpaper'}
                  <input
                    type="file"
                    accept="image/*,video/mp4,video/webm,video/quicktime,video/x-matroska,.mp4,.webm,.mov,.mkv"
                    className={styles.visuallyHidden}
                    onChange={(event) => {
                      pickReplacement(event.target.files?.[0]);
                      event.target.value = '';
                    }}
                  />
                </label>
                {replacement && <span className={styles.meta}>{replacement.name}</span>}
              </div>
              <p className={styles.meta}>
                Images, or videos up to {megabytes(MAX_VIDEO_BYTES)} each.
                {isVideo && ' Older versions of Serpantinum get a still frame from the video.'}
              </p>
            </div>

            <button type="button" className={styles.buttonPrimary} disabled={!canSubmit} onClick={submit}>
              {submitting ? 'Publishing' : 'Publish preset'}
            </button>
            {!session.signedIn && session.ready && <p className={styles.meta}>Sign in to publish.</p>}
            {quotaFull && <p className={styles.meta}>You have reached a publishing limit. Delete a preset or try again tomorrow.</p>}
          </div>
        </div>
      )}
    </div>
  );
}

export default function PresetUploadPage(): ReactNode {
  return (
    <Layout title="Share a preset" description="Publish your Serpantinum preset to the community store">
      <BrowserOnly>{() => <Upload />}</BrowserOnly>
    </Layout>
  );
}
