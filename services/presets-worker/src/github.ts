import { ApiError, GitHubError } from "./errors";
import type { PresetUrls, PublishInput, Storage } from "./storage";
import { contentTypeFor } from "./storage";

export interface GitHubConfig {
  token: string;
  repo: string;
  branch: string;
  apiBase?: string;
  uploadBase?: string;
  maxCommitAttempts?: number;
}

interface FileChange {
  path: string;
  content: Uint8Array | null;
}

export class GitHubStorage implements Storage {
  private api: string;
  private uploads: string;
  private attempts: number;

  constructor(private config: GitHubConfig) {
    this.api = config.apiBase ?? "https://api.github.com";
    this.uploads = config.uploadBase ?? "https://uploads.github.com";
    this.attempts = config.maxCommitAttempts ?? 5;
  }

  urls(id: string): PresetUrls {
    const { repo, branch } = this.config;
    return {
      presetUrl: `https://raw.githubusercontent.com/${repo}/${branch}/presets/${id}/preset.json`,
      previewUrl: `https://raw.githubusercontent.com/${repo}/${branch}/presets/${id}/preview.jpg`,
      wallpaperUrl: `https://github.com/${repo}/releases/download/p-${id}/wallpaper.jpg`,
    };
  }

  assetUrl(id: string, file: string): string {
    return `https://github.com/${this.config.repo}/releases/download/p-${id}/${file}`;
  }

  private headers(extra: Record<string, string> = {}): Record<string, string> {
    return {
      Authorization: `Bearer ${this.config.token}`,
      Accept: "application/vnd.github+json",
      "X-GitHub-Api-Version": "2022-11-28",
      "User-Agent": "serpantinum-presets-worker",
      ...extra,
    };
  }

  private async call(method: string, url: string, body?: unknown, okStatuses: number[] = []): Promise<any> {
    const response = await fetch(url, {
      method,
      headers: this.headers(body === undefined ? {} : { "Content-Type": "application/json" }),
      body: body === undefined ? undefined : JSON.stringify(body),
    });
    if (response.status === 204) return null;
    const text = await response.text();
    if (!response.ok && !okStatuses.includes(response.status)) {
      throw new GitHubError(response.status, `${method} ${url} failed: ${response.status} ${text.slice(0, 300)}`);
    }
    if (!text) return { status: response.status };
    try {
      const parsed = JSON.parse(text);
      return okStatuses.includes(response.status) ? { status: response.status, ...parsed } : parsed;
    } catch {
      return { status: response.status };
    }
  }

  private repoUrl(path: string): string {
    return `${this.api}/repos/${this.config.repo}${path}`;
  }

  async publish(input: PublishInput): Promise<void> {
    const tag = `p-${input.id}`;
    const safeName = input.name.replace(/@/g, "").slice(0, 80);
    let releaseId: number | null = null;
    try {
      const release = await this.call("POST", this.repoUrl("/releases"), {
        tag_name: tag,
        target_commitish: this.config.branch,
        name: tag,
        body: `Community preset ${input.id}: ${safeName}`,
        draft: false,
        prerelease: false,
        make_latest: "false",
      });
      releaseId = release.id;
      const asset = await this.uploadAsset(release, "wallpaper.jpg", input.wallpaper);
      if (typeof asset.digest === "string" && asset.digest.toLowerCase() !== `sha256:${input.wallpaperSha256}`) {
        throw new ApiError(422, "invalid_image", "Wallpaper hash does not match wallpaperSha256.");
      }
      if (input.video) {
        const video = await this.uploadAsset(release, input.video.file, input.video.data);
        if (typeof video.digest === "string" && video.digest.toLowerCase() !== `sha256:${input.video.sha256}`) {
          throw new ApiError(422, "invalid_video", "Video hash does not match videoSha256.");
        }
      }
      for (const image of input.images) await this.uploadAsset(release, image.file, image.data);
      await this.commit(
        [
          { path: `presets/${input.id}/preset.json`, content: new TextEncoder().encode(input.presetJson) },
          { path: `presets/${input.id}/preview.jpg`, content: input.preview },
        ],
        `add preset ${input.id}`,
      );
    } catch (error) {
      if (releaseId !== null) await this.deleteRelease(releaseId, tag).catch(() => {});
      throw error;
    }
  }

  private async uploadAsset(release: { id: number; upload_url?: string }, name: string, data: Uint8Array | Blob): Promise<any> {
    const url = `${this.uploads}/repos/${this.config.repo}/releases/${release.id}/assets?name=${encodeURIComponent(name)}`;
    const response = await fetch(url, {
      method: "POST",
      headers: this.headers({ "Content-Type": contentTypeFor(name) }),
      body: data,
    });
    const text = await response.text();
    if (!response.ok) throw new GitHubError(response.status, `asset upload failed: ${response.status} ${text.slice(0, 300)}`);
    return JSON.parse(text);
  }

  private async deleteRelease(releaseId: number, tag: string): Promise<void> {
    await this.call("DELETE", this.repoUrl(`/releases/${releaseId}`), undefined, [404]);
    await this.call("DELETE", this.repoUrl(`/git/refs/tags/${tag}`), undefined, [404, 422]);
  }

  async remove(id: string): Promise<void> {
    await this.removeMany([id]);
  }

  async removeMany(ids: string[]): Promise<void> {
    if (ids.length === 0) return;
    for (const id of ids) {
      const tag = `p-${id}`;
      const release = await this.call("GET", this.repoUrl(`/releases/tags/${tag}`), undefined, [404]);
      if (release.status !== 404 && typeof release.id === "number") {
        await this.deleteRelease(release.id, tag);
      } else {
        await this.call("DELETE", this.repoUrl(`/git/refs/tags/${tag}`), undefined, [404, 422]);
      }
    }
    const changes = ids.flatMap((id) => [
      { path: `presets/${id}/preset.json`, content: null },
      { path: `presets/${id}/preview.jpg`, content: null },
    ]);
    const message = ids.length === 1 ? `remove preset ${ids[0]}` : `remove ${ids.length} presets`;
    await this.commit(changes, message);
  }

  private async commit(changes: FileChange[], message: string): Promise<void> {
    const entries: { path: string; mode: string; type: string; sha: string | null }[] = [];
    for (const change of changes) {
      if (change.content === null) {
        entries.push({ path: change.path, mode: "100644", type: "blob", sha: null });
        continue;
      }
      const blob = await this.call("POST", this.repoUrl("/git/blobs"), {
        content: Buffer.from(change.content).toString("base64"),
        encoding: "base64",
      });
      entries.push({ path: change.path, mode: "100644", type: "blob", sha: blob.sha });
    }
    const refPath = `/git/refs/heads/${this.config.branch}`;
    let lastError: unknown;
    for (let attempt = 0; attempt < this.attempts; attempt++) {
      const ref = await this.call("GET", this.repoUrl(`/git/ref/heads/${this.config.branch}`));
      const headSha: string = ref.object.sha;
      const head = await this.call("GET", this.repoUrl(`/git/commits/${headSha}`));
      const tree = await this.call("POST", this.repoUrl("/git/trees"), { base_tree: head.tree.sha, tree: entries });
      const commit = await this.call("POST", this.repoUrl("/git/commits"), {
        message,
        tree: tree.sha,
        parents: [headSha],
      });
      try {
        await this.call("PATCH", this.repoUrl(refPath), { sha: commit.sha, force: false });
        return;
      } catch (error) {
        lastError = error;
        if (!(error instanceof GitHubError) || (error.status !== 422 && error.status !== 409)) throw error;
      }
    }
    throw lastError;
  }
}
