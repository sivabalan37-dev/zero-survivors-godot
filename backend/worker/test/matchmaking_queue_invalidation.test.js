import test from "node:test";
import assert from "node:assert/strict";
import {
  invalidateMatchmakingQueues,
  invalidateSquadQueueTickets
} from "../src/matchmaking_queue_invalidation.js";

function makeEnv({ roster = [], failWhen = null } = {}) {
  const calls = [];
  const env = {
    MATCHMAKERS: {
      idFromName(name) { return name; },
      get(name) {
        return {
          async fetch(url, init) {
            const body = JSON.parse(init.body);
            calls.push({ name, url, body });
            if (failWhen && failWhen(name, body)) {
              return new Response(JSON.stringify({ ok: false }), { status: 503 });
            }
            return new Response(JSON.stringify({ ok: true, ticket: null }), {
              status: 200,
              headers: { "content-type": "application/json" }
            });
          }
        };
      }
    },
    DB: {
      prepare(sql) {
        return {
          bind(squadId) {
            return {
              async all() {
                assert.match(sql, /FROM player_squad_members/);
                assert.equal(squadId, "sqd_alpha");
                return { results: roster.map((userId) => ({ userId })) };
              }
            };
          }
        };
      }
    }
  };
  return { env, calls };
}

test("invalidates all mode-region queues for current and departing squad members", async () => {
  const { env, calls } = makeEnv({ roster: ["uid-a", "uid-b"] });
  const result = await invalidateSquadQueueTickets(env, "sqd_alpha", ["uid-left", "uid-a"]);

  assert.equal(result.checked, 27);
  assert.equal(calls.length, 27);
  assert.equal(new Set(calls.map((call) => call.body.playerId)).size, 3);
  assert.deepEqual(
    [...new Set(calls.map((call) => call.name))].sort(),
    [
      "asia:duo", "asia:solo", "asia:squad",
      "europe:duo", "europe:solo", "europe:squad",
      "north-america:duo", "north-america:solo", "north-america:squad"
    ]
  );
  assert.equal(calls.every((call) => call.url === "https://matchmaker/leave"), true);
});

test("deduplicates player IDs and safely skips when matchmaking is not configured", async () => {
  const { env, calls } = makeEnv();
  assert.deepEqual(await invalidateMatchmakingQueues(env, ["uid-a", "uid-a"]), { checked: 9 });
  assert.equal(calls.length, 9);

  const disabledEnv = { DB: env.DB };
  assert.deepEqual(await invalidateMatchmakingQueues(disabledEnv, ["uid-a"]), { checked: 0 });
});

test("reports a retryable error if any queue cannot be invalidated", async () => {
  const { env, calls } = makeEnv({
    roster: ["uid-a"],
    failWhen: (name, body) => name === "asia:squad" && body.playerId === "uid-a"
  });

  await assert.rejects(
    invalidateSquadQueueTickets(env, "sqd_alpha"),
    (error) => error.code === "MATCH_QUEUE_SYNC_FAILED" && error.status === 503
  );
  assert.equal(calls.length, 9);
});
