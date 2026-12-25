// Server-owned mission definitions. Progress is derived only from verified match results.
// Rewards are credited through an idempotent D1 batch; the client never supplies reward amounts.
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
  const earliestStart = Math.min(dayStart, weekStart);
  const rows = await env.DB.prepare(
    "SELECT match_id AS matchId, placement, damage_dealt AS damageDealt, survival_seconds AS survivalSeconds, completed_at AS completedAt FROM verified_match_results WHERE user_id = ? AND completed_at >= ? ORDER BY completed_at"
  ).bind(userId, earliestStart).all();

  const results = rows.results || [];
  const dayResults = results.filter((row) => Number(row.completedAt) >= dayStart);
  const weekResults = results.filter((row) => Number(row.completedAt) >= weekStart);
  const metrics = {
    daily_matches_completed: dayResults.length,
    daily_survival_seconds: dayResults.reduce((max, row) => Math.max(max, Number(row.survivalSeconds) || 0), 0),
    daily_damage_dealt: dayResults.reduce((sum, row) => sum + (Number(row.damageDealt) || 0), 0),
    weekly_top_five_finishes: weekResults.filter((row) => Number(row.placement) <= 5).length,
    weekly_matches_completed: weekResults.length
  };

  const dailyPeriod = new Date(dayStart).toISOString().slice(0, 10);
  const date = new Date(weekStart);
  const weekPeriod = date.getUTCFullYear() + "-W" + String(Math.ceil((((weekStart - Date.UTC(date.getUTCFullYear(), 0, 1)) / 86400000) + new Date(Date.UTC(date.getUTCFullYear(), 0, 1)).getUTCDay() + 1) / 7)).padStart(2, "0");
  const claimRows = await env.DB.prepare(
    "SELECT mission_id AS missionId, period_key AS periodKey FROM player_mission_claims WHERE user_id = ? AND period_key IN (?, ?)"
  ).bind(userId, dailyPeriod, weekPeriod).all();
  const claimed = new Set((claimRows.results || []).map((row) => row.missionId + ":" + row.periodKey));

  return {
    progressEnabled: true,
    progressMessage: "Progress and eligibility are calculated from completed, server-verified matches.",
    missions: MISSIONS.map((mission) => {
      const metricKey = mission.category + "_" + mission.metric;
      const rawProgress = Number(metrics[metricKey]) || 0;
      const progress = Math.min(mission.target, Math.max(0, Math.floor(rawProgress * 10) / 10));
      const periodKey = mission.category === "daily" ? dailyPeriod : weekPeriod;
      const alreadyClaimed = claimed.has(mission.id + ":" + periodKey);
      return {
        ...mission,
        progress,
        completed: progress >= mission.target,
        claimable: progress >= mission.target && !alreadyClaimed,
        claimed: alreadyClaimed,
        periodKey
      };
    })
  };
}


export async function claimMissionReward(env, userId, missionId, now = Date.now()) {
  if (!env?.DB) throw Object.assign(new Error("Mission service is unavailable."), { code: "DATABASE_UNAVAILABLE", status: 503 });
  if (typeof missionId !== "string" || !/^[a-z0-9_]{3,48}$/.test(missionId)) {
    throw Object.assign(new Error("Choose a valid mission."), { code: "INVALID_MISSION", status: 400 });
  }
  const catalog = await getMissionCatalog(env, userId, now);
  const mission = catalog.missions.find((entry) => entry.id === missionId);
  if (!mission) throw Object.assign(new Error("Mission not found."), { code: "MISSION_NOT_FOUND", status: 404 });
  if (mission.claimed) {
    const previous = await env.DB.prepare(
      "SELECT transaction_id AS transactionId, balance_after AS balanceAfter FROM currency_transactions WHERE user_id = ? AND reference_id = ? AND reason = 'system_grant' ORDER BY created_at DESC LIMIT 1"
    ).bind(userId, "mission:" + missionId + ":" + mission.periodKey).first();
    return { replayed: true, claimed: true, missionId, rewardGoldCoins: mission.rewardGoldCoins, transaction: previous || null };
  }
  if (!mission.completed) throw Object.assign(new Error("Complete this mission before claiming its reward."), { code: "MISSION_NOT_COMPLETE", status: 409 });

  const transactionSeed = userId + "|" + missionId + "|" + mission.periodKey;
  const digest = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(transactionSeed));
  const transactionId = "mission_" + [...new Uint8Array(digest)].map((byte) => byte.toString(16).padStart(2, "0")).join("");
  const idempotencyKey = "mission_" + transactionId.slice(8);
  const nowSeconds = Math.floor(now / 1000);
  await env.DB.prepare(
    "INSERT OR IGNORE INTO player_wallets (user_id, diamonds, gold_coins, updated_at) VALUES (?, 0, 0, ?)"
  ).bind(userId, nowSeconds).run();

  try {
    const batch = await env.DB.batch([
      env.DB.prepare(
        "INSERT OR IGNORE INTO player_mission_claims (user_id, mission_id, period_key, reward_gold_coins, transaction_id, claimed_at) VALUES (?, ?, ?, ?, ?, ?)"
      ).bind(userId, missionId, mission.periodKey, mission.rewardGoldCoins, transactionId, now),
      env.DB.prepare(
        "UPDATE player_wallets SET gold_coins = gold_coins + ?, updated_at = ? WHERE user_id = ? AND changes() = 1"
      ).bind(mission.rewardGoldCoins, nowSeconds, userId),
      env.DB.prepare(
        "INSERT INTO currency_transactions (transaction_id, user_id, currency, amount_delta, balance_after, reason, reference_id, idempotency_key, created_at) SELECT ?, ?, 'gold_coins', ?, gold_coins, 'system_grant', ?, ?, ? FROM player_wallets WHERE user_id = ? AND changes() = 1"
      ).bind(transactionId, userId, mission.rewardGoldCoins, "mission:" + missionId + ":" + mission.periodKey, idempotencyKey, nowSeconds, userId)
    ]);
    const transaction = await env.DB.prepare(
      "SELECT transaction_id AS transactionId, balance_after AS balanceAfter FROM currency_transactions WHERE transaction_id = ? AND user_id = ? LIMIT 1"
    ).bind(transactionId, userId).first();
    if (transaction) {
      return { replayed: false, claimed: true, missionId, rewardGoldCoins: mission.rewardGoldCoins, transaction };
    }
    const existingClaim = await env.DB.prepare(
      "SELECT transaction_id FROM player_mission_claims WHERE user_id = ? AND mission_id = ? AND period_key = ? LIMIT 1"
    ).bind(userId, missionId, mission.periodKey).first();
    if (existingClaim) {
      const existingTransaction = await env.DB.prepare(
        "SELECT transaction_id AS transactionId, balance_after AS balanceAfter FROM currency_transactions WHERE transaction_id = ? AND user_id = ? LIMIT 1"
      ).bind(existingClaim.transaction_id, userId).first();
      if (existingTransaction) return { replayed: true, claimed: true, missionId, rewardGoldCoins: mission.rewardGoldCoins, transaction: existingTransaction };
    }
    throw Object.assign(new Error("The reward could not be credited. Please refresh and try again."), { code: "MISSION_CLAIM_FAILED", status: 503 });
  } catch (error) {
    if (error?.code) throw error;
    const replay = await env.DB.prepare(
      "SELECT transaction_id AS transactionId, balance_after AS balanceAfter FROM currency_transactions WHERE transaction_id = ? AND user_id = ? LIMIT 1"
    ).bind(transactionId, userId).first();
    if (replay) return { replayed: true, claimed: true, missionId, rewardGoldCoins: mission.rewardGoldCoins, transaction: replay };
    throw Object.assign(new Error("The reward could not be credited. Please try again."), { code: "MISSION_CLAIM_FAILED", status: 503 });
  }
}
