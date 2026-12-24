// Server-owned mission definitions. Progress and rewards are intentionally not
// client-writable; they will be enabled only after authoritative match settlement.
const MISSIONS = Object.freeze([
  { id: "daily_play_one", title: "First Deployment", description: "Complete one match.", category: "daily", metric: "matches_completed", target: 1, rewardGoldCoins: 100 },
  { id: "daily_survive_300", title: "Hold the Line", description: "Survive for five minutes in a match.", category: "daily", metric: "survival_seconds", target: 300, rewardGoldCoins: 150 },
  { id: "daily_damage_500", title: "Focused Pressure", description: "Deal 500 damage in matches.", category: "daily", metric: "damage_dealt", target: 500, rewardGoldCoins: 125 },
  { id: "weekly_top_five", title: "Last Five", description: "Finish in the top five three times.", category: "weekly", metric: "top_five_finishes", target: 3, rewardGoldCoins: 500 },
  { id: "weekly_play_ten", title: "Island Regular", description: "Complete ten matches.", category: "weekly", metric: "matches_completed", target: 10, rewardGoldCoins: 400 }
]);

export function getMissionCatalog() {
  return {
    progressEnabled: false,
    progressMessage: "Mission progress will activate after verified match results are connected.",
    missions: MISSIONS.map((mission) => ({ ...mission, progress: 0, completed: false, claimable: false }))
  };
}
