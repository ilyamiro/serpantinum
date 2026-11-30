import { ApiError } from "./errors";
import type { Env } from "./env";
import { sha256Hex } from "./util";
import { GitHubStorage } from "./github";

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
}

export const IMAGE_FILES = [0, 1, 2, 3, 4, 5].flatMap((n) => [`image-${n}.jpg`, `image-${n}.png`]);

export interface Storage {
  urls(id: string): PresetUrls;
  assetUrl(id: string, file: string): string;
  publish(input: PublishInput): Promise<void>;
  remove(id: string): Promise<void>;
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
    await this.kv.put(`releases/p-${input.id}/wallpaper.jpg`, input.wallpaper);
    try {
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
    for (const file of IMAGE_FILES) await this.kv.delete(`releases/p-${id}/${file}`);
    await this.kv.delete(`presets/${id}/preset.json`);
    await this.kv.delete(`presets/${id}/preview.jpg`);
  }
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
  return "application/octet-stream";
}
