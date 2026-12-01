import type { ErrorCode } from "./errors";

export const MAX_LIVE = 100;
export const MAX_PER_DAY = 10;
export const MAX_VIDEO_BYTES_PER_DAY = 50 * 1024 * 1024;
export const MIN_ACCOUNT_AGE_MS = 30 * 24 * 60 * 60 * 1000;

export function checkAccountAge(githubCreated: number, now: number): ErrorCode | null {
  return now - githubCreated < MIN_ACCOUNT_AGE_MS ? "account_too_new" : null;
}

export function checkUploadQuota(live: number, today: number): ErrorCode | null {
  if (live >= MAX_LIVE) return "quota_live";
  if (today >= MAX_PER_DAY) return "quota_daily";
  return null;
}

export function checkVideoQuota(usedToday: number, size: number): ErrorCode | null {
  return usedToday + size > MAX_VIDEO_BYTES_PER_DAY ? "quota_video" : null;
}
