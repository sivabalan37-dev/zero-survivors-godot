// Read-only player profile assembled from server-owned account and match data.
export async function getPlayerProfile(env, userId) {
  if (!env?.DB || typeof userId !== "string" || !userId) {
    throw Object.assign(new Error("Profile service is unavailable."), { code: "DATABASE_UNAVAILABLE", status: 503 });
  }
  const [username, stats, loadout] = await Promise.all([
    env.DB.prepare("SELECT username FROM player_usernames WHERE user_id = ? LIMIT 1").bind(userId).first(),
    env.DB.prepare(
      "SELECT COUNT(*) AS matchesPlayed, COALESCE(SUM(winner), 0) AS victories, COALESCE(SUM(kills), 0) AS totalKills, COALESCE(SUM(damage_dealt), 0) AS totalDamage, COALESCE(MAX(CASE WHEN winner = 1 THEN 1 ELSE 0 END), 0) AS hasVictory, MIN(placement) AS bestPlacement FROM verified_match_results WHERE user_id = ?"
    ).bind(userId).first(),
    env.DB.prepare(
      "SELECT l.character_id AS characterId, l.pet_id AS petId FROM player_collection_loadouts l WHERE l.user_id = ? LIMIT 1"
    ).bind(userId).first()
  ]);
  const values = stats || {};
  return {
    username: username?.username || "PLAYER",
    stats: {
      matchesPlayed: Number(values.matchesPlayed) || 0,
      victories: Number(values.victories) || 0,
      totalKills: Number(values.totalKills) || 0,
      totalDamage: Math.round(Number(values.totalDamage) || 0),
      bestPlacement: values.bestPlacement == null ? 0 : Number(values.bestPlacement)
    },
    equipped: {
      characterId: loadout?.characterId || "kael_vanguard",
      petId: loadout?.petId || null
    }
  };
}
