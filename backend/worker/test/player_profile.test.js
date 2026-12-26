import test from "node:test";
import assert from "node:assert/strict";
import { getPlayerProfile } from "../src/player_profile.js";

function makeEnv({ matchesPlayed = 0, victories = 0, totalKills = 0, placementXp = 0 } = {}) {
  return {
    DB: {
      prepare(sql) {
        return {
          bind() {
            return {
              async first() {
                if (sql.includes("player_usernames")) return { username: "TEST_PLAYER" };
                if (sql.includes("verified_match_results")) {
                  return { matchesPlayed, victories, totalKills, placementXp, totalDamage: 0, bestPlacement: null };
                }
                if (sql.includes("player_collection_loadouts")) return { characterId: "kael_vanguard", petId: null };
                return null;
              },
              async all() {
                return { results: sql.includes("player_equipped_royale_emote_slots")
                  ? [{ slot: 2, emoteId: "royale_lucky_wave" }]
                  : [] };
              }
            };
          }
        };
      }
    }
  };
}

test("profile derives level and XP from verified match totals", async () => {
  const profile = await getPlayerProfile(makeEnv({ matchesPlayed: 3, victories: 1, totalKills: 4, placementXp: 50 }), "uid-1");
  assert.deepEqual(profile.progression, { level: 2, xp: 50, xpToNextLevel: 500, totalXp: 550 });
});

test("profile includes the verified first-place XP bonus", async () => {
  const profile = await getPlayerProfile(makeEnv({ matchesPlayed: 1, placementXp: 50 }), "uid-placement");
  assert.deepEqual(profile.progression, { level: 1, xp: 150, xpToNextLevel: 500, totalXp: 150 });
});

test("profile starts at level one with no match XP", async () => {
  const profile = await getPlayerProfile(makeEnv(), "uid-2");
  assert.deepEqual(profile.progression, { level: 1, xp: 0, xpToNextLevel: 500, totalXp: 0 });
});

test("profile rejects missing database", async () => {
  await assert.rejects(() => getPlayerProfile({}, "uid-3"), /Profile service is unavailable/);
});

test("profile exposes server-saved equipped Royale emote slots", async () => {
  const profile = await getPlayerProfile(makeEnv(), "uid-emotes");
  assert.deepEqual(profile.equippedRoyaleEmotes, [{ slot: 2, emoteId: "royale_lucky_wave" }]);
});
