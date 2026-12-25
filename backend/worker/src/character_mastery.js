// Mastery progress is derived only from XP in the verified match ledger.
export const CHARACTER_MASTERY_XP_PER_LEVEL = 500;

// Mastery tiers are progression labels only. They do not alter combat stats.
export const CHARACTER_MASTERY_TIERS = Object.freeze([
  Object.freeze({ name: "NOVICE", minLevel: 1 }),
  Object.freeze({ name: "SKILLED", minLevel: 5 }),
  Object.freeze({ name: "EXPERT", minLevel: 10 }),
  Object.freeze({ name: "ELITE", minLevel: 15 })
]);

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
  let tier = CHARACTER_MASTERY_TIERS[0];
  for (const candidate of CHARACTER_MASTERY_TIERS) {
    if (level >= candidate.minLevel) tier = candidate;
  }
  const nextTier = CHARACTER_MASTERY_TIERS.find((candidate) => candidate.minLevel > level) || null;
  return {
    abilityLevel: level,
    abilityXp: xp,
    abilityXpToNextLevel: CHARACTER_MASTERY_XP_PER_LEVEL,
    abilityTotalXp: safeXp,
    abilityTier: tier.name,
    abilityLevelsToNextTier: nextTier ? nextTier.minLevel - level : 0,
    abilityTierMaxed: nextTier === null
  };
}
