CREATE TABLE comments (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  preset_id TEXT NOT NULL,
  user_id INTEGER NOT NULL,
  body TEXT NOT NULL,
  created INTEGER NOT NULL
);
CREATE INDEX idx_comments_preset ON comments(preset_id, id DESC);
CREATE INDEX idx_comments_user ON comments(user_id, created);
ALTER TABLE presets ADD COLUMN comment_version INTEGER NOT NULL DEFAULT 0;
