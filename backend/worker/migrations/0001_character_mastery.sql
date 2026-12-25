-- Per-character mastery XP, credited only from trusted finalized match settlements.
CREATE TABLE IF NOT EXISTS player_character_mastery_matches (
  match_id TEXT NOT NULL,
  user_id TEXT NOT NULL,
  character_id TEXT NOT NULL,
  xp_earned INTEGER NOT NULL CHECK (xp_earned >= 0),
  completed_at INTEGER NOT NULL,
  PRIMARY KEY (match_id, user_id)
);
CREATE INDEX IF NOT EXISTS idx_character_mastery_user_character
  ON player_character_mastery_matches (user_id, character_id, completed_at DESC);
