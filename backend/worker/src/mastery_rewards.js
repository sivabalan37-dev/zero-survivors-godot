// Server-authoritative cosmetic rewards for character mastery milestones.
import { COLLECTION_CATALOG } from "./collection.js";

export const MASTERY_REWARD_CATALOG = Object.freeze(Object.fromEntries(
  Array.from({ length: 20 }, (_, index) => {
    const level = (index + 1) * 5;
    let rewardType = "profile_badge";
    let rewardName = "MASTERY PROFILE BADGE";
    if (level === 5) [rewardType, rewardName] = ["skill_aura_bright", "BRIGHT SKILL AURA"];
    else if (level === 10) [rewardType, rewardName] = ["skill_aura_radiant", "RADIANT SKILL AURA"];
    else if (level === 15) [rewardType, rewardName] = ["skill_aura_prismatic", "PRISMATIC SKILL AURA"];
    else if (level % 20 === 0) [rewardType, rewardName] = ["profile_frame", "SPECIAL PROFILE FRAME"];
    else if (level % 10 === 0) [rewardType, rewardName] = ["profile_title", "RARE PROFILE TITLE"];
    return [level, Object.freeze({ rewardType, rewardName, rewardId: "mastery_" + level + "_" + rewardType })];
  })
));

function rewardError(code, message, status = 400) {
  const error = new Error(message);
  error.code = code;
  error.status = status;
  return error;
}

export async function claimMasteryMilestoneReward(env, uid, body) {
  if (!env.DB) throw rewardError("DATABASE_UNAVAILABLE", "Mastery rewards are not configured.", 503);
  const characterId = body?.characterId;
  const milestoneLevel = body?.milestoneLevel;
  if (typeof characterId !== "string" ||
      !COLLECTION_CATALOG.some((asset) => asset.id === characterId && asset.type === "character")) {
    throw rewardError("INVALID_CHARACTER", "Choose a valid character.", 400);
  }
  if (!Number.isSafeInteger(milestoneLevel) || !MASTERY_REWARD_CATALOG[milestoneLevel]) {
    throw rewardError("INVALID_MILESTONE", "Choose a valid mastery milestone.", 400);
  }

  const reward = MASTERY_REWARD_CATALOG[milestoneLevel];
  const now = Math.floor(Date.now() / 1000);
  // XP is read from the finalized match ledger; no client-supplied level is trusted.
  const progress = await env.DB.prepare(
    "SELECT COALESCE(SUM(xp_earned), 0) AS totalXp FROM player_character_mastery_matches WHERE user_id = ? AND character_id = ?"
  ).bind(uid, characterId).first();
  const totalXp = Math.max(0, Number(progress?.totalXp) || 0);
  const requiredXp = (milestoneLevel - 1) * 500;
  if (totalXp < requiredXp) {
    throw rewardError("MASTERY_MILESTONE_LOCKED", "Complete more verified matches to unlock this gift.", 403);
  }

  const insertResult = await env.DB.prepare(
    "INSERT OR IGNORE INTO player_mastery_milestone_rewards (user_id, character_id, milestone_level, reward_id, claimed_at) VALUES (?, ?, ?, ?, ?)"
  ).bind(uid, characterId, milestoneLevel, reward.rewardId, now).run();

  const claimed = await env.DB.prepare(
    "SELECT reward_id AS rewardId, claimed_at AS claimedAt FROM player_mastery_milestone_rewards WHERE user_id = ? AND character_id = ? AND milestone_level = ? LIMIT 1"
  ).bind(uid, characterId, milestoneLevel).first();
  if (!claimed || claimed.rewardId !== reward.rewardId) {
    throw rewardError("MASTERY_REWARD_UNCONFIRMED", "The gift could not be confirmed. Refresh and try again.", 503);
  }
  return {
    characterId,
    milestoneLevel,
    rewardId: reward.rewardId,
    rewardType: reward.rewardType,
    rewardName: reward.rewardName,
    claimedAt: Number(claimed.claimedAt),
    alreadyClaimed: Number(insertResult?.meta?.changes || 0) === 0
  };
}

const EQUIPPABLE_REWARD_TYPES = new Set(["profile_frame", "profile_title", "profile_badge", "skill_aura_bright", "skill_aura_radiant", "skill_aura_prismatic"]);

export async function equipMasteryCosmetic(env, uid, body) {
  if (!env.DB) throw rewardError("DATABASE_UNAVAILABLE", "Mastery rewards are not configured.", 503);
  const rewardId = body?.rewardId;
  if (typeof rewardId !== "string" || !/^mastery_(?:[5-9]|[1-9][0-9]|100)_[a-z_]{3,40}$/.test(rewardId)) {
    throw rewardError("INVALID_REWARD", "Choose a valid mastery gift.", 400);
  }
  const owned = await env.DB.prepare(
    "SELECT reward_id AS rewardId FROM player_mastery_milestone_rewards WHERE user_id = ? AND reward_id = ? LIMIT 1"
  ).bind(uid, rewardId).first();
  if (!owned) throw rewardError("MASTERY_REWARD_NOT_OWNED", "Claim this mastery gift before equipping it.", 403);
  const reward = Object.values(MASTERY_REWARD_CATALOG).find((entry) => entry.rewardId === rewardId);
  if (!reward || !EQUIPPABLE_REWARD_TYPES.has(reward.rewardType)) {
    throw rewardError("REWARD_NOT_EQUIPPABLE", "This mastery gift cannot be equipped.", 400);
  }
  const slot = reward.rewardType.startsWith("skill_aura_") ? "skill_aura" : reward.rewardType;
  const now = Math.floor(Date.now() / 1000);
  await env.DB.prepare(
    "INSERT INTO player_mastery_equipped_cosmetics (user_id, slot, reward_id, equipped_at) VALUES (?, ?, ?, ?) ON CONFLICT(user_id, slot) DO UPDATE SET reward_id = excluded.reward_id, equipped_at = excluded.equipped_at"
  ).bind(uid, slot, rewardId, now).run();
  return { rewardId, rewardType: reward.rewardType, slot, equippedAt: now };
}
