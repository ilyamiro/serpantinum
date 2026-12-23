ALTER TABLE likes ADD COLUMN created INTEGER NOT NULL DEFAULT 0;
CREATE INDEX idx_likes_created ON likes(created);
