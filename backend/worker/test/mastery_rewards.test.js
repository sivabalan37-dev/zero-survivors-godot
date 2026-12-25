import test from "node:test";
import assert from "node:assert/strict";
import { MASTERY_REWARD_CATALOG } from "../src/mastery_rewards.js";

test("every five-level milestone has a unique cosmetic reward", () => {
  const levels = Object.keys(MASTERY_REWARD_CATALOG).map(Number);
  assert.equal(levels.length, 20);
  assert.deepEqual(levels, Array.from({ length: 20 }, (_, index) => (index + 1) * 5));
  const ids = Object.values(MASTERY_REWARD_CATALOG).map((reward) => reward.rewardId);
  assert.equal(new Set(ids).size, ids.length);
});

test("mastery cosmetic reward slots are cosmetic-only categories", () => {
  assert.equal(MASTERY_REWARD_CATALOG[5].rewardType, "skill_aura_bright");
  assert.equal(MASTERY_REWARD_CATALOG[10].rewardType, "skill_aura_radiant");
  assert.equal(MASTERY_REWARD_CATALOG[15].rewardType, "skill_aura_prismatic");
  assert.equal(MASTERY_REWARD_CATALOG[20].rewardType, "profile_frame");
  assert.equal(MASTERY_REWARD_CATALOG[30].rewardType, "profile_title");
  assert.equal(MASTERY_REWARD_CATALOG[25].rewardType, "profile_badge");
});
