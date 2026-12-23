CREATE INDEX idx_presets_author_popular ON presets(author_id, hidden, popular DESC, created DESC, id DESC);
CREATE INDEX idx_presets_author_trending ON presets(author_id, hidden, trending DESC, created DESC, id DESC);

CREATE TABLE preset_tags (
  tag TEXT NOT NULL,
  preset_id TEXT NOT NULL,
  PRIMARY KEY (tag, preset_id)
) WITHOUT ROWID;

CREATE TABLE preset_colors (
  color TEXT NOT NULL,
  preset_id TEXT NOT NULL,
  PRIMARY KEY (color, preset_id)
) WITHOUT ROWID;

INSERT OR IGNORE INTO preset_tags(tag, preset_id) SELECT j.value, p.id FROM presets p, json_each(p.tags) j;
INSERT OR IGNORE INTO preset_colors(color, preset_id) SELECT j.value, p.id FROM presets p, json_each(COALESCE(p.colors, '[]')) j;

CREATE TRIGGER presets_labels_insert AFTER INSERT ON presets BEGIN
  INSERT OR IGNORE INTO preset_tags(tag, preset_id) SELECT value, NEW.id FROM json_each(NEW.tags);
  INSERT OR IGNORE INTO preset_colors(color, preset_id) SELECT value, NEW.id FROM json_each(COALESCE(NEW.colors, '[]'));
END;

CREATE TRIGGER presets_labels_update AFTER UPDATE OF tags, colors ON presets BEGIN
  DELETE FROM preset_tags WHERE preset_id = OLD.id AND tag IN (SELECT value FROM json_each(OLD.tags));
  DELETE FROM preset_colors WHERE preset_id = OLD.id AND color IN (SELECT value FROM json_each(COALESCE(OLD.colors, '[]')));
  INSERT OR IGNORE INTO preset_tags(tag, preset_id) SELECT value, NEW.id FROM json_each(NEW.tags);
  INSERT OR IGNORE INTO preset_colors(color, preset_id) SELECT value, NEW.id FROM json_each(COALESCE(NEW.colors, '[]'));
END;

CREATE TRIGGER presets_labels_delete AFTER DELETE ON presets BEGIN
  DELETE FROM preset_tags WHERE preset_id = OLD.id AND tag IN (SELECT value FROM json_each(OLD.tags));
  DELETE FROM preset_colors WHERE preset_id = OLD.id AND color IN (SELECT value FROM json_each(COALESCE(OLD.colors, '[]')));
END;

ALTER TABLE snapshots ADD COLUMN updated INTEGER NOT NULL DEFAULT 0;
