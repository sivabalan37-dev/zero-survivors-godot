import test from "node:test";
import assert from "node:assert/strict";
import { getPlayerProfile } from "../src/player_profile.js";

function makeEnv({ matchesPlayed = 0, victories = 0, totalKills = 0 } = {}) {
  return {
    DB: {
      prepare(sql) {
        return {
          bind() {
            return {
              async first() {
                if (sql.includes("player_usernames")) return { username: "TEST_PLAYER" };
                if (sql.includes("verified_match_results")) {
                  return { matchesPlayed, victories, totalKills, totalDamage: 0, bestPlacement: null };
                }
                if (sql.includes("player_collection_loadouts")) return { characterId: "kael_vanguard", petId: null };
                return null;
              }
            };
          }
        };
      }
    }
  };
}

test("profile derives level and XP from verified match totals", async () => {
  const profile = await getPlayerProfile(makeEnv({ matchesPlayed: 3, victories: 1, totalKills: 4 }), "uid-1");
  assert.deepEqual(profile.progression, { level: 2, xp: 0, xpToNextLevel: 500, totalXp: 500 });
});

test("profile starts at level one with no match XP", async () => {
  const profile = await getPlayerProfile(makeEnv(), "uid-2");
  assert.deepEqual(profile.progression, { level: 1, xp: 0, xpToNextLevel: 500, totalXp: 0 });
});

test("profile rejects missing database", async () => {
  await assert.rejects(() => getPlayerProfile({}, "uid-3"), /Profile service is unavailable/);
});
