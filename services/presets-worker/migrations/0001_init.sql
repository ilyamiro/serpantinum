CREATE TABLE users (
  id INTEGER PRIMARY KEY,
  login TEXT NOT NULL,
  avatar TEXT NOT NULL DEFAULT '',
  github_created INTEGER NOT NULL,
  banned INTEGER NOT NULL DEFAULT 0,
  created INTEGER NOT NULL
);
CREATE INDEX idx_users_login ON users(login COLLATE NOCASE);

CREATE TABLE sessions (
  hash TEXT PRIMARY KEY,
  user_id INTEGER NOT NULL,
  expires INTEGER NOT NULL
);
CREATE INDEX idx_sessions_expires ON sessions(expires);

CREATE TABLE presets (
  id TEXT PRIMARY KEY,
  author_id INTEGER NOT NULL,
  name TEXT NOT NULL,
  name_lower TEXT NOT NULL,
  description TEXT NOT NULL DEFAULT '',
  tags TEXT NOT NULL DEFAULT '[]',
  created INTEGER NOT NULL,
  palette_json TEXT NOT NULL,
  accent_json TEXT NOT NULL,
  wallpaper_sha256 TEXT NOT NULL,
  wallpaper_url TEXT NOT NULL,
  wallpaper_w INTEGER NOT NULL,
  wallpaper_h INTEGER NOT NULL,
  preview_url TEXT NOT NULL,
  preset_url TEXT NOT NULL,
  shell_version TEXT NOT NULL DEFAULT '',
  downloads INTEGER NOT NULL DEFAULT 0,
  likes INTEGER NOT NULL DEFAULT 0,
  reports INTEGER NOT NULL DEFAULT 0,
  trending REAL NOT NULL DEFAULT 0,
  popular INTEGER NOT NULL DEFAULT 0,
  hidden INTEGER NOT NULL DEFAULT 0
);
CREATE INDEX idx_presets_trending ON presets(hidden, trending DESC, created DESC, id DESC);
CREATE INDEX idx_presets_popular ON presets(hidden, popular DESC, created DESC, id DESC);
CREATE INDEX idx_presets_new ON presets(hidden, created DESC, id DESC);
CREATE INDEX idx_presets_author ON presets(author_id, hidden, created DESC);
CREATE INDEX idx_presets_sha ON presets(wallpaper_sha256);

CREATE TABLE likes (
  preset_id TEXT NOT NULL,
  user_id INTEGER NOT NULL,
  PRIMARY KEY (preset_id, user_id)
);
CREATE INDEX idx_likes_user ON likes(user_id);

CREATE TABLE reports (
  preset_id TEXT NOT NULL,
  user_id INTEGER NOT NULL,
  reason TEXT NOT NULL DEFAULT '',
  created INTEGER NOT NULL,
  PRIMARY KEY (preset_id, user_id)
);

CREATE TABLE downloads_daily (
  preset_id TEXT NOT NULL,
  day TEXT NOT NULL,
  count INTEGER NOT NULL DEFAULT 0,
  PRIMARY KEY (preset_id, day)
);
CREATE INDEX idx_downloads_daily_day ON downloads_daily(day);

CREATE TABLE download_seen (
  key TEXT PRIMARY KEY,
  day TEXT NOT NULL
);
CREATE INDEX idx_download_seen_day ON download_seen(day);

CREATE TABLE uploads (
  user_id INTEGER NOT NULL,
  created INTEGER NOT NULL
);
CREATE INDEX idx_uploads_user ON uploads(user_id, created);

CREATE TABLE meta (
  key TEXT PRIMARY KEY,
  value INTEGER NOT NULL
);
INSERT INTO meta(key, value) VALUES ('list_version', 1);

CREATE INDEX idx_reports_user ON reports(user_id, created);
