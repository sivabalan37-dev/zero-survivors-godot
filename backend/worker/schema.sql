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

-- Server-authoritative soft currency. Integer balances only; never accept client balances.

-- Friend requests are private to their sender/recipient; accepted relationships are stored once.
CREATE TABLE IF NOT EXISTS player_friend_requests (
  request_id TEXT PRIMARY KEY,
  from_user_id TEXT NOT NULL,
  to_user_id TEXT NOT NULL,
  status TEXT NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'accepted', 'declined')),
  created_at INTEGER NOT NULL,
  updated_at INTEGER NOT NULL,
  CHECK (from_user_id <> to_user_id)
);
CREATE UNIQUE INDEX IF NOT EXISTS idx_friend_requests_pending_pair
  ON player_friend_requests (from_user_id, to_user_id) WHERE status = 'pending';
CREATE INDEX IF NOT EXISTS idx_friend_requests_recipient_status
  ON player_friend_requests (to_user_id, status, created_at DESC);

CREATE TABLE IF NOT EXISTS player_presence (
  user_id TEXT PRIMARY KEY,
  last_seen INTEGER NOT NULL
);
CREATE INDEX IF NOT EXISTS idx_player_presence_last_seen
  ON player_presence (last_seen);

CREATE TABLE IF NOT EXISTS player_friends (
  user_id TEXT NOT NULL,
  friend_user_id TEXT NOT NULL,
  created_at INTEGER NOT NULL,
  PRIMARY KEY (user_id, friend_user_id),
  CHECK (user_id <> friend_user_id)
);
CREATE INDEX IF NOT EXISTS idx_player_friends_friend
  ON player_friends (friend_user_id);

CREATE TABLE IF NOT EXISTS player_squads (
  squad_id TEXT PRIMARY KEY,
  leader_user_id TEXT NOT NULL,
  created_at INTEGER NOT NULL,
  updated_at INTEGER NOT NULL
);
CREATE TABLE IF NOT EXISTS player_squad_members (
  squad_id TEXT NOT NULL,
  user_id TEXT NOT NULL UNIQUE,
  ready INTEGER NOT NULL DEFAULT 0 CHECK (ready IN (0, 1)),
  joined_at INTEGER NOT NULL,
  PRIMARY KEY (squad_id, user_id)
);
CREATE INDEX IF NOT EXISTS idx_squad_members_squad
  ON player_squad_members (squad_id, joined_at);
CREATE TABLE IF NOT EXISTS player_squad_invites (
  invite_id TEXT PRIMARY KEY,
  squad_id TEXT NOT NULL,
  from_user_id TEXT NOT NULL,
  to_user_id TEXT NOT NULL,
  status TEXT NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'accepted', 'declined', 'cancelled')),
  created_at INTEGER NOT NULL,
  updated_at INTEGER NOT NULL,
  CHECK (from_user_id <> to_user_id)
);
CREATE UNIQUE INDEX IF NOT EXISTS idx_squad_invites_pending
  ON player_squad_invites (squad_id, to_user_id) WHERE status = 'pending';
CREATE INDEX IF NOT EXISTS idx_squad_invites_recipient
  ON player_squad_invites (to_user_id, status, created_at DESC);

CREATE TABLE IF NOT EXISTS player_wallets (
  user_id TEXT PRIMARY KEY,
  diamonds INTEGER NOT NULL DEFAULT 0 CHECK (diamonds >= 0),
  gold_coins INTEGER NOT NULL DEFAULT 0 CHECK (gold_coins >= 0),
  updated_at INTEGER NOT NULL
);

-- Append-only audit ledger. A unique per-player idempotency key blocks replayed mutations.
CREATE TABLE IF NOT EXISTS currency_transactions (
  transaction_id TEXT PRIMARY KEY,
  user_id TEXT NOT NULL,
  currency TEXT NOT NULL CHECK (currency IN ('diamonds', 'gold_coins')),
  amount_delta INTEGER NOT NULL CHECK (amount_delta != 0),
  balance_after INTEGER NOT NULL CHECK (balance_after >= 0),
  reason TEXT NOT NULL CHECK (reason IN ('purchase', 'spend', 'admin_gift', 'refund', 'reversal', 'system_grant')),
  reference_id TEXT,
  idempotency_key TEXT NOT NULL,
  created_at INTEGER NOT NULL,
  UNIQUE (user_id, idempotency_key)
);

CREATE INDEX IF NOT EXISTS idx_currency_transactions_user_created
  ON currency_transactions (user_id, created_at DESC);

CREATE INDEX IF NOT EXISTS idx_currency_transactions_reference
  ON currency_transactions (reference_id);

-- Store product identifiers and token rewards are configured by the trusted admin API.
-- No client-provided reward amounts are accepted.
CREATE TABLE IF NOT EXISTS currency_shop_packs (
  pack_id TEXT PRIMARY KEY,
  store TEXT NOT NULL CHECK (store IN ('google_play', 'apple', 'steam')),
  store_product_id TEXT NOT NULL UNIQUE,
  diamonds INTEGER NOT NULL DEFAULT 0 CHECK (diamonds >= 0),
  gold_coins INTEGER NOT NULL DEFAULT 0 CHECK (gold_coins >= 0),
  active INTEGER NOT NULL DEFAULT 0 CHECK (active IN (0, 1)),
  updated_at INTEGER NOT NULL,
  CHECK (diamonds > 0 OR gold_coins > 0)
);

-- Store purchase proof is recorded once. The raw purchase token is never stored.
CREATE TABLE IF NOT EXISTS currency_purchase_receipts (
  receipt_id TEXT PRIMARY KEY,
  user_id TEXT NOT NULL,
  store TEXT NOT NULL CHECK (store IN ('google_play', 'apple', 'steam')),
  store_transaction_id TEXT NOT NULL,
  purchase_token_sha256 TEXT NOT NULL,
  pack_id TEXT NOT NULL,
  status TEXT NOT NULL CHECK (status IN ('verified', 'credited', 'refunded', 'revoked')),
  verified_at INTEGER NOT NULL,
  credited_at INTEGER,
  UNIQUE (store, store_transaction_id),
  UNIQUE (store, purchase_token_sha256)
);

CREATE INDEX IF NOT EXISTS idx_currency_receipts_user
  ON currency_purchase_receipts (user_id, verified_at DESC);

-- Admin identities are provisioned out-of-band. Password/TOTP secrets are never in the game client.
CREATE TABLE IF NOT EXISTS currency_admins (
  admin_id TEXT PRIMARY KEY,
  email TEXT NOT NULL UNIQUE,
  password_hash TEXT NOT NULL,
  totp_secret_encrypted TEXT NOT NULL,
  enabled INTEGER NOT NULL DEFAULT 1 CHECK (enabled IN (0, 1)),
  created_at INTEGER NOT NULL,
  last_login_at INTEGER
);

CREATE TABLE IF NOT EXISTS currency_admin_sessions (
  session_hash TEXT PRIMARY KEY,
  admin_id TEXT NOT NULL,
  expires_at INTEGER NOT NULL,
  created_at INTEGER NOT NULL,
  last_step_up_at INTEGER NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_currency_admin_sessions_expiry
  ON currency_admin_sessions (expires_at);

CREATE TABLE IF NOT EXISTS currency_admin_audit (
  audit_id TEXT PRIMARY KEY,
  admin_id TEXT NOT NULL,
  action TEXT NOT NULL,
  target_user_id TEXT,
  details_json TEXT NOT NULL,
  created_at INTEGER NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_currency_admin_audit_created
  ON currency_admin_audit (created_at DESC);

-- Server-defined non-IAP items that players can buy with soft currency.
-- Rows are provisioned by trusted operators; client requests contain item_id only.
CREATE TABLE IF NOT EXISTS currency_spend_items (
  item_id TEXT PRIMARY KEY,
  currency TEXT NOT NULL CHECK (currency IN ('diamonds', 'gold_coins')),
  cost INTEGER NOT NULL CHECK (cost > 0),
  active INTEGER NOT NULL DEFAULT 0 CHECK (active IN (0, 1)),
  updated_at INTEGER NOT NULL
);

CREATE TABLE IF NOT EXISTS player_item_inventory (
  user_id TEXT NOT NULL,
  item_id TEXT NOT NULL,
  quantity INTEGER NOT NULL DEFAULT 0 CHECK (quantity >= 0),
  updated_at INTEGER NOT NULL,
  PRIMARY KEY (user_id, item_id)
);

CREATE INDEX IF NOT EXISTS idx_currency_spend_items_active
  ON currency_spend_items (active, item_id);


-- One-time transfer of purchased soft-currency items into a specific match.
-- The composite key prevents reconnects from consuming the same ownership twice.
CREATE TABLE IF NOT EXISTS player_match_item_grants (
  user_id TEXT NOT NULL,
  match_id TEXT NOT NULL,
  item_id TEXT NOT NULL,
  quantity INTEGER NOT NULL CHECK (quantity > 0),
  created_at INTEGER NOT NULL,
  PRIMARY KEY (user_id, match_id, item_id)
);

CREATE INDEX IF NOT EXISTS idx_player_match_item_grants_match
  ON player_match_item_grants (match_id, user_id);


-- A TOTP time step may authorize only one privileged operation per admin.
CREATE TABLE IF NOT EXISTS currency_admin_totp_steps (
  admin_id TEXT NOT NULL,
  time_step INTEGER NOT NULL,
  created_at INTEGER NOT NULL,
  PRIMARY KEY (admin_id, time_step)
);

CREATE INDEX IF NOT EXISTS idx_currency_admin_totp_steps_created
  ON currency_admin_totp_steps (created_at);


-- Match results are written only by the MatchInstance after its trusted finalization.
-- Unique (match_id, user_id) makes settlement retries safe and prevents duplicate mission credit.
CREATE TABLE IF NOT EXISTS verified_match_results (
  match_id TEXT NOT NULL,
  user_id TEXT NOT NULL,
  placement INTEGER NOT NULL CHECK (placement >= 1),
  kills INTEGER NOT NULL DEFAULT 0 CHECK (kills >= 0),
  damage_dealt REAL NOT NULL DEFAULT 0 CHECK (damage_dealt >= 0),
  survival_seconds INTEGER NOT NULL DEFAULT 0 CHECK (survival_seconds >= 0),
  winner INTEGER NOT NULL DEFAULT 0 CHECK (winner IN (0, 1)),
  completed_at INTEGER NOT NULL,
  PRIMARY KEY (match_id, user_id)
);
CREATE INDEX IF NOT EXISTS idx_verified_match_results_user_completed
  ON verified_match_results (user_id, completed_at DESC);

-- Mission claim ledger is reserved for the later atomic reward-claim endpoint.
-- No client can write to this table; uniqueness blocks repeat claims per mission period.
CREATE TABLE IF NOT EXISTS player_mission_claims (
  user_id TEXT NOT NULL,
  mission_id TEXT NOT NULL,
  period_key TEXT NOT NULL,
  reward_gold_coins INTEGER NOT NULL CHECK (reward_gold_coins > 0),
  transaction_id TEXT NOT NULL UNIQUE,
  claimed_at INTEGER NOT NULL,
  PRIMARY KEY (user_id, mission_id, period_key)
);
CREATE INDEX IF NOT EXISTS idx_player_mission_claims_user_claimed
  ON player_mission_claims (user_id, claimed_at DESC);

-- Original character and cosmetic pet collection. Prices are server-owned catalogue data.
CREATE TABLE IF NOT EXISTS player_collection_ownership (
  user_id TEXT NOT NULL,
  asset_id TEXT NOT NULL,
  asset_type TEXT NOT NULL CHECK (asset_type IN ('character', 'pet')),
  acquired_at INTEGER NOT NULL,
  PRIMARY KEY (user_id, asset_id)
);
CREATE INDEX IF NOT EXISTS idx_player_collection_user_type
  ON player_collection_ownership (user_id, asset_type);

CREATE TABLE IF NOT EXISTS player_collection_loadouts (
  user_id TEXT PRIMARY KEY,
  character_id TEXT NOT NULL DEFAULT 'kael_vanguard',
  pet_id TEXT,
  updated_at INTEGER NOT NULL
);


-- Character mastery is credited only from trusted, finalized match settlements.
-- The composite key makes retries idempotent for each player and match.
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


-- Guaranteed Royale emote unlocks from completed, server-verified matches.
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


-- Four-slot Royale emote loadout; migration 0005 preserves legacy slot 1.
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
