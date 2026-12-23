import { ApiError } from "./errors";
import type { Env } from "./env";
import { sha256Hex } from "./util";
import { GitHubStorage } from "./github";
import { VIDEO_TYPES } from "./video";

export interface PresetUrls {
  presetUrl: string;
  previewUrl: string;
  wallpaperUrl: string;
}

export interface PublishInput {
  id: string;
  name: string;
  presetJson: string;
  preview: Uint8Array;
  wallpaper: Uint8Array;
  wallpaperSha256: string;
  images: { file: string; data: Uint8Array }[];
  video?: { file: string; data: Blob; sha256: string };
}

export const IMAGE_FILES = Array.from({ length: 10 }, (_, n) => n).flatMap((n) => [`image-${n}.jpg`, `image-${n}.png`]);
export const CLIP_FILES = Array.from({ length: 10 }, (_, n) => n).flatMap((n) => Object.keys(VIDEO_TYPES).map((ext) => `clip-${n}.${ext}`));
export const VIDEO_FILES = Object.keys(VIDEO_TYPES).map((ext) => `video.${ext}`);
export const OVERLAY_FILE = "overlay.png";
export const LOCK_PREVIEW_FILES = ["lock-0.jpg", "lock-1.jpg"];
export const FONT_FILES = ["font.ttf", "font.otf", "font.ttc"];
const KV_CHUNK = 20 * 1024 * 1024;

export interface Storage {
  urls(id: string): PresetUrls;
  assetUrl(id: string, file: string): string;
  publish(input: PublishInput): Promise<void>;
  remove(id: string): Promise<void>;
  removeMany(ids: string[]): Promise<void>;
}

export class LocalStorage implements Storage {
  constructor(
    private kv: KVNamespace,
    private origin: string,
  ) {}

  urls(id: string): PresetUrls {
    return {
      presetUrl: `${this.origin}/dev-files/presets/${id}/preset.json`,
      previewUrl: `${this.origin}/dev-files/presets/${id}/preview.jpg`,
      wallpaperUrl: `${this.origin}/dev-files/releases/p-${id}/wallpaper.jpg`,
    };
  }

  assetUrl(id: string, file: string): string {
    return `${this.origin}/dev-files/releases/p-${id}/${file}`;
  }

  async publish(input: PublishInput): Promise<void> {
    const digest = await sha256Hex(input.wallpaper);
    if (digest !== input.wallpaperSha256) {
      throw new ApiError(422, "invalid_image", "Wallpaper hash does not match wallpaperSha256.");
    }
    const video = input.video ? new Uint8Array(await input.video.data.arrayBuffer()) : null;
    if (input.video && video && (await sha256Hex(video)) !== input.video.sha256) {
      throw new ApiError(422, "invalid_video", "Video hash does not match videoSha256.");
    }
    await this.kv.put(`releases/p-${input.id}/wallpaper.jpg`, input.wallpaper);
    try {
      if (input.video && video) await this.putLarge(`releases/p-${input.id}/${input.video.file}`, video);
      for (const image of input.images) await this.kv.put(`releases/p-${input.id}/${image.file}`, image.data);
      await this.kv.put(`presets/${input.id}/preset.json`, input.presetJson);
      await this.kv.put(`presets/${input.id}/preview.jpg`, input.preview);
    } catch (error) {
      await this.remove(input.id);
      throw error;
    }
  }

  async remove(id: string): Promise<void> {
    await this.kv.delete(`releases/p-${id}/wallpaper.jpg`);
    for (const file of VIDEO_FILES) await this.deleteLarge(`releases/p-${id}/${file}`);
    for (const file of [...IMAGE_FILES, ...CLIP_FILES, OVERLAY_FILE, ...LOCK_PREVIEW_FILES, ...FONT_FILES]) await this.kv.delete(`releases/p-${id}/${file}`);
    await this.kv.delete(`presets/${id}/preset.json`);
    await this.kv.delete(`presets/${id}/preview.jpg`);
  }

  async removeMany(ids: string[]): Promise<void> {
    for (const id of ids) await this.remove(id);
  }

  private async putLarge(key: string, data: Uint8Array): Promise<void> {
    if (data.length <= KV_CHUNK) {
      await this.kv.put(key, data);
      return;
    }
    const chunks = Math.ceil(data.length / KV_CHUNK);
    for (let i = 0; i < chunks; i++) await this.kv.put(`${key}#${i}`, data.subarray(i * KV_CHUNK, (i + 1) * KV_CHUNK));
    await this.kv.put(key, new Uint8Array(), { metadata: { chunks } });
  }

  private async deleteLarge(key: string): Promise<void> {
    const { metadata } = await this.kv.getWithMetadata<{ chunks?: number }>(key, "arrayBuffer");
    for (let i = 0; i < (metadata?.chunks ?? 0); i++) await this.kv.delete(`${key}#${i}`);
    await this.kv.delete(key);
  }
}

export async function readDevFile(kv: KVNamespace, key: string): Promise<ArrayBuffer | null> {
  const { value, metadata } = await kv.getWithMetadata<{ chunks?: number }>(key, "arrayBuffer");
  if (!value || !metadata?.chunks) return value;
  const parts: Uint8Array[] = [];
  for (let i = 0; i < metadata.chunks; i++) {
    const part = await kv.get(`${key}#${i}`, "arrayBuffer");
    if (!part) return null;
    parts.push(new Uint8Array(part));
  }
  const out = new Uint8Array(parts.reduce((n, part) => n + part.length, 0));
  let offset = 0;
  for (const part of parts) {
    out.set(part, offset);
    offset += part.length;
  }
  return out.buffer;
}

export function storageFor(env: Env, requestUrl: URL): Storage {
  if (env.ENVIRONMENT === "dev") {
    if (!env.DEV_FILES) throw new Error("DEV_FILES binding is missing");
    return new LocalStorage(env.DEV_FILES, requestUrl.origin);
  }
  return new GitHubStorage({
    token: env.GITHUB_TOKEN ?? "",
    repo: env.GITHUB_REPO,
    branch: env.GITHUB_BRANCH ?? "main",
  });
}

export function contentTypeFor(path: string): string {
  if (path.endsWith(".json")) return "application/json; charset=utf-8";
  if (path.endsWith(".jpg") || path.endsWith(".jpeg")) return "image/jpeg";
  if (path.endsWith(".png")) return "image/png";
  if (path.endsWith(".ttf")) return "font/ttf";
  if (path.endsWith(".otf")) return "font/otf";
  if (path.endsWith(".ttc")) return "font/collection";
  const ext = path.split(".").pop() ?? "";
  if (VIDEO_TYPES[ext]) return VIDEO_TYPES[ext];
  return "application/octet-stream";
}
