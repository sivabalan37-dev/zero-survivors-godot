// Server-owned mission definitions. Progress is derived only from verified match results.
// Rewards remain disabled until the atomic claim-and-wallet transaction is implemented.
const MISSIONS = Object.freeze([
  { id: "daily_play_one", title: "First Deployment", description: "Complete one match.", category: "daily", metric: "matches_completed", target: 1, rewardGoldCoins: 100 },
  { id: "daily_survive_300", title: "Hold the Line", description: "Survive for five minutes in a match.", category: "daily", metric: "survival_seconds", target: 300, rewardGoldCoins: 150 },
  { id: "daily_damage_500", title: "Focused Pressure", description: "Deal 500 damage in matches.", category: "daily", metric: "damage_dealt", target: 500, rewardGoldCoins: 125 },
  { id: "weekly_top_five", title: "Last Five", description: "Finish in the top five three times.", category: "weekly", metric: "top_five_finishes", target: 3, rewardGoldCoins: 500 },
  { id: "weekly_play_ten", title: "Island Regular", description: "Complete ten matches.", category: "weekly", metric: "matches_completed", target: 10, rewardGoldCoins: 400 }
]);

function utcDayStart(now) {
  const date = new Date(now);
  return Date.UTC(date.getUTCFullYear(), date.getUTCMonth(), date.getUTCDate());
}

function utcWeekStart(now) {
  const dayStart = utcDayStart(now);
  const weekday = new Date(dayStart).getUTCDay();
  return dayStart - ((weekday + 6) % 7) * 86400000;
}

export async function getMissionCatalog(env, userId, now = Date.now()) {
  if (!env?.DB || typeof userId !== "string" || !userId) {
    return {
      progressEnabled: false,
      progressMessage: "Mission progress is temporarily unavailable.",
      missions: MISSIONS.map((mission) => ({ ...mission, progress: 0, completed: false, claimable: false }))
    };
  }

  const dayStart = utcDayStart(now);
  const weekStart = utcWeekStart(now);
  const earliestStart = Math.floor(Math.min(dayStart, weekStart) / 1000);
  const rows = await env.DB.prepare(
    "SELECT match_id AS matchId, placement, damage_dealt AS damageDealt, survival_seconds AS survivalSeconds, completed_at AS completedAt FROM verified_match_results WHERE user_id = ? AND completed_at >= ? ORDER BY completed_at"
  ).bind(userId, earliestStart).all();

  const results = rows.results || [];
  const dayResults = results.filter((row) => Number(row.completedAt) >= Math.floor(dayStart / 1000));
  const weekResults = results.filter((row) => Number(row.completedAt) >= Math.floor(weekStart / 1000));
  const metrics = {
    daily_matches_completed: dayResults.length,
    daily_survival_seconds: dayResults.reduce((max, row) => Math.max(max, Number(row.survivalSeconds) || 0), 0),
    daily_damage_dealt: dayResults.reduce((sum, row) => sum + (Number(row.damageDealt) || 0), 0),
    weekly_top_five_finishes: weekResults.filter((row) => Number(row.placement) <= 5).length,
    weekly_matches_completed: weekResults.length
  };

  return {
    progressEnabled: true,
    progressMessage: "Progress is calculated from completed, server-verified matches. Gold Coin claims are not active yet.",
    missions: MISSIONS.map((mission) => {
      const metricKey = mission.category + "_" + mission.metric;
      const rawProgress = Number(metrics[metricKey]) || 0;
      const progress = Math.min(mission.target, Math.max(0, Math.floor(rawProgress * 10) / 10));
      return {
        ...mission,
        progress,
        completed: progress >= mission.target,
        claimable: false
      };
    })
  };
}
