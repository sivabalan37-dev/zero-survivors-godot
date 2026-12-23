-- ZERO SURVIVORS backend schema
-- Safe to apply more than once. Does not delete or rewrite existing data.

CREATE TABLE IF NOT EXISTS player_usernames (
  normalized_username TEXT PRIMARY KEY,
  username TEXT NOT NULL,
  user_id TEXT NOT NULL UNIQUE,
  created_at INTEGER NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_player_usernames_user_id
  ON player_usernames (user_id);
