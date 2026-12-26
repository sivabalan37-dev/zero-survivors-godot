import test from "node:test";
import assert from "node:assert/strict";
import { getSquadOverview } from "../src/squads.js";

function makeEnv() {
  return {
    DB: {
      prepare(sql) {
        return {
          bind(...values) {
            return {
              async first() {
                if (sql.includes("FROM player_squad_members m JOIN player_squads")) {
                  return { squadId: "sqd_test", leaderUserId: "uid-a" };
                }
                if (sql.includes("player_collection_loadouts")) {
                  return values[0] === "uid-b"
                    ? { characterId: "nyra_flux" }
                    : { characterId: "kael_vanguard" };
                }
                return null;
              },
              async all() {
                if (sql.includes("FROM player_squad_members m JOIN player_usernames")) {
                  return { results: [
                    { userId: "uid-a", username: "ALPHA", ready: 1, online: 1, isLeader: 1, isSelf: 1 },
                    { userId: "uid-b", username: "BRAVO", ready: 0, online: 0, isLeader: 0, isSelf: 0 }
                  ] };
                }
                if (sql.includes("player_equipped_royale_emote_slots")) {
                  return { results: values[0] === "uid-b"
                    ? [{ slot: 3, emoteId: "royale_diamond_salute" }]
                    : [{ slot: 1, emoteId: "royale_lucky_wave" }] };
                }
                return { results: [] };
              }
            };
          }
        };
      }
    }
  };
}

test("squad overview shares each member's server-owned character and emote slots", async () => {
  const result = await getSquadOverview(makeEnv(), "uid-a");
  assert.equal(result.squad.members.length, 2);
  assert.equal(result.squad.members[1].characterId, "nyra_flux");
  assert.deepEqual(result.squad.members[1].equippedEmotes, [
    { slot: 3, emoteId: "royale_diamond_salute" }
  ]);
  assert.equal("userId" in result.squad.members[1], false);
});
