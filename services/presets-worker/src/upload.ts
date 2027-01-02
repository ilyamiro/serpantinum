import { requireActive } from "./auth";
import { ApiError, GitHubError } from "./errors";
import type { Ctx } from "./http";
import { json } from "./http";
import { parseJpeg } from "./jpeg";
import { accentOf, normalizePalette, paletteColors } from "./palette";
import type { Palette } from "./palette";
import { pluginsOf } from "./plugins";
import { bumpListVersionStatement, detailOf } from "./presets";
import type { PresetRow } from "./presets";
import { isValidTag, MAX_TAGS } from "./tags";
import {
  checkAccountAge,
  checkClipQuota,
  checkImageQuota,
  checkUploadQuota,
  checkVideoQuota,
  MAX_CLIP_BYTES_PER_DAY,
  MAX_LIVE,
  MAX_LIVE_VIDEO,
  MAX_PER_DAY,
  MAX_VIDEO_BYTES_PER_DAY,
  MAX_VIDEOS_PER_DAY,
  usageOf,
} from "./quota";
import type { Usage } from "./quota";
import { keepPlugins, type Lockscreen, sanitize, sanitizeLockscreen, sanitizeWidgets } from "./safety";
import { LOCK_PREVIEW_FILES, OVERLAY_FILE, storageFor } from "./storage";
import { canonicalJson, randomId, sha256Hex } from "./util";
import { allowedOrigins } from "./http";
import { videoFormat } from "./video";

export const MAX_PREVIEW_BYTES = 600 * 1024;
export const MAX_WALLPAPER_BYTES = 10 * 1024 * 1024;
export const MAX_PRESET_BYTES = 256 * 1024;
export const MAX_IMAGES = 10;
export const MAX_IMAGE_BYTES = 2 * 1024 * 1024;
export const MAX_VIDEO_BYTES = 50 * 1024 * 1024;
export const MAX_CLIPS = 10;
export const MAX_CLIP_BYTES = 10 * 1024 * 1024;
export const MAX_OVERLAY_BYTES = 1536 * 1024;
export const MAX_FONT_BYTES = 10 * 1024 * 1024;
const MAX_IMAGE_EDGE = 2048;
const IMAGE_NAME = /^image-[0-9]$/;
const CLIP_NAME = /^clip-[0-9]$/;
const MAX_REQUEST_BYTES =
  MAX_WALLPAPER_BYTES + MAX_VIDEO_BYTES + MAX_OVERLAY_BYTES + (1 + LOCK_PREVIEW_FILES.length) * MAX_PREVIEW_BYTES + MAX_PRESET_BYTES + MAX_IMAGES * MAX_IMAGE_BYTES + MAX_CLIPS * MAX_CLIP_BYTES + MAX_FONT_BYTES + 64 * 1024;

function asBlob(value: unknown): Blob | null {
  if (value && typeof value === "object" && "arrayBuffer" in value && "size" in value && "slice" in value) return value as Blob;
  return null;
}

export async function checkVideo(blob: Blob): Promise<string> {
  if (blob.size > MAX_VIDEO_BYTES) {
    throw new ApiError(413, "too_large", `Video wallpapers can be at most ${MAX_VIDEO_BYTES / 1024 / 1024} MB.`);
  }
  const format = videoFormat(new Uint8Array(await blob.slice(0, 64).arrayBuffer()));
  if (!format) throw new ApiError(422, "invalid_video", "Video wallpapers must be MP4, MOV, WebM or MKV.");
  return format;
}

export async function checkClip(blob: Blob): Promise<string> {
  if (blob.size > MAX_CLIP_BYTES) {
    throw new ApiError(413, "too_large", `Video widgets can be at most ${MAX_CLIP_BYTES / 1024 / 1024} MB.`);
  }
  const format = videoFormat(new Uint8Array(await blob.slice(0, 64).arrayBuffer()));
  if (!format) throw new ApiError(422, "invalid_video", "Video widgets must be MP4, MOV, WebM or MKV.");
  return format;
}

export function checkOverlay(bytes: Uint8Array, maxWidth: number, maxHeight: number): void {
  if (bytes.length > MAX_OVERLAY_BYTES) throw new ApiError(413, "too_large", "Overlay is too large.");
  const info = parsePng(bytes);
  if (!info) throw new ApiError(422, "invalid_image", "Overlay must be a PNG.");
  if (info.width > maxWidth || info.height > maxHeight) throw new ApiError(422, "invalid_image", "Overlay dimensions are too large.");
}

export function checkFont(bytes: Uint8Array): "ttf" | "otf" | "ttc" {
  if (bytes.length > MAX_FONT_BYTES) throw new ApiError(413, "too_large", `Fonts can be at most ${MAX_FONT_BYTES / 1024 / 1024} MB.`);
  const tag = bytes.length >= 12 ? String.fromCharCode(bytes[0], bytes[1], bytes[2], bytes[3]) : "";
  if (tag === "OTTO") return "otf";
  if (tag === "ttcf") return "ttc";
  if (tag === "\u0000\u0001\u0000\u0000" || tag === "true") return "ttf";
  throw new ApiError(422, "invalid_font", "The font must be a TrueType or OpenType file.");
}

function invalid(message: string): ApiError {
  return new ApiError(422, "invalid_preset", message);
}

export interface PresetFields {
  name: string;
  description: string;
  tags: string[];
}

export function validateFields(form: { get(key: string): unknown }): PresetFields {
  const name = typeof form.get("name") === "string" ? (form.get("name") as string).trim() : "";
  if (name.length < 1 || name.length > 40 || /[\u0000-\u001f]/.test(name)) throw invalid("Name must be 1-40 characters.");
  const description = typeof form.get("description") === "string" ? (form.get("description") as string).trim() : "";
  if (description.length > 280) throw invalid("Description must be at most 280 characters.");
  const rawTags = typeof form.get("tags") === "string" ? (form.get("tags") as string) : "";
  const tags = [
    ...new Set(
      rawTags
        .split(",")
        .map((t) => t.trim())
        .filter(Boolean),
    ),
  ];
  if (tags.length > MAX_TAGS) throw invalid(`At most ${MAX_TAGS} tags.`);
  if (!tags.every(isValidTag)) throw invalid("Tags must be 2-24 lowercase letters, digits or dashes.");
  return { name, description, tags };
}

export interface ParsedPreset {
  shellVersion: string;
  palette: Palette;
  settings: Record<string, unknown>;
  widgets: Record<string, unknown>[];
  plugins: unknown;
  canvas: { width: number; height: number };
  lockscreen: Lockscreen | null;
  images: string[];
  clips: string[];
}

function withImageRefs(widgets: Record<string, unknown>[]): Record<string, unknown>[] {
  return widgets.flatMap((widget) => {
    const { wImage, wClip, ...rest } = widget;
    if (widget.type === "image") return typeof wImage === "string" && IMAGE_NAME.test(wImage) ? [{ ...rest, wImage }] : [];
    if (widget.type === "video" && typeof wClip === "string" && CLIP_NAME.test(wClip)) return [{ ...rest, wClip }];
    return [rest];
  });
}

function canvasSize(data: any): { width: number; height: number } {
  for (const source of [data.canvas, data.snapshot]) {
    if (!source || typeof source !== "object") continue;
    const width = Number(source.width);
    const height = Number(source.height);
    const ok = (n: number) => Number.isFinite(n) && n >= 320 && n <= 16384;
    if (ok(width) && ok(height)) return { width: Math.round(width), height: Math.round(height) };
  }
  return { width: 1920, height: 1080 };
}

export function withPlugins(parsed: ParsedPreset, ids: string[]): ParsedPreset {
  return {
    ...parsed,
    settings: keepPlugins(parsed.settings, ids) as Record<string, unknown>,
    widgets: keepPlugins(parsed.widgets, ids) as Record<string, unknown>[],
    lockscreen: keepPlugins(parsed.lockscreen, ids) as Lockscreen | null,
  };
}

export function parsePresetText(text: string): ParsedPreset {
  if (text.length > MAX_PRESET_BYTES) throw new ApiError(413, "too_large", "preset.json is too large.");
  let data: any;
  try {
    data = JSON.parse(text);
  } catch {
    throw invalid("preset is not valid JSON.");
  }
  if (!data || typeof data !== "object" || data.kind !== "serpantinum-preset" || data.format !== 1) {
    throw invalid("Unsupported preset format.");
  }
  const palette = normalizePalette(data.palette);
  if (!palette) throw invalid("Palette must contain the 22 colors as #rrggbb.");
  const shellVersion = typeof data.shellVersion === "string" ? data.shellVersion.slice(0, 40) : "";
  const widgets = withImageRefs(sanitizeWidgets(data.widgets));
  const lockscreen = sanitizeLockscreen(data.lockscreen);
  const lockImages = lockscreen ? [...lockscreen.screen, ...lockscreen.items].map((item) => String(item.iimage)).filter((name) => name !== "") : [];
  return {
    shellVersion,
    palette,
    settings: sanitize(data.settings),
    widgets,
    plugins: data.plugins,
    canvas: canvasSize(data),
    lockscreen,
    images: [...new Set([...widgets.filter((w) => w.type === "image").map((w) => String(w.wImage)), ...lockImages])],
    clips: [...new Set(widgets.filter((w) => typeof w.wClip === "string").map((w) => String(w.wClip)))],
  };
}

export function checkImage(
  bytes: Uint8Array,
  limits: { maxBytes: number; maxWidth: number; maxHeight: number },
  label: string,
): { width: number; height: number } {
  if (bytes.length > limits.maxBytes) throw new ApiError(413, "too_large", `${label} is too large.`);
  const info = parseJpeg(bytes);
  if (!info) throw new ApiError(422, "invalid_image", `${label} must be a valid JPEG.`);
  if (info.width > limits.maxWidth || info.height > limits.maxHeight) {
    throw new ApiError(422, "invalid_image", `${label} dimensions are too large.`);
  }
  return info;
}

export function parsePng(bytes: Uint8Array): { width: number; height: number } | null {
  const signature = [0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a];
  if (bytes.length < 24 || !signature.every((b, i) => bytes[i] === b)) return null;
  if (String.fromCharCode(bytes[12], bytes[13], bytes[14], bytes[15]) !== "IHDR") return null;
  const view = new DataView(bytes.buffer, bytes.byteOffset, bytes.byteLength);
  const width = view.getUint32(16);
  const height = view.getUint32(20);
  return width > 0 && height > 0 ? { width, height } : null;
}

export function checkWidgetImage(bytes: Uint8Array): { width: number; height: number; ext: "jpg" | "png" } {
  if (bytes.length > MAX_IMAGE_BYTES) throw new ApiError(413, "too_large", "A widget image is too large.");
  const jpeg = parseJpeg(bytes);
  const png = jpeg ? null : parsePng(bytes);
  const info = jpeg ?? png;
  if (!info) throw new ApiError(422, "invalid_image", "Widget images must be JPEG or PNG.");
  if (info.width > MAX_IMAGE_EDGE || info.height > MAX_IMAGE_EDGE) {
    throw new ApiError(422, "invalid_image", "A widget image is too large.");
  }
  return { width: info.width, height: info.height, ext: jpeg ? "jpg" : "png" };
}

function quotaError(code: string, usage: Usage, video: boolean): ApiError {
  if (code === "quota_live") {
    return new ApiError(
      403,
      code,
      video ? `You reached the limit of ${MAX_LIVE_VIDEO} shared video presets.` : `You reached the limit of ${MAX_LIVE} shared presets.`,
    );
  }
  if (code === "quota_daily") return new ApiError(429, code, `You reached the limit of ${MAX_PER_DAY} image presets per day.`);
  if (usage.videosToday >= MAX_VIDEOS_PER_DAY) {
    return new ApiError(429, "quota_video", `You can upload ${MAX_VIDEOS_PER_DAY} video presets per day.`);
  }
  const left = Math.max(0, MAX_VIDEO_BYTES_PER_DAY - usage.videoBytesToday);
  return new ApiError(
    429,
    "quota_video",
    `You can upload ${MAX_VIDEO_BYTES_PER_DAY / 1024 / 1024} MB of video per day. ${Math.floor(left / 1024 / 1024)} MB left today.`,
  );
}

export async function uploadPreset(ctx: Ctx): Promise<Response> {
  const user = await requireActive(ctx);
  const now = Date.now();
  const age = checkAccountAge(user.github_created, now);
  if (age) throw new ApiError(403, age, "Your GitHub account must be at least 30 days old to share presets.");

  const usage = await usageOf(ctx.env.DB, user.id, now);
  const quota = checkUploadQuota(usage);
  if (quota) throw quotaError(quota, usage, false);

  const declared = Number(ctx.req.headers.get("Content-Length") ?? "0");
  if (declared > MAX_REQUEST_BYTES) throw new ApiError(413, "too_large", "Upload is too large.");
  const declaredVideo = declared - (MAX_REQUEST_BYTES - MAX_VIDEO_BYTES);
  const earlyVideoQuota = declaredVideo > 0 ? checkVideoQuota(usage, declaredVideo) : null;
  if (earlyVideoQuota) throw quotaError(earlyVideoQuota, usage, true);

  let form: FormData;
  try {
    form = await ctx.req.formData();
  } catch {
    throw invalid("Expected a multipart form.");
  }
  const fields = validateFields(form);
  const presetText = form.get("preset");
  if (typeof presetText !== "string") throw invalid("Missing preset.");
  const manifest = parsePresetText(presetText);
  const plugins = await pluginsOf(ctx.env, manifest.plugins);
  const parsed = withPlugins(manifest, plugins.map((plugin) => plugin.id));

  const previewBlob = asBlob(form.get("preview"));
  const wallpaperBlob = asBlob(form.get("wallpaper"));
  if (!previewBlob || !wallpaperBlob) throw new ApiError(422, "invalid_image", "preview and wallpaper are required.");
  if (previewBlob.size > MAX_PREVIEW_BYTES) throw new ApiError(413, "too_large", "Preview is too large.");
  if (wallpaperBlob.size > MAX_WALLPAPER_BYTES) throw new ApiError(413, "too_large", "Wallpaper is too large.");
  const preview = new Uint8Array(await previewBlob.arrayBuffer());
  const wallpaper = new Uint8Array(await wallpaperBlob.arrayBuffer());
  const previewInfo = checkImage(preview, { maxBytes: MAX_PREVIEW_BYTES, maxWidth: 1920, maxHeight: 1200 }, "Preview");

  const videoBlob = asBlob(form.get("video"));
  let video: { file: string; data: Blob; sha256: string } | undefined;
  let overlay: Uint8Array | null = null;
  if (videoBlob) {
    const format = await checkVideo(videoBlob);
    const videoShaField = form.get("videoSha256");
    const videoSha256 = typeof videoShaField === "string" ? videoShaField.trim().toLowerCase() : "";
    if (!/^[0-9a-f]{64}$/.test(videoSha256)) throw invalid("videoSha256 must be a hex SHA-256.");
    video = { file: `video.${format}`, data: videoBlob, sha256: videoSha256 };
    const overlayBlob = asBlob(form.get("overlay"));
    if (overlayBlob) {
      if (overlayBlob.size > MAX_OVERLAY_BYTES) throw new ApiError(413, "too_large", "Overlay is too large.");
      overlay = new Uint8Array(await overlayBlob.arrayBuffer());
      checkOverlay(overlay, previewInfo.width, previewInfo.height);
    }
  }
  const lockPreviews: { file: string; data: Uint8Array }[] = [];
  if (parsed.lockscreen) {
    for (const [index, file] of LOCK_PREVIEW_FILES.entries()) {
      const blob = asBlob(form.get(`lockPreview${index}`));
      if (!blob) break;
      if (blob.size > MAX_PREVIEW_BYTES) throw new ApiError(413, "too_large", "Lockscreen preview is too large.");
      const data = new Uint8Array(await blob.arrayBuffer());
      checkImage(data, { maxBytes: MAX_PREVIEW_BYTES, maxWidth: 1920, maxHeight: 1200 }, "Lockscreen preview");
      lockPreviews.push({ file, data });
    }
  }
  const wallpaperInfo = checkImage(wallpaper, { maxBytes: MAX_WALLPAPER_BYTES, maxWidth: 3840, maxHeight: 3840 }, "Wallpaper");

  const images: { name: string; file: string; data: Uint8Array; sha256: string; width: number; height: number }[] = [];
  for (const name of parsed.images) {
    const blob = asBlob(form.get(name));
    if (!blob) continue;
    if (blob.size > MAX_IMAGE_BYTES) throw new ApiError(413, "too_large", "A widget image is too large.");
    const data = new Uint8Array(await blob.arrayBuffer());
    const info = checkWidgetImage(data);
    images.push({ name, file: `${name}.${info.ext}`, data, sha256: await sha256Hex(data), width: info.width, height: info.height });
  }
  const clips: { name: string; file: string; data: Uint8Array; sha256: string }[] = [];
  for (const name of parsed.clips) {
    const blob = asBlob(form.get(name));
    if (!blob) continue;
    const format = await checkClip(blob);
    const data = new Uint8Array(await blob.arrayBuffer());
    clips.push({ name, file: `${name}.${format}`, data, sha256: await sha256Hex(data) });
  }
  const clipBytes = clips.reduce((n, clip) => n + clip.data.length, 0);
  if (checkClipQuota(usage, clipBytes)) {
    const left = Math.max(0, MAX_CLIP_BYTES_PER_DAY - usage.clipBytesToday);
    throw new ApiError(
      429,
      "quota_clip",
      `You can upload ${MAX_CLIP_BYTES_PER_DAY / 1024 / 1024} MB of video widgets per day. ${Math.floor(left / 1024 / 1024)} MB left today.`,
    );
  }
  const fontFamily = (parsed.settings.theme as Record<string, unknown> | undefined)?.fontFamily;
  const fontBlob = typeof fontFamily === "string" && fontFamily !== "" ? asBlob(form.get("font")) : null;
  let font: { file: string; data: Uint8Array; sha256: string } | null = null;
  if (fontBlob) {
    if (fontBlob.size > MAX_FONT_BYTES) throw new ApiError(413, "too_large", `Fonts can be at most ${MAX_FONT_BYTES / 1024 / 1024} MB.`);
    const data = new Uint8Array(await fontBlob.arrayBuffer());
    font = { file: `font.${checkFont(data)}`, data, sha256: await sha256Hex(data) };
  }
  const imageNames = new Set(images.map((image) => image.name));
  const clipNames = new Set(clips.map((clip) => clip.name));
  const widgets = parsed.widgets
    .filter((w) => w.type !== "image" || imageNames.has(String(w.wImage)))
    .map((w) => {
      if (w.wClip === undefined || clipNames.has(String(w.wClip))) return w;
      const { wClip: _, ...rest } = w;
      return rest;
    });
  const hasImage = (item: Record<string, unknown>) => item.iimage === "" || imageNames.has(String(item.iimage));
  const lockscreen = parsed.lockscreen
    ? { ...parsed.lockscreen, screen: parsed.lockscreen.screen.filter(hasImage), items: parsed.lockscreen.items.filter(hasImage) }
    : null;

  const shaField = form.get("wallpaperSha256");
  const wallpaperSha256 = typeof shaField === "string" ? shaField.trim().toLowerCase() : "";
  if (!/^[0-9a-f]{64}$/.test(wallpaperSha256)) throw invalid("wallpaperSha256 must be a hex SHA-256.");

  const widgetsSha256 = await sha256Hex(
    canonicalJson({
      widgets,
      images: Object.fromEntries(images.map((image) => [image.name, image.sha256])),
      ...(clips.length > 0 ? { clips: Object.fromEntries(clips.map((clip) => [clip.name, clip.sha256])) } : {}),
      ...(lockscreen ? { lockscreen } : {}),
    }),
  );
  const duplicate = await (video
    ? ctx.env.DB.prepare("SELECT 1 FROM presets WHERE video_sha256 = ? AND widgets_sha256 = ? LIMIT 1").bind(video.sha256, widgetsSha256)
    : ctx.env.DB.prepare("SELECT 1 FROM presets WHERE wallpaper_sha256 = ? AND widgets_sha256 = ? LIMIT 1").bind(wallpaperSha256, widgetsSha256)
  ).first();
  if (duplicate) throw new ApiError(409, "duplicate", "A preset with this wallpaper and these widgets already exists.");
  const presetQuota = video ? checkVideoQuota(usage, video.data.size) : checkImageQuota(usage);
  if (presetQuota) throw quotaError(presetQuota, usage, !!video);

  const id = randomId(10);
  const storage = storageFor(ctx.env, ctx.url);
  const urls = storage.urls(id);
  const stored = {
    format: 1,
    kind: "serpantinum-preset",
    id,
    name: fields.name,
    description: fields.description,
    tags: fields.tags,
    author: { id: user.id, login: user.login },
    created: now,
    shellVersion: parsed.shellVersion,
    palette: parsed.palette,
    settings: parsed.settings,
    widgets,
    ...(plugins.length > 0 ? { plugins } : {}),
    canvas: parsed.canvas,
    ...(lockscreen ? { lockscreen } : {}),
    images: Object.fromEntries(
      images.map((image) => [
        image.name,
        {
          file: image.file,
          url: storage.assetUrl(id, image.file),
          sha256: image.sha256,
          width: image.width,
          height: image.height,
        },
      ]),
    ),
    ...(clips.length > 0
      ? { clips: Object.fromEntries(clips.map((clip) => [clip.name, { file: clip.file, url: storage.assetUrl(id, clip.file), sha256: clip.sha256 }])) }
      : {}),
    wallpaper: {
      file: "wallpaper.jpg",
      url: urls.wallpaperUrl,
      sha256: wallpaperSha256,
      width: wallpaperInfo.width,
      height: wallpaperInfo.height,
    },
    ...(video ? { video: { file: video.file, url: storage.assetUrl(id, video.file), sha256: video.sha256 } } : {}),
    ...(font ? { font: { file: font.file, url: storage.assetUrl(id, font.file), sha256: font.sha256 } } : {}),
  };

  try {
    await storage.publish({
      id,
      name: fields.name,
      presetJson: JSON.stringify(stored, null, 2),
      preview,
      wallpaper,
      wallpaperSha256,
      images: [
        ...images.map((image) => ({ file: image.file, data: image.data })),
        ...clips.map((clip) => ({ file: clip.file, data: clip.data })),
        ...(overlay ? [{ file: OVERLAY_FILE, data: overlay }] : []),
        ...lockPreviews,
        ...(font ? [{ file: font.file, data: font.data }] : []),
      ],
      video,
    });
  } catch (error) {
    if (error instanceof GitHubError) {
      console.error(error.message);
      throw new ApiError(502, "github_failed", "Could not store the preset. Try again later.");
    }
    throw error;
  }

  try {
    await ctx.env.DB.batch([
      ctx.env.DB.prepare(
        "INSERT INTO presets(id, author_id, name, name_lower, description, tags, created, palette_json, accent_json, wallpaper_sha256, wallpaper_url, wallpaper_w, wallpaper_h, preview_url, preset_url, shell_version, colors, widgets_sha256, video_url, video_sha256, overlay_url, lock_preview_urls, plugins) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)",
      ).bind(
        id,
        user.id,
        fields.name,
        fields.name.toLowerCase(),
        fields.description,
        JSON.stringify(fields.tags),
        now,
        JSON.stringify(parsed.palette),
        JSON.stringify(accentOf(parsed.palette)),
        wallpaperSha256,
        urls.wallpaperUrl,
        wallpaperInfo.width,
        wallpaperInfo.height,
        urls.previewUrl,
        urls.presetUrl,
        parsed.shellVersion,
        JSON.stringify(paletteColors(parsed.palette)),
        widgetsSha256,
        video ? storage.assetUrl(id, video.file) : null,
        video ? video.sha256 : null,
        overlay ? storage.assetUrl(id, OVERLAY_FILE) : null,
        lockPreviews.length > 0 ? JSON.stringify(lockPreviews.map((image) => storage.assetUrl(id, image.file))) : null,
        plugins.length > 0 ? JSON.stringify(plugins) : null,
      ),
      ctx.env.DB.prepare("INSERT INTO uploads(user_id, created, video_bytes, clip_bytes) VALUES (?, ?, ?, ?)").bind(
        user.id,
        now,
        videoBlob ? videoBlob.size : 0,
        clipBytes,
      ),
      bumpListVersionStatement(ctx.env),
    ]);
  } catch (error) {
    await storage.remove(id).catch(() => {});
    throw error;
  }

  notifyTelegram(ctx, id, fields.name, user.login);

  const row = await ctx.env.DB.prepare("SELECT p.*, u.login, u.avatar FROM presets p JOIN users u ON u.id = p.author_id WHERE p.id = ?")
    .bind(id)
    .first<PresetRow>();
  return json(await detailOf(ctx.env, row!, user), 201);
}

function notifyTelegram(ctx: Ctx, id: string, name: string, login: string): void {
  const { TELEGRAM_TOKEN, TELEGRAM_CHAT_ID } = ctx.env;
  if (!TELEGRAM_TOKEN || !TELEGRAM_CHAT_ID) return;
  const site = allowedOrigins(ctx.env)[0] ?? "";
  ctx.ec.waitUntil(
    fetch(`https://api.telegram.org/bot${TELEGRAM_TOKEN}/sendMessage`, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({
        chat_id: TELEGRAM_CHAT_ID,
        text: `New preset "${name}" by ${login}\n${site}/presets/view?id=${id}`,
        disable_web_page_preview: true,
      }),
    }).catch(() => {}),
  );
}
