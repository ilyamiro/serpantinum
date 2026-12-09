import type { ErrorCode } from "./errors";

export const MAX_LIVE = 100;
export const MAX_LIVE_VIDEO = 25;
export const MAX_PER_DAY = 10;
export const MAX_VIDEOS_PER_DAY = 2;
export const MAX_VIDEO_BYTES_PER_DAY = 100 * 1024 * 1024;
export const MAX_CLIP_BYTES_PER_DAY = 100 * 1024 * 1024;
export const MIN_ACCOUNT_AGE_MS = 30 * 24 * 60 * 60 * 1000;

export interface Usage {
  live: number;
  liveVideo: number;
  today: number;
  videosToday: number;
  videoBytesToday: number;
  clipBytesToday: number;
}

export function checkAccountAge(githubCreated: number, now: number): ErrorCode | null {
  return now - githubCreated < MIN_ACCOUNT_AGE_MS ? "account_too_new" : null;
}

export function checkImageQuota(usage: Usage): ErrorCode | null {
  if (usage.live >= MAX_LIVE) return "quota_live";
  if (usage.today >= MAX_PER_DAY) return "quota_daily";
  return null;
}

export function checkVideoQuota(usage: Usage, size: number): ErrorCode | null {
  if (usage.liveVideo >= MAX_LIVE_VIDEO) return "quota_live";
  if (usage.videosToday >= MAX_VIDEOS_PER_DAY) return "quota_video";
  return usage.videoBytesToday + size > MAX_VIDEO_BYTES_PER_DAY ? "quota_video" : null;
}

export function checkClipQuota(usage: Usage, size: number): ErrorCode | null {
  return size > 0 && usage.clipBytesToday + size > MAX_CLIP_BYTES_PER_DAY ? "quota_clip" : null;
}

export function checkUploadQuota(usage: Usage): ErrorCode | null {
  const image = checkImageQuota(usage);
  return image && checkVideoQuota(usage, 1) ? image : null;
}

export async function usageOf(db: D1Database, userId: number, now: number): Promise<Usage> {
  const live = await db
    .prepare("SELECT COALESCE(SUM(video_url IS NULL), 0) AS images, COALESCE(SUM(video_url IS NOT NULL), 0) AS videos FROM presets WHERE author_id = ?")
    .bind(userId)
    .first<{ images: number; videos: number }>();
  const today = await db
    .prepare("SELECT COALESCE(SUM(video_bytes = 0), 0) AS n, COALESCE(SUM(video_bytes > 0), 0) AS videos, COALESCE(SUM(video_bytes), 0) AS bytes, COALESCE(SUM(clip_bytes), 0) AS clips FROM uploads WHERE user_id = ? AND created > ?")
    .bind(userId, now - 24 * 60 * 60 * 1000)
    .first<{ n: number; videos: number; bytes: number; clips: number }>();
  return {
    live: live?.images ?? 0,
    liveVideo: live?.videos ?? 0,
    today: today?.n ?? 0,
    videosToday: today?.videos ?? 0,
    videoBytesToday: today?.bytes ?? 0,
    clipBytesToday: today?.clips ?? 0,
  };
}
