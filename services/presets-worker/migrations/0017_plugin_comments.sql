CREATE INDEX idx_comments_plugin ON comments(preset_id, user_id) WHERE instr(preset_id, '.') > 0;
