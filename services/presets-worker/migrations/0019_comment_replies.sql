ALTER TABLE comments ADD COLUMN parent_id INTEGER;
CREATE INDEX idx_comments_parent ON comments(parent_id) WHERE parent_id IS NOT NULL;
