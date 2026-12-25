import test from "node:test";
import assert from "node:assert/strict";
import {
  CHARACTER_MASTERY_XP_PER_LEVEL,
  characterMasteryProgress,
  masteryXpForVerifiedMatch
} from "../src/character_mastery.js";

test("verified match mastery XP is deterministic and uses trusted result fields", () => {
  assert.equal(masteryXpForVerifiedMatch({ kills: 0, placement: 10, winner: false }), 100);
  assert.equal(masteryXpForVerifiedMatch({ kills: 2, placement: 1, winner: true }), 300);
  assert.equal(masteryXpForVerifiedMatch({ kills: -1, placement: 1, winner: true }), 0);
});

test("character mastery levels advance every 500 verified XP", () => {
  assert.deepEqual(characterMasteryProgress(0), {
    abilityLevel: 1, abilityXp: 0, abilityXpToNextLevel: CHARACTER_MASTERY_XP_PER_LEVEL,
    abilityTotalXp: 0, abilityTier: "NOVICE", abilityLevelsToNextTier: 4, abilityTierMaxed: false
  });
  assert.equal(characterMasteryProgress(625).abilityLevel, 2);
  assert.equal(characterMasteryProgress(625).abilityXp, 125);
});

test("mastery tiers unlock at the documented level thresholds", () => {
  assert.equal(characterMasteryProgress(1999).abilityTier, "NOVICE");
  assert.equal(characterMasteryProgress(2000).abilityTier, "SKILLED");
  assert.equal(characterMasteryProgress(4500).abilityTier, "EXPERT");
  assert.equal(characterMasteryProgress(7000).abilityTier, "ELITE");
  assert.equal(characterMasteryProgress(7000).abilityTierMaxed, true);
});

test("invalid XP never produces negative mastery progress", () => {
  assert.equal(characterMasteryProgress(-500).abilityTotalXp, 0);
  assert.equal(characterMasteryProgress(Number.NaN).abilityLevel, 1);
});
