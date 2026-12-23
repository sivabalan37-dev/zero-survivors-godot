import test from "node:test";
import assert from "node:assert/strict";
import worker, { signSessionToken } from "../src/index.js";

const secret = "test-only-session-signing-secret-with-32-bytes-min";
const matchId = "zs_0123456789abcdefabcd";
const instanceId = "zsi_0123456789abcdefabcd";

function makeTicket(playerId = "firebase-user-001", overrides = {}) {
  return {
    ticketId: "ticket-12345678",
    playerId,
    mode: "solo",
    region: "asia",
    status: "matched",
    matchId,
    teamId: matchId + "_team_01",
    teamIndex: 1,
    teamPosition: 1,
    teamSize: 1,
    teamCapacity: 1,
    teamIsPartial: false,
    instance: {
      instanceId,
      mapId: "veyra_island",
      mapVersion: "greybox-220-v1",
      runtimeStatus: "not_provisioned"
    },
    team: {
      teamId: matchId + "_team_01",
      teamIndex: 1,
      teamPosition: 1,
      teamSize: 1,
      teamCapacity: 1
    },
    spawn: {
      zoneId: "spawn_01",
      position: { x: 12, y: 1.2, z: -24 },
      rotationY: 0
    },
    ...overrides
  };
}

function makeEnv(ticket) {
  const calls = { matcherPath: "", authorization: null };
  const matchStub = {
    async fetch(url) {
      calls.matcherPath = String(url);
      return Response.json({ ok: true, ticket });
    }
  };
  const instanceStub = {
    async fetch(_url, options) {
      calls.authorization = JSON.parse(options.body);
      return Response.json({ ok: true, authorized: true });
    }
  };
  return {
    calls,
    env: {
      SESSION_SIGNING_SECRET: secret,
      MATCHMAKERS: {
        idFromName: (name) => name,
        get: () => matchStub
      },
      MATCH_INSTANCES: {
        idFromName: (name) => name,
        get: () => instanceStub
      }
    }
  };
}

async function requestConnect(ticket, uid = "firebase-user-001") {
  const token = await signSessionToken(uid, secret);
  const { env, calls } = makeEnv(ticket);
  const response = await worker.fetch(new Request(
    "https://game.example/v1/matches/" + matchId + "/connect",
    {
      method: "POST",
      headers: {
        authorization: "Bearer " + token,
        "content-type": "application/json"
      },
      body: JSON.stringify({ mode: "solo", region: "asia" })
    }
  ), env);
  return { response, calls };
}

test("issues a short-lived single-use instance grant only for the signed-in matched player", async () => {
  const { response, calls } = await requestConnect(makeTicket());
  const payload = await response.json();

  assert.equal(response.status, 201);
  assert.equal(payload.ok, true);
  assert.equal(payload.matchId, matchId);
  assert.equal(payload.instanceId, instanceId);
  assert.match(payload.connectUrl, /^wss:\/\/game\.example\/v1\/instances\//);
  const grant = new URL(payload.connectUrl).searchParams.get("grant");
  assert.match(grant, /^[A-Za-z0-9_-]{43}$/);
  assert.equal(calls.authorization.playerId, "firebase-user-001");
  assert.equal(calls.authorization.instanceId, instanceId);
  assert.equal(calls.authorization.matchId, matchId);
  assert.equal(calls.authorization.grantHash.length, 43);
  assert.equal(Object.hasOwn(calls.authorization, "grant"), false);
  assert.equal(calls.matcherPath.includes("firebase-user-001"), true);
});

test("rejects a ticket belonging to a different signed-in player", async () => {
  const { response, calls } = await requestConnect(makeTicket("another-player"));
  const payload = await response.json();
  assert.equal(response.status, 409);
  assert.equal(payload.code, "MATCH_ASSIGNMENT_NOT_FOUND");
  assert.equal(calls.authorization, null);
});

test("rejects a matched ticket for another match ID", async () => {
  const { response, calls } = await requestConnect(makeTicket("firebase-user-001", {
    matchId: "zs_fedcba9876543210abcd"
  }));
  const payload = await response.json();
  assert.equal(response.status, 409);
  assert.equal(payload.code, "MATCH_ASSIGNMENT_NOT_FOUND");
  assert.equal(calls.authorization, null);
});

test("requires a valid signed game session before issuing a connection grant", async () => {
  const { env, calls } = makeEnv(makeTicket());
  const response = await worker.fetch(new Request(
    "https://game.example/v1/matches/" + matchId + "/connect",
    {
      method: "POST",
      headers: { "content-type": "application/json" },
      body: JSON.stringify({ mode: "solo", region: "asia" })
    }
  ), env);
  const payload = await response.json();
  assert.equal(response.status, 401);
  assert.equal(payload.code, "AUTH_REQUIRED");
  assert.equal(calls.authorization, null);
});
