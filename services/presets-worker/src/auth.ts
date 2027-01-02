import type { Ctx } from "./http";
import { allowedOrigins, json, noContent } from "./http";
import { ApiError } from "./errors";
import { signState, verifyState } from "./state";
import { randomHex, sha256Hex } from "./util";
import { MAX_CLIP_BYTES_PER_DAY, MAX_LIVE, MAX_LIVE_VIDEO, MAX_PER_DAY, MAX_VIDEO_BYTES_PER_DAY, MAX_VIDEOS_PER_DAY, usageOf } from "./quota";

export interface User {
  id: number;
  login: string;
  avatar: string;
  github_created: number;
  banned: number;
  isAdmin: boolean;
}

export const SESSION_TTL_MS = 30 * 24 * 60 * 60 * 1000;

export function adminLogins(ctx: Ctx): string[] {
  return ctx.env.ADMIN_LOGINS.split(",")
    .map((l) => l.trim().toLowerCase())
    .filter(Boolean);
}

export function bearerToken(ctx: Ctx): string | null {
  const header = ctx.req.headers.get("Authorization") ?? "";
  const match = header.match(/^Bearer ([0-9a-f]{64})$/i);
  return match ? match[1].toLowerCase() : null;
}

export async function authenticate(ctx: Ctx): Promise<User | null> {
  const token = bearerToken(ctx);
  if (!token) return null;
  const hash = await sha256Hex(token);
  const row = await ctx.env.DB.prepare(
    "SELECT u.id, u.login, u.avatar, u.github_created, u.banned FROM sessions s JOIN users u ON u.id = s.user_id WHERE s.hash = ? AND s.expires > ?",
  )
    .bind(hash, Date.now())
    .first<Omit<User, "isAdmin">>();
  if (!row) return null;
  return { ...row, isAdmin: adminLogins(ctx).includes(row.login.toLowerCase()) };
}

export async function requireUser(ctx: Ctx): Promise<User> {
  const user = await authenticate(ctx);
  if (!user) throw new ApiError(401, "unauthorized", "Sign in required.");
  return user;
}

export async function requireActive(ctx: Ctx): Promise<User> {
  const user = await requireUser(ctx);
  if (user.banned) throw new ApiError(403, "banned", "This account is banned.");
  return user;
}

export async function requireAdmin(ctx: Ctx): Promise<User> {
  const user = await requireActive(ctx);
  if (!user.isAdmin) throw new ApiError(403, "forbidden", "Admin only.");
  return user;
}

function validReturn(ctx: Ctx, value: string | null): string {
  if (value) {
    try {
      const parsed = new URL(value);
      if (allowedOrigins(ctx.env).includes(parsed.origin)) return parsed.toString();
    } catch {}
  }
  throw new ApiError(403, "forbidden", "return must be on an allowed origin.");
}

async function createSession(ctx: Ctx, userId: number): Promise<string> {
  const token = randomHex(32);
  await ctx.env.DB.prepare("INSERT INTO sessions(hash, user_id, expires) VALUES (?, ?, ?)")
    .bind(await sha256Hex(token), userId, Date.now() + SESSION_TTL_MS)
    .run();
  return token;
}

function redirectWithSession(returnUrl: string, token: string): Response {
  const target = new URL(returnUrl);
  target.hash = `session=${token}`;
  return new Response(null, { status: 302, headers: { Location: target.toString() } });
}

export async function login(ctx: Ctx): Promise<Response> {
  const returnUrl = validReturn(ctx, ctx.url.searchParams.get("return"));
  if (!ctx.env.GITHUB_CLIENT_ID) throw new ApiError(502, "github_failed", "OAuth is not configured.");
  const state = await signState(ctx.env.SESSION_SECRET, returnUrl, Date.now());
  const authorize = new URL("https://github.com/login/oauth/authorize");
  authorize.searchParams.set("client_id", ctx.env.GITHUB_CLIENT_ID);
  authorize.searchParams.set("redirect_uri", `${ctx.url.origin}/v1/auth/callback`);
  authorize.searchParams.set("state", state);
  return new Response(null, { status: 302, headers: { Location: authorize.toString() } });
}

export async function callback(ctx: Ctx): Promise<Response> {
  const code = ctx.url.searchParams.get("code");
  const state = ctx.url.searchParams.get("state");
  if (!code || !state) throw new ApiError(403, "forbidden", "Missing code or state.");
  const payload = await verifyState(ctx.env.SESSION_SECRET, state, Date.now());
  if (!payload) throw new ApiError(403, "forbidden", "Invalid or expired state.");
  const returnUrl = validReturn(ctx, payload.return);

  const tokenResponse = await fetch("https://github.com/login/oauth/access_token", {
    method: "POST",
    headers: { Accept: "application/json", "Content-Type": "application/json", "User-Agent": "serpantinum-presets-worker" },
    body: JSON.stringify({
      client_id: ctx.env.GITHUB_CLIENT_ID,
      client_secret: ctx.env.GITHUB_CLIENT_SECRET,
      code,
      redirect_uri: `${ctx.url.origin}/v1/auth/callback`,
    }),
  });
  const tokenData = (await tokenResponse.json().catch(() => null)) as { access_token?: string } | null;
  if (!tokenResponse.ok || !tokenData?.access_token) throw new ApiError(502, "github_failed", "GitHub sign-in failed.");

  const userResponse = await fetch("https://api.github.com/user", {
    headers: {
      Authorization: `Bearer ${tokenData.access_token}`,
      Accept: "application/vnd.github+json",
      "User-Agent": "serpantinum-presets-worker",
    },
  });
  const profile = (await userResponse.json().catch(() => null)) as {
    id?: number;
    login?: string;
    avatar_url?: string;
    created_at?: string;
  } | null;
  if (!userResponse.ok || !profile?.id || !profile.login || !profile.created_at) {
    throw new ApiError(502, "github_failed", "Could not read the GitHub profile.");
  }

  await ctx.env.DB.prepare(
    "INSERT INTO users(id, login, avatar, github_created, banned, created) VALUES (?, ?, ?, ?, 0, ?) ON CONFLICT(id) DO UPDATE SET login = excluded.login, avatar = excluded.avatar, github_created = excluded.github_created",
  )
    .bind(profile.id, profile.login, profile.avatar_url ?? "", Date.parse(profile.created_at), Date.now())
    .run();
  return redirectWithSession(returnUrl, await createSession(ctx, profile.id));
}

export async function devLogin(ctx: Ctx): Promise<Response> {
  if (ctx.env.ENVIRONMENT !== "dev") throw new ApiError(404, "not_found", "Not found.");
  const login = ctx.url.searchParams.get("login") ?? "";
  if (!/^[A-Za-z0-9-]{1,39}$/.test(login)) throw new ApiError(403, "forbidden", "Invalid login.");
  const hash = await sha256Hex(`dev:${login.toLowerCase()}`);
  const id = 1_000_000_000 + (parseInt(hash.slice(0, 7), 16) % 900_000_000);
  const now = Date.now();
  await ctx.env.DB.prepare(
    "INSERT INTO users(id, login, avatar, github_created, banned, created) VALUES (?, ?, ?, ?, 0, ?) ON CONFLICT(id) DO UPDATE SET login = excluded.login",
  )
    .bind(id, login, `https://avatars.githubusercontent.com/u/${id}`, now - 365 * 24 * 60 * 60 * 1000, now)
    .run();
  const token = await createSession(ctx, id);
  const returnParam = ctx.url.searchParams.get("return");
  if (returnParam) return redirectWithSession(validReturn(ctx, returnParam), token);
  return json({ session: token, login });
}

export async function logout(ctx: Ctx): Promise<Response> {
  await requireUser(ctx);
  const token = (ctx.req.headers.get("Authorization") ?? "").slice(7).toLowerCase();
  await ctx.env.DB.prepare("DELETE FROM sessions WHERE hash = ?")
    .bind(await sha256Hex(token))
    .run();
  return noContent();
}

export async function me(ctx: Ctx): Promise<Response> {
  const user = await requireUser(ctx);
  const [usage, liked, bookmarks] = await Promise.all([
    usageOf(ctx.env.DB, user.id, Date.now()),
    ctx.env.DB.prepare("SELECT preset_id FROM likes WHERE user_id = ?").bind(user.id).all<{ preset_id: string }>(),
    ctx.env.DB.prepare("SELECT plugin_id FROM plugin_bookmarks WHERE user_id = ?").bind(user.id).all<{ plugin_id: string }>(),
  ]);
  return json({
    login: user.login,
    avatar: user.avatar,
    isAdmin: user.isAdmin,
    banned: !!user.banned,
    liked: liked.results.map((row) => row.preset_id),
    bookmarks: bookmarks.results.map((row) => row.plugin_id),
    quota: {
      live: usage.live,
      maxLive: MAX_LIVE,
      liveVideo: usage.liveVideo,
      maxLiveVideo: MAX_LIVE_VIDEO,
      today: usage.today,
      maxPerDay: MAX_PER_DAY,
      videosToday: usage.videosToday,
      maxVideosPerDay: MAX_VIDEOS_PER_DAY,
      videoToday: usage.videoBytesToday,
      maxVideoPerDay: MAX_VIDEO_BYTES_PER_DAY,
      clipToday: usage.clipBytesToday,
      maxClipPerDay: MAX_CLIP_BYTES_PER_DAY,
    },
  });
}
