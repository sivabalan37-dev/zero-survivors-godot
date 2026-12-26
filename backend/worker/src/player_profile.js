// Read-only player profile assembled from server-owned account and match data.
export async function getPlayerProfile(env, userId) {
  if (!env?.DB || typeof userId !== "string" || !userId) {
    throw Object.assign(new Error("Profile service is unavailable."), { code: "DATABASE_UNAVAILABLE", status: 503 });
  }
  const [username, stats, loadout, masteryCosmetics, royaleEmotes] = await Promise.all([
    env.DB.prepare("SELECT username FROM player_usernames WHERE user_id = ? LIMIT 1").bind(userId).first(),
    env.DB.prepare(
      "SELECT COUNT(*) AS matchesPlayed, COALESCE(SUM(winner), 0) AS victories, COALESCE(SUM(kills), 0) AS totalKills, COALESCE(SUM(damage_dealt), 0) AS totalDamage, COALESCE(SUM(CASE WHEN placement = 1 THEN 50 ELSE 0 END), 0) AS placementXp, MIN(placement) AS bestPlacement FROM verified_match_results WHERE user_id = ?"
    ).bind(userId).first(),
    env.DB.prepare(
      "SELECT l.character_id AS characterId, l.pet_id AS petId FROM player_collection_loadouts l WHERE l.user_id = ? LIMIT 1"
    ).bind(userId).first(),
    env.DB.prepare(
      "SELECT slot, reward_id AS rewardId FROM player_mastery_equipped_cosmetics WHERE user_id = ? ORDER BY slot"
    ).bind(userId).all(),
    env.DB.prepare(
      "SELECT slot, emote_id AS emoteId FROM player_equipped_royale_emote_slots WHERE user_id = ? ORDER BY slot"
    ).bind(userId).all()
  ]);
  const values = stats || {};
  // XP is derived only from immutable, server-verified match results.
  const matchesPlayed = Number(values.matchesPlayed) || 0;
  const victories = Number(values.victories) || 0;
  const totalKills = Number(values.totalKills) || 0;
  const placementXp = Math.max(0, Number(values.placementXp) || 0);
  const totalXp = Math.max(0, matchesPlayed * 100 + totalKills * 25 + placementXp + victories * 100);
  const xpPerLevel = 500;
  const level = Math.floor(totalXp / xpPerLevel) + 1;
  const xp = totalXp % xpPerLevel;
  return {
    username: username?.username || "PLAYER",
    stats: {
      matchesPlayed,
      victories,
      totalKills,
      totalDamage: Math.round(Number(values.totalDamage) || 0),
      bestPlacement: values.bestPlacement == null ? 0 : Number(values.bestPlacement)
    },
    progression: {
      level,
      xp,
      xpToNextLevel: xpPerLevel,
      totalXp
    },
    equipped: {
      characterId: loadout?.characterId || "kael_vanguard",
      petId: loadout?.petId || null
    },
    equippedMasteryCosmetics: (masteryCosmetics.results || []).map((row) => ({
      slot: row.slot,
      rewardId: row.rewardId
    })),
    equippedRoyaleEmotes: (royaleEmotes.results || []).map((row) => ({
      slot: Number(row.slot),
      emoteId: row.emoteId
    }))
  };
}
