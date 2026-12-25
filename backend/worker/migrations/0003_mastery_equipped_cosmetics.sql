-- Server-owned currently equipped mastery cosmetic per slot.
CREATE TABLE IF NOT EXISTS player_mastery_equipped_cosmetics (
  user_id TEXT NOT NULL,
  slot TEXT NOT NULL CHECK (slot IN ('profile_frame', 'profile_title', 'profile_badge', 'skill_aura')),
  reward_id TEXT NOT NULL,
  equipped_at INTEGER NOT NULL,
  PRIMARY KEY (user_id, slot),
  UNIQUE (user_id, reward_id)
);
