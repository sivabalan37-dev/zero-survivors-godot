-- Four server-owned Royale emote slots. Preserve the previous single equipped emote in slot 1.
CREATE TABLE IF NOT EXISTS player_equipped_royale_emote_slots (
  user_id TEXT NOT NULL,
  slot INTEGER NOT NULL CHECK (slot BETWEEN 1 AND 4),
  emote_id TEXT NOT NULL CHECK (emote_id IN ('royale_lucky_wave', 'royale_diamond_salute')),
  equipped_at INTEGER NOT NULL,
  PRIMARY KEY (user_id, slot),
  UNIQUE (user_id, emote_id),
  FOREIGN KEY (user_id, emote_id)
    REFERENCES player_royale_emote_claims (user_id, emote_id)
);

INSERT OR IGNORE INTO player_equipped_royale_emote_slots (user_id, slot, emote_id, equipped_at)
SELECT user_id, 1, emote_id, equipped_at FROM player_equipped_royale_emotes;
