ALTER TABLE presets ADD COLUMN widgets_sha256 TEXT;
CREATE INDEX idx_presets_layout ON presets(wallpaper_sha256, widgets_sha256);
