import test from "node:test";
import assert from "node:assert/strict";
import { ROYALE_EMOTE_TRACKS } from "../src/royale_emote_catalog.js";
import {
  claimRoyaleEmote,
  equipRoyaleEmote,
  getRoyaleEmoteProgress
} from "../src/royale_emotes.js";

class FakeRoyaleDb {
  constructor(matchesPlayed = 0) {
    this.matchesPlayed = matchesPlayed;
    this.claims = new Map();
    this.equippedEmoteId = "";
    this.equippedAt = 0;
    this.equippedSlots = new Map();
  }

  prepare(sql) {
    const db = this;
    let params = [];
    return {
      bind(...values) {
        params = values;
        return this;
      },
      async first() {
        if (sql.includes("COUNT(*) AS matchesPlayed")) {
          return { matchesPlayed: db.matchesPlayed };
        }
        if (sql.includes("FROM player_royale_emote_claims")) {
          const key = sql.includes("track_id = ?") ? params[1] : [...db.claims.values()].find((row) => row.emoteId === params[1])?.trackId;
          const row = key ? db.claims.get(key) : null;
          return row ? { emoteId: row.emoteId, claimedAt: row.claimedAt, owned: 1 } : null;
        }
        if (sql.includes("FROM player_equipped_royale_emote_slots")) {
          if (sql.includes("AND emote_id = ?")) {
            const row = [...db.equippedSlots.values()].find((entry) => entry.emoteId === params[1]);
            return row ? { slot: row.slot } : null;
          }
          const row = [...db.equippedSlots.values()].find((entry) => entry.slot === params[1]);
          return row || null;
        }
        return null;
      },
      async all() {
        if (sql.includes("FROM player_royale_emote_claims")) {
          return { results: [...db.claims.values()].map((row) => ({
            trackId: row.trackId, emoteId: row.emoteId, claimedAt: row.claimedAt
          })) };
        }
        if (sql.includes("FROM player_equipped_royale_emote_slots")) {
          return { results: [...db.equippedSlots.values()] };
        }
        return { results: [] };
      },
      async run() {
        if (sql.includes("INSERT OR IGNORE INTO player_royale_emote_claims")) {
          const [userId, trackId, emoteId, matches, claimedAt] = params;
          if (!db.claims.has(trackId)) {
            db.claims.set(trackId, { userId, trackId, emoteId, matches, claimedAt });
            return { meta: { changes: 1 } };
          }
          return { meta: { changes: 0 } };
        }
        if (sql.includes("INSERT INTO player_equipped_royale_emote_slots")) {
          const [userId, slot, emoteId, equippedAt] = params;
          db.equippedSlots.set(slot, { slot, emoteId, equippedAt });
          if (slot === 1) db.equippedEmoteId = emoteId;
          db.equippedAt = equippedAt;
          return { meta: { changes: 1 } };
        }
        return { meta: { changes: 0 } };
      }
    };
  }
}

function makeEnv(matchesPlayed) {
  return { DB: new FakeRoyaleDb(matchesPlayed) };
}

test("Royale rewards are fixed, free progression unlocks with unique original emote IDs", () => {
  assert.deepEqual(ROYALE_EMOTE_TRACKS.map((track) => track.trackId), ["lucky_royale", "diamond_royale"]);
  assert.deepEqual(ROYALE_EMOTE_TRACKS.map((track) => track.requiredMatches), [3, 8]);
  const emoteIds = ROYALE_EMOTE_TRACKS.map((track) => track.emoteId);
  assert.equal(new Set(emoteIds).size, 2);
  assert.ok(ROYALE_EMOTE_TRACKS.every((track) => !("price" in track) && !("spinCost" in track)));
});

test("Lucky Royale emote cannot be claimed before three verified matches", async () => {
  const env = makeEnv(2);
  await assert.rejects(
    claimRoyaleEmote(env, "player-1", { trackId: "lucky_royale" }),
    (error) => error.code === "ROYALE_EMOTE_LOCKED" && error.status === 403
  );
  assert.equal(env.DB.claims.size, 0);
});

test("Lucky Royale emote is guaranteed after three verified matches and claim replay is idempotent", async () => {
  const env = makeEnv(3);
  const first = await claimRoyaleEmote(env, "player-1", { trackId: "lucky_royale" });
  const replay = await claimRoyaleEmote(env, "player-1", { trackId: "lucky_royale" });
  assert.equal(first.emoteId, "royale_lucky_wave");
  assert.equal(first.alreadyClaimed, false);
  assert.equal(replay.alreadyClaimed, true);
  assert.equal(env.DB.claims.size, 1);
});

test("Diamond Royale emote needs eight verified matches and equips only after claim", async () => {
  const env = makeEnv(7);
  await assert.rejects(
    claimRoyaleEmote(env, "player-2", { trackId: "diamond_royale" }),
    (error) => error.code === "ROYALE_EMOTE_LOCKED"
  );
  await assert.rejects(
    equipRoyaleEmote(env, "player-2", { emoteId: "royale_diamond_salute", slot: 1 }),
    (error) => error.code === "ROYALE_EMOTE_NOT_OWNED"
  );

  env.DB.matchesPlayed = 8;
  const claim = await claimRoyaleEmote(env, "player-2", { trackId: "diamond_royale" });
  assert.equal(claim.emoteId, "royale_diamond_salute");
  const equipped = await equipRoyaleEmote(env, "player-2", { emoteId: "royale_diamond_salute", slot: 1 });
  assert.equal(equipped.emoteId, "royale_diamond_salute");
  assert.equal(env.DB.equippedEmoteId, "royale_diamond_salute");
});

test("progress returns verified match count, guaranteed claim status and equipped emote", async () => {
  const env = makeEnv(4);
  await claimRoyaleEmote(env, "player-3", { trackId: "lucky_royale" });
  await equipRoyaleEmote(env, "player-3", { emoteId: "royale_lucky_wave", slot: 1 });
  const progress = await getRoyaleEmoteProgress(env, "player-3");
  assert.equal(progress.verifiedMatchesPlayed, 4);
  assert.equal(progress.equippedEmoteId, "royale_lucky_wave");
  assert.equal(progress.tracks.find((track) => track.trackId === "lucky_royale").claimed, true);
  assert.equal(progress.tracks.find((track) => track.trackId === "diamond_royale").claimed, false);
});

test("invalid Royale track and unowned emote IDs are rejected", async () => {
  const env = makeEnv(100);
  await assert.rejects(
    claimRoyaleEmote(env, "player-4", { trackId: "random_spin" }),
    (error) => error.code === "INVALID_ROYALE_TRACK"
  );
  await assert.rejects(
    equipRoyaleEmote(env, "player-4", { emoteId: "not_an_emote" }),
    (error) => error.code === "INVALID_ROYALE_EMOTE"
  );
});


test("four-slot loadout keeps emotes in distinct slots and rejects duplicate assignments", async () => {
  const env = makeEnv(8);
  await claimRoyaleEmote(env, "player-slots", { trackId: "lucky_royale" });
  await claimRoyaleEmote(env, "player-slots", { trackId: "diamond_royale" });
  await equipRoyaleEmote(env, "player-slots", { emoteId: "royale_lucky_wave", slot: 1 });
  await equipRoyaleEmote(env, "player-slots", { emoteId: "royale_diamond_salute", slot: 2 });
  await assert.rejects(
    equipRoyaleEmote(env, "player-slots", { emoteId: "royale_lucky_wave", slot: 3 }),
    (error) => error.code === "ROYALE_EMOTE_ALREADY_SLOTTED" && error.status === 409
  );
  const progress = await getRoyaleEmoteProgress(env, "player-slots");
  assert.deepEqual(progress.equippedSlots.map((entry) => [entry.slot, entry.emoteId]), [
    [1, "royale_lucky_wave"], [2, "royale_diamond_salute"]
  ]);
});
