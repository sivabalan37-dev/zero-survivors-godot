-- Persistent, guaranteed Royale emote claims and one active emote per player.
-- Unlock eligibility is derived from verified_match_results; no paid/random reward path exists.
CREATE TABLE IF NOT EXISTS player_royale_emote_claims (
  user_id TEXT NOT NULL,
  track_id TEXT NOT NULL CHECK (track_id IN ('lucky_royale', 'diamond_royale')),
  emote_id TEXT NOT NULL CHECK (emote_id IN ('royale_lucky_wave', 'royale_diamond_salute')),
  verified_matches_at_claim INTEGER NOT NULL CHECK (verified_matches_at_claim >= 0),
  claimed_at INTEGER NOT NULL,
  PRIMARY KEY (user_id, track_id),
  UNIQUE (user_id, emote_id)
);

CREATE INDEX IF NOT EXISTS idx_player_royale_emote_claims_user
  ON player_royale_emote_claims (user_id, claimed_at DESC);

CREATE TABLE IF NOT EXISTS player_equipped_royale_emotes (
  user_id TEXT PRIMARY KEY,
  emote_id TEXT NOT NULL CHECK (emote_id IN ('royale_lucky_wave', 'royale_diamond_salute')),
  equipped_at INTEGER NOT NULL,
  FOREIGN KEY (user_id, emote_id)
    REFERENCES player_royale_emote_claims (user_id, emote_id)
);
