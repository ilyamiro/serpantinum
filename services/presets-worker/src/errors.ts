export type ErrorCode =
  | "unauthorized"
  | "forbidden"
  | "banned"
  | "account_too_new"
  | "quota_live"
  | "quota_daily"
  | "quota_video"
  | "quota_clip"
  | "duplicate"
  | "invalid_preset"
  | "invalid_image"
  | "invalid_video"
  | "invalid_font"
  | "too_large"
  | "not_found"
  | "rate_limited"
  | "github_failed"
  | "registry_failed"
  | "invalid_comment"
  | "comment_limit"
  | "comment_cooldown"
  | "comment_gone";

export class ApiError extends Error {
  constructor(
    public status: number,
    public code: ErrorCode,
    message: string,
  ) {
    super(message);
  }
}

export class GitHubError extends Error {
  constructor(
    public status: number,
    message: string,
  ) {
    super(message);
  }
}
