// Server-owned, original ZERO SURVIVORS character and cosmetic pet catalogue.
import { characterMasteryProgress } from "./character_mastery.js";
import { getRoyaleEmoteProgress } from "./royale_emotes.js";
export const COLLECTION_CATALOG = Object.freeze([
  Object.freeze({ id: "kael_vanguard", type: "character", name: "Kael Vanguard", rarity: "common", price: 0, currency: "gold_coins", description: "A disciplined frontier defender.", default: true }),
  Object.freeze({ id: "nyra_flux", type: "character", name: "Nyra Flux", rarity: "rare", price: 1200, currency: "gold_coins", description: "A quick-thinking energy scout." }),
  Object.freeze({ id: "orion_spark", type: "character", name: "Orion Spark", rarity: "epic", price: 2400, currency: "gold_coins", description: "A bold explorer of unstable worlds." }),
  Object.freeze({ id: "emberling", type: "pet", name: "Emberling", rarity: "rare", price: 700, currency: "gold_coins", description: "A tiny glowing companion; cosmetic only." }),
  Object.freeze({ id: "holo_fox", type: "pet", name: "Holo Fox", rarity: "epic", price: 1100, currency: "gold_coins", description: "A holographic lobby companion; cosmetic only." }),
  Object.freeze({ id: "skyfinch", type: "pet", name: "Skyfinch", rarity: "common", price: 500, currency: "gold_coins", description: "A cheerful flying lobby companion; cosmetic only." }),
  Object.freeze({ id: "royale_lucky_wave", type: "emote", name: "Lucky Wave", rarity: "rare", price: 0, currency: "gold_coins", trackId: "lucky_royale", unlockMatches: 3, description: "A cheerful wave; guaranteed after 3 verified matches." }),
  Object.freeze({ id: "royale_diamond_salute", type: "emote", name: "Diamond Salute", rarity: "epic", price: 0, currency: "gold_coins", trackId: "diamond_royale", unlockMatches: 8, description: "A bright salute; guaranteed after 8 verified matches." })
]);

function collectionError(code, message, status = 400) {
  const error = new Error(message);
  error.code = code;
  error.status = status;
  return error;
}

function publicAsset(asset, owned) {
  return { id: asset.id, type: asset.type, name: asset.name, rarity: asset.rarity,
    price: asset.price, currency: asset.currency, description: asset.description,
    owned: Boolean(owned), default: Boolean(asset.default), cosmeticOnly: asset.type !== "character",
    trackId: asset.trackId || "", unlockMatches: Number(asset.unlockMatches) || 0 };
}

export async function getPlayerCollection(env, uid) {
  if (!env.DB) throw collectionError("DATABASE_UNAVAILABLE", "Collection service is not configured.", 503);
  const now = Math.floor(Date.now() / 1000);
  await env.DB.prepare(
    "INSERT OR IGNORE INTO player_collection_ownership (user_id, asset_id, asset_type, acquired_at) VALUES (?, 'kael_vanguard', 'character', ?)"
  ).bind(uid, now).run();
  await env.DB.prepare(
    "INSERT OR IGNORE INTO player_collection_loadouts (user_id, character_id, pet_id, updated_at) VALUES (?, 'kael_vanguard', NULL, ?)"
  ).bind(uid, now).run();
  const [ownedResult, loadout, masteryResult, claimedRewardsResult, equippedMasteryResult] = await Promise.all([
    env.DB.prepare("SELECT asset_id AS assetId FROM player_collection_ownership WHERE user_id = ?").bind(uid).all(),
    env.DB.prepare("SELECT character_id AS characterId, pet_id AS petId FROM player_collection_loadouts WHERE user_id = ? LIMIT 1").bind(uid).first(),
    env.DB.prepare(
      "SELECT character_id AS characterId, COALESCE(SUM(xp_earned), 0) AS totalXp FROM player_character_mastery_matches WHERE user_id = ? GROUP BY character_id"
    ).bind(uid).all(),
    env.DB.prepare(
      "SELECT character_id AS characterId, milestone_level AS milestoneLevel, reward_id AS rewardId, claimed_at AS claimedAt FROM player_mastery_milestone_rewards WHERE user_id = ? ORDER BY character_id, milestone_level"
    ).bind(uid).all(),
    env.DB.prepare(
      "SELECT slot, reward_id AS rewardId, equipped_at AS equippedAt FROM player_mastery_equipped_cosmetics WHERE user_id = ? ORDER BY slot"
    ).bind(uid).all()
  ]);
  const royaleEmotes = await getRoyaleEmoteProgress(env, uid);
  const royaleOwned = new Set(royaleEmotes.tracks.filter((track) => track.claimed).map((track) => track.emoteId));
  const owned = new Set((ownedResult.results || []).map((row) => row.assetId));
  const masteryByCharacter = new Map((masteryResult.results || []).map((row) => [row.characterId, characterMasteryProgress(Number(row.totalXp) || 0)]));
  return {
    assets: COLLECTION_CATALOG.map((asset) => ({
      ...publicAsset(asset, asset.type === "emote" ? royaleOwned.has(asset.id) : owned.has(asset.id)),
      ...(asset.type === "character"
        ? (masteryByCharacter.get(asset.id) || characterMasteryProgress(0))
        : {})
    })),
    ownedAssetIds: [...owned],
    masteryClaimedRewards: (claimedRewardsResult.results || []).map((row) => ({
      characterId: row.characterId,
      milestoneLevel: Number(row.milestoneLevel),
      rewardId: row.rewardId,
      claimedAt: Number(row.claimedAt)
    })),
    equippedMasteryCosmetics: (equippedMasteryResult.results || []).map((row) => ({
      slot: row.slot, rewardId: row.rewardId, equippedAt: Number(row.equippedAt)
    })),
    equipped: loadout || { characterId: "kael_vanguard", petId: null },
    royaleEmotes
  };
}

export async function purchaseCollectionAsset(env, uid, body) {
  if (!env.DB) throw collectionError("DATABASE_UNAVAILABLE", "Collection service is not configured.", 503);
  const assetId = body?.assetId;
  const idempotencyKey = body?.idempotencyKey;
  if (typeof assetId !== "string" || !/^[a-z0-9_]{2,48}$/.test(assetId)) {
    throw collectionError("INVALID_ASSET", "Choose a valid collection item.");
  }
  if (typeof idempotencyKey !== "string" || !/^[A-Za-z0-9_-]{16,80}$/.test(idempotencyKey)) {
    throw collectionError("INVALID_IDEMPOTENCY_KEY", "A unique purchase request ID is required.");
  }
  const asset = COLLECTION_CATALOG.find((entry) => entry.id === assetId && entry.price > 0);
  if (!asset) throw collectionError("ASSET_UNAVAILABLE", "This collection item is not available for purchase.", 404);

  const previous = await env.DB.prepare(
    "SELECT transaction_id AS transactionId, currency, amount_delta AS amountDelta, balance_after AS balanceAfter, reference_id AS assetId FROM currency_transactions WHERE user_id = ? AND idempotency_key = ? LIMIT 1"
  ).bind(uid, idempotencyKey).first();
  if (previous) {
    if (previous.assetId !== assetId) throw collectionError("IDEMPOTENCY_CONFLICT", "This request ID was already used for another item.", 409);
    return { replayed: true, transaction: previous };
  }

  const now = Math.floor(Date.now() / 1000);
  await env.DB.prepare(
    "INSERT OR IGNORE INTO player_wallets (user_id, diamonds, gold_coins, updated_at) VALUES (?, 0, 0, ?)"
  ).bind(uid, now).run();
  const transactionId = crypto.randomUUID();
  try {
    await env.DB.batch([
      env.DB.prepare(
        "UPDATE player_wallets SET gold_coins = gold_coins - ?, updated_at = ? WHERE user_id = ? AND gold_coins >= ? AND NOT EXISTS (SELECT 1 FROM player_collection_ownership WHERE user_id = ? AND asset_id = ?)"
      ).bind(asset.price, now, uid, asset.price, uid, asset.id),
      env.DB.prepare(
        "INSERT INTO player_collection_ownership (user_id, asset_id, asset_type, acquired_at) SELECT ?, ?, ?, ? WHERE changes() = 1"
      ).bind(uid, asset.id, asset.type, now),
      env.DB.prepare(
        "INSERT INTO currency_transactions (transaction_id, user_id, currency, amount_delta, balance_after, reason, reference_id, idempotency_key, created_at) SELECT ?, ?, 'gold_coins', ?, gold_coins, 'spend', ?, ?, ? FROM player_wallets WHERE user_id = ? AND changes() = 1"
      ).bind(transactionId, uid, -asset.price, asset.id, idempotencyKey, now, uid)
    ]);
  } catch {
    const replay = await env.DB.prepare(
      "SELECT transaction_id AS transactionId, currency, amount_delta AS amountDelta, balance_after AS balanceAfter, reference_id AS assetId FROM currency_transactions WHERE user_id = ? AND idempotency_key = ? LIMIT 1"
    ).bind(uid, idempotencyKey).first();
    if (replay?.assetId === assetId) return { replayed: true, transaction: replay };
    throw collectionError("COLLECTION_PURCHASE_CONFLICT", "The purchase could not be completed. Check ownership and Gold Coins, then refresh.", 409);
  }
  const transaction = await env.DB.prepare(
    "SELECT transaction_id AS transactionId, currency, amount_delta AS amountDelta, balance_after AS balanceAfter, reference_id AS assetId FROM currency_transactions WHERE transaction_id = ? AND user_id = ? LIMIT 1"
  ).bind(transactionId, uid).first();
  if (!transaction) {
    const owned = await env.DB.prepare("SELECT 1 AS yes FROM player_collection_ownership WHERE user_id = ? AND asset_id = ? LIMIT 1").bind(uid, asset.id).first();
    if (owned) throw collectionError("ASSET_ALREADY_OWNED", "You already own this item.", 409);
    const wallet = await env.DB.prepare("SELECT gold_coins AS balance FROM player_wallets WHERE user_id = ? LIMIT 1").bind(uid).first();
    if (!wallet || Number(wallet.balance) < asset.price) throw collectionError("INSUFFICIENT_FUNDS", "You do not have enough Gold Coins.", 409);
    throw collectionError("COLLECTION_PURCHASE_FAILED", "The purchase could not be confirmed.", 503);
  }
  return { replayed: false, transaction };
}

export async function equipCollectionAsset(env, uid, body) {
  if (!env.DB) throw collectionError("DATABASE_UNAVAILABLE", "Collection service is not configured.", 503);
  const assetId = body?.assetId;
  const asset = COLLECTION_CATALOG.find((entry) => entry.id === assetId);
  if (!asset) throw collectionError("INVALID_ASSET", "Choose a valid character or pet.");
  const owned = await env.DB.prepare(
    "SELECT 1 AS yes FROM player_collection_ownership WHERE user_id = ? AND asset_id = ? AND asset_type = ? LIMIT 1"
  ).bind(uid, asset.id, asset.type).first();
  if (!owned) throw collectionError("ASSET_NOT_OWNED", "Unlock this item before equipping it.", 403);
  const now = Math.floor(Date.now() / 1000);
  const current = await env.DB.prepare(
    "SELECT character_id AS characterId, pet_id AS petId FROM player_collection_loadouts WHERE user_id = ? LIMIT 1"
  ).bind(uid).first();
  const characterId = asset.type === "character" ? asset.id : (current?.characterId || "kael_vanguard");
  const petId = asset.type === "pet" ? asset.id : (current?.petId || null);
  await env.DB.prepare(
    "INSERT INTO player_collection_loadouts (user_id, character_id, pet_id, updated_at) VALUES (?, ?, ?, ?) ON CONFLICT(user_id) DO UPDATE SET character_id = excluded.character_id, pet_id = excluded.pet_id, updated_at = excluded.updated_at"
  ).bind(uid, characterId, petId, now).run();
  const equipped = await env.DB.prepare(
    "SELECT character_id AS characterId, pet_id AS petId FROM player_collection_loadouts WHERE user_id = ? LIMIT 1"
  ).bind(uid).first();
  return { equipped };
}
