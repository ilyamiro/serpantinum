ALTER TABLE presets ADD COLUMN video_url TEXT;
ALTER TABLE presets ADD COLUMN video_sha256 TEXT;
ALTER TABLE presets ADD COLUMN overlay_url TEXT;
CREATE INDEX idx_presets_video ON presets(video_sha256, widgets_sha256);
ALTER TABLE uploads ADD COLUMN video_bytes INTEGER NOT NULL DEFAULT 0;
