-- One-time ownership ledger for character mastery cosmetic milestone gifts.
CREATE TABLE IF NOT EXISTS player_mastery_milestone_rewards (
  user_id TEXT NOT NULL,
  character_id TEXT NOT NULL,
  milestone_level INTEGER NOT NULL CHECK (milestone_level BETWEEN 5 AND 100 AND milestone_level % 5 = 0),
  reward_id TEXT NOT NULL,
  claimed_at INTEGER NOT NULL,
  PRIMARY KEY (user_id, character_id, milestone_level),
  UNIQUE (user_id, character_id, reward_id)
);

CREATE INDEX IF NOT EXISTS idx_mastery_rewards_user
  ON player_mastery_milestone_rewards (user_id, character_id, milestone_level);
