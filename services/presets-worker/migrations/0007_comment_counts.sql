ALTER TABLE presets ADD COLUMN comments INTEGER NOT NULL DEFAULT 0;
UPDATE presets SET comments = (
  SELECT COUNT(*) FROM comments c JOIN users u ON u.id = c.user_id WHERE c.preset_id = presets.id AND u.banned = 0
);
