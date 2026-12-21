import { afterEach, describe, expect, it, vi } from "vitest";
import { GitHubError } from "../src/errors";
import { GitHubStorage } from "../src/github";
import { sha256Hex } from "../src/util";

interface Call {
  method: string;
  url: string;
  body: any;
}

function mockGitHub(handler: (call: Call) => Response | undefined) {
  const calls: Call[] = [];
  vi.stubGlobal(
    "fetch",
    vi.fn(async (url: string, init: RequestInit) => {
      let body: any = init.body;
      if (typeof body === "string") body = JSON.parse(body);
      const call = { method: init.method ?? "GET", url, body };
      calls.push(call);
      const response = handler(call);
      if (response) return response;
      throw new Error(`unexpected call ${call.method} ${call.url}`);
    }),
  );
  return calls;
}

const jsonResponse = (data: unknown, status = 200) => new Response(JSON.stringify(data), { status });

const storage = () => new GitHubStorage({ token: "t", repo: "owner/repo", branch: "main" });

async function input(overrides: Record<string, unknown> = {}) {
  const wallpaper = new Uint8Array([1, 2, 3, 4]);
  return {
    id: "abc123def4",
    name: "Cool @everyone preset",
    presetJson: "{}",
    preview: new Uint8Array([9, 9]),
    wallpaper,
    wallpaperSha256: await sha256Hex(wallpaper),
    images: [],
    ...overrides,
  };
}

function happyPath(call: Call, digest: string | null, state: { refCalls: number; failPatches: number }): Response | undefined {
  const { method, url } = call;
  if (method === "POST" && url.endsWith("/releases")) return jsonResponse({ id: 77, upload_url: "x" }, 201);
  if (method === "POST" && url.includes("uploads.github.com")) return jsonResponse({ id: 5, digest }, 201);
  if (method === "POST" && url.endsWith("/git/blobs")) return jsonResponse({ sha: `blob${call.body.content.length}` }, 201);
  if (method === "GET" && url.endsWith("/git/ref/heads/main")) return jsonResponse({ object: { sha: `head${++state.refCalls}` } });
  if (method === "GET" && url.includes("/git/commits/")) return jsonResponse({ tree: { sha: "tree0" } });
  if (method === "POST" && url.endsWith("/git/trees")) return jsonResponse({ sha: "tree1" }, 201);
  if (method === "POST" && url.endsWith("/git/commits")) return jsonResponse({ sha: "commit1" }, 201);
  if (method === "PATCH" && url.endsWith("/git/refs/heads/main")) {
    if (state.failPatches > 0) {
      state.failPatches--;
      return jsonResponse({ message: "Update is not a fast forward" }, 422);
    }
    return jsonResponse({ ref: "refs/heads/main" });
  }
  if (method === "DELETE") return new Response(null, { status: 204 });
  return undefined;
}

afterEach(() => vi.unstubAllGlobals());

describe("GitHubStorage", () => {
  it("builds the expected urls", () => {
    expect(storage().urls("abc")).toEqual({
      presetUrl: "https://raw.githubusercontent.com/owner/repo/main/presets/abc/preset.json",
      previewUrl: "https://raw.githubusercontent.com/owner/repo/main/presets/abc/preview.jpg",
      wallpaperUrl: "https://github.com/owner/repo/releases/download/p-abc/wallpaper.jpg",
    });
  });

  it("publishes a release, asset and one commit", async () => {
    const data = await input();
    const state = { refCalls: 0, failPatches: 0 };
    const calls = mockGitHub((c) => happyPath(c, `sha256:${data.wallpaperSha256}`, state));
    await storage().publish(data);
    const release = calls.find((c) => c.url.endsWith("/releases"))!;
    expect(release.body.tag_name).toBe("p-abc123def4");
    expect(release.body.body).not.toContain("@");
    expect(release.body.target_commitish).toBe("main");
    const upload = calls.find((c) => c.url.includes("uploads.github.com"))!;
    expect(upload.url).toBe("https://uploads.github.com/repos/owner/repo/releases/77/assets?name=wallpaper.jpg");
    const tree = calls.find((c) => c.url.endsWith("/git/trees"))!;
    expect(tree.body.base_tree).toBe("tree0");
    expect(tree.body.tree.map((t: any) => t.path)).toEqual(["presets/abc123def4/preset.json", "presets/abc123def4/preview.jpg"]);
    expect(calls.filter((c) => c.method === "DELETE")).toHaveLength(0);
    expect(calls.filter((c) => c.method === "PATCH")).toHaveLength(1);
  });

  it("uploads widget images next to the wallpaper", async () => {
    const data = await input({ images: [{ file: "image-0.jpg", data: new Uint8Array([1]) }] });
    const state = { refCalls: 0, failPatches: 0 };
    const calls = mockGitHub((c) => happyPath(c, `sha256:${data.wallpaperSha256}`, state));
    await storage().publish(data);
    const uploads = calls.filter((c) => c.url.includes("uploads.github.com")).map((c) => c.url.split("name=")[1]);
    expect(uploads).toEqual(["wallpaper.jpg", "image-0.jpg"]);
  });

  it("uploads a video as an extra release asset and keeps wallpaper.jpg", async () => {
    const bytes = new Uint8Array([0, 0, 0, 24, 0x66, 0x74, 0x79, 0x70]);
    const video = { file: "video.mp4", data: new Blob([bytes]), sha256: await sha256Hex(bytes) };
    const data = await input({ video });
    const state = { refCalls: 0, failPatches: 0 };
    const calls = mockGitHub((c) => {
      if (c.url.includes("name=video.mp4")) return jsonResponse({ id: 6, digest: `sha256:${video.sha256}` }, 201);
      return happyPath(c, `sha256:${data.wallpaperSha256}`, state);
    });
    await storage().publish(data);
    const uploads = calls.filter((c) => c.url.includes("uploads.github.com")).map((c) => c.url.split("name=")[1]);
    expect(uploads).toEqual(["wallpaper.jpg", "video.mp4"]);
    expect(storage().urls("abc").wallpaperUrl).toBe("https://github.com/owner/repo/releases/download/p-abc/wallpaper.jpg");
  });

  it("rolls back when the video digest does not match", async () => {
    const bytes = new Uint8Array([1, 2]);
    const data = await input({ video: { file: "video.webm", data: new Blob([bytes]), sha256: await sha256Hex(bytes) } });
    const state = { refCalls: 0, failPatches: 0 };
    const calls = mockGitHub((c) => {
      if (c.url.includes("name=video.webm")) return jsonResponse({ id: 6, digest: `sha256:${"0".repeat(64)}` }, 201);
      return happyPath(c, `sha256:${data.wallpaperSha256}`, state);
    });
    await expect(storage().publish(data)).rejects.toMatchObject({ code: "invalid_video" });
    expect(calls.some((c) => c.url.endsWith("/git/commits"))).toBe(false);
    expect(calls.filter((c) => c.method === "DELETE")).toHaveLength(2);
  });

  it("retries the ref update on non-fast-forward", async () => {
    const data = await input();
    const state = { refCalls: 0, failPatches: 2 };
    const calls = mockGitHub((c) => happyPath(c, `sha256:${data.wallpaperSha256}`, state));
    await storage().publish(data);
    expect(calls.filter((c) => c.method === "PATCH")).toHaveLength(3);
    const parents = calls.filter((c) => c.url.endsWith("/git/commits") && c.method === "POST").map((c) => c.body.parents[0]);
    expect(parents).toEqual(["head1", "head2", "head3"]);
    expect(calls.filter((c) => c.url.endsWith("/git/blobs"))).toHaveLength(2);
  });

  it("rolls back the release when the digest does not match", async () => {
    const data = await input();
    const state = { refCalls: 0, failPatches: 0 };
    const calls = mockGitHub((c) => happyPath(c, `sha256:${"0".repeat(64)}`, state));
    await expect(storage().publish(data)).rejects.toMatchObject({ code: "invalid_image" });
    expect(calls.some((c) => c.url.endsWith("/git/commits"))).toBe(false);
    expect(calls.filter((c) => c.method === "DELETE").map((c) => c.url)).toEqual([
      "https://api.github.com/repos/owner/repo/releases/77",
      "https://api.github.com/repos/owner/repo/git/refs/tags/p-abc123def4",
    ]);
  });

  it("rolls back the release when the commit keeps failing", async () => {
    const data = await input();
    const state = { refCalls: 0, failPatches: 99 };
    const calls = mockGitHub((c) => happyPath(c, `sha256:${data.wallpaperSha256}`, state));
    await expect(new GitHubStorage({ token: "t", repo: "owner/repo", branch: "main", maxCommitAttempts: 2 }).publish(data)).rejects.toBeInstanceOf(GitHubError);
    expect(calls.filter((c) => c.method === "PATCH")).toHaveLength(2);
    expect(calls.filter((c) => c.method === "DELETE")).toHaveLength(2);
  });

  it("rolls back when the asset upload fails", async () => {
    const data = await input();
    const calls = mockGitHub((c) => {
      if (c.url.includes("uploads.github.com")) return jsonResponse({ message: "boom" }, 500);
      return happyPath(c, null, { refCalls: 0, failPatches: 0 });
    });
    await expect(storage().publish(data)).rejects.toBeInstanceOf(GitHubError);
    expect(calls.filter((c) => c.method === "DELETE")).toHaveLength(2);
  });

  it("removes the release, tag and files", async () => {
    const calls = mockGitHub((c) => {
      if (c.method === "GET" && c.url.endsWith("/releases/tags/p-abc123def4")) return jsonResponse({ id: 77 });
      return happyPath(c, null, { refCalls: 0, failPatches: 0 });
    });
    await storage().remove("abc123def4");
    const tree = calls.find((c) => c.url.endsWith("/git/trees"))!;
    expect(tree.body.tree.every((t: any) => t.sha === null)).toBe(true);
    expect(calls.some((c) => c.method === "DELETE" && c.url.endsWith("/releases/77"))).toBe(true);
  });

  it("tolerates a missing release when removing", async () => {
    const calls = mockGitHub((c) => {
      if (c.method === "GET" && c.url.includes("/releases/tags/")) return jsonResponse({ message: "Not Found" }, 404);
      if (c.method === "DELETE") return jsonResponse({ message: "Not Found" }, 404);
      return happyPath(c, null, { refCalls: 0, failPatches: 0 });
    });
    await storage().remove("abc123def4");
    expect(calls.some((c) => c.url.endsWith("/git/commits") && c.method === "POST")).toBe(true);
  });

  it("removes multiple presets in a single commit", async () => {
    const calls = mockGitHub((c) => {
      if (c.method === "GET" && c.url.endsWith("/releases/tags/p-first12345")) return jsonResponse({ id: 11 });
      if (c.method === "GET" && c.url.endsWith("/releases/tags/p-second6789")) return jsonResponse({ id: 22 });
      return happyPath(c, null, { refCalls: 0, failPatches: 0 });
    });
    await storage().removeMany(["first12345", "second6789"]);
    const commits = calls.filter((c) => c.method === "POST" && c.url.endsWith("/git/commits"));
    expect(commits).toHaveLength(1);
    const tree = calls.find((c) => c.url.endsWith("/git/trees"))!;
    expect(tree.body.tree.map((t: any) => t.path)).toEqual([
      "presets/first12345/preset.json",
      "presets/first12345/preview.jpg",
      "presets/second6789/preset.json",
      "presets/second6789/preview.jpg",
    ]);
    expect(tree.body.tree.every((t: any) => t.sha === null)).toBe(true);
    expect(calls.some((c) => c.method === "DELETE" && c.url.endsWith("/releases/11"))).toBe(true);
    expect(calls.some((c) => c.method === "DELETE" && c.url.endsWith("/releases/22"))).toBe(true);
  });
});
