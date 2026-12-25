// Personal match history is read-only and scoped to the authenticated player.
export async function getMatchHistory(env, userId, limit = 25) {
  if (!env?.DB || typeof userId !== "string" || !userId) {
    return { historyEnabled: false, matches: [], message: "Match history is temporarily unavailable." };
  }
  const safeLimit = Math.max(1, Math.min(50, Number.isSafeInteger(Number(limit)) ? Number(limit) : 25));
  const result = await env.DB.prepare(
    "SELECT match_id AS matchId, placement, kills, damage_dealt AS damageDealt, survival_seconds AS survivalSeconds, winner, completed_at AS completedAt FROM verified_match_results WHERE user_id = ? ORDER BY completed_at DESC LIMIT ?"
  ).bind(userId, safeLimit).all();
  const matches = (result.results || []).map((row) => ({
    matchId: String(row.matchId),
    placement: Number(row.placement) || 0,
    kills: Number(row.kills) || 0,
    damageDealt: Number(row.damageDealt) || 0,
    survivalSeconds: Number(row.survivalSeconds) || 0,
    winner: Number(row.winner) === 1,
    completedAt: Number(row.completedAt) || 0
  }));
  return { historyEnabled: true, matches, message: "Showing your latest server-verified matches." };
}
