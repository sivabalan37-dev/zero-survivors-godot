import test from "node:test";
import assert from "node:assert/strict";
import worker, { signSessionToken } from "../src/index.js";

const secret = "test-only-matchmaking-api-signing-secret-at-least-32-bytes";
const playerId = "firebase-player-api-001";

function makeEnv({ membership = null, members = [], matchmakerStatus = "queued" } = {}) {
  const calls = {
    matcherId: null,
    matcherUrl: null,
    matcherMethod: null,
    matcherBody: null,
    dbQueries: []
  };

  const matcher = {
    async fetch(url, options = {}) {
      calls.matcherUrl = String(url);
      calls.matcherMethod = options.method || "GET";
      calls.matcherBody = options.body ? JSON.parse(options.body) : null;
      const ticket = {
        ticketId: "ticket-api-123456",
        playerId,
        status: matchmakerStatus,
        mode: "solo",
        region: "asia",
        position: 1
      };
      return Response.json({ ok: true, ticket }, { status: 200 });
    }
  };

  const db = {
    prepare(sql) {
      return {
        bind(...values) {
          calls.dbQueries.push({ sql, values });
          return {
            async first() {
              if (sql.includes("player_squad_members") && sql.includes("player_squads")) {
                return membership;
              }
              return null;
            },
            async all() {
              if (sql.includes("SELECT user_id AS userId, ready")) {
                return { results: members };
              }
              return { results: [] };
            }
          };
        }
      };
    }
  };

  return {
    calls,
    env: {
      SESSION_SIGNING_SECRET: secret,
      MATCHMAKERS: {
        idFromName(name) {
          calls.matcherId = name;
          return name;
        },
        get() {
          return matcher;
        }
      },
      DB: db
    }
  };
}

async function dispatch(env, path, method, body, uid = playerId, withSession = true) {
  const headers = { "content-type": "application/json" };
  if (withSession) {
    headers.authorization = "Bearer " + await signSessionToken(uid, secret);
  }
  const response = await worker.fetch(new Request("https://game.example" + path, {
    method,
    headers,
    body: body === undefined ? undefined : JSON.stringify(body)
  }), env);
  return { response, payload: await response.json() };
}

test("public matchmaking queue requires a signed session and never calls the Matchmaker anonymously", async () => {
  const { env, calls } = makeEnv();
  const { response, payload } = await dispatch(
    env,
    "/v1/matchmaking/queue",
    "POST",
    { mode: "solo", region: "asia" },
    playerId,
    false
  );

  assert.equal(response.status, 401);
  assert.equal(payload.code, "AUTH_REQUIRED");
  assert.equal(calls.matcherId, null);
  assert.equal(calls.matcherUrl, null);
});

test("Solo queue binds the ticket to the signed-in UID and ignores a spoofed body player ID", async () => {
  const { env, calls } = makeEnv();
  const { response, payload } = await dispatch(env, "/v1/matchmaking/queue", "POST", {
    mode: "solo",
    region: "asia",
    playerId: "attacker-selected-player"
  });

  assert.equal(response.status, 200);
  assert.equal(payload.ok, true);
  assert.equal(calls.matcherId, "asia:solo");
  assert.equal(calls.matcherUrl, "https://matchmaker/queue");
  assert.equal(calls.matcherMethod, "POST");
  assert.equal(calls.matcherBody.playerId, playerId);
  assert.deepEqual(calls.matcherBody.playerIds, [playerId]);
  assert.equal(calls.matcherBody.mode, "solo");
  assert.equal(calls.matcherBody.region, "asia");
  assert.equal(calls.matcherBody.playerIds.includes("attacker-selected-player"), false);
});

test("party queue is submitted only by the squad leader after every member is ready", async () => {
  const members = [
    { userId: playerId, ready: 1 },
    { userId: "firebase-teammate-api-002", ready: 1 }
  ];
  const { env, calls } = makeEnv({
    membership: { squadId: "squad-api-001", leaderUserId: playerId },
    members
  });
  const { response, payload } = await dispatch(env, "/v1/matchmaking/queue", "POST", {
    mode: "duo",
    region: "europe",
    playerIds: ["attacker-selected-player"]
  });

  assert.equal(response.status, 200);
  assert.equal(payload.ok, true);
  assert.equal(calls.matcherId, "europe:duo");
  assert.equal(calls.matcherBody.playerId, playerId);
  assert.deepEqual(calls.matcherBody.playerIds, [playerId, "firebase-teammate-api-002"]);
  assert.match(calls.matcherBody.partyId, /^party_[A-Za-z0-9]{20}$/);
});

test("a non-leader cannot start party matchmaking", async () => {
  const { env, calls } = makeEnv({
    membership: { squadId: "squad-api-002", leaderUserId: "another-leader" },
    members: [{ userId: playerId, ready: 1 }]
  });
  const { response, payload } = await dispatch(env, "/v1/matchmaking/queue", "POST", {
    mode: "duo",
    region: "asia"
  });

  assert.equal(response.status, 403);
  assert.equal(payload.code, "SQUAD_LEADER_REQUIRED");
  assert.equal(calls.matcherUrl, null);
});

test("party matchmaking rejects a squad while any member is not ready", async () => {
  const { env, calls } = makeEnv({
    membership: { squadId: "squad-api-003", leaderUserId: playerId },
    members: [
      { userId: playerId, ready: 1 },
      { userId: "firebase-teammate-api-003", ready: 0 }
    ]
  });
  const { response, payload } = await dispatch(env, "/v1/matchmaking/queue", "POST", {
    mode: "duo",
    region: "asia"
  });

  assert.equal(response.status, 409);
  assert.equal(payload.code, "SQUAD_NOT_READY");
  assert.equal(calls.matcherUrl, null);
});

test("party matchmaking enforces the selected mode capacity before queueing", async () => {
  const { env, calls } = makeEnv({
    membership: { squadId: "squad-api-004", leaderUserId: playerId },
    members: [
      { userId: playerId, ready: 1 },
      { userId: "firebase-teammate-api-004", ready: 1 },
      { userId: "firebase-teammate-api-005", ready: 1 }
    ]
  });
  const { response, payload } = await dispatch(env, "/v1/matchmaking/queue", "POST", {
    mode: "duo",
    region: "asia"
  });

  assert.equal(response.status, 409);
  assert.equal(payload.code, "PARTY_TOO_LARGE");
  assert.equal(calls.matcherUrl, null);
});

test("queue status looks up only the UID from the signed session", async () => {
  const { env, calls } = makeEnv({ matchmakerStatus: "queued" });
  const { response, payload } = await dispatch(
    env,
    "/v1/matchmaking/status?mode=squad&region=north-america&playerId=attacker-selected-player",
    "GET"
  );

  assert.equal(response.status, 200);
  assert.equal(payload.ok, true);
  assert.equal(calls.matcherId, "north-america:squad");
  assert.equal(calls.matcherUrl, "https://matchmaker/status?playerId=" + encodeURIComponent(playerId));
  assert.equal(calls.matcherMethod, "GET");
  assert.equal(calls.matcherBody, null);
});

test("queue leave uses the signed-in UID instead of a body-supplied player ID", async () => {
  const { env, calls } = makeEnv({ matchmakerStatus: "cancelled" });
  const { response, payload } = await dispatch(env, "/v1/matchmaking/leave", "POST", {
    mode: "duo",
    region: "europe",
    playerId: "attacker-selected-player"
  });

  assert.equal(response.status, 200);
  assert.equal(payload.ok, true);
  assert.equal(calls.matcherId, "europe:duo");
  assert.equal(calls.matcherUrl, "https://matchmaker/leave");
  assert.equal(calls.matcherMethod, "POST");
  assert.deepEqual(calls.matcherBody, { playerId, });
});

test("public matchmaking routes reject unsupported modes and regions before calling the Matchmaker", async () => {
  const { env, calls } = makeEnv();
  const invalidMode = await dispatch(env, "/v1/matchmaking/queue", "POST", {
    mode: "trio",
    region: "asia"
  });
  assert.equal(invalidMode.response.status, 400);
  assert.equal(invalidMode.payload.code, "INVALID_MATCH_MODE");
  assert.equal(calls.matcherUrl, null);

  const invalidRegion = await dispatch(env, "/v1/matchmaking/queue", "POST", {
    mode: "solo",
    region: "moon"
  });
  assert.equal(invalidRegion.response.status, 400);
  assert.equal(invalidRegion.payload.code, "INVALID_REGION");
  assert.equal(calls.matcherUrl, null);

  const invalidStatus = await dispatch(env, "/v1/matchmaking/status?mode=solo&region=moon", "GET");
  assert.equal(invalidStatus.response.status, 400);
  assert.equal(invalidStatus.payload.code, "INVALID_QUEUE_REQUEST");
  assert.equal(calls.matcherUrl, null);
});
