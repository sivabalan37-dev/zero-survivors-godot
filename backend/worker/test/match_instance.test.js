import test from "node:test";
import assert from "node:assert/strict";
import { MatchInstance, normalizeMovementInput, stepPlayerPosition, stepPlayerPhysics } from "../src/match_instance.js";
import { isWorldPositionBlocked, isWorldPositionSafe, isSafeTeamSpawnCenter } from "../src/world_collision.js";

class MemoryStorage {
  constructor() {
    this.data = new Map();
    this.tail = Promise.resolve();
    this.alarmTime = null;
  }
  async getAlarm() { return this.alarmTime; }
  async setAlarm(time) { this.alarmTime = time; }
  async deleteAlarm() { this.alarmTime = null; }
  async get(key) { return this.data.get(key); }
  async put(key, value) { this.data.set(key, structuredClone(value)); }
  async delete(key) { return this.data.delete(key); }
  async list({ prefix = "", limit = 1000 } = {}) {
    return new Map([...this.data.entries()].filter(([key]) => key.startsWith(prefix)).slice(0, limit));
  }
  async transaction(callback) {
    const run = this.tail.then(async () => {
      const working = new Map(this.data);
      const txn = {
        get: async (key) => working.get(key),
        put: async (key, value) => { working.set(key, structuredClone(value)); },
        delete: async (key) => { working.delete(key); },
        list: async ({ prefix = "", limit = 1000 } = {}) =>
          new Map([...working.entries()].filter(([key]) => key.startsWith(prefix)).slice(0, limit))
      };
      const result = await callback(txn);
      this.data = working;
      return result;
    });
    this.tail = run.catch(() => {});
    return run;
  }
}

function makeInstance() {
  const storage = new MemoryStorage();
  const state = {
    storage,
    accepted: [],
    sockets: [],
    getWebSockets() { return this.sockets; },
    acceptWebSocket(socket) { this.accepted.push(socket); this.sockets.push(socket); }
  };
  return { instance: new MatchInstance(state, {}), storage, state };
}

function authorization(overrides = {}) {
  const matchId = "zs_0123456789abcdefabcd";
  const instanceId = "zsi_0123456789abcdefabcd";
  return {
    grantHash: "a".repeat(43),
    playerId: "firebase-user-001",
    playerRef: "P-ABCDEFGH",
    matchId,
    instanceId,
    ticketId: "ticket-12345678",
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
    expiresAt: Date.now() + 60_000,
    ...overrides
  };
}

async function send(instance, path, method, body, headers = {}) {
  return instance.fetch(new Request("https://match-instance" + path, {
    method,
    headers: body ? { "content-type": "application/json", ...headers } : headers,
    body: body ? JSON.stringify(body) : undefined
  }));
}

test("authorizes one short-lived player grant and initializes reserved instance metadata", async () => {
  const { instance, storage } = makeInstance();
  const body = authorization();
  const response = await send(instance, "/authorize", "POST", body);
  const result = await response.json();

  assert.equal(response.status, 200);
  assert.equal(result.ok, true);
  assert.equal((await storage.get("grant:" + body.grantHash)).playerId, body.playerId);
  const meta = await storage.get("meta");
  assert.equal(meta.matchId, body.matchId);
  assert.equal(meta.instanceId, body.instanceId);
  assert.equal(meta.runtimeStatus, "reserved");
});

test("keeps only one pending connection grant per player", async () => {
  const { instance, storage } = makeInstance();
  const first = authorization();
  const second = authorization({
    grantHash: "b".repeat(43),
    spawn: {
      zoneId: "spawn_02",
      position: { x: 24, y: 1.2, z: -12 },
      rotationY: 0
    }
  });

  assert.equal((await send(instance, "/authorize", "POST", first)).status, 200);
  assert.equal((await storage.get("grant:" + first.grantHash)).playerId, first.playerId);
  assert.equal((await send(instance, "/authorize", "POST", second)).status, 200);

  assert.equal(await storage.get("grant:" + first.grantHash), undefined);
  assert.equal((await storage.get("grant:" + second.grantHash)).playerId, second.playerId);
  assert.equal((await storage.get("pending:" + first.playerId)).grantHash, second.grantHash);
});

test("rejects expired, malformed, or out-of-bounds connection grants", async () => {
  const { instance } = makeInstance();
  const expired = authorization({ expiresAt: Date.now() - 1 });
  const expiredResponse = await send(instance, "/authorize", "POST", expired);
  assert.equal(expiredResponse.status, 400);

  const malformed = authorization({ grantHash: "not-a-hash" });
  const malformedResponse = await send(instance, "/authorize", "POST", malformed);
  assert.equal(malformedResponse.status, 400);

  const outOfBounds = authorization({
    spawn: { zoneId: "spawn_01", position: { x: 999, y: 1.2, z: 0 }, rotationY: 0 }
  });
  const boundsResponse = await send(instance, "/authorize", "POST", outOfBounds);
  assert.equal(boundsResponse.status, 400);

  const blockedSpawn = authorization({
    spawn: { zoneId: "spawn_02", position: { x: 0, y: 1.2, z: 0 }, rotationY: 0 }
  });
  const blockedResponse = await send(instance, "/authorize", "POST", blockedSpawn);
  assert.equal(blockedResponse.status, 400);
});

test("prevents one match instance from accepting grants for a different match", async () => {
  const { instance } = makeInstance();
  const first = authorization();
  assert.equal((await send(instance, "/authorize", "POST", first)).status, 200);

  const otherMatch = authorization({
    grantHash: "b".repeat(43),
    matchId: "zs_fedcba9876543210abcd",
    team: {
      teamId: "zs_fedcba9876543210abcd_team_01",
      teamIndex: 1,
      teamPosition: 1,
      teamSize: 1,
      teamCapacity: 1
    }
  });
  const response = await send(instance, "/authorize", "POST", otherMatch);
  const result = await response.json();
  assert.equal(response.status, 409);
  assert.equal(result.code, "INSTANCE_CONFLICT");
});

test("enforces the 50-player instance capacity but permits a reconnect for an existing player", async () => {
  const { instance, storage } = makeInstance();
  for (let index = 0; index < 50; index++) {
    storage.data.set("player:existing-" + index, {
      playerId: "existing-" + index,
      connected: false,
      position: { x: 0, y: 1.2, z: 0 }
    });
  }

  const overflow = authorization({
    playerId: "new-player-51",
    grantHash: "c".repeat(43)
  });
  const overflowResponse = await send(instance, "/authorize", "POST", overflow);
  const overflowBody = await overflowResponse.json();
  assert.equal(overflowResponse.status, 409);
  assert.equal(overflowBody.code, "INSTANCE_FULL");

  const reconnect = authorization({
    playerId: "existing-0",
    grantHash: "d".repeat(43)
  });
  const reconnectResponse = await send(instance, "/authorize", "POST", reconnect);
  assert.equal(reconnectResponse.status, 200);
});

test("does not accept a WebSocket without a single-use connection grant", async () => {
  const { instance, state } = makeInstance();
  const response = await send(
    instance,
    "/v1/instances/zsi_0123456789abcdefabcd/connect",
    "GET",
    null,
    { upgrade: "websocket" }
  );
  assert.equal(response.status, 401);
  assert.equal(state.accepted.length, 0);
});

test("models the solid Veyra tower, buildings and quarry rocks as blocked space", () => {
  assert.equal(isWorldPositionBlocked(0, 0), true, "Zero Tower base should block player movement");
  assert.equal(isWorldPositionBlocked(-29, 84), true, "Greenfall Village building should block player movement");
  assert.equal(isWorldPositionBlocked(-94, -13), true, "Old Quarry rock should block player movement");
  assert.equal(isWorldPositionSafe(-5, 0), true, "A point just outside the tower should remain walkable");
  assert.equal(isSafeTeamSpawnCenter(0, 0), false, "A team spawn cannot overlap the tower");
  assert.equal(isSafeTeamSpawnCenter(96, 96), true, "A clear edge-grid spawn should remain available");
});

test("slides along a building wall and prevents movement through it", () => {
  const start = { x: -5, y: 1.2, z: 0 };
  const towardTower = stepPlayerPosition(start, { moveX: 1, moveZ: 0 }, 0.1);
  assert.ok(towardTower.x < -4.5 && towardTower.x > -4.8);
  assert.equal(towardTower.z, 0);
  assert.equal(isWorldPositionBlocked(towardTower.x, towardTower.z), false);

  const alongWall = stepPlayerPosition(
    { x: -5, y: 1.2, z: 0 },
    { moveX: 1, moveZ: 1 },
    0.1
  );
  assert.ok(alongWall.x < -4.5 && alongWall.x > -4.8, "The player should remain outside the tower wall");
  assert.ok(alongWall.z > 0.5, "The player should slide along the wall on the open axis");
  assert.equal(isWorldPositionBlocked(alongWall.x, alongWall.z), false);
});

test("validates movement input and ignores client-supplied position values", () => {
  const input = normalizeMovementInput({
    type: "input", seq: 1, moveX: 1, moveZ: 1, yaw: 1.5,
    position: { x: 999999, y: 999999, z: 999999 }
  });
  assert.ok(input);
  assert.ok(Math.abs(Math.hypot(input.moveX, input.moveZ) - 1) < 1e-9);
  assert.equal(Object.hasOwn(input, "position"), false);

  assert.equal(normalizeMovementInput({ type: "input", seq: 0, moveX: 0, moveZ: 0 }), null);
  assert.equal(normalizeMovementInput({ type: "input", seq: 2, moveX: 5, moveZ: 0 }), null);
  assert.equal(normalizeMovementInput({ type: "input", seq: 3, moveX: 0, moveZ: 0, jump: "yes" }), null);
  assert.equal(normalizeMovementInput({ type: "teleport", seq: 3, moveX: 0, moveZ: 0 }), null);
});

test("advances previous movement using server time and ignores client-supplied coordinates", async () => {
  const { instance, storage, state } = makeInstance();
  const originalNow = Date.now;
  Date.now = () => 1_000;
  try {
    storage.data.set("meta", { matchId: "zs_0123456789abcdefabcd" });
    storage.data.set("player:firebase-user-001", {
      playerId: "firebase-user-001",
      playerRef: "P-ABCDEFGH",
      connectionId: "connection-current",
      position: { x: -96, y: 1.2, z: -96 },
      rotationY: 0,
      connected: true,
      teamIndex: 1,
      teamPosition: 1,
      lastInputSeq: 0,
      lastMessageAt: 0,
      lastInputAt: 980,
      lastSimulatedAt: 950,
      input: { moveX: 1, moveZ: 0, yaw: 0.5 }
    });
    const attachment = {
      playerId: "firebase-user-001",
      connectionId: "connection-current"
    };
    const messages = [];
    const socket = {
      deserializeAttachment: () => attachment,
      send: (raw) => messages.push(JSON.parse(raw))
    };
    state.sockets.push(socket);

    await instance.webSocketMessage(socket, JSON.stringify({
      type: "input",
      seq: 1,
      moveX: 0,
      moveZ: 0,
      yaw: 0.5,
      position: { x: 999999, y: 999999, z: 999999 }
    }));

    const player = await storage.get("player:firebase-user-001");
    assert.ok(Math.abs(player.position.x - (-95.725)) < 1e-9);
    assert.equal(player.position.y, 1.2);
    assert.equal(player.position.z, -96);
    assert.equal(player.rotationY, 0.5);
    assert.equal(player.lastInputSeq, 1);
    assert.deepEqual(player.input, { moveX: 0, moveZ: 0, yaw: 0.5 });
    assert.equal(messages.some((packet) => packet.type === "player_update"), true);
  } finally {
    Date.now = originalNow;
  }
});

test("serializes concurrent duplicate input sequences in one storage transaction", async () => {
  const { instance, storage, state } = makeInstance();
  const originalNow = Date.now;
  Date.now = () => 1_000;
  try {
    storage.data.set("meta", { matchId: "zs_0123456789abcdefabcd" });
    storage.data.set("player:firebase-user-001", {
      playerId: "firebase-user-001",
      playerRef: "P-ABCDEFGH",
      connectionId: "connection-current",
      position: { x: -96, y: 1.2, z: -96 },
      rotationY: 0,
      connected: true,
      lastInputSeq: 0,
      lastMessageAt: 0,
      lastInputAt: 980,
      lastSimulatedAt: 950,
      input: { moveX: 1, moveZ: 0, yaw: 0 }
    });
    const attachment = {
      playerId: "firebase-user-001",
      connectionId: "connection-current"
    };
    const messages = [];
    const socket = {
      deserializeAttachment: () => attachment,
      send: (raw) => messages.push(JSON.parse(raw))
    };
    state.sockets.push(socket);

    const packet = JSON.stringify({ type: "input", seq: 1, moveX: 0, moveZ: 0, yaw: 0 });
    await Promise.all([
      instance.webSocketMessage(socket, packet),
      instance.webSocketMessage(socket, packet)
    ]);

    const player = await storage.get("player:firebase-user-001");
    assert.equal(player.lastInputSeq, 1);
    assert.ok(Math.abs(player.position.x - (-95.725)) < 1e-9);
    assert.equal(messages.filter((message) => message.type === "player_update").length, 1);
    assert.equal(messages.filter((message) => message.code === "STALE_INPUT").length, 1);
  } finally {
    Date.now = originalNow;
  }
});

test("does not apply movement input after it becomes stale", async () => {
  const { instance, storage, state } = makeInstance();
  const originalNow = Date.now;
  Date.now = () => 2_000;
  try {
    storage.data.set("meta", { matchId: "zs_0123456789abcdefabcd" });
    storage.data.set("player:firebase-user-001", {
      playerId: "firebase-user-001",
      playerRef: "P-ABCDEFGH",
      connectionId: "connection-current",
      position: { x: -96, y: 1.2, z: -96 },
      rotationY: 0,
      connected: true,
      lastInputSeq: 0,
      lastMessageAt: 0,
      lastInputAt: 1_700,
      lastSimulatedAt: 1_950,
      input: { moveX: 1, moveZ: 0, yaw: 0 }
    });
    const attachment = {
      playerId: "firebase-user-001",
      connectionId: "connection-current"
    };
    const socket = {
      deserializeAttachment: () => attachment,
      send: () => {}
    };
    state.sockets.push(socket);
    await instance.webSocketMessage(socket, JSON.stringify({
      type: "input", seq: 1, moveX: 0, moveZ: 0, yaw: 0
    }));
    const player = await storage.get("player:firebase-user-001");
    assert.deepEqual(player.position, { x: -96, y: 1.2, z: -96 });
  } finally {
    Date.now = originalNow;
  }
});

test("stale socket close cannot mark a newer reconnect as offline", async () => {
  const { instance, storage } = makeInstance();
  storage.data.set("player:firebase-user-001", {
    playerId: "firebase-user-001",
    connectionId: "connection-new",
    position: { x: 1, y: 1.2, z: 2 },
    connected: true
  });
  const oldSocket = {
    deserializeAttachment: () => ({
      playerId: "firebase-user-001",
      connectionId: "connection-old"
    })
  };

  await instance.markDisconnected(oldSocket);
  const player = await storage.get("player:firebase-user-001");
  assert.equal(player.connected, true);
  assert.equal(player.connectionId, "connection-new");
});

test("server movement uses server delta, caps step size and keeps player inside the island", () => {
  const start = { x: -96, y: 1.2, z: -96 };
  const input = { moveX: 1, moveZ: 0, yaw: 0 };
  const moved = stepPlayerPosition(start, input, 1);
  assert.ok(Math.abs(moved.x - (-95.45)) < 1e-9);
  assert.equal(moved.y, 1.2);

  const capped = stepPlayerPosition({ x: 105.9, y: 1.2, z: 0 }, input, 5);
  assert.equal(capped.x, 105.45);
  assert.equal(capped.y, 1.2);

  const stopped = stepPlayerPosition(start, { moveX: 0, moveZ: 0 }, 0.1);
  assert.deepEqual(stopped, start);
});
\n\ntest("server jump uses a fixed impulse, gravity and trusted ground height", () => {\n  const start = { x: 4, y: 1.2, z: 6 };\n  const first = stepPlayerPhysics(start, { moveX: 0, moveZ: 0, jump: true }, 0.05, { groundY: 1.2, grounded: true, verticalVelocity: 0, previousJump: false });\n  assert.ok(first.position.y > 1.2);\n  assert.equal(first.grounded, false);\n  assert.ok(first.verticalVelocity < 5.2);\n\n  const held = stepPlayerPhysics(first.position, { moveX: 0, moveZ: 0, jump: true }, 0.05, first);\n  assert.ok(held.position.y > first.position.y);\n  assert.ok(held.position.y < 2.0, "A held jump must not retrigger or set arbitrary height");\n\n  let state = held;\n  for (let i = 0; i < 100; i++) {\n    state = stepPlayerPhysics(state.position, { moveX: 0, moveZ: 0, jump: false }, 0.1, state);\n  }\n  assert.equal(state.position.y, 1.2);\n  assert.equal(state.verticalVelocity, 0);\n  assert.equal(state.grounded, true);\n});\n\ntest("jump input cannot set a client-selected vertical coordinate or velocity", () => {\n  const input = normalizeMovementInput({ type: "input", seq: 1, moveX: 0, moveZ: 0, yaw: 0, jump: true, y: 500, velocityY: 999 });\n  assert.deepEqual(input, { seq: 1, moveX: 0, moveZ: 0, yaw: 0, jump: true });\n});\n