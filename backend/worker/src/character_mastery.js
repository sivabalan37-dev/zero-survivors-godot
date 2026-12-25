// Mastery progress is derived only from XP in the verified match ledger.
export const CHARACTER_MASTERY_XP_PER_LEVEL = 500;

export function masteryXpForVerifiedMatch(row) {
  if (!row || !Number.isSafeInteger(row.kills) || row.kills < 0) return 0;
  const placementBonus = Number.isSafeInteger(row.placement) && row.placement === 1 ? 50 : 0;
  const victoryBonus = row.winner === true ? 100 : 0;
  return 100 + row.kills * 25 + placementBonus + victoryBonus;
}

export function characterMasteryProgress(totalXp) {
  const safeXp = Number.isSafeInteger(totalXp) ? Math.max(0, totalXp) : 0;
  const level = Math.floor(safeXp / CHARACTER_MASTERY_XP_PER_LEVEL) + 1;
  const xp = safeXp % CHARACTER_MASTERY_XP_PER_LEVEL;
  return {
    abilityLevel: level,
    abilityXp: xp,
    abilityXpToNextLevel: CHARACTER_MASTERY_XP_PER_LEVEL,
    abilityTotalXp: safeXp
  };
}
