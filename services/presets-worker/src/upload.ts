import { requireActive } from "./auth";
import { ApiError, GitHubError } from "./errors";
import type { Ctx } from "./http";
import { json } from "./http";
import { parseJpeg } from "./jpeg";
import { accentOf, findDuplicate, normalizePalette, paletteColors } from "./palette";
import type { ExistingPreset, Palette } from "./palette";
import { bumpListVersionStatement, detailOf } from "./presets";
import type { PresetRow } from "./presets";
import { isValidTag, MAX_TAGS } from "./tags";
import { checkAccountAge, checkUploadQuota, MAX_LIVE, MAX_PER_DAY } from "./quota";
import { sanitize, sanitizeWidgets } from "./safety";
import { storageFor } from "./storage";
import { randomId, sha256Hex } from "./util";
import { allowedOrigins } from "./http";

export const MAX_PREVIEW_BYTES = 600 * 1024;
export const MAX_WALLPAPER_BYTES = 10 * 1024 * 1024;
export const MAX_PRESET_BYTES = 256 * 1024;
export const MAX_IMAGES = 6;
export const MAX_IMAGE_BYTES = 2 * 1024 * 1024;
const MAX_IMAGE_EDGE = 2048;
const IMAGE_NAME = /^image-[0-5]$/;
const MAX_REQUEST_BYTES = MAX_WALLPAPER_BYTES + MAX_PREVIEW_BYTES + MAX_PRESET_BYTES + MAX_IMAGES * MAX_IMAGE_BYTES + 64 * 1024;

interface Blob {
  size: number;
  arrayBuffer(): Promise<ArrayBuffer>;
}

function asBlob(value: unknown): Blob | null {
  if (value && typeof value === "object" && "arrayBuffer" in value && "size" in value) return value as Blob;
  return null;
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
  canvas: { width: number; height: number };
  images: string[];
}

function withImageRefs(widgets: Record<string, unknown>[]): Record<string, unknown>[] {
  return widgets.flatMap((widget) => {
    if (widget.type !== "image") {
      const { wImage: _, ...rest } = widget;
      return [rest];
    }
    return typeof widget.wImage === "string" && IMAGE_NAME.test(widget.wImage) ? [widget] : [];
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
  return {
    shellVersion,
    palette,
    settings: sanitize(data.settings),
    widgets,
    canvas: canvasSize(data),
    images: [...new Set(widgets.filter((w) => w.type === "image").map((w) => String(w.wImage)))],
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

export async function uploadPreset(ctx: Ctx): Promise<Response> {
  const user = await requireActive(ctx);
  const now = Date.now();
  const age = checkAccountAge(user.github_created, now);
  if (age) throw new ApiError(403, age, "Your GitHub account must be at least 30 days old to share presets.");

  const live = await ctx.env.DB.prepare("SELECT COUNT(*) AS n FROM presets WHERE author_id = ?")
    .bind(user.id)
    .first<{ n: number }>();
  const today = await ctx.env.DB.prepare("SELECT COUNT(*) AS n FROM uploads WHERE user_id = ? AND created > ?")
    .bind(user.id, now - 24 * 60 * 60 * 1000)
    .first<{ n: number }>();
  const quota = checkUploadQuota(live?.n ?? 0, today?.n ?? 0);
  if (quota) {
    throw new ApiError(
      quota === "quota_live" ? 403 : 429,
      quota,
      quota === "quota_live" ? `You reached the limit of ${MAX_LIVE} shared presets.` : `You reached the limit of ${MAX_PER_DAY} uploads per day.`,
    );
  }

  const declared = Number(ctx.req.headers.get("Content-Length") ?? "0");
  if (declared > MAX_REQUEST_BYTES) throw new ApiError(413, "too_large", "Upload is too large.");

  let form: FormData;
  try {
    form = await ctx.req.formData();
  } catch {
    throw invalid("Expected a multipart form.");
  }
  const fields = validateFields(form);
  const presetText = form.get("preset");
  if (typeof presetText !== "string") throw invalid("Missing preset.");
  const parsed = parsePresetText(presetText);

  const previewBlob = asBlob(form.get("preview"));
  const wallpaperBlob = asBlob(form.get("wallpaper"));
  if (!previewBlob || !wallpaperBlob) throw new ApiError(422, "invalid_image", "preview and wallpaper are required.");
  if (previewBlob.size > MAX_PREVIEW_BYTES) throw new ApiError(413, "too_large", "Preview is too large.");
  if (wallpaperBlob.size > MAX_WALLPAPER_BYTES) throw new ApiError(413, "too_large", "Wallpaper is too large.");
  const preview = new Uint8Array(await previewBlob.arrayBuffer());
  const wallpaper = new Uint8Array(await wallpaperBlob.arrayBuffer());
  checkImage(preview, { maxBytes: MAX_PREVIEW_BYTES, maxWidth: 1920, maxHeight: 1200 }, "Preview");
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
  const imageNames = new Set(images.map((image) => image.name));
  const widgets = parsed.widgets.filter((w) => w.type !== "image" || imageNames.has(String(w.wImage)));

  const shaField = form.get("wallpaperSha256");
  const wallpaperSha256 = typeof shaField === "string" ? shaField.trim().toLowerCase() : "";
  if (!/^[0-9a-f]{64}$/.test(wallpaperSha256)) throw invalid("wallpaperSha256 must be a hex SHA-256.");

  const candidates = await ctx.env.DB.prepare(
    "SELECT author_id, wallpaper_sha256, palette_json FROM presets WHERE author_id = ? OR wallpaper_sha256 = ?",
  )
    .bind(user.id, wallpaperSha256)
    .all<{ author_id: number; wallpaper_sha256: string; palette_json: string }>();
  const existing: ExistingPreset[] = candidates.results.map((r) => ({
    authorId: r.author_id,
    wallpaperSha256: r.wallpaper_sha256,
    palette: JSON.parse(r.palette_json),
  }));
  const duplicate = findDuplicate({ authorId: user.id, wallpaperSha256, palette: parsed.palette }, existing);
  if (duplicate) {
    throw new ApiError(
      409,
      duplicate,
      duplicate === "duplicate_own" ? "You already shared a very similar preset." : "This preset is a copy of an existing one.",
    );
  }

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
    canvas: parsed.canvas,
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
    wallpaper: {
      file: "wallpaper.jpg",
      url: urls.wallpaperUrl,
      sha256: wallpaperSha256,
      width: wallpaperInfo.width,
      height: wallpaperInfo.height,
    },
  };

  try {
    await storage.publish({
      id,
      name: fields.name,
      presetJson: JSON.stringify(stored, null, 2),
      preview,
      wallpaper,
      wallpaperSha256,
      images: images.map((image) => ({ file: image.file, data: image.data })),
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
        "INSERT INTO presets(id, author_id, name, name_lower, description, tags, created, palette_json, accent_json, wallpaper_sha256, wallpaper_url, wallpaper_w, wallpaper_h, preview_url, preset_url, shell_version, colors) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)",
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
      ),
      ctx.env.DB.prepare("INSERT INTO uploads(user_id, created) VALUES (?, ?)").bind(user.id, now),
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
