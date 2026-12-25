import test from "node:test";
import assert from "node:assert/strict";
import { MASTERY_REWARD_CATALOG, claimMasteryMilestoneReward, equipMasteryCosmetic } from "../src/mastery_rewards.js";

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

test("all mastery milestones map to the intended cosmetic reward category", () => {
  for (let level = 5; level <= 100; level += 5) {
    const reward = MASTERY_REWARD_CATALOG[level];
    assert.ok(reward, `missing reward at level ${level}`);
    assert.equal(reward.rewardId, `mastery_${level}_${reward.rewardType}`);
    if (level === 5) assert.equal(reward.rewardType, "skill_aura_bright");
    else if (level === 10) assert.equal(reward.rewardType, "skill_aura_radiant");
    else if (level === 15) assert.equal(reward.rewardType, "skill_aura_prismatic");
    else if (level % 20 === 0) assert.equal(reward.rewardType, "profile_frame");
    else if (level % 10 === 0) assert.equal(reward.rewardType, "profile_title");
    else assert.equal(reward.rewardType, "profile_badge");
  }
});

test("mastery rewards are not defined for non-milestone levels", () => {
  for (const level of [0, 1, 4, 6, 9, 11, 99, 101]) {
    assert.equal(MASTERY_REWARD_CATALOG[level], undefined);
  }
});

function masteryDb(totalXp, claimedReward = null) {
  const statements = [];
  return {
    statements,
    prepare(sql) {
      const statement = {
        bind(...args) { statement.args = args; return statement; },
        async first() {
          statements.push({ sql, args: statement.args, method: "first" });
          if (sql.includes("SUM(xp_earned)")) return { totalXp };
          if (sql.includes("SELECT reward_id AS rewardId")) return claimedReward;
          return null;
        },
        async run() {
          statements.push({ sql, args: statement.args, method: "run" });
          return { meta: { changes: 1 } };
        }
      };
      return statement;
    }
  };
}

test("mastery claim rejects a milestone until verified match XP reaches its threshold", async () => {
  const DB = masteryDb(1999);
  await assert.rejects(
    claimMasteryMilestoneReward({ DB }, "player-1", {
      characterId: "kael_vanguard",
      milestoneLevel: 5
    }),
    (error) => error.code === "MASTERY_MILESTONE_LOCKED" && error.status === 403
  );
  assert.equal(DB.statements.some((entry) => entry.sql.startsWith("INSERT OR IGNORE")), false);
});

test("mastery claim confirms the exact server catalog reward after insertion", async () => {
  const reward = MASTERY_REWARD_CATALOG[5];
  const DB = masteryDb(2000, { rewardId: reward.rewardId, claimedAt: 12345 });
  const result = await claimMasteryMilestoneReward({ DB }, "player-1", {
    characterId: "kael_vanguard",
    milestoneLevel: 5
  });
  assert.equal(result.rewardId, reward.rewardId);
  assert.equal(result.rewardType, reward.rewardType);
  assert.equal(result.alreadyClaimed, false);
  assert.equal(DB.statements.some((entry) => entry.sql.startsWith("INSERT OR IGNORE")), true);
});

test("mastery claim rejects invalid character and non-milestone input before database access", async () => {
  const DB = masteryDb(100000);
  await assert.rejects(
    claimMasteryMilestoneReward({ DB }, "player-1", {
      characterId: "unknown_character",
      milestoneLevel: 5
    }),
    (error) => error.code === "INVALID_CHARACTER"
  );
  await assert.rejects(
    claimMasteryMilestoneReward({ DB }, "player-1", {
      characterId: "kael_vanguard",
      milestoneLevel: 6
    }),
    (error) => error.code === "INVALID_MILESTONE"
  );
  assert.equal(DB.statements.length, 0);
});

function equipDb(ownedRewardId = null) {
  const statements = [];
  return {
    statements,
    prepare(sql) {
      const statement = {
        bind(...args) { statement.args = args; return statement; },
        async first() {
          statements.push({ sql, args: statement.args, method: "first" });
          if (sql.includes("SELECT reward_id AS rewardId")) {
            return ownedRewardId === statement.args[1] ? { rewardId: ownedRewardId } : null;
          }
          return null;
        },
        async run() {
          statements.push({ sql, args: statement.args, method: "run" });
          return { meta: { changes: 1 } };
        }
      };
      return statement;
    }
  };
}

test("mastery cosmetic cannot be equipped until the authenticated player owns it", async () => {
  const rewardId = MASTERY_REWARD_CATALOG[5].rewardId;
  const DB = equipDb(null);
  await assert.rejects(
    equipMasteryCosmetic({ DB }, "player-1", { rewardId }),
    (error) => error.code === "MASTERY_REWARD_NOT_OWNED" && error.status === 403
  );
  assert.equal(DB.statements.some((entry) => entry.method === "run"), false);
  assert.deepEqual(DB.statements[0].args, ["player-1", rewardId]);
});

test("owned mastery aura equips into the shared skill aura slot", async () => {
  const rewardId = MASTERY_REWARD_CATALOG[5].rewardId;
  const DB = equipDb(rewardId);
  const result = await equipMasteryCosmetic({ DB }, "player-1", { rewardId });
  assert.equal(result.rewardId, rewardId);
  assert.equal(result.rewardType, "skill_aura_bright");
  assert.equal(result.slot, "skill_aura");
  const write = DB.statements.find((entry) => entry.method === "run");
  assert.ok(write);
  assert.deepEqual(write.args.slice(0, 3), ["player-1", "skill_aura", rewardId]);
});

test("mastery cosmetic equip rejects malformed reward IDs before database access", async () => {
  const DB = equipDb(null);
  await assert.rejects(
    equipMasteryCosmetic({ DB }, "player-1", { rewardId: "../admin" }),
    (error) => error.code === "INVALID_REWARD"
  );
  assert.equal(DB.statements.length, 0);
});
