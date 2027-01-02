export interface Env {
  DB: D1Database;
  COMMENT_LIMITER: RateLimit;
  REPLY_LIMITER: RateLimit;
  EXPLORE_LIMITER: RateLimit;
  DEV_FILES?: KVNamespace;
  ENVIRONMENT: string;
  GITHUB_REPO: string;
  PLUGIN_REGISTRY: string;
  GITHUB_BRANCH?: string;
  ADMIN_LOGINS: string;
  ALLOWED_ORIGINS: string;
  GITHUB_CLIENT_ID?: string;
  GITHUB_CLIENT_SECRET?: string;
  GITHUB_TOKEN?: string;
  SESSION_SECRET: string;
  IP_SALT: string;
  TELEGRAM_TOKEN?: string;
  TELEGRAM_CHAT_ID?: string;
}
