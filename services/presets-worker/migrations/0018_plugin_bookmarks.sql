ALTER TABLE plugin_downloads ADD COLUMN bookmarks INTEGER NOT NULL DEFAULT 0;

CREATE TABLE plugin_bookmarks (
  user_id INTEGER NOT NULL,
  plugin_id TEXT NOT NULL,
  created INTEGER NOT NULL,
  own INTEGER NOT NULL DEFAULT 0,
  PRIMARY KEY (user_id, plugin_id)
) WITHOUT ROWID;
CREATE INDEX idx_plugin_bookmarks_created ON plugin_bookmarks(created);

CREATE TABLE plugin_downloads_daily (
  day TEXT NOT NULL,
  plugin_id TEXT NOT NULL,
  count INTEGER NOT NULL,
  PRIMARY KEY (day, plugin_id)
) WITHOUT ROWID;

INSERT INTO plugin_downloads_daily(day, plugin_id, count) SELECT '2026-12-27', plugin_id, count FROM plugin_downloads;
