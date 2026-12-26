import test from "node:test";
import assert from "node:assert/strict";
import { createHash, webcrypto } from "node:crypto";
import { Matchmaker } from "../src/matchmaker.js";
import { MatchInstance } from "../src/match_instance.js";

class MemoryStorage {
  constructor() {
    this.data = new Map();
    this.tail = Promise.resolve();
    this.alarmTime = null;
  }

  async get(key) {
    const value = this.data.get(key);
    return value === undefined ? undefined : structuredClone(value);
  }

  async put(key, value) {
    this.data.set(key, structuredClone(value));
  }

  async delete(key) {
    return this.data.delete(key);
  }

  async list({ prefix = "", limit = 1000 } = {}) {
    return new Map(
      [...this.data.entries()]
        .filter(([key]) => key.startsWith(prefix))
        .slice(0, limit)
        .map(([key, value]) => [key, structuredClone(value)])
    );
  }

  async transaction(callback) {
    const run = this.tail.then(async () => {
      const working = new Map(
        [...this.data.entries()].map(([key, value]) => [key, structuredClone(value)])
      );
      const txn = {
        get: async (key) => {
          const value = working.get(key);
          return value === undefined ? undefined : structuredClone(value);
        },
        put: async (key, value) => {
          working.set(key, structuredClone(value));
        },
        delete: async (key) => working.delete(key),
        list: async ({ prefix = "", limit = 1000 } = {}) => new Map(
          [...working.entries()]
            .filter(([key]) => key.startsWith(prefix))
            .slice(0, limit)
            .map(([key, value]) => [key, structuredClone(value)])
        )
      };
      const result = await callback(txn);
      this.data = working;
      return result;
    });
    this.tail = run.catch(() => {});
    return run;
  }

  async setAlarm(time) {
    this.alarmTime = time;
  }

  async getAlarm() {
    return this.alarmTime;
  }

  async deleteAlarm() {
    this.alarmTime = null;
  }
}

class MockSocket {
  constructor() {
    this.sent = [];
    this.attachment = null;
    this.closed = null;
  }

  send(raw) {
    this.sent.push(raw);
  }

  serializeAttachment(value) {
    this.attachment = structuredClone(value);
  }

  deserializeAttachment() {
    return this.attachment ? structuredClone(this.attachment) : null;
  }

  close(code, reason) {
    this.closed = { code, reason };
  }
}

class MockWebSocketPair {
  constructor() {
    this[0] = new MockSocket();
    this[1] = new MockSocket();
  }
}

async function sendMatchmaker(matchmaker, path, method, body) {
  return matchmaker.fetch(new Request("https://matchmaker" + path, {
    method,
    headers: body ? { "content-type": "application/json" } : {},
    body: body ? JSON.stringify(body) : undefined
  }));
}

async function getTicket(matchmaker, playerId) {
  const response = await sendMatchmaker(
    matchmaker,
    "/status?playerId=" + encodeURIComponent(playerId),
    "GET"
  );
  assert.equal(response.status, 200);
  const result = await response.json();
  assert.equal(result.ok, true);
  return result.ticket;
}

function makeGrant(label) {
  const grant = label.padEnd(43, "x").slice(0, 43);
  const grantHash = createHash("sha256").update(grant).digest("base64url");
  return { grant, grantHash };
}

function makeAuthorization(ticket, playerId, grantHash) {
  return {
    grantHash,
    playerId,
    playerRef: "P-" + String(ticket.ticketId).replace(/-/g, "").slice(0, 8).toUpperCase(),
    matchId: ticket.matchId,
    instanceId: ticket.instance.instanceId,
    ticketId: ticket.ticketId,
    characterId: "kael_vanguard",
    petId: "",
    team: ticket.team,
    spawn: ticket.spawn,
    expiresAt: Date.now() + 60_000
  };
}

test("matchmaking assignment admits a player and reconnect replaces the old socket safely", async () => {
  const originalCrypto = globalThis.crypto;
  const OriginalResponse = globalThis.Response;
  const originalPair = globalThis.WebSocketPair;

  // Workers support WebSocketPair and 101 upgrade Responses. Node's built-in
  // Response does not, so the test substitutes only those two platform edges.
  globalThis.crypto = webcrypto;
  globalThis.WebSocketPair = MockWebSocketPair;
  globalThis.Response = class WorkerCompatibleResponse extends OriginalResponse {
    constructor(body, init = {}) {
      if (init.status === 101) {
        return { status: 101, webSocket: init.webSocket };
      }
      super(body, init);
    }
  };

  try {
    const matchmakerStorage = new MemoryStorage();
    const matchmaker = new Matchmaker({ storage: matchmakerStorage }, {});

    // A match is assembled only after the configured 50-player queue fills.
    await Promise.all(Array.from({ length: 50 }, (_, index) =>
      sendMatchmaker(matchmaker, "/queue", "POST", {
        playerId: "flow-player-" + index,
        mode: "solo",
        region: "asia"
      })
    ));

    const playerId = "flow-player-0";
    const ticket = await getTicket(matchmaker, playerId);
    assert.equal(ticket.status, "matched");
    assert.match(ticket.matchId, /^zs_[A-Za-z0-9]{10,30}$/);
    assert.match(ticket.instance.instanceId, /^zsi_[A-Za-z0-9]{10,30}$/);
    assert.ok(ticket.team.teamId);
    assert.ok(ticket.spawn.position);

    const instanceStorage = new MemoryStorage();
    const acceptedSockets = [];
    const state = {
      storage: instanceStorage,
      acceptWebSocket(socket) {
        acceptedSockets.push(socket);
      },
      getWebSockets() {
        return acceptedSockets;
      }
    };
    const instance = new MatchInstance(state, {});

    // Reproduce the Worker authorization handoff using the exact ticket fields
    // produced by the Matchmaker.
    const firstGrant = makeGrant("first-connection-grant");
    const firstAuthorization = await instance.fetch(new Request("https://match-instance/authorize", {
      method: "POST",
      headers: { "content-type": "application/json" },
      body: JSON.stringify(makeAuthorization(ticket, playerId, firstGrant.grantHash))
    }));
    assert.equal(firstAuthorization.status, 200);
    assert.equal((await firstAuthorization.json()).authorized, true);

    const connectPath = "/v1/instances/" + ticket.instance.instanceId + "/connect?grant=" + encodeURIComponent(firstGrant.grant);
    const firstConnection = await instance.fetch(new Request("https://match-instance" + connectPath, {
      headers: { upgrade: "websocket" }
    }));
    assert.equal(firstConnection.status, 101);
    assert.equal(acceptedSockets.length, 1);

    const firstSocket = acceptedSockets[0];
    const firstAttachment = firstSocket.deserializeAttachment();
    assert.equal(firstAttachment.playerId, playerId);
    assert.ok(firstAttachment.connectionId);

    const firstWelcome = firstSocket.sent
      .map((raw) => JSON.parse(raw))
      .find((packet) => packet.type === "welcome");
    assert.ok(firstWelcome);
    assert.equal(firstWelcome.matchId, ticket.matchId);
    assert.equal(firstWelcome.instanceId, ticket.instance.instanceId);
    assert.equal(firstWelcome.mapId, "veyra_island");
    assert.equal(firstWelcome.player.playerRef, makeAuthorization(ticket, playerId, firstGrant.grantHash).playerRef);

    let health = await instance.fetch(new Request("https://match-instance/health"));
    let healthBody = await health.json();
    assert.equal(healthBody.runtimeStatus, "active");
    assert.equal(healthBody.playerCount, 1);
    assert.equal(healthBody.onlineCount, 1);

    // A second single-use grant reconnects the same player to the same instance.
    const secondGrant = makeGrant("second-connection-grant");
    const secondAuthorization = await instance.fetch(new Request("https://match-instance/authorize", {
      method: "POST",
      headers: { "content-type": "application/json" },
      body: JSON.stringify(makeAuthorization(ticket, playerId, secondGrant.grantHash))
    }));
    assert.equal(secondAuthorization.status, 200);

    const secondConnection = await instance.fetch(new Request(
      "https://match-instance" + connectPath.replace(encodeURIComponent(firstGrant.grant), encodeURIComponent(secondGrant.grant)),
      { headers: { upgrade: "websocket" } }
    ));
    assert.equal(secondConnection.status, 101);
    assert.equal(acceptedSockets.length, 2);

    const secondSocket = acceptedSockets[1];
    const secondAttachment = secondSocket.deserializeAttachment();
    assert.equal(secondAttachment.playerId, playerId);
    assert.notEqual(secondAttachment.connectionId, firstAttachment.connectionId);
    assert.equal(firstSocket.closed?.code, 4001);

    // A late close from the old socket must not mark the new connection offline.
    await instance.webSocketClose(firstSocket, 4001, "replaced by reconnect");
    const currentPlayer = await instanceStorage.get("player:" + playerId);
    assert.equal(currentPlayer.connected, true);
    assert.equal(currentPlayer.connectionId, secondAttachment.connectionId);

    health = await instance.fetch(new Request("https://match-instance/health"));
    healthBody = await health.json();
    assert.equal(healthBody.runtimeStatus, "active");
    assert.equal(healthBody.playerCount, 1);
    assert.equal(healthBody.onlineCount, 1);
  } finally {
    globalThis.crypto = originalCrypto;
    globalThis.Response = OriginalResponse;
    if (originalPair === undefined) {
      delete globalThis.WebSocketPair;
    } else {
      globalThis.WebSocketPair = originalPair;
    }
  }
});
