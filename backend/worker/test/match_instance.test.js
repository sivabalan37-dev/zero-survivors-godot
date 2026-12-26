import test from "node:test";
import assert from "node:assert/strict";
import { createHash } from "node:crypto";
import { MatchInstance, normalizeMovementInput, stepPlayerPosition, stepPlayerPhysics, convertMPToHealth } from "../src/match_instance.js";
import { isWorldPositionBlocked, isWorldPositionSafe, isSafeTeamSpawnCenter } from "../src/world_collision.js";
import { activateCharacterSkill, absorbShieldDamage } from "../src/character_skills.js";
import { consumeInventoryItem, publicInventory, splitInventoryForLoot, transferInventoryContents } from "../src/game_items.js";
import { ARC_TOOL, WEAPONS, findArcToolTarget, normalizeCombatMessage } from "../src/combat_rules.js";
import { createEnergyWall } from "../src/energy_wall_rules.js";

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
    characterId: "kael_vanguard",
    petId: "",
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

test("answers WebSocket ping packets with a pong timestamp", async () => {
  const { instance } = makeInstance();
  const sent = [];
  const socket = {
    deserializeAttachment: () => ({ playerId: "firebase-user-001", connectionId: "connection-current" }),
    send: (raw) => sent.push(JSON.parse(raw))
  };
  const originalNow = Date.now;
  Date.now = () => 123456789;
  try {
    await instance.webSocketMessage(socket, JSON.stringify({ type: "ping" }));
    assert.deepEqual(sent, [{ type: "pong", serverTime: 123456789 }]);
  } finally {
    Date.now = originalNow;
  }
});

test("allows team voice only while the match is active and the player is connected and alive", async () => {
  const { instance, storage } = makeInstance();
  const matchId = "zs_0123456789abcdefabcd";
  const teamId = matchId + "_team_01";
  const userId = "firebase-user-001";
  storage.data.set("meta", { matchId, runtimeStatus: "active" });
  storage.data.set("player:" + userId, {
    playerId: userId, teamId, connected: true, eliminated: false
  });
  const body = { userId, matchId, teamId };

  let response = await send(instance, "/voice/eligibility", "POST", body);
  assert.equal((await response.json()).eligible, true);

  await storage.put("meta", { matchId, runtimeStatus: "results", matchResults: {} });
  response = await send(instance, "/voice/eligibility", "POST", body);
  assert.equal((await response.json()).eligible, false);

  await storage.put("meta", { matchId, runtimeStatus: "active" });
  await storage.put("player:" + userId, {
    playerId: userId, teamId, connected: true, eliminated: true
  });
  response = await send(instance, "/voice/eligibility", "POST", body);
  assert.equal((await response.json()).eligible, false);
});

test("accepts a valid team ID belonging to the active match", async () => {
  const { instance, storage } = makeInstance();
  const matchId = "zs_0123456789abcdefabcd";
  const teamId = matchId + "_team_01";
  storage.data.set("meta", { matchId, runtimeStatus: "active" });
  storage.data.set("player:firebase-user-001", {
    playerId: "firebase-user-001", teamId, connected: true, eliminated: false
  });
  const response = await send(instance, "/voice/eligibility", "POST", {
    userId: "firebase-user-001", matchId, teamId
  });
  assert.equal(response.status, 200);
  const result = await response.json();
  assert.equal(result.eligible, true);
});

test("rejects malformed or cross-match team IDs for voice eligibility", async () => {
  const { instance, storage } = makeInstance();
  const matchId = "zs_0123456789abcdefabcd";
  storage.data.set("meta", { matchId, runtimeStatus: "active" });
  const validTeam = matchId + "_team_01";
  storage.data.set("player:firebase-user-001", {
    playerId: "firebase-user-001", teamId: validTeam, connected: true, eliminated: false
  });

  const malformed = await send(instance, "/voice/eligibility", "POST", {
    userId: "firebase-user-001", matchId, teamId: matchId + "_team_admin"
  });
  assert.equal(malformed.status, 400);

  const otherMatch = await send(instance, "/voice/eligibility", "POST", {
    userId: "firebase-user-001", matchId, teamId: "zs_aaaaaaaaaaaa_team_01"
  });
  assert.equal(otherMatch.status, 400);
});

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
    assert.deepEqual(player.input, { moveX: 0, moveZ: 0, yaw: 0.5, jump: false });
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

test("squad pings are bounded, rate-limited and delivered only to living teammates", async () => {
  const { instance, storage, state } = makeInstance();
  const originalNow = Date.now;
  Date.now = () => 50_000;
  try {
    storage.data.set("player:sender", {
      playerId: "sender", playerRef: "P-SENDER001", teamId: "team-0001", teamIndex: 1,
      connectionId: "sender-connection", connected: true, eliminated: false, lastSquadPingAt: 0
    });
    storage.data.set("player:friend", {
      playerId: "friend", teamId: "team-0001", teamIndex: 1, connected: true, eliminated: false
    });
    storage.data.set("player:enemy", {
      playerId: "enemy", teamId: "team-0002", teamIndex: 2, connected: true, eliminated: false
    });
    const senderMessages = [];
    const friendMessages = [];
    const enemyMessages = [];
    const sender = { deserializeAttachment: () => ({ playerId: "sender", connectionId: "sender-connection" }), send: (raw) => senderMessages.push(JSON.parse(raw)) };
    const friend = { deserializeAttachment: () => ({ playerId: "friend" }), send: (raw) => friendMessages.push(JSON.parse(raw)) };
    const enemy = { deserializeAttachment: () => ({ playerId: "enemy" }), send: (raw) => enemyMessages.push(JSON.parse(raw)) };
    state.sockets.push(sender, friend, enemy);

    await instance.webSocketMessage(sender, JSON.stringify({ type: "squad_ping", pingType: "danger", x: 24.5, z: -18 }));
    assert.equal(senderMessages.some((packet) => packet.type === "squad_ping" && packet.ping.pingType === "danger"), true);
    assert.equal(friendMessages.some((packet) => packet.type === "squad_ping"), true);
    assert.equal(enemyMessages.some((packet) => packet.type === "squad_ping"), false);

    await instance.webSocketMessage(sender, JSON.stringify({ type: "squad_ping", x: 12, z: 12 }));
    assert.equal(senderMessages.some((packet) => packet.code === "PING_RATE_LIMITED"), true);

    await instance.webSocketMessage(sender, JSON.stringify({ type: "squad_ping", x: 111, z: 0 }));
    assert.equal(senderMessages.some((packet) => packet.code === "INVALID_PING_POSITION"), true);

    await instance.webSocketMessage(sender, JSON.stringify({ type: "squad_ping", pingType: "admin", x: 1, z: 1 }));
    assert.equal(senderMessages.some((packet) => packet.code === "INVALID_PING_TYPE"), true);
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


test("server jump uses a fixed impulse, gravity and trusted ground height", () => {
  const start = { x: 4, y: 1.2, z: 6 };
  const first = stepPlayerPhysics(start, { moveX: 0, moveZ: 0, jump: true }, 0.05, { groundY: 1.2, grounded: true, verticalVelocity: 0, previousJump: false });
  assert.ok(first.position.y > 1.2);
  assert.equal(first.grounded, false);
  assert.ok(first.verticalVelocity < 5.2);

  const held = stepPlayerPhysics(first.position, { moveX: 0, moveZ: 0, jump: true }, 0.05, first);
  assert.ok(held.position.y > first.position.y);
  assert.ok(held.position.y < 2.0, "A held jump must not retrigger or set arbitrary height");

  let state = held;
  for (let i = 0; i < 100; i++) {
    state = stepPlayerPhysics(state.position, { moveX: 0, moveZ: 0, jump: false }, 0.1, state);
  }
  assert.equal(state.position.y, 1.2);
  assert.equal(state.verticalVelocity, 0);
  assert.equal(state.grounded, true);
});

test("jump input cannot set a client-selected vertical coordinate or velocity", () => {
  const input = normalizeMovementInput({ type: "input", seq: 1, moveX: 0, moveZ: 0, yaw: 0, jump: true, y: 500, velocityY: 999 });
  assert.deepEqual(input, { seq: 1, moveX: 0, moveZ: 0, yaw: 0, jump: true });
});


test("server damage is bounded, idempotent and updates health without client authority", async () => {
  const { instance, storage, state } = makeInstance();
  storage.data.set("player:target-player", {
    playerId: "target-player",
    playerRef: "P-TARGET01",
    position: { x: 8, y: 1.2, z: 12 },
    health: 100,
    eliminated: false,
    connected: true,
    connectionId: "connection-target"
  });
  const packets = [];
  state.sockets.push({ send: (raw) => packets.push(JSON.parse(raw)) });

  const first = await instance.applyServerDamage("target-player", 35, "damage_event_0001", "gameplay");
  assert.equal(first.ok, true);
  assert.equal(first.damageApplied, 35);
  assert.equal(first.player.health, 65);
  assert.equal(first.player.eliminated, false);
  assert.equal(first.player.lootCrate, null);

  const duplicate = await instance.applyServerDamage("target-player", 35, "damage_event_0001", "gameplay");
  assert.deepEqual(duplicate, { ok: false, code: "DUPLICATE_EVENT" });
  assert.equal((await storage.get("player:target-player")).health, 65);
  assert.equal(packets.some((packet) => packet.type === "player_update"), true);
});

test("server finalizes a match with authoritative team placements and kill statistics", async () => {
  const { instance, storage, state } = makeInstance();
  const packets = [];
  state.sockets.push({ send: (raw) => packets.push(JSON.parse(raw)) });
  await storage.put("meta", { matchId: "zs_0123456789abcdefabcd", runtimeStatus: "active" });
  await storage.put("player:winner", {
    playerId: "winner", playerRef: "P-WINNER01", teamId: "team-winner", teamIndex: 1,
    position: { x: 0, y: 1.2, z: 0 }, health: 150, eliminated: false, connected: true,
    joinedAt: Date.now() - 120000, kills: 0, damageDealt: 0
  });
  await storage.put("player:loser", {
    playerId: "loser", playerRef: "P-LOSER001", teamId: "team-loser", teamIndex: 2,
    position: { x: 0, y: 1.2, z: -8 }, health: 25, eliminated: false, connected: true,
    joinedAt: Date.now() - 90000, kills: 0, damageDealt: 0
  });

  const damage = await instance.applyServerDamage("loser", 30, "result_kill_event_01", "gameplay", "winner");
  assert.equal(damage.ok, true);
  assert.equal(damage.player.eliminated, true);
  const winner = await storage.get("player:winner");
  assert.equal(winner.kills, 1);
  assert.equal(winner.damageDealt, 30);
  const meta = await storage.get("meta");
  assert.equal(meta.runtimeStatus, "results");
  assert.equal(meta.matchResults.players[0].playerRef, "P-WINNER01");
  assert.equal(meta.matchResults.players[0].placement, 1);
  assert.equal(meta.matchResults.players[0].winner, true);
  assert.equal(meta.matchResults.players[0].kills, 1);
  assert.equal(meta.matchResults.players[1].playerRef, "P-LOSER001");
  assert.equal(meta.matchResults.players[1].placement, 2);
  assert.equal(meta.matchResults.players[1].eliminated, true);
  assert.ok(packets.some((packet) => packet.type === "match_results" && packet.results.playerCount === 2));
  assert.deepEqual(await instance.finalizeMatchIfComplete(), meta.matchResults);
});

test("match does not finalize while more than one team still has a survivor", async () => {
  const { instance, storage } = makeInstance();
  await storage.put("meta", { matchId: "zs_0123456789abcdefabcd", runtimeStatus: "active" });
  await storage.put("player:one", { playerId: "one", teamId: "team-one", eliminated: false });
  await storage.put("player:two", { playerId: "two", teamId: "team-two", eliminated: false });
  assert.equal(await instance.finalizeMatchIfComplete(), null);
  assert.equal((await storage.get("meta")).runtimeStatus, "active");
});

test("server damage eliminates at zero health and transfers carried items into one loot cache", async () => {
  const { instance, storage, state } = makeInstance();
  const packets = [];
  state.sockets.push({ send: (raw) => packets.push(JSON.parse(raw)) });
  storage.data.set("player:target-player", {
    playerId: "target-player",
    playerRef: "P-TARGET01",
    position: { x: 8, y: 1.2, z: 12 },
    health: 25,
    eliminated: false,
    connected: true,
    connectionId: "connection-target",
    inventory: {
      items: { arc_tool: 1, field_kit: 2, energy_cell: 8 },
      equipped: { tool: "arc_tool", gadget: null },
      armorLevel: 0
    }
  });

  const result = await instance.applyServerDamage("target-player", 40, "damage_event_0002", "storm");
  assert.equal(result.ok, true);
  assert.equal(result.player.health, 0);
  assert.equal(result.player.eliminated, true);
  assert.equal(result.player.lootCrate.itemCount, 10);
  assert.equal(Object.hasOwn(result.player.lootCrate, "contents"), false);

  const storedCrate = await storage.get("loot-crate:" + result.player.lootCrate.crateId);
  assert.equal(storedCrate.crateId, result.player.lootCrate.crateId);
  const eliminationEvent = packets.find((packet) => packet.type === "damage_state" && packet.eliminated === true);
  assert.ok(eliminationEvent);
  assert.equal(eliminationEvent.targetRef, "P-TARGET01");
  assert.equal(eliminationEvent.health, 0);
  assert.deepEqual(storedCrate.position, { x: 8, y: 1.2, z: 12 });
  assert.deepEqual(storedCrate.contents, { field_kit: 2, energy_cell: 8 });
  assert.deepEqual((await storage.get("player:target-player")).inventory.items, { arc_tool: 1 });

  const repeated = await instance.applyServerDamage("target-player", 10, "damage_event_0003", "storm");
  assert.deepEqual(repeated, { ok: false, code: "PLAYER_ALREADY_ELIMINATED" });
  assert.equal((await storage.get("player:target-player")).health, 0);
});

test("rejects malformed server damage and refuses unknown targets", async () => {
  const { instance } = makeInstance();
  assert.deepEqual(
    await instance.applyServerDamage("target-player", 0, "damage_event_0004"),
    { ok: false, code: "INVALID_DAMAGE_EVENT" }
  );
  assert.deepEqual(
    await instance.applyServerDamage("target-player", 101, "damage_event_0005"),
    { ok: false, code: "INVALID_DAMAGE_EVENT" }
  );
  assert.deepEqual(
    await instance.applyServerDamage("missing-player", 20, "damage_event_0006"),
    { ok: false, code: "PLAYER_NOT_FOUND" }
  );
});

test("WebSocket clients cannot submit damage or elimination commands", async () => {
  const { instance, storage } = makeInstance();
  storage.data.set("player:target-player", {
    playerId: "target-player",
    connectionId: "connection-target",
    position: { x: 8, y: 1.2, z: 12 },
    health: 100,
    eliminated: false,
    connected: true
  });
  const messages = [];
  const socket = {
    deserializeAttachment: () => ({ playerId: "target-player", connectionId: "connection-target" }),
    send: (raw) => messages.push(JSON.parse(raw))
  };

  await instance.webSocketMessage(socket, JSON.stringify({
    type: "damage",
    targetPlayerId: "target-player",
    amount: 100,
    health: 0
  }));
  assert.equal(messages.some((message) => message.code === "INVALID_INPUT"), true);
  assert.equal((await storage.get("player:target-player")).health, 100);
});


test("eliminated players cannot move or initiate another jump", async () => {
  const { instance, storage } = makeInstance();
  storage.data.set("player:target-player", {
    playerId: "target-player",
    playerRef: "P-TARGET01",
    connectionId: "connection-target",
    position: { x: 8, y: 1.2, z: 12 },
    rotationY: 0,
    health: 0,
    eliminated: true,
    connected: true,
    lastInputSeq: 0,
    lastMessageAt: 0,
    lastInputAt: 0,
    lastSimulatedAt: Date.now(),
    input: { moveX: 0, moveZ: 0, yaw: 0, jump: false }
  });
  const messages = [];
  const socket = {
    deserializeAttachment: () => ({ playerId: "target-player", connectionId: "connection-target" }),
    send: (raw) => messages.push(JSON.parse(raw))
  };
  await instance.webSocketMessage(socket, JSON.stringify({
    type: "input", seq: 1, moveX: 1, moveZ: 0, yaw: 0, jump: true
  }));
  const player = await storage.get("player:target-player");
  assert.deepEqual(player.position, { x: 8, y: 1.2, z: 12 });
  assert.equal(player.lastInputSeq, 0);
  assert.equal(messages.some((message) => message.code === "PLAYER_ELIMINATED"), true);
});


test("MP restores missing health gradually at the configured rate and stops at max HP", () => {
  const first = convertMPToHealth(150, 100, 0.1);
  assert.equal(first.converted, 0.05);
  assert.equal(first.health, 150.05);
  assert.equal(first.mp, 99.95);

  const nearlyFull = convertMPToHealth(199.99, 100, 0.1);
  assert.equal(nearlyFull.health, 200);
  assert.ok(nearlyFull.mp < 100);
  assert.equal(convertMPToHealth(200, 100, 0.1).converted, 0);
  assert.equal(convertMPToHealth(150, 0, 0.1).converted, 0);
});

test("trusted MP awards are capped, idempotent and cannot target missing or eliminated players", async () => {
  const { instance, storage } = makeInstance();
  storage.data.set("player:mp-player", {
    playerId: "mp-player",
    playerRef: "P-MPPLAYER",
    position: { x: 8, y: 1.2, z: 12 },
    health: 125,
    mp: 180,
    eliminated: false
  });

  const award = await instance.addServerMP("mp-player", 50, "mp_event_0001", "pickup");
  assert.equal(award.ok, true);
  assert.equal(award.awarded, 20);
  assert.equal(award.player.mp, 200);

  const duplicate = await instance.addServerMP("mp-player", 50, "mp_event_0001", "pickup");
  assert.deepEqual(duplicate, { ok: false, code: "DUPLICATE_EVENT" });

  storage.data.set("player:eliminated-mp", {
    playerId: "eliminated-mp",
    health: 0,
    mp: 10,
    eliminated: true,
    position: { x: 0, y: 1.2, z: 0 }
  });
  assert.deepEqual(
    await instance.addServerMP("eliminated-mp", 25, "mp_event_0002", "bonus"),
    { ok: false, code: "PLAYER_ELIMINATED" }
  );
  assert.deepEqual(
    await instance.addServerMP("unknown-player", 25, "mp_event_0003", "bonus"),
    { ok: false, code: "PLAYER_NOT_FOUND" }
  );
});

test("MP awards reject invalid amounts, causes and event identifiers", async () => {
  const { instance } = makeInstance();
  assert.deepEqual(
    await instance.addServerMP("player", 0, "mp_event_0004"),
    { ok: false, code: "INVALID_MP_EVENT" }
  );
  assert.deepEqual(
    await instance.addServerMP("player", 201, "mp_event_0005"),
    { ok: false, code: "INVALID_MP_EVENT" }
  );
  assert.deepEqual(
    await instance.addServerMP("player", 20, "mp_event_0006", "client"),
    { ok: false, code: "INVALID_MP_EVENT" }
  );
});

test("MP is never accepted as a client-selected movement value", () => {
  const input = normalizeMovementInput({
    type: "input", seq: 4, moveX: 0, moveZ: 0, yaw: 0, mp: 200, health: 200
  });
  assert.deepEqual(input, {
    seq: 4, moveX: 0, moveZ: 0, yaw: 0, jump: false
  });
});


test("server movement applies MP conversion to stored player vitals", async () => {
  const { instance, storage, state } = makeInstance();
  const originalNow = Date.now;
  Date.now = () => 1_000;
  try {
    storage.data.set("meta", { matchId: "zs_0123456789abcdefabcd" });
    storage.data.set("player:mp-regeneration", {
      playerId: "mp-regeneration",
      playerRef: "P-MPREGEN",
      connectionId: "connection-mp",
      position: { x: -96, y: 1.2, z: -96 },
      rotationY: 0,
      health: 150,
      mp: 20,
      eliminated: false,
      connected: true,
      lastInputSeq: 0,
      lastMessageAt: 0,
      lastInputAt: 980,
      lastSimulatedAt: 900,
      lastInputSeq: 0,
      input: { moveX: 0, moveZ: 0, yaw: 0, jump: false }
    });
    const messages = [];
    const socket = {
      deserializeAttachment: () => ({ playerId: "mp-regeneration", connectionId: "connection-mp" }),
      send: (raw) => messages.push(JSON.parse(raw))
    };
    state.sockets.push(socket);

    await instance.webSocketMessage(socket, JSON.stringify({
      type: "input", seq: 1, moveX: 0, moveZ: 0, yaw: 0, jump: false
    }));

    const player = await storage.get("player:mp-regeneration");
    assert.equal(player.health, 150.05);
    assert.equal(player.mp, 19.95);
    assert.equal(messages.some((packet) => packet.player?.maxHealth === 200 && packet.player?.maxMp === 200), true);
  } finally {
    Date.now = originalNow;
  }
});

test("the 200 HP pool requires two bounded 100 point damage events to eliminate", async () => {
  const { instance, storage } = makeInstance();
  storage.data.set("player:full-health", {
    playerId: "full-health",
    playerRef: "P-FULLHP",
    position: { x: 4, y: 1.2, z: 4 },
    health: 200,
    mp: 0,
    eliminated: false
  });

  const first = await instance.applyServerDamage("full-health", 100, "damage_full_hp_001", "gameplay");
  assert.equal(first.player.health, 100);
  assert.equal(first.player.maxHealth, 200);
  assert.equal(first.player.eliminated, false);

  const second = await instance.applyServerDamage("full-health", 100, "damage_full_hp_002", "gameplay");
  assert.equal(second.player.health, 0);
  assert.equal(second.player.eliminated, true);
  assert.equal((await storage.get("player:full-health")).health, 0);
});


test("server skill activation validates character, applies healing and enforces cooldown", () => {
  const player = { characterId: "mira_tide", health: 150, mp: 10, eliminated: false };
  const first = activateCharacterSkill(player, 10_000);
  assert.equal(first.ok, true);
  assert.equal(first.player.health, 180);
  assert.equal(first.player.skillCooldownUntil, 58_000);
  assert.deepEqual(activateCharacterSkill(first.player, 20_000), {
    ok: false, code: "SKILL_ON_COOLDOWN", retryAt: 58_000
  });
  assert.deepEqual(activateCharacterSkill({ ...player, characterId: "not_a_hero" }, 10_000), {
    ok: false, code: "CHARACTER_NOT_SELECTED"
  });
});

test("server shield absorbs damage before health and cannot become negative", () => {
  assert.deepEqual(absorbShieldDamage({ shield: 35 }, 20), {
    shield: 15, remainingDamage: 0, absorbed: 20
  });
  assert.deepEqual(absorbShieldDamage({ shield: 10 }, 25), {
    shield: 0, remainingDamage: 15, absorbed: 10
  });
});

test("server damage broadcasts shield-break and health state without client authority", async () => {
  const { instance, storage, state } = makeInstance();
  storage.data.set("player:shield-break-player", {
    playerId: "shield-break-player",
    playerRef: "P-SHIELDBRK",
    position: { x: 3, y: 1.2, z: 7 },
    health: 100,
    shield: 20,
    eliminated: false,
    connected: true
  });
  const packets = [];
  state.sockets.push({ send: (raw) => packets.push(JSON.parse(raw)) });

  const result = await instance.applyServerDamage(
    "shield-break-player", 30, "damage_shield_break_01", "gameplay"
  );
  assert.equal(result.ok, true, JSON.stringify(result));
  assert.equal(result.shieldAbsorbed, 20);
  assert.equal(result.damageApplied, 10);
  const event = packets.find((packet) => packet.type === "damage_state");
  assert.ok(event);
  assert.equal(event.targetRef, "P-SHIELDBRK");
  assert.equal(event.shield, 0);
  assert.equal(event.shieldAbsorbed, 20);
  assert.equal(event.health, 90);
  assert.equal(event.eliminated, false);
});

test("online WebSocket character selection cannot replace the server loadout", async () => {
  const { instance, storage, state } = makeInstance();
  storage.data.set("player:skill-player", {
    playerId: "skill-player",
    playerRef: "P-SKILL001",
    connectionId: "skill-connection",
    position: { x: 8, y: 1.2, z: 12 },
    health: 150,
    mp: 0,
    shield: 0,
    characterId: "kael_vanguard",
    eliminated: false,
    connected: true
  });
  const messages = [];
  const socket = {
    deserializeAttachment: () => ({ playerId: "skill-player", connectionId: "skill-connection" }),
    send: (raw) => messages.push(JSON.parse(raw))
  };
  state.sockets.push(socket);

  await instance.webSocketMessage(socket, JSON.stringify({
    type: "character_select", characterId: "mira_tide"
  }));
  const selectedPlayer = await storage.get("player:skill-player");
  assert.equal(selectedPlayer.characterId, "kael_vanguard");
  assert.equal(messages.some((packet) => packet.type === "error" && packet.code === "CHARACTER_LOADOUT_LOCKED"), true);

  await instance.webSocketMessage(socket, JSON.stringify({ type: "skill_activate" }));
  const player = await storage.get("player:skill-player");
  assert.equal(player.characterId, "kael_vanguard");
  assert.equal(player.activeSkill.type, "speed");
  assert.ok(player.skillCooldownUntil > Date.now());
  assert.equal(messages.some((packet) => packet.type === "skill_activated"), true);

  await instance.webSocketMessage(socket, JSON.stringify({ type: "skill_activate" }));
  assert.equal(messages.some((packet) => packet.code === "SKILL_ON_COOLDOWN"), true);
  assert.equal((await storage.get("player:skill-player")).characterId, "kael_vanguard");
});


test("server movement modifiers apply speed and jump boosts without trusting client values", () => {
  const start = { x: -96, y: 1.2, z: -96 };
  const normal = stepPlayerPosition(start, { moveX: 1, moveZ: 0 }, 0.1);
  const boosted = stepPlayerPosition(start, { moveX: 1, moveZ: 0 }, 0.1, 1.5);
  assert.ok(boosted.x > normal.x);
  assert.ok(Math.abs((boosted.x - start.x) / (normal.x - start.x) - 1.5) < 1e-9);

  const normalJump = stepPlayerPhysics(start, { moveX: 0, moveZ: 0, jump: true }, 0.05, {
    groundY: 1.2, verticalVelocity: 0, grounded: true, previousJump: false
  });
  const boostedJump = stepPlayerPhysics(start, { moveX: 0, moveZ: 0, jump: true }, 0.05, {
    groundY: 1.2, verticalVelocity: 0, grounded: true, previousJump: false
  }, { jumpMultiplier: 1.5 });
  assert.ok(boostedJump.position.y > normalJump.position.y);
});

test("server character skill speed and jump effects change authoritative movement", async () => {
  const { instance, storage } = makeInstance();
  const now = 1_000;
  const start = { x: -96, y: 1.2, z: -96 };
  storage.data.set("player:boosted", {
    playerId: "boosted", playerRef: "P-BOOSTED", connectionId: "boosted-connection",
    position: start, rotationY: 0, health: 200, mp: 0, shield: 0,
    characterId: "kael_vanguard", eliminated: false, connected: true,
    teamIndex: 1, lastInputSeq: 0, lastMessageAt: 0, lastInputAt: now - 20,
    lastSimulatedAt: now - 100, input: { moveX: 1, moveZ: 0, yaw: 0, jump: false },
    activeSkill: { type: "speed", value: 1.35, expiresAt: now + 5000 }
  });
  const originalNow = Date.now;
  Date.now = () => now;
  try {
    const messages = [];
    const socket = {
      deserializeAttachment: () => ({ playerId: "boosted", connectionId: "boosted-connection" }),
      send: (raw) => messages.push(JSON.parse(raw))
    };
    await instance.webSocketMessage(socket, JSON.stringify({
      type: "input", seq: 1, moveX: 0, moveZ: 0, yaw: 0, jump: false
    }));
    const updated = await storage.get("player:boosted");
    assert.ok(updated.position.x > start.x + 0.05);
  } finally {
    Date.now = originalNow;
  }
});

test("team speed skill gives nearby teammates a server-calculated movement bonus", async () => {
  const { instance, storage } = makeInstance();
  const now = 2_000;
  const start = { x: -96, y: 1.2, z: -96 };
  storage.data.set("player:captain", {
    playerId: "captain", teamIndex: 2, connected: true, eliminated: false,
    position: start, activeSkill: { type: "team_speed", value: 1.2, expiresAt: now + 5000 }
  });
  storage.data.set("player:teammate", {
    playerId: "teammate", playerRef: "P-TEAMMATE", connectionId: "teammate-connection",
    position: { x: -95, y: 1.2, z: -96 }, rotationY: 0, health: 200, mp: 0,
    eliminated: false, connected: true, teamIndex: 2, lastInputSeq: 0,
    lastMessageAt: 0, lastInputAt: now - 20, lastSimulatedAt: now - 100,
    input: { moveX: 1, moveZ: 0, yaw: 0, jump: false }
  });
  const originalNow = Date.now;
  Date.now = () => now;
  try {
    const socket = {
      deserializeAttachment: () => ({ playerId: "teammate", connectionId: "teammate-connection" }),
      send: () => {}
    };
    await instance.webSocketMessage(socket, JSON.stringify({
      type: "input", seq: 1, moveX: 0, moveZ: 0, yaw: 0, jump: false
    }));
    const updated = await storage.get("player:teammate");
    assert.ok(updated.position.x > -94.5, "team aura should boost teammate's movement distance");
  } finally {
    Date.now = originalNow;
  }
});


test("loot snapshot seeds safe, spaced drops and preserves claimed state", async () => {
  const { instance, storage } = makeInstance();
  const drops = await instance.getLootSnapshot();
  assert.ok(drops.length >= 8, "the island should receive enough loot containers");
  for (const drop of drops) {
    assert.equal(isWorldPositionSafe(drop.position.x, drop.position.z, 1.0), true);
    assert.equal(drop.claimed, undefined);
  }
  const again = await instance.getLootSnapshot();
  assert.deepEqual(again, drops);
  assert.ok(drops.some((drop) => drop.itemId === "vehicle_repair_kit"), "repair kits should exist in the server loot table");
  assert.ok(await storage.get("loot:seeded"));
});

test("building loot is server-seeded at fixed interior points and backfilled without resetting existing drops", async () => {
  const { instance, storage } = makeInstance();
  await storage.put("loot:seeded", { createdAt: 1234, count: 24 });
  await storage.put("loot:drop:loot_01", {
    dropId: "loot_01", itemId: "field_kit", amount: 1,
    position: { x: 10, y: 0.25, z: 10 }, claimed: true, createdAt: 1234
  });

  const drops = await instance.getLootSnapshot();
  const expected = {
    loot_25: { itemId: "pulse_cell", amount: 36, position: { x: -4.3, y: 0.25, z: 65.9 } },
    loot_26: { itemId: "field_kit", amount: 1, position: { x: -1.5, y: 0.25, z: 65.7 } },
    loot_27: { itemId: "barrier_pod", amount: 1, position: { x: -4.2, y: 0.25, z: 72.1 } },
    loot_28: { itemId: "energy_cell", amount: 24, position: { x: 66.0, y: 0.25, z: -65.5 } },
    loot_29: { itemId: "armor_plate", amount: 1, position: { x: 75.0, y: 0.25, z: -72.5 } },
    loot_30: { itemId: "nova_repeater", amount: 1, position: { x: 75.0, y: 0.25, z: -65.5 } }
  };
  const byId = new Map(drops.map((drop) => [drop.dropId, drop]));
  for (const [dropId, definition] of Object.entries(expected)) {
    const drop = byId.get(dropId);
    assert.ok(drop, dropId + " should be present in the server snapshot");
    assert.equal(drop.itemId, definition.itemId);
    assert.equal(drop.amount, definition.amount);
    assert.deepEqual(drop.position, definition.position);
    assert.equal(isWorldPositionSafe(drop.position.x, drop.position.z, 1.0), true);
  }
  assert.equal((await storage.get("loot:seeded")).count, 30);
  assert.equal((await storage.get("loot:drop:loot_01")).claimed, true);
});

test("indoor loot claims use server-owned item data and server-owned player distance", async () => {
  const { instance, storage, state } = makeInstance();
  const drops = await instance.getLootSnapshot();
  const drop = drops.find((entry) => entry.dropId === "loot_25");
  assert.ok(drop);
  storage.data.set("meta", { matchId: "zs_0123456789abcdefabcd" });
  storage.data.set("player:indoor-looter", {
    playerId: "indoor-looter", playerRef: "P-INDOOR01", connectionId: "indoor-connection",
    position: { x: drop.position.x + 30, y: 1.2, z: drop.position.z },
    health: 200, mp: 0, eliminated: false, connected: true
  });
  const messages = [];
  const socket = {
    deserializeAttachment: () => ({ playerId: "indoor-looter", connectionId: "indoor-connection" }),
    send: (raw) => messages.push(JSON.parse(raw))
  };
  state.sockets.push(socket);

  await instance.webSocketMessage(socket, JSON.stringify({ type: "loot_claim", dropId: drop.dropId }));
  assert.equal(messages.at(-1).code, "LOOT_TOO_FAR");

  const player = await storage.get("player:indoor-looter");
  player.position = { x: drop.position.x, y: 1.2, z: drop.position.z };
  await storage.put("player:indoor-looter", player);
  await instance.webSocketMessage(socket, JSON.stringify({
    type: "loot_claim", dropId: drop.dropId,
    itemId: "nova_repeater", amount: 999,
    position: { x: 0, y: 0, z: 0 }
  }));

  const updated = await storage.get("player:indoor-looter");
  assert.equal(updated.inventory.items.pulse_cell, 36);
  assert.equal(updated.inventory.items.nova_repeater, undefined);
  assert.equal(messages.some((packet) => packet.type === "loot_claimed"
    && packet.dropId === drop.dropId
    && packet.itemId === "pulse_cell"
    && packet.amount === 36), true);
  assert.equal((await instance.getLootSnapshot()).some((entry) => entry.dropId === drop.dropId), false);
});

test("aircraft and parachute phases are driven by the authoritative match clock", () => {
  const { instance } = makeInstance();
  const startedAt = 1_000_000;
  assert.equal(instance.getAirdropStates({ startedAt }, startedAt + 119_999).length, 0);
  const inbound = instance.getAirdropStates({ startedAt }, startedAt + 120_000);
  assert.equal(inbound.length, 1);
  assert.equal(inbound[0].aircraftActive, true);
  assert.equal(inbound[0].parachuteActive, false);
  assert.equal(inbound[0].aircraftPosition.y, 32);
  const release = instance.getAirdropStates({ startedAt }, startedAt + 126_000);
  assert.equal(release[0].aircraftActive, true);
  assert.equal(release[0].parachuteActive, true);
  assert.equal(release[0].parachutePosition.y, 32);
  assert.equal(release[0].landingPosition.x, release[0].parachutePosition.x);
  const descending = instance.getAirdropStates({ startedAt }, startedAt + 130_000);
  assert.ok(descending[0].parachutePosition.y < 32);
  assert.ok(descending[0].parachutePosition.y > 1.15);
  assert.equal(descending[0].aircraftActive, true);
  const final = instance.getAirdropStates({ startedAt }, startedAt + 133_000);
  assert.equal(final[0].aircraftActive, false);
  assert.equal(final[0].parachuteActive, true);
  assert.equal(instance.getAirdropStates({ startedAt }, startedAt + 138_000).length, 0);
});

test("scheduled airdrops become claimable only after parachutes reach safe landing points", async () => {
  const { instance, storage } = makeInstance();
  const startedAt = 1_000_000;
  await instance.getLootSnapshot();
  const before = await instance.spawnScheduledAirdrops({ startedAt }, startedAt + 137_999);
  assert.equal(before, false);
  assert.equal((await instance.getLootSnapshot()).some((drop) => drop.dropId === "loot_90"), false);
  const first = await instance.spawnScheduledAirdrops({ startedAt }, startedAt + 138_000);
  assert.equal(first, true);
  const drops = await instance.getLootSnapshot();
  const airdrop = drops.find((drop) => drop.dropId === "loot_90");
  assert.ok(airdrop);
  assert.equal(airdrop.airdrop, true);
  assert.equal(airdrop.itemId, "nova_repeater");
  assert.equal(drops.some((drop) => drop.dropId === "loot_04"), false, "the landing point should not contain overlapping ground loot");
  assert.equal(isWorldPositionSafe(airdrop.position.x, airdrop.position.z, 1.0), true);
  assert.equal(await instance.spawnScheduledAirdrops({ startedAt }, startedAt + 138_500), false);
  assert.ok(await instance.spawnScheduledAirdrops({ startedAt }, startedAt + 8 * 60_000));
  const allAirdrops = (await instance.getLootSnapshot()).filter((drop) => drop.airdrop);
  assert.equal(allAirdrops.length, 3);
  for (const supply of allAirdrops) assert.equal(isWorldPositionSafe(supply.position.x, supply.position.z, 1.0), true);
  assert.ok(await storage.get("loot:drop:loot_90"));
});

test("vehicle spawns are seeded once at separated collision-safe island locations", async () => {
  const { instance, storage } = makeInstance();
  const vehicles = await instance.getVehicleSnapshot();
  assert.equal(vehicles.length, 8);
  assert.equal((await instance.getVehicleSnapshot()).length, 8);
  assert.ok(await storage.get("vehicles:seeded"));
  for (const vehicle of vehicles) {
    assert.equal(isWorldPositionSafe(vehicle.position.x, vehicle.position.z, 1.9), true);
    assert.equal(vehicle.seatCount, 2);
    assert.equal(vehicle.speed, 0);
    assert.equal(vehicle.health, 300);
    assert.equal(vehicle.maxHealth, 300);
    assert.equal(vehicle.destroyed, false);
    assert.equal(vehicle.driverRef, "");
    assert.equal(vehicle.passengerRef, "");
  }
  for (let index = 0; index < vehicles.length; index++) {
    for (let other = index + 1; other < vehicles.length; other++) {
      const a = vehicles[index].position;
      const b = vehicles[other].position;
      assert.ok(Math.hypot(a.x - b.x, a.z - b.z) >= 28);
    }
  }
});

test("server vehicle movement stops before overlapping another vehicle", async () => {
  const { instance, storage, state } = makeInstance();
  const originalNow = Date.now;
  let now = 80_000;
  Date.now = () => now;
  try {
    const vehicles = await instance.getVehicleSnapshot();
    const first = vehicles[0];
    const second = vehicles[1];
    let safePoint = null;
    for (let x = -75; x <= 75 && !safePoint; x += 5) {
      for (let z = -75; z <= 75; z += 5) {
        if (isWorldPositionSafe(x, z, 1.9)
          && isWorldPositionSafe(x, z - 0.2, 1.9)
          && isWorldPositionSafe(x, z - 3.5, 1.9)) {
          safePoint = { x, z };
          break;
        }
      }
    }
    assert.ok(safePoint);
    const firstStored = await storage.get("vehicle:" + first.vehicleId);
    const secondStored = await storage.get("vehicle:" + second.vehicleId);
    await storage.put("vehicle:" + first.vehicleId, {
      ...firstStored, position: { x: safePoint.x, y: 1.0, z: safePoint.z }, rotationY: 0, speed: 10
    });
    await storage.put("vehicle:" + second.vehicleId, {
      ...secondStored, position: { x: safePoint.x, y: 1.0, z: safePoint.z - 3.5 }
    });
    storage.data.set("player:collision-driver", {
      playerId: "collision-driver", playerRef: "P-COLLISION01",
      connectionId: "collision-connection",
      position: { x: safePoint.x, y: 1.2, z: safePoint.z },
      groundY: 1.2, rotationY: 0, health: 200, mp: 0,
      eliminated: false, connected: true
    });
    const packets = [];
    const socket = {
      deserializeAttachment: () => ({ playerId: "collision-driver", connectionId: "collision-connection" }),
      send: (raw) => packets.push(JSON.parse(raw))
    };
    state.sockets.push(socket);
    await instance.webSocketMessage(socket, JSON.stringify({
      type: "vehicle_enter", vehicleId: first.vehicleId
    }));
    now += 100;
    await instance.webSocketMessage(socket, JSON.stringify({
      type: "vehicle_input", seq: 1, steer: 0, throttle: 1
    }));
    const stopped = await storage.get("vehicle:" + first.vehicleId);
    assert.deepEqual(stopped.position, { x: safePoint.x, y: 1.0, z: safePoint.z });
    assert.equal(stopped.speed, 0);
    assert.equal(stopped.health, 252);
    assert.equal(stopped.destroyed, false);
    const impactedSecond = await storage.get("vehicle:" + second.vehicleId);
    assert.equal(impactedSecond.health, 276);
    assert.equal(packets.some((packet) => packet.type === "vehicle_impact" && packet.damage === 48), true);
  } finally {
    Date.now = originalNow;
  }
});

test("positive vehicle steering input turns toward the right side", async () => {
  const { instance, storage, state } = makeInstance();
  const originalNow = Date.now;
  let now = 90_000;
  Date.now = () => now;
  try {
    const vehicles = await instance.getVehicleSnapshot();
    const vehicle = vehicles[0];
    let safePoint = null;
    for (let x = -70; x <= 70 && !safePoint; x += 5) {
      for (let z = -70; z <= 70; z += 5) {
        const farFromFleet = vehicles.slice(1).every((other) =>
          Math.hypot(x - other.position.x, z - other.position.z) > 8
        );
        if (farFromFleet && isWorldPositionSafe(x, z, 1.9)
          && isWorldPositionSafe(x + 0.1, z - 0.2, 1.9)) {
          safePoint = { x, z };
          break;
        }
      }
    }
    assert.ok(safePoint);
    const stored = await storage.get("vehicle:" + vehicle.vehicleId);
    await storage.put("vehicle:" + vehicle.vehicleId, {
      ...stored, position: { x: safePoint.x, y: 1.0, z: safePoint.z }, rotationY: 0
    });
    storage.data.set("player:right-steer", {
      playerId: "right-steer", playerRef: "P-RIGHTSTEER",
      connectionId: "right-steer-connection",
      position: { x: safePoint.x, y: 1.2, z: safePoint.z },
      groundY: 1.2, rotationY: 0, health: 200, mp: 0,
      eliminated: false, connected: true
    });
    const socket = {
      deserializeAttachment: () => ({ playerId: "right-steer", connectionId: "right-steer-connection" }),
      send: () => {}
    };
    state.sockets.push(socket);
    await instance.webSocketMessage(socket, JSON.stringify({
      type: "vehicle_enter", vehicleId: vehicle.vehicleId
    }));
    now += 100;
    await instance.webSocketMessage(socket, JSON.stringify({
      type: "vehicle_input", seq: 1, steer: 1, throttle: 1
    }));
    const moved = await storage.get("vehicle:" + vehicle.vehicleId);
    assert.ok(moved.rotationY < 0);
    assert.ok(moved.position.x > safePoint.x);
  } finally {
    Date.now = originalNow;
  }
});

test("vehicle impacts apply server-calculated damage and destroyed vehicles stop accepting driving", async () => {
  const { instance, storage, state } = makeInstance();
  const originalNow = Date.now;
  let now = 100_000;
  Date.now = () => now;
  try {
    const vehicles = await instance.getVehicleSnapshot();
    const first = vehicles[0];
    const second = vehicles[1];
    let safePoint = null;
    for (let x = -75; x <= 75 && !safePoint; x += 5) {
      for (let z = -75; z <= 75; z += 5) {
        if (isWorldPositionSafe(x, z, 1.9) && isWorldPositionSafe(x, z - 3.5, 1.9)) {
          safePoint = { x, z };
          break;
        }
      }
    }
    assert.ok(safePoint);
    const firstStored = await storage.get("vehicle:" + first.vehicleId);
    const secondStored = await storage.get("vehicle:" + second.vehicleId);
    await storage.put("vehicle:" + first.vehicleId, {
      ...firstStored, position: { x: safePoint.x, y: 1.0, z: safePoint.z },
      speed: 10, health: 25, destroyed: false
    });
    await storage.put("vehicle:" + second.vehicleId, {
      ...secondStored, position: { x: safePoint.x, y: 1.0, z: safePoint.z - 3.5 }
    });
    storage.data.set("player:impact-driver", {
      playerId: "impact-driver", playerRef: "P-IMPACT001",
      connectionId: "impact-driver-connection",
      position: { x: safePoint.x, y: 1.2, z: safePoint.z },
      groundY: 1.2, rotationY: 0, health: 200, mp: 0,
      eliminated: false, connected: true
    });
    const packets = [];
    const socket = {
      deserializeAttachment: () => ({ playerId: "impact-driver", connectionId: "impact-driver-connection" }),
      send: (raw) => packets.push(JSON.parse(raw))
    };
    state.sockets.push(socket);
    await instance.webSocketMessage(socket, JSON.stringify({
      type: "vehicle_enter", vehicleId: first.vehicleId
    }));
    now += 100;
    await instance.webSocketMessage(socket, JSON.stringify({
      type: "vehicle_input", seq: 1, steer: 0, throttle: 1,
      damage: 0, health: 300, impactDamage: 0
    }));
    const destroyed = await storage.get("vehicle:" + first.vehicleId);
    assert.equal(destroyed.health, 0);
    assert.equal(destroyed.destroyed, true);
    assert.equal(destroyed.speed, 0);
    assert.equal(packets.some((packet) => packet.type === "vehicle_impact" && packet.destroyed === true), true);
    now += 100;
    await instance.webSocketMessage(socket, JSON.stringify({
      type: "vehicle_input", seq: 2, steer: 0, throttle: 1
    }));
    assert.equal(packets.at(-1).code, "VEHICLE_DESTROYED");
    const entered = await instance.storage.get("player:impact-driver");
    assert.equal(entered.vehicleId, first.vehicleId);
  } finally {
    Date.now = originalNow;
  }
});

test("vehicle repair consumes one repair kit and restores at most the server repair amount", async () => {
  const { instance, storage, state } = makeInstance();
  const originalNow = Date.now;
  let now = 120_000;
  Date.now = () => now;
  try {
    const vehicles = await instance.getVehicleSnapshot();
    const vehicle = vehicles[0];
    const storedVehicle = await storage.get("vehicle:" + vehicle.vehicleId);
    await storage.put("vehicle:" + vehicle.vehicleId, {
      ...storedVehicle, health: 100, destroyed: true, speed: 0
    });
    storage.data.set("player:repairer", {
      playerId: "repairer", playerRef: "P-REPAIR001",
      connectionId: "repairer-connection",
      position: { x: vehicle.position.x, y: 1.2, z: vehicle.position.z },
      groundY: 1.2, rotationY: 0, health: 200, mp: 0,
      eliminated: false, connected: true, vehicleId: "", vehicleSeat: "",
      inventory: { items: { vehicle_repair_kit: 2 } }
    });
    const packets = [];
    const socket = {
      deserializeAttachment: () => ({ playerId: "repairer", connectionId: "repairer-connection" }),
      send: (raw) => packets.push(JSON.parse(raw))
    };
    state.sockets.push(socket);
    await instance.webSocketMessage(socket, JSON.stringify({
      type: "vehicle_repair", vehicleId: vehicle.vehicleId,
      amount: 9999, health: 300
    }));
    const repaired = await storage.get("vehicle:" + vehicle.vehicleId);
    const repairedPlayer = await storage.get("player:repairer");
    assert.equal(repaired.health, 225);
    assert.equal(repaired.destroyed, false);
    assert.equal(repairedPlayer.inventory.items.vehicle_repair_kit, 1);
    assert.equal(packets.some((packet) => packet.type === "vehicle_repaired" && packet.restored === 125), true);

    await instance.webSocketMessage(socket, JSON.stringify({
      type: "vehicle_repair", vehicleId: vehicle.vehicleId
    }));
    assert.equal(packets.at(-1).code, "REPAIR_COOLDOWN");

    now += 2000;
    await instance.webSocketMessage(socket, JSON.stringify({
      type: "vehicle_repair", vehicleId: vehicle.vehicleId
    }));
    assert.equal((await storage.get("vehicle:" + vehicle.vehicleId)).health, 300);
    assert.equal((await storage.get("player:repairer")).inventory.items.vehicle_repair_kit, undefined);
  } finally {
    Date.now = originalNow;
  }
});

test("vehicle repair rejects missing kits and players outside repair range", async () => {
  const { instance, storage, state } = makeInstance();
  const vehicles = await instance.getVehicleSnapshot();
  const vehicle = vehicles[0];
  const storedVehicle = await storage.get("vehicle:" + vehicle.vehicleId);
  await storage.put("vehicle:" + vehicle.vehicleId, { ...storedVehicle, health: 100 });
  storage.data.set("player:no-kit", {
    playerId: "no-kit", connectionId: "no-kit-connection",
    position: { x: vehicle.position.x, y: 1.2, z: vehicle.position.z },
    health: 200, eliminated: false, connected: true, inventory: { items: {} }
  });
  storage.data.set("player:far-away", {
    playerId: "far-away", connectionId: "far-away-connection",
    position: { x: vehicle.position.x + 80, y: 1.2, z: vehicle.position.z },
    health: 200, eliminated: false, connected: true, inventory: { items: { vehicle_repair_kit: 1 } }
  });
  const packets = new Map();
  for (const id of ["no-kit", "far-away"]) {
    const messages = [];
    packets.set(id, messages);
    const socket = {
      deserializeAttachment: () => ({ playerId: id, connectionId: id + "-connection" }),
      send: (raw) => messages.push(JSON.parse(raw))
    };
    state.sockets.push(socket);
    await instance.webSocketMessage(socket, JSON.stringify({ type: "vehicle_repair", vehicleId: vehicle.vehicleId }));
  }
  assert.equal(packets.get("no-kit").at(-1).code, "NO_REPAIR_KIT");
  assert.equal(packets.get("far-away").at(-1).code, "VEHICLE_TOO_FAR");
  assert.equal((await storage.get("vehicle:" + vehicle.vehicleId)).health, 100);
});

test("vehicle headlights are controlled only by the active driver and appear in snapshots", async () => {
  const { instance, storage, state } = makeInstance();
  const vehicle = (await instance.getVehicleSnapshot())[0];
  await storage.put("vehicle:" + vehicle.vehicleId, {
    ...await storage.get("vehicle:" + vehicle.vehicleId),
    driverId: "light-driver",
    driverRef: "P-LIGHT001"
  });
  storage.data.set("player:light-driver", {
    playerId: "light-driver", playerRef: "P-LIGHT001",
    connectionId: "light-connection", connected: true, eliminated: false,
    vehicleId: vehicle.vehicleId, vehicleSeat: "driver",
    position: { x: vehicle.position.x, y: 1.2, z: vehicle.position.z }
  });
  const messages = [];
  const socket = {
    deserializeAttachment: () => ({ playerId: "light-driver", connectionId: "light-connection" }),
    send: raw => messages.push(JSON.parse(raw))
  };
  state.sockets.push(socket);
  await instance.webSocketMessage(socket, JSON.stringify({ type: "vehicle_lights", enabled: true }));
  assert.equal((await storage.get("vehicle:" + vehicle.vehicleId)).headlights, true);
  assert.equal((await instance.getVehicleSnapshot())[0].headlights, true);
  assert.equal(messages.some(packet => packet.type === "vehicle_action" && packet.ok === true), true);
});

test("vehicle horn is broadcast to the match and rate limited by the server", async () => {
  const { instance, storage, state } = makeInstance();
  const vehicle = (await instance.getVehicleSnapshot())[0];
  await storage.put("vehicle:" + vehicle.vehicleId, {
    ...await storage.get("vehicle:" + vehicle.vehicleId),
    driverId: "horn-driver",
    driverRef: "P-HORN001"
  });
  storage.data.set("player:horn-driver", {
    playerId: "horn-driver", playerRef: "P-HORN001",
    connectionId: "horn-connection", connected: true, eliminated: false,
    vehicleId: vehicle.vehicleId, vehicleSeat: "driver",
    position: { x: vehicle.position.x, y: 1.2, z: vehicle.position.z }
  });
  const messages = [];
  const socket = {
    deserializeAttachment: () => ({ playerId: "horn-driver", connectionId: "horn-connection" }),
    send: raw => messages.push(JSON.parse(raw))
  };
  state.sockets.push(socket);
  const originalNow = Date.now;
  let now = 300_000;
  Date.now = () => now;
  try {
    await instance.webSocketMessage(socket, JSON.stringify({ type: "vehicle_horn" }));
    assert.equal(messages.some(packet => packet.type === "vehicle_horn" && packet.vehicleId === vehicle.vehicleId), true);
    await instance.webSocketMessage(socket, JSON.stringify({ type: "vehicle_horn" }));
    assert.equal(messages.at(-1).code, "HORN_COOLDOWN");
    now += 1201;
    await instance.webSocketMessage(socket, JSON.stringify({ type: "vehicle_horn" }));
    assert.equal(messages.filter(packet => packet.type === "vehicle_horn").length, 2);
  } finally {
    Date.now = originalNow;
  }
});

test("server validates vehicle seats, driver controls, passenger sync and safe exit", async () => {
  const { instance, storage, state } = makeInstance();
  const originalNow = Date.now;
  let now = 50_000;
  Date.now = () => now;
  try {
    const vehicles = await instance.getVehicleSnapshot();
    const vehicle = vehicles[0];
    let safePoint = null;
    for (let x = -75; x <= 75 && !safePoint; x += 5) {
      for (let z = -75; z <= 75; z += 5) {
        if (isWorldPositionSafe(x, z, 1.9)
          && isWorldPositionSafe(x, z - 0.2, 1.9)
          && isWorldPositionSafe(x - 2.8, z, 0.8)
          && isWorldPositionSafe(x + 2.8, z, 0.8)) {
          safePoint = { x, z };
          break;
        }
      }
    }
    assert.ok(safePoint, "tests require an open vehicle bay");
    const storedVehicle = await storage.get("vehicle:" + vehicle.vehicleId);
    await storage.put("vehicle:" + vehicle.vehicleId, {
      ...storedVehicle,
      position: { x: safePoint.x, y: 1.0, z: safePoint.z },
      rotationY: 0
    });

    const messages = new Map();
    const sockets = {};
    for (const [id, playerRef] of [["driver", "P-DRIVER01"], ["passenger", "P-PASSENGER"], ["third", "P-THIRD0001"]]) {
      storage.data.set("player:" + id, {
        playerId: id, playerRef, connectionId: id + "-connection",
        position: { x: safePoint.x, y: 1.2, z: safePoint.z },
        groundY: 1.2, rotationY: 0, health: 200, mp: 0,
        eliminated: false, connected: true, vehicleId: "", vehicleSeat: ""
      });
      messages.set(id, []);
      sockets[id] = {
        deserializeAttachment: () => ({ playerId: id, connectionId: id + "-connection" }),
        send: (raw) => messages.get(id).push(JSON.parse(raw))
      };
      state.sockets.push(sockets[id]);
    }

    await instance.webSocketMessage(sockets.driver, JSON.stringify({ type: "vehicle_enter", vehicleId: vehicle.vehicleId }));
    assert.equal((await storage.get("player:driver")).vehicleSeat, "driver");
    await instance.webSocketMessage(sockets.passenger, JSON.stringify({ type: "vehicle_enter", vehicleId: vehicle.vehicleId }));
    assert.equal((await storage.get("player:passenger")).vehicleSeat, "passenger");
    await instance.webSocketMessage(sockets.driver, JSON.stringify({
      type: "input", seq: 1, moveX: 1, moveZ: 0, yaw: 0.5
    }));
    assert.equal(messages.get("driver").at(-1).code, "IN_VEHICLE");
    assert.equal((await storage.get("player:driver")).position.z, safePoint.z);
    await instance.webSocketMessage(sockets.third, JSON.stringify({ type: "vehicle_enter", vehicleId: vehicle.vehicleId }));
    assert.equal(messages.get("third").at(-1).code, "VEHICLE_FULL");

    now += 100;
    await instance.webSocketMessage(sockets.driver, JSON.stringify({
      type: "vehicle_input", seq: 1, steer: 0, throttle: 1,
      x: 99999, z: 99999, damage: 99999
    }));
    const movedVehicle = await storage.get("vehicle:" + vehicle.vehicleId);
    const movedDriver = await storage.get("player:driver");
    const movedPassenger = await storage.get("player:passenger");
    assert.ok(movedVehicle.position.z < safePoint.z);
    assert.ok(Math.abs(movedDriver.position.z - movedVehicle.position.z) < 1e-9);
    assert.ok(Math.abs(movedPassenger.position.z - movedVehicle.position.z) < 1e-9);
    assert.equal(movedVehicle.speed <= 12.0, true);
    await instance.webSocketMessage(sockets.passenger, JSON.stringify({ type: "vehicle_input", seq: 1, steer: 1, throttle: 1 }));
    assert.equal(messages.get("passenger").at(-1).code, "DRIVER_SEAT_REQUIRED");

    now += 100;
    await instance.webSocketMessage(sockets.driver, JSON.stringify({ type: "vehicle_exit" }));
    const exited = await storage.get("player:driver");
    const parkedVehicle = await storage.get("vehicle:" + vehicle.vehicleId);
    assert.equal(exited.vehicleId, "");
    assert.equal(exited.vehicleSeat, "");
    assert.equal(parkedVehicle.driverId, "");
    assert.equal(parkedVehicle.speed, 0);
    assert.equal(isWorldPositionSafe(exited.position.x, exited.position.z, 0.8), true);
    assert.equal(parkedVehicle.passengerId, "passenger");
  } finally {
    Date.now = originalNow;
  }
});

test("elimination releases the occupied vehicle and stops a driven vehicle", async () => {
  const { instance, storage } = makeInstance();
  const vehicles = await instance.getVehicleSnapshot();
  const vehicleId = vehicles[0].vehicleId;
  const vehicle = await storage.get("vehicle:" + vehicleId);
  await storage.put("vehicle:" + vehicleId, {
    ...vehicle, driverId: "fallen-driver", driverRef: "P-FALLEN01",
    passengerId: "riding-passenger", passengerRef: "P-PASSENGER",
    speed: 7.5
  });
  await storage.put("player:fallen-driver", {
    playerId: "fallen-driver", playerRef: "P-FALLEN01",
    position: vehicle.position, vehicleId, vehicleSeat: "driver",
    health: 10, shield: 0, mp: 0, eliminated: false,
    inventory: { items: { field_kit: 1 } }
  });
  const result = await instance.applyServerDamage(
    "fallen-driver", 20, "vehicle_elimination_01", "gameplay"
  );
  assert.equal(result.player.eliminated, true);
  assert.equal(result.player.vehicleId, "");
  assert.equal(result.player.vehicleSeat, "");
  const parked = await storage.get("vehicle:" + vehicleId);
  assert.equal(parked.driverId, "");
  assert.equal(parked.driverRef, "");
  assert.equal(parked.passengerId, "riding-passenger");
  assert.equal(parked.speed, 0);
});

test("loot claim checks range, stores inventory on server and broadcasts consumed drop", async () => {
  const { instance, storage, state } = makeInstance();
  const drops = await instance.getLootSnapshot();
  const drop = drops[0];
  storage.data.set("meta", { matchId: "zs_0123456789abcdefabcd" });
  storage.data.set("player:looter", {
    playerId: "looter", playerRef: "P-LOOTER01", connectionId: "loot-connection",
    position: { x: drop.position.x + 80, y: 1.2, z: drop.position.z },
    health: 200, mp: 0, eliminated: false, connected: true,
    inventory: undefined
  });
  const messages = [];
  const socket = {
    deserializeAttachment: () => ({ playerId: "looter", connectionId: "loot-connection" }),
    send: (raw) => messages.push(JSON.parse(raw))
  };
  state.sockets.push(socket);

  await instance.webSocketMessage(socket, JSON.stringify({ type: "loot_claim", dropId: drop.dropId }));
  assert.equal(messages.at(-1).code, "LOOT_TOO_FAR");

  const player = await storage.get("player:looter");
  player.position = { x: drop.position.x, y: 1.2, z: drop.position.z };
  await storage.put("player:looter", player);
  await instance.webSocketMessage(socket, JSON.stringify({
    type: "loot_claim", dropId: drop.dropId, itemId: "field_kit", amount: 999,
    position: { x: 0, y: 0, z: 0 }
  }));
  const updated = await storage.get("player:looter");
  const expected = publicInventory(updated.inventory);
  assert.equal(updated.inventory.items[drop.itemId], drop.amount);
  assert.deepEqual(messages.find((packet) => packet.type === "loot_claimed")?.inventory, expected);
  assert.equal(messages.some((packet) => packet.type === "loot_state"), true);
  assert.equal((await instance.getLootSnapshot()).some((entry) => entry.dropId === drop.dropId), false);

  await instance.webSocketMessage(socket, JSON.stringify({ type: "loot_claim", dropId: drop.dropId }));
  assert.equal(messages.at(-1).code, "LOOT_ALREADY_CLAIMED");
});

test("concurrent players cannot claim the same loot drop twice", async () => {
  const { instance, storage, state } = makeInstance();
  const [drop] = await instance.getLootSnapshot();
  storage.data.set("meta", { matchId: "zs_0123456789abcdefabcd" });
  for (const id of ["looter-a", "looter-b"]) {
    storage.data.set("player:" + id, {
      playerId: id, playerRef: "P-" + id.toUpperCase(), connectionId: "conn-" + id,
      position: { x: drop.position.x, y: 1.2, z: drop.position.z },
      health: 200, mp: 0, eliminated: false, connected: true
    });
  }
  const packets = [[], []];
  const sockets = ["looter-a", "looter-b"].map((id, index) => ({
    deserializeAttachment: () => ({ playerId: id, connectionId: "conn-" + id }),
    send: (raw) => packets[index].push(JSON.parse(raw))
  }));
  state.sockets.push(...sockets);
  await Promise.all(sockets.map((socket) => instance.webSocketMessage(socket, JSON.stringify({
    type: "loot_claim", dropId: drop.dropId
  }))));
  const outcomes = packets.flat().filter((packet) => packet.type === "loot_claimed" || packet.code === "LOOT_ALREADY_CLAIMED");
  assert.equal(outcomes.length, 2);
  assert.equal(outcomes.filter((packet) => packet.type === "loot_claimed").length, 1);
  assert.equal(outcomes.filter((packet) => packet.code === "LOOT_ALREADY_CLAIMED").length, 1);
});

test("equipment updates require item ownership and only expose public slots", async () => {
  const { instance, storage, state } = makeInstance();
  const drops = await instance.getLootSnapshot();
  const drop = drops.find((entry) => entry.itemId === "barrier_pod");
  assert.ok(drop, "the loot table should include at least one gadget");
  const playerId = "equip-player";
  storage.data.set("player:" + playerId, {
    playerId, playerRef: "P-EQUIP01", connectionId: "equip-connection",
    position: { x: drop.position.x, y: 1.2, z: drop.position.z },
    health: 200, mp: 0, eliminated: false, connected: true
  });
  const messages = [];
  const socket = {
    deserializeAttachment: () => ({ playerId, connectionId: "equip-connection" }),
    send: (raw) => messages.push(JSON.parse(raw))
  };
  state.sockets.push(socket);
  await instance.webSocketMessage(socket, JSON.stringify({ type: "equip_item", itemId: "barrier_pod" }));
  assert.equal(messages.at(-1).code, "ITEM_NOT_OWNED");

  await instance.webSocketMessage(socket, JSON.stringify({ type: "loot_claim", dropId: drop.dropId }));
  const inventory = (await storage.get("player:" + playerId)).inventory;
  const hasGadget = inventory.items.barrier_pod === 1;
  if (hasGadget) {
    await instance.webSocketMessage(socket, JSON.stringify({ type: "equip_item", itemId: "barrier_pod" }));
    assert.equal((await storage.get("player:" + playerId)).inventory.equipped.gadget, "barrier_pod");
    assert.equal(messages.some((packet) => packet.type === "equipment_updated"), true);
  } else {
    assert.equal(inventory.items[drop.itemId], drop.amount);
  }
});

test("clients cannot assign their own inventory or teleport to a loot drop", async () => {
  const { instance, storage, state } = makeInstance();
  const playerId = "forgery-player";
  storage.data.set("player:" + playerId, {
    playerId, playerRef: "P-FORGERY", connectionId: "forgery-connection",
    position: { x: 0, y: 1.2, z: 0 }, health: 200, mp: 0,
    eliminated: false, connected: true
  });
  const messages = [];
  const socket = {
    deserializeAttachment: () => ({ playerId, connectionId: "forgery-connection" }),
    send: (raw) => messages.push(JSON.parse(raw))
  };
  state.sockets.push(socket);
  await instance.webSocketMessage(socket, JSON.stringify({
    type: "inventory_update", items: { energy_cell: 60 }, position: { x: 80, y: 1.2, z: 80 }
  }));
  assert.equal(messages.at(-1).code, "INVALID_INPUT");
  const player = await storage.get("player:" + playerId);
  assert.equal(player.inventory, undefined);
  assert.deepEqual(player.position, { x: 0, y: 1.2, z: 0 });
});


test("server validates Field Kit and Energy Cell use and restores only bounded HP or MP", async () => {
  const { instance, storage, state } = makeInstance();
  const playerId = "consumable-player";
  storage.data.set("player:" + playerId, {
    playerId, playerRef: "P-CONSUME", connectionId: "consume-connection",
    position: { x: 12, y: 1.2, z: 24 }, health: 150, mp: 195,
    eliminated: false, connected: true,
    inventory: {
      items: { arc_tool: 1, field_kit: 1, energy_cell: 1 },
      equipped: { tool: "arc_tool", gadget: null }, armorLevel: 0
    }
  });
  const messages = [];
  const socket = {
    deserializeAttachment: () => ({ playerId, connectionId: "consume-connection" }),
    send: (raw) => messages.push(JSON.parse(raw))
  };
  state.sockets.push(socket);
  await instance.webSocketMessage(socket, JSON.stringify({
    type: "use_item", itemId: "field_kit", restored: 999, health: 200
  }));
  let player = await storage.get("player:" + playerId);
  assert.equal(player.health, 185);
  assert.equal(player.inventory.items.field_kit, undefined);
  assert.equal(messages.some((packet) => packet.type === "item_used" && packet.restored === 35), true);

  await instance.webSocketMessage(socket, JSON.stringify({
    type: "use_item", itemId: "energy_cell", restored: 999, mp: 0
  }));
  player = await storage.get("player:" + playerId);
  assert.equal(player.mp, 200);
  assert.equal(player.inventory.items.energy_cell, undefined);
  assert.equal(messages.some((packet) => packet.type === "item_used" && packet.restored === 5), true);
});

test("server does not consume items when use has no effect or item is not usable", async () => {
  const { instance, storage, state } = makeInstance();
  const playerId = "full-consumable";
  storage.data.set("player:" + playerId, {
    playerId, playerRef: "P-FULLKIT", connectionId: "full-connection",
    position: { x: 12, y: 1.2, z: 24 }, health: 200, mp: 200,
    eliminated: false, connected: true,
    inventory: {
      items: { arc_tool: 1, field_kit: 1, barrier_pod: 1 },
      equipped: { tool: "arc_tool", gadget: null }, armorLevel: 0
    }
  });
  const messages = [];
  const socket = {
    deserializeAttachment: () => ({ playerId, connectionId: "full-connection" }),
    send: (raw) => messages.push(JSON.parse(raw))
  };
  state.sockets.push(socket);
  await instance.webSocketMessage(socket, JSON.stringify({ type: "use_item", itemId: "field_kit" }));
  assert.equal(messages.at(-1).code, "NO_EFFECT");
  await instance.webSocketMessage(socket, JSON.stringify({ type: "use_item", itemId: "barrier_pod" }));
  assert.equal(messages.at(-1).code, "ITEM_NOT_USABLE");
  const player = await storage.get("player:" + playerId);
  assert.equal(player.inventory.items.field_kit, 1);
  assert.equal(player.inventory.items.barrier_pod, 1);
});

test("consumable inventory helper never consumes equipment or resources through unsupported actions", () => {
  const invalid = consumeInventoryItem({ items: { arc_tool: 1, energy_cell: 2 } }, "arc_tool");
  assert.deepEqual(invalid, { ok: false, code: "ITEM_NOT_USABLE" });
});


test("armor plates reduce server damage after shield absorption with a 30 percent cap", async () => {
  const { instance, storage } = makeInstance();
  storage.data.set("player:armored", {
    playerId: "armored", playerRef: "P-ARMORED",
    position: { x: 10, y: 1.2, z: 10 },
    health: 200, mp: 0, shield: 20, eliminated: false,
    inventory: {
      items: { arc_tool: 1, armor_plate: 2 },
      equipped: { tool: "arc_tool", gadget: null },
      armorLevel: 2
    }
  });
  const result = await instance.applyServerDamage("armored", 100, "armor_event_0001", "gameplay");
  assert.equal(result.ok, true);
  assert.equal(result.shieldAbsorbed, 20);
  assert.equal(result.armorAbsorbed, 16);
  assert.equal(result.damageApplied, 64);
  assert.equal(result.player.health, 136);
  assert.equal((await storage.get("player:armored")).shield, 0);
});

test("armor reduction is zero without plates and capped at 30 percent", async () => {
  const { instance, storage } = makeInstance();
  storage.data.set("player:no-armor", {
    playerId: "no-armor", playerRef: "P-NOARMOR",
    position: { x: 10, y: 1.2, z: 10 }, health: 200, mp: 0, shield: 0, eliminated: false,
    inventory: { items: { arc_tool: 1 }, equipped: { tool: "arc_tool", gadget: null }, armorLevel: 0 }
  });
  storage.data.set("player:max-armor", {
    playerId: "max-armor", playerRef: "P-MAXARMOR",
    position: { x: 20, y: 1.2, z: 20 }, health: 200, mp: 0, shield: 0, eliminated: false,
    inventory: {
      items: { arc_tool: 1, armor_plate: 3 },
      equipped: { tool: "arc_tool", gadget: null }, armorLevel: 3
    }
  });
  const normal = await instance.applyServerDamage("no-armor", 80, "armor_event_0002", "storm");
  const armored = await instance.applyServerDamage("max-armor", 80, "armor_event_0003", "storm");
  assert.equal(normal.damageApplied, 80);
  assert.equal(normal.armorAbsorbed, 0);
  assert.equal(armored.armorAbsorbed, 24);
  assert.equal(armored.damageApplied, 56);
});

test("elimination transfers the player's inventory into a private-content loot crate", async () => {
  const { instance, storage } = makeInstance();
  storage.data.set("player:fallen", {
    playerId: "fallen", playerRef: "P-FALLEN01", connectionId: "fall-connection",
    position: { x: 14, y: 1.2, z: 16 }, health: 50, mp: 0, shield: 0,
    eliminated: false, connected: true,
    inventory: {
      items: { arc_tool: 1, barrier_pod: 1, field_kit: 2, armor_plate: 2, energy_cell: 14 },
      equipped: { tool: "arc_tool", gadget: "barrier_pod" }, armorLevel: 2
    }
  });
  const result = await instance.applyServerDamage("fallen", 100, "death_event_0001", "gameplay");
  assert.equal(result.ok, true);
  assert.equal(result.player.eliminated, true);
  assert.equal(result.player.lootCrate.itemCount, 19);
  assert.equal(Object.hasOwn(result.player.lootCrate, "contents"), false);

  const fallen = await storage.get("player:fallen");
  assert.deepEqual(fallen.inventory.items, { arc_tool: 1 });
  assert.equal(fallen.inventory.equipped.gadget, null);

  const crate = await storage.get("loot-crate:crate_death_event_0001");
  assert.deepEqual(crate.contents, {
    barrier_pod: 1, field_kit: 2, armor_plate: 2, energy_cell: 14
  });
  const snapshots = await instance.getLootCrateSnapshot();
  assert.equal(snapshots.some((item) => item.crateId === crate.crateId && item.itemCount === 19), true);
});

test("survivors can partially claim elimination caches and the crate keeps its remainder", async () => {
  const { instance, storage, state } = makeInstance();
  const crateId = "crate_death_event_0002";
  storage.data.set("player:fallen-owner", {
    playerId: "fallen-owner", playerRef: "P-FALLEN02", health: 0, mp: 0, eliminated: true,
    position: { x: 18, y: 1.2, z: 18 },
    lootCrate: { crateId, position: { x: 18, y: 1.2, z: 18 }, itemCount: 12, createdAt: 1 }
  });
  storage.data.set("loot-crate:" + crateId, {
    crateId, ownerPlayerId: "fallen-owner",
    position: { x: 18, y: 1.2, z: 18 },
    contents: { energy_cell: 10, field_kit: 2, barrier_pod: 1 },
    itemCount: 13, createdAt: 1
  });
  storage.data.set("player:scavenger", {
    playerId: "scavenger", playerRef: "P-SCAVENGER", connectionId: "scavenger-connection",
    position: { x: 18, y: 1.2, z: 18 }, health: 200, mp: 0, eliminated: false, connected: true,
    inventory: {
      items: { arc_tool: 1, energy_cell: 59, field_kit: 4 },
      equipped: { tool: "arc_tool", gadget: null }, armorLevel: 0
    }
  });
  const messages = [];
  const socket = {
    deserializeAttachment: () => ({ playerId: "scavenger", connectionId: "scavenger-connection" }),
    send: (raw) => messages.push(JSON.parse(raw))
  };
  state.sockets.push(socket);

  await instance.webSocketMessage(socket, JSON.stringify({ type: "crate_claim", crateId }));
  const scavenger = await storage.get("player:scavenger");
  assert.equal(scavenger.inventory.items.energy_cell, 60);
  assert.equal(scavenger.inventory.items.field_kit, 5);
  assert.equal(scavenger.inventory.items.barrier_pod, 1);
  const remaining = await storage.get("loot-crate:" + crateId);
  assert.deepEqual(remaining.contents, { energy_cell: 9, field_kit: 1 });
  assert.equal(remaining.itemCount, 10);
  assert.equal(messages.some((packet) => packet.type === "crate_claimed" && packet.remainingCount === 10), true);
  assert.equal((await storage.get("player:fallen-owner")).lootCrate.itemCount, 10);
});

test("crate claims enforce proximity, living player status and inventory capacity", async () => {
  const { instance, storage, state } = makeInstance();
  const crateId = "crate_death_event_0003";
  storage.data.set("loot-crate:" + crateId, {
    crateId, ownerPlayerId: "fallen", position: { x: 20, y: 1.2, z: 20 },
    contents: { barrier_pod: 1 }, itemCount: 1, createdAt: 1
  });
  storage.data.set("player:far-player", {
    playerId: "far-player", playerRef: "P-FARPLAYER", connectionId: "far-connection",
    position: { x: -20, y: 1.2, z: -20 }, health: 200, mp: 0, eliminated: false, connected: true
  });
  storage.data.set("player:dead-player", {
    playerId: "dead-player", playerRef: "P-DEADPLAYER", connectionId: "dead-connection",
    position: { x: 20, y: 1.2, z: 20 }, health: 0, mp: 0, eliminated: true, connected: true
  });
  const packets = [];
  const farSocket = {
    deserializeAttachment: () => ({ playerId: "far-player", connectionId: "far-connection" }),
    send: (raw) => packets.push(JSON.parse(raw))
  };
  const deadSocket = {
    deserializeAttachment: () => ({ playerId: "dead-player", connectionId: "dead-connection" }),
    send: (raw) => packets.push(JSON.parse(raw))
  };
  state.sockets.push(farSocket, deadSocket);
  await instance.webSocketMessage(farSocket, JSON.stringify({ type: "crate_claim", crateId }));
  assert.equal(packets.at(-1).code, "CRATE_TOO_FAR");
  await instance.webSocketMessage(deadSocket, JSON.stringify({ type: "crate_claim", crateId }));
  assert.equal(packets.at(-1).code, "PLAYER_ELIMINATED");
  assert.ok(await storage.get("loot-crate:" + crateId));
});

test("a fully collected crate is removed and cannot be claimed twice", async () => {
  const { instance, storage, state } = makeInstance();
  const crateId = "crate_death_event_0004";
  storage.data.set("loot-crate:" + crateId, {
    crateId, ownerPlayerId: "fallen", position: { x: 22, y: 1.2, z: 22 },
    contents: { barrier_pod: 1 }, itemCount: 1, createdAt: 1
  });
  storage.data.set("player:survivor", {
    playerId: "survivor", playerRef: "P-SURVIVOR", connectionId: "survivor-connection",
    position: { x: 22, y: 1.2, z: 22 }, health: 200, mp: 0, eliminated: false, connected: true
  });
  const packets = [];
  const socket = {
    deserializeAttachment: () => ({ playerId: "survivor", connectionId: "survivor-connection" }),
    send: (raw) => packets.push(JSON.parse(raw))
  };
  state.sockets.push(socket);
  await instance.webSocketMessage(socket, JSON.stringify({ type: "crate_claim", crateId }));
  assert.equal(await storage.get("loot-crate:" + crateId), undefined);
  await instance.webSocketMessage(socket, JSON.stringify({ type: "crate_claim", crateId }));
  assert.equal(packets.at(-1).code, "CRATE_EMPTY_OR_GONE");
});


test("players with no transferable inventory still leave a visible empty elimination cache", async () => {
  const { instance, storage } = makeInstance();
  storage.data.set("player:empty-fallen", {
    playerId: "empty-fallen", playerRef: "P-EMPTYFALL",
    position: { x: 30, y: 1.2, z: 30 }, health: 10, mp: 0,
    eliminated: false, inventory: { items: { arc_tool: 1 } }
  });
  const result = await instance.applyServerDamage("empty-fallen", 20, "death_event_empty_01", "gameplay");
  assert.equal(result.player.eliminated, true);
  assert.equal(result.player.lootCrate.itemCount, 0);
  assert.equal(Object.hasOwn(result.player.lootCrate, "contents"), false);
  const stored = await storage.get("loot-crate:" + result.player.lootCrate.crateId);
  assert.deepEqual(stored.contents, {});
  const snapshot = await instance.getLootCrateSnapshot();
  assert.equal(snapshot.some((entry) => entry.crateId === stored.crateId && entry.itemCount === 0), true);
});

test("full item stacks leave cache contents untouched instead of overwriting inventory", async () => {
  const { instance, storage, state } = makeInstance();
  const crateId = "crate_death_event_0005";
  storage.data.set("loot-crate:" + crateId, {
    crateId, ownerPlayerId: "fallen", position: { x: 24, y: 1.2, z: 24 },
    contents: { barrier_pod: 1 }, itemCount: 1, createdAt: 1
  });
  storage.data.set("player:full-survivor", {
    playerId: "full-survivor", playerRef: "P-FULLSURV", connectionId: "full-survivor-connection",
    position: { x: 24, y: 1.2, z: 24 }, health: 200, mp: 0, eliminated: false, connected: true,
    inventory: {
      items: { arc_tool: 1, barrier_pod: 1 },
      equipped: { tool: "arc_tool", gadget: "barrier_pod" }
    }
  });
  const packets = [];
  const socket = {
    deserializeAttachment: () => ({ playerId: "full-survivor", connectionId: "full-survivor-connection" }),
    send: (raw) => packets.push(JSON.parse(raw))
  };
  state.sockets.push(socket);
  await instance.webSocketMessage(socket, JSON.stringify({ type: "crate_claim", crateId }));
  assert.equal(packets.at(-1).code, "INVENTORY_FULL");
  assert.equal((await storage.get("loot-crate:" + crateId)).itemCount, 1);
  assert.equal((await storage.get("player:full-survivor")).inventory.items.barrier_pod, 1);
});


test("Arc Tool combat input is restricted to fire sequence or reload messages", () => {
  assert.deepEqual(normalizeCombatMessage({ type: "combat_fire", seq: 1 }), { type: "combat_fire", seq: 1 });
  assert.deepEqual(normalizeCombatMessage({ type: "combat_reload" }), { type: "combat_reload" });
  assert.equal(normalizeCombatMessage({ type: "combat_fire", seq: -1 }), null);
  assert.equal(normalizeCombatMessage({ type: "combat_fire", seq: 1, damage: 999 }), null);
  assert.equal(ARC_TOOL.damage, 25);
});

test("Arc Tool target selection is server-positioned, forward-only and excludes teammates", () => {
  const attacker = {
    playerId: "attacker", teamId: "team-a",
    position: { x: 0, y: 1.2, z: 0 }, rotationY: 0
  };
  const teammate = {
    playerId: "friend", teamId: "team-a", connected: true, eliminated: false,
    position: { x: 0, y: 1.2, z: -3 }
  };
  const behind = {
    playerId: "behind", teamId: "team-b", connected: true, eliminated: false,
    position: { x: 0, y: 1.2, z: 4 }
  };
  const enemy = {
    playerId: "enemy", playerRef: "P-ENEMY01", teamId: "team-b", connected: true, eliminated: false,
    position: { x: 0, y: 1.2, z: -8 }
  };
  assert.equal(findArcToolTarget(attacker, [teammate, behind, enemy]), enemy);
});

test("online Arc Tool consumes server-owned ammo and applies fixed damage to a valid enemy", async () => {
  const { instance, storage, state } = makeInstance();
  const attackerId = "combat-attacker";
  const targetId = "combat-target";
  storage.data.set("player:" + attackerId, {
    playerId: attackerId, playerRef: "P-ATTACKER", teamId: "team-a",
    connectionId: "attack-connection", connected: true, eliminated: false,
    position: { x: 0, y: 1.2, z: 0 }, rotationY: 0,
    health: 200, mp: 0, shield: 0, arcAmmo: 12, lastCombatAt: 0, lastCombatSeq: 0,
    inventory: { items: { arc_tool: 1 }, equipped: { tool: "arc_tool", gadget: null }, armorLevel: 0 }
  });
  storage.data.set("player:" + targetId, {
    playerId: targetId, playerRef: "P-TARGET01", teamId: "team-b",
    connectionId: "target-connection", connected: true, eliminated: false,
    position: { x: 0, y: 1.2, z: -8 }, rotationY: Math.PI,
    health: 200, mp: 0, shield: 0,
    inventory: { items: { arc_tool: 1 }, equipped: { tool: "arc_tool", gadget: null }, armorLevel: 0 }
  });
  const packets = [];
  const socket = {
    deserializeAttachment: () => ({ playerId: attackerId, connectionId: "attack-connection" }),
    send: raw => packets.push(JSON.parse(raw))
  };
  state.sockets.push(socket);
  await instance.webSocketMessage(socket, JSON.stringify({ type: "combat_fire", seq: 1 }));
  const attacker = await storage.get("player:" + attackerId);
  const target = await storage.get("player:" + targetId);
  assert.equal(attacker.arcAmmo, 11);
  assert.equal(target.health, 175);
  assert.equal(packets.some(packet => packet.type === "combat_result" && packet.hit === true && packet.damage === 25), true);
  const shotEvent = packets.find(packet => packet.type === "combat_event" && packet.event === "shot");
  assert.ok(shotEvent);
  assert.equal(shotEvent.shooterRef, "P-ATTACKER");
  assert.equal(shotEvent.targetRef, "P-TARGET01");
  assert.deepEqual(shotEvent.origin, { x: 0, y: 2.45, z: 0 });
  assert.deepEqual(shotEvent.direction, { x: 0, y: 0, z: -1 });
  assert.deepEqual(shotEvent.hitPosition, { x: 0, y: 2.2, z: -8 });
  await instance.webSocketMessage(socket, JSON.stringify({ type: "combat_fire", seq: 2 }));
  assert.equal(packets.at(-1).code, "FIRE_RATE_LIMITED");
});

test("Arc Tool reload is server timed and cannot refill ammo instantly", async () => {
  const { instance, storage, state } = makeInstance();
  const playerId = "reload-player";
  storage.data.set("player:" + playerId, {
    playerId, playerRef: "P-RELOAD01", connectionId: "reload-connection",
    connected: true, eliminated: false, arcAmmo: 3, arcReloadingUntil: 0,
    inventory: { items: { arc_tool: 1 }, equipped: { tool: "arc_tool", gadget: null }, armorLevel: 0 }
  });
  const packets = [];
  const socket = {
    deserializeAttachment: () => ({ playerId, connectionId: "reload-connection" }),
    send: raw => packets.push(JSON.parse(raw))
  };
  state.sockets.push(socket);
  await instance.webSocketMessage(socket, JSON.stringify({ type: "combat_reload" }));
  const player = await storage.get("player:" + playerId);
  assert.equal(player.arcAmmo, 3);
  assert.ok(player.arcReloadingUntil > Date.now());
  assert.equal(packets.some(packet => packet.type === "combat_reloading"), true);
  const reloadEvent = packets.find(packet => packet.type === "combat_event" && packet.event === "reload");
  assert.ok(reloadEvent);
  assert.equal(reloadEvent.shooterRef, "P-RELOAD01");
  assert.equal(reloadEvent.weaponId, "arc_tool");
  assert.ok(reloadEvent.reloadUntil > reloadEvent.serverTime);
});


test("completed Arc Tool reload restores the magazine only when the server timer has elapsed", async () => {
  const { instance, storage, state } = makeInstance();
  const playerId = "reload-finish-player";
  storage.data.set("player:" + playerId, {
    playerId, playerRef: "P-RELOAD02", connectionId: "reload-finish-connection",
    connected: true, eliminated: false, arcAmmo: 2, arcReloadingUntil: Date.now() - 10,
    lastCombatAt: 0, lastCombatSeq: 0, position: { x: 0, y: 1.2, z: 0 }, rotationY: 0,
    inventory: { items: { arc_tool: 1 }, equipped: { tool: "arc_tool", gadget: null }, armorLevel: 0 }
  });
  const packets = [];
  const socket = {
    deserializeAttachment: () => ({ playerId, connectionId: "reload-finish-connection" }),
    send: raw => packets.push(JSON.parse(raw))
  };
  state.sockets.push(socket);
  await instance.webSocketMessage(socket, JSON.stringify({ type: "combat_fire", seq: 1 }));
  const updated = await storage.get("player:" + playerId);
  assert.equal(updated.arcAmmo, ARC_TOOL.magazine - 1);
  assert.equal(updated.arcReloadingUntil, 0);
});


test("weapon definitions expose distinct fictional classes with bounded magazines and balance", () => {
  assert.deepEqual(Object.keys(WEAPONS).sort(), ["arc_tool", "nova_repeater", "pulse_carbine"]);
  assert.ok(WEAPONS.pulse_carbine.magazine > WEAPONS.nova_repeater.magazine);
  assert.ok(WEAPONS.nova_repeater.damage > WEAPONS.pulse_carbine.damage);
  assert.equal(WEAPONS.pulse_carbine.ammo, "pulse_cell");
  assert.equal(WEAPONS.nova_repeater.ammo, "nova_charge");
});

test("server equips an owned weapon and rejects a weapon not in inventory", async () => {
  const { instance, storage, state } = makeInstance();
  const playerId = "weapon-switcher";
  storage.data.set("player:" + playerId, {
    playerId, playerRef: "P-WEAPON01", connectionId: "weapon-connection",
    connected: true, eliminated: false, health: 200, mp: 0,
    inventory: {
      items: { arc_tool: 1, pulse_carbine: 1 },
      equipped: { tool: "arc_tool", gadget: null }, armorLevel: 0
    }
  });
  const packets = [];
  const socket = {
    deserializeAttachment: () => ({ playerId, connectionId: "weapon-connection" }),
    send: raw => packets.push(JSON.parse(raw))
  };
  state.sockets.push(socket);
  await instance.webSocketMessage(socket, JSON.stringify({ type: "equip_item", itemId: "pulse_carbine" }));
  let player = await storage.get("player:" + playerId);
  assert.equal(player.inventory.equipped.tool, "pulse_carbine");
  assert.equal(packets.some(packet => packet.type === "equipment_updated"), true);
  await instance.webSocketMessage(socket, JSON.stringify({ type: "equip_item", itemId: "nova_repeater" }));
  assert.equal(packets.at(-1).code, "ITEM_NOT_OWNED");
});

test("Pulse Carbine consumes reserve ammo and applies its server-defined damage", async () => {
  const { instance, storage, state } = makeInstance();
  const attackerId = "pulse-attacker";
  const targetId = "pulse-target";
  storage.data.set("player:" + attackerId, {
    playerId: attackerId, playerRef: "P-PULSE01", teamId: "team-a",
    connectionId: "pulse-connection", connected: true, eliminated: false,
    position: { x: 0, y: 1.2, z: 0 }, rotationY: 0,
    health: 200, mp: 0, shield: 0, lastCombatAt: 0, lastCombatSeq: 0,
    inventory: {
      items: { arc_tool: 1, pulse_carbine: 1, pulse_cell: 10 },
      equipped: { tool: "pulse_carbine", gadget: null }, armorLevel: 0
    }
  });
  storage.data.set("player:" + targetId, {
    playerId: targetId, playerRef: "P-PULSETGT", teamId: "team-b",
    connectionId: "target-connection", connected: true, eliminated: false,
    position: { x: 0, y: 1.2, z: -8 }, rotationY: Math.PI,
    health: 200, mp: 0, shield: 0,
    inventory: { items: { arc_tool: 1 }, equipped: { tool: "arc_tool", gadget: null }, armorLevel: 0 }
  });
  const packets = [];
  const socket = {
    deserializeAttachment: () => ({ playerId: attackerId, connectionId: "pulse-connection" }),
    send: raw => packets.push(JSON.parse(raw))
  };
  state.sockets.push(socket);
  await instance.webSocketMessage(socket, JSON.stringify({ type: "combat_fire", seq: 1 }));
  const attacker = await storage.get("player:" + attackerId);
  const target = await storage.get("player:" + targetId);
  assert.equal(attacker.weaponAmmo.pulse_carbine, WEAPONS.pulse_carbine.magazine - 1);
  assert.equal(attacker.inventory.items.pulse_cell, 10);
  assert.equal(target.health, 200 - WEAPONS.pulse_carbine.damage);
  assert.equal(packets.some(packet => packet.type === "combat_result" && packet.weaponId === "pulse_carbine"), true);
});

test("weapon reload consumes only available reserve ammo after the server timer completes", async () => {
  const { instance, storage, state } = makeInstance();
  const playerId = "pulse-reloader";
  storage.data.set("player:" + playerId, {
    playerId, playerRef: "P-PULSREL", connectionId: "pulse-reload-connection",
    connected: true, eliminated: false, position: { x: 0, y: 1.2, z: 0 }, rotationY: 0,
    weaponAmmo: { pulse_carbine: 2 },
    weaponReloadingUntil: Date.now() - 10,
    lastCombatAt: 0, lastCombatSeq: 0,
    inventory: {
      items: { arc_tool: 1, pulse_carbine: 1, pulse_cell: 5 },
      equipped: { tool: "pulse_carbine", gadget: null }, armorLevel: 0
    }
  });
  const socket = {
    deserializeAttachment: () => ({ playerId, connectionId: "pulse-reload-connection" }),
    send: () => {}
  };
  state.sockets.push(socket);
  await instance.webSocketMessage(socket, JSON.stringify({ type: "combat_fire", seq: 1 }));
  const player = await storage.get("player:" + playerId);
  assert.equal(player.weaponAmmo.pulse_carbine, 6);
  assert.equal(player.inventory.items.pulse_cell, undefined);
  assert.equal(player.weaponReloadingUntil, 0);
});


test("Energy Wall deployment is server-authoritative, consumes an equipped item and syncs its state", async () => {
  const { instance, storage, state } = makeInstance();
  const playerId = "wall-owner";
  storage.data.set("player:" + playerId, {
    playerId, playerRef: "P-WALLOWNER", connectionId: "wall-connection",
    connected: true, eliminated: false, vehicleId: "",
    position: { x: 0, y: 1.2, z: 80 }, rotationY: 0,
    inventory: {
      items: { arc_tool: 1, barrier_pod: 1 },
      equipped: { tool: "arc_tool", gadget: "barrier_pod" },
      armorLevel: 0
    }
  });
  const packets = [];
  const socket = {
    deserializeAttachment: () => ({ playerId, connectionId: "wall-connection" }),
    send: (raw) => packets.push(JSON.parse(raw))
  };
  state.sockets.push(socket);

  await instance.handleEnergyWallDeploy(socket, { playerId, connectionId: "wall-connection" });

  const player = await storage.get("player:" + playerId);
  assert.equal(player.inventory.items.barrier_pod, undefined);
  assert.ok(player.lastEnergyWallAt > 0);
  const walls = await instance.getEnergyWallSnapshot();
  assert.equal(walls.length, 1);
  assert.equal(walls[0].ownerId, playerId);
  assert.equal(walls[0].position.y, 1.4);
  assert.equal(packets.some((packet) => packet.type === "energy_wall_deployed"), true);
  assert.equal(packets.some((packet) => packet.type === "energy_wall_state" && packet.walls.length === 1), true);

  await instance.handleEnergyWallDeploy(socket, { playerId, connectionId: "wall-connection" });
  assert.equal(packets.at(-1).code, "ENERGY_WALL_COOLDOWN");
});


test("server Energy Wall damage updates durability and removes destroyed walls", async () => {
  const { instance, storage } = makeInstance();
  const now = Date.now();
  const wall = createEnergyWall({ wallId: "damage-wall", ownerId: "wall-owner", x: 0, z: 80, facing: 0, now });
  storage.data.set("energy-wall:damage-wall", wall);

  const first = await instance.applyEnergyWallDamage("damage-wall", 70, now + 1);
  assert.equal(first.durability, 110);
  assert.equal(first.destroyed, false);
  assert.equal((await storage.get("energy-wall:damage-wall")).durability, 110);

  const second = await instance.applyEnergyWallDamage("damage-wall", 200, now + 2);
  assert.equal(second.durability, 0);
  assert.equal(second.destroyed, true);
  assert.equal(await storage.get("energy-wall:damage-wall"), undefined);
});

test("Energy Wall deployment rejects players without the equipped gadget", async () => {
  const { instance, storage } = makeInstance();
  const playerId = "wall-not-equipped";
  storage.data.set("player:" + playerId, {
    playerId, connectionId: "wall-no-equip-connection",
    connected: true, eliminated: false, vehicleId: "",
    position: { x: 0, y: 1.2, z: 80 }, rotationY: 0,
    inventory: {
      items: { arc_tool: 1, barrier_pod: 1 },
      equipped: { tool: "arc_tool", gadget: null },
      armorLevel: 0
    }
  });
  const packets = [];
  const socket = {
    deserializeAttachment: () => ({ playerId, connectionId: "wall-no-equip-connection" }),
    send: (raw) => packets.push(JSON.parse(raw))
  };
  await instance.handleEnergyWallDeploy(socket, { playerId, connectionId: "wall-no-equip-connection" });
  assert.equal(packets.at(-1).code, "ENERGY_WALL_NOT_EQUIPPED");
  assert.equal((await storage.get("player:" + playerId)).inventory.items.barrier_pod, 1);
  assert.equal((await instance.getEnergyWallSnapshot()).length, 0);
});

test("failed LiveKit room cleanup remains pending for the Durable Object alarm retry", async () => {
  const { instance, storage } = makeInstance();
  instance.env = {
    LIVEKIT_URL: "ws://invalid-provider.example.test",
    LIVEKIT_API_KEY: "LK_test_key",
    LIVEKIT_API_SECRET: "x".repeat(40)
  };
  const matchId = "zs_0123456789abcdefabcd";
  const teamId = matchId + "_team_01";
  await storage.put("meta", {
    matchId,
    runtimeStatus: "results",
    matchResults: { matchId },
    voiceCleanupPending: [teamId],
    voiceCleanupCompletedAt: 0
  });
  await storage.put("player:firebase-user-001", {
    playerId: "firebase-user-001",
    teamId
  });
  const complete = await instance.cleanupLiveKitRooms(matchId);
  const meta = await storage.get("meta");
  assert.equal(complete, false);
  assert.deepEqual(meta.voiceCleanupPending, [teamId]);
  assert.equal(meta.voiceCleanupCompletedAt, 0);
});

test("LiveKit cleanup refuses to act on a different match record", async () => {
  const { instance, storage } = makeInstance();
  instance.env = {
    LIVEKIT_URL: "ws://invalid-provider.example.test",
    LIVEKIT_API_KEY: "LK_test_key",
    LIVEKIT_API_SECRET: "x".repeat(40)
  };
  await storage.put("meta", { matchId: "zs_0123456789abcdefabcd", matchResults: {} });
  assert.equal(await instance.cleanupLiveKitRooms("zs_abcdef0123456789abcd"), false);
});


test("server movement can climb garage stairs and enter the upper office through its doorway", () => {
  let position = { x: 80, y: 1.2, z: -63.8 };
  let state = {
    groundY: 1.2,
    verticalVelocity: 0,
    grounded: true,
    previousJump: false
  };

  for (let step = 0; step < 19; step++) {
    state = stepPlayerPhysics(
      position,
      { moveX: 0, moveZ: -1, jump: false },
      0.1,
      state
    );
    position = state.position;
  }

  assert.ok(position.z < -73.1 && position.z > -75.0, "player reaches the top stair/landing");
  assert.ok(position.y >= 5.2 && position.y <= 5.36, "server places player at upper-floor height");
  assert.equal(state.grounded, true);

  for (let step = 0; step < 3; step++) {
    state = stepPlayerPhysics(
      position,
      { moveX: -1, moveZ: 0, jump: false },
      0.1,
      state
    );
    position = state.position;
  }

  assert.ok(position.x < 79, "player crosses the upper stair doorway");
  assert.ok(Math.abs(position.y - 5.35) < 1e-9, "player stands on the upper office floor");
  assert.equal(state.grounded, true);
});

test("server vertical collision does not permit walking through the garage wall from ground level", () => {
  const start = { x: 80, y: 1.2, z: -70 };
  const stopped = stepPlayerPosition(start, { moveX: -1, moveZ: 0 }, 0.1, 1, [], Date.now(), start.y);
  assert.ok(stopped.x >= 79.5, "ground-level movement is stopped by the right wall");
});


test("building interaction validates proximity and broadcasts authoritative state to every player", async () => {
  const { instance, storage, state } = makeInstance();
  const originalNow = Date.now;
  Date.now = () => 20_000;
  try {
    storage.data.set("player:firebase-user-001", {
      playerId: "firebase-user-001",
      connectionId: "connection-current",
      connected: true,
      eliminated: false,
      vehicleId: "",
      position: { x: -3.2, y: 1.2, z: 73.5 }
    });
    const senderMessages = [];
    const teammateMessages = [];
    const sender = {
      deserializeAttachment: () => ({ playerId: "firebase-user-001", connectionId: "connection-current" }),
      send: (raw) => senderMessages.push(JSON.parse(raw))
    };
    const teammate = { send: (raw) => teammateMessages.push(JSON.parse(raw)) };
    state.sockets.push(sender, teammate);

    await instance.webSocketMessage(sender, JSON.stringify({
      type: "building_interact",
      buildingId: "greenfall_house",
      isOpen: true
    }));

    const saved = await storage.get("building:greenfall_house");
    assert.equal(saved.isOpen, true);
    assert.equal(saved.revision, 1);
    assert.equal(senderMessages.some((packet) => packet.type === "building_state" && packet.state.isOpen), true);
    assert.equal(teammateMessages.some((packet) => packet.type === "building_state" && packet.state.isOpen), true);
  } finally {
    Date.now = originalNow;
  }
});

test("building interaction rejects remote players and unknown building IDs", async () => {
  const { instance, storage, state } = makeInstance();
  storage.data.set("player:firebase-user-001", {
    playerId: "firebase-user-001",
    connectionId: "connection-current",
    connected: true,
    eliminated: false,
    vehicleId: "",
    position: { x: 80, y: 1.2, z: -20 }
  });
  const messages = [];
  const socket = {
    deserializeAttachment: () => ({ playerId: "firebase-user-001", connectionId: "connection-current" }),
    send: (raw) => messages.push(JSON.parse(raw))
  };
  state.sockets.push(socket);

  await instance.webSocketMessage(socket, JSON.stringify({
    type: "building_interact",
    buildingId: "greenfall_house",
    isOpen: true
  }));
  await instance.webSocketMessage(socket, JSON.stringify({
    type: "building_interact",
    buildingId: "unknown_building",
    isOpen: true
  }));

  assert.equal(messages.some((packet) => packet.code === "BUILDING_TOO_FAR"), true);
  assert.equal(messages.some((packet) => packet.code === "INVALID_BUILDING_ACTION"), true);
  assert.equal(await storage.get("building:greenfall_house"), undefined);
});

test("building interaction is connection-bound, blocks vehicle occupants, and ignores duplicate desired state", async () => {
  const { instance, storage, state } = makeInstance();
  const originalNow = Date.now;
  Date.now = () => 30_000;
  try {
    storage.data.set("player:firebase-user-001", {
      playerId: "firebase-user-001",
      connectionId: "connection-new",
      connected: true,
      eliminated: false,
      vehicleId: "",
      position: { x: 70, y: 1.2, z: -62.5 }
    });
    const messages = [];
    const socket = {
      deserializeAttachment: () => ({ playerId: "firebase-user-001", connectionId: "connection-old" }),
      send: (raw) => messages.push(JSON.parse(raw))
    };
    state.sockets.push(socket);

    await instance.webSocketMessage(socket, JSON.stringify({
      type: "building_interact",
      buildingId: "rustyard_garage",
      isOpen: true
    }));
    assert.equal(messages.some((packet) => packet.code === "PLAYER_NOT_ACTIVE"), true);
    assert.equal(await storage.get("building:rustyard_garage"), undefined);

    socket.deserializeAttachment = () => ({ playerId: "firebase-user-001", connectionId: "connection-new" });
    await instance.webSocketMessage(socket, JSON.stringify({
      type: "building_interact",
      buildingId: "rustyard_garage",
      isOpen: true
    }));
    const afterOpen = await storage.get("building:rustyard_garage");
    assert.equal(afterOpen.isOpen, true);
    assert.equal(afterOpen.revision, 1);

    await instance.webSocketMessage(socket, JSON.stringify({
      type: "building_interact",
      buildingId: "rustyard_garage",
      isOpen: true
    }));
    const afterDuplicate = await storage.get("building:rustyard_garage");
    assert.equal(afterDuplicate.revision, 1);

    Date.now = () => 30_501;
    const currentPlayer = await storage.get("player:firebase-user-001");
    await storage.put("player:firebase-user-001", { ...currentPlayer, vehicleId: "rover_01" });
    await instance.webSocketMessage(socket, JSON.stringify({
      type: "building_interact",
      buildingId: "rustyard_garage",
      isOpen: false
    }));
    assert.equal(messages.some((packet) => packet.code === "IN_VEHICLE"), true);
    assert.equal((await storage.get("building:rustyard_garage")).isOpen, true);
  } finally {
    Date.now = originalNow;
  }
});

test("building state snapshot seeds closed defaults and returns each supported building", async () => {
  const { instance } = makeInstance();
  const snapshot = await instance.getBuildingStateSnapshot();
  assert.deepEqual(snapshot.map((entry) => entry.buildingId), ["greenfall_house", "rustyard_garage"]);
  assert.equal(snapshot.every((entry) => entry.isOpen === false && entry.revision === 0), true);
});


test("authoritative movement transaction blocks the house door until its stored state is open", async () => {
  const originalNow = Date.now;
  let now = 50_000;
  Date.now = () => now;
  try {
    async function moveOnceWithDoor(isOpen) {
      const { instance, storage, state } = makeInstance();
      storage.data.set("player:firebase-user-001", {
        playerId: "firebase-user-001", connectionId: "door-movement-connection",
        connected: true, eliminated: false, vehicleId: "",
        position: { x: -3, y: 1.2, z: 73.3 }, rotationY: 0,
        groundY: 1.2, verticalVelocity: 0, grounded: true, previousJump: false,
        lastInputSeq: 0, lastMessageAt: 0, lastInputAt: 0, lastSimulatedAt: now
      });
      if (isOpen) storage.data.set("building:greenfall_house", {
        buildingId: "greenfall_house", isOpen: true, revision: 1, updatedAt: now
      });
      const packets = [];
      const socket = {
        deserializeAttachment: () => ({ playerId: "firebase-user-001", connectionId: "door-movement-connection" }),
        send: (raw) => packets.push(JSON.parse(raw))
      };
      state.sockets.push(socket);
      await instance.webSocketMessage(socket, JSON.stringify({ type: "input", seq: 1, moveX: 0, moveZ: 1, yaw: 0 }));
      const afterFirstInput = await storage.get("player:firebase-user-001");
      now += 20;
      await instance.webSocketMessage(socket, JSON.stringify({ type: "input", seq: 2, moveX: 0, moveZ: 1, yaw: 0 }));
      const afterSecondInput = await storage.get("player:firebase-user-001");
      return { z: afterSecondInput.position.z, savedMoveZ: afterFirstInput.input?.moveZ, packets };
    }

    const closedResult = await moveOnceWithDoor(false);
    now += 100;
    const openResult = await moveOnceWithDoor(true);
    assert.equal(closedResult.z, 73.3, "closed door prevents movement through the doorway");
    assert.ok(openResult.z > closedResult.z,
      `open door allows authoritative movement through (open=${openResult.z}, closed=${closedResult.z}, input=${openResult.savedMoveZ}, packets=${JSON.stringify(openResult.packets)})`);
  } finally {
    Date.now = originalNow;
  }
});

test("equipped Royale emote plays through the match server and broadcasts to every connected player", async () => {
  const { instance, storage, state } = makeInstance();
  const originalNow = Date.now;
  let now = 90_000;
  Date.now = () => now;
  try {
    instance.env = {
      DB: {
        prepare: (sql) => ({
          bind: (...params) => ({
            first: async () => sql.includes("player_equipped_royale_emote_slots")
              ? { emoteId: "royale_lucky_wave" } : null
          })
        })
      }
    };
    storage.data.set("player:firebase-user-001", {
      playerId: "firebase-user-001", playerRef: "P-EMOTE01",
      connectionId: "emote-connection", connected: true, eliminated: false,
      vehicleId: "", lastEmoteAt: 0
    });
    const senderMessages = [];
    const teammateMessages = [];
    const sender = {
      deserializeAttachment: () => ({ playerId: "firebase-user-001", connectionId: "emote-connection" }),
      send: (raw) => senderMessages.push(JSON.parse(raw))
    };
    const teammate = { send: (raw) => teammateMessages.push(JSON.parse(raw)) };
    state.sockets.push(sender, teammate);

    await instance.webSocketMessage(sender, JSON.stringify({ type: "emote_play", slot: 1 }));
    const event = senderMessages.find((packet) => packet.type === "emote_played");
    assert.deepEqual(event, {
      type: "emote_played", playerRef: "P-EMOTE01",
      emoteId: "royale_lucky_wave", slot: 1, serverTime: now
    });
    assert.equal(teammateMessages.some((packet) =>
      packet.type === "emote_played" && packet.emoteId === "royale_lucky_wave"), true);

    await instance.webSocketMessage(sender, JSON.stringify({ type: "emote_play", slot: 1 }));
    assert.equal(senderMessages.some((packet) => packet.code === "EMOTE_COOLDOWN"), true);

    now += 3500;
    const player = await storage.get("player:firebase-user-001");
    await storage.put("player:firebase-user-001", { ...player, vehicleId: "rover_01" });
    await instance.webSocketMessage(sender, JSON.stringify({ type: "emote_play", slot: 1 }));
    assert.equal(senderMessages.some((packet) => packet.code === "IN_VEHICLE"), true);
  } finally {
    Date.now = originalNow;
  }
});


test("Royale emote action rejects unowned emotes, eliminated players and stale connections", async () => {
  const { instance, storage, state } = makeInstance();
  instance.env = {
    DB: {
      prepare: () => ({ bind: () => ({ first: async () => null }) })
    }
  };
  storage.data.set("player:firebase-user-001", {
    playerId: "firebase-user-001", playerRef: "P-EMOTE02",
    connectionId: "emote-current", connected: true, eliminated: false,
    vehicleId: "", lastEmoteAt: 0
  });
  const messages = [];
  const socket = {
    deserializeAttachment: () => ({ playerId: "firebase-user-001", connectionId: "emote-old" }),
    send: (raw) => messages.push(JSON.parse(raw))
  };
  state.sockets.push(socket);
  await instance.webSocketMessage(socket, JSON.stringify({ type: "emote_play", slot: 1 }));
  assert.equal(messages.some((packet) => packet.code === "EMOTE_NOT_EQUIPPED"), true);

  instance.env.DB = {
    prepare: () => ({ bind: () => ({ first: async () => ({ emoteId: "royale_diamond_salute" }) }) })
  };
  socket.deserializeAttachment = () => ({ playerId: "firebase-user-001", connectionId: "emote-old" });
  await instance.webSocketMessage(socket, JSON.stringify({ type: "emote_play", slot: 1 }));
  assert.equal(messages.some((packet) => packet.code === "PLAYER_NOT_ACTIVE"), true);

  socket.deserializeAttachment = () => ({ playerId: "firebase-user-001", connectionId: "emote-current" });
  const current = await storage.get("player:firebase-user-001");
  await storage.put("player:firebase-user-001", { ...current, eliminated: true });
  await instance.webSocketMessage(socket, JSON.stringify({ type: "emote_play", slot: 1 }));
  assert.equal(messages.some((packet) => packet.code === "PLAYER_ELIMINATED"), true);
});


test("emote wheel selection resolves the requested server-owned slot and rejects empty slots", async () => {
  const { instance, storage, state } = makeInstance();
  instance.env = {
    DB: {
      prepare: (sql) => ({
        bind: (...params) => ({
          first: async () => sql.includes("player_equipped_royale_emote_slots") && params[1] === 2
            ? { emoteId: "royale_diamond_salute" } : null
        })
      })
    }
  };
  storage.data.set("player:firebase-user-001", {
    playerId: "firebase-user-001", playerRef: "P-EMOTE-SLOT",
    connectionId: "emote-slot-connection", connected: true, eliminated: false,
    vehicleId: "", lastEmoteAt: 0
  });
  const messages = [];
  const socket = {
    deserializeAttachment: () => ({ playerId: "firebase-user-001", connectionId: "emote-slot-connection" }),
    send: (raw) => messages.push(JSON.parse(raw))
  };
  state.sockets.push(socket);

  await instance.webSocketMessage(socket, JSON.stringify({ type: "emote_play", slot: 2 }));
  assert.equal(messages.some((packet) =>
    packet.type === "emote_played" && packet.slot === 2 && packet.emoteId === "royale_diamond_salute"), true);

  await instance.webSocketMessage(socket, JSON.stringify({ type: "emote_play", slot: 3 }));
  assert.equal(messages.some((packet) => packet.type === "emote_action_error" && packet.code === "EMOTE_NOT_EQUIPPED"), true);

  await instance.webSocketMessage(socket, JSON.stringify({ type: "emote_play", slot: 0 }));
  assert.equal(messages.some((packet) => packet.type === "emote_action_error" && packet.code === "INVALID_EMOTE_SLOT"), true);
});


test("disconnect starts a fixed 90-second reconnect grace and duplicate callbacks cannot extend it", async () => {
  const { instance, storage } = makeInstance();
  const playerId = "offline-player";
  await storage.put("player:" + playerId, {
    playerId,
    playerRef: "P-OFFLINE01",
    connectionId: "connection-offline",
    connected: true,
    eliminated: false,
    position: { x: 8, y: 1.2, z: 12 }
  });
  const socket = {
    deserializeAttachment: () => ({ playerId, connectionId: "connection-offline" })
  };
  const originalNow = Date.now;
  try {
    Date.now = () => 1_000;
    await instance.markDisconnected(socket);
    const first = await storage.get("player:" + playerId);
    assert.equal(first.connected, false);
    assert.equal(first.disconnectedAt, 1_000);
    assert.equal(first.reconnectUntil, 91_000);

    Date.now = () => 10_000;
    await instance.markDisconnected(socket);
    const repeated = await storage.get("player:" + playerId);
    assert.equal(repeated.reconnectUntil, 91_000);
  } finally {
    Date.now = originalNow;
  }
});

test("refuses a reconnect grant after the disconnect grace has expired", async () => {
  const { instance, storage } = makeInstance();
  const body = authorization({ grantHash: "e".repeat(43), expiresAt: 60_000 });
  await storage.put("meta", {
    matchId: body.matchId,
    instanceId: body.instanceId,
    runtimeStatus: "active",
    createdAt: 1,
    startedAt: 1
  });
  await storage.put("player:" + body.playerId, {
    playerId: body.playerId,
    connected: false,
    reconnectCount: 0,
    lastSeenAt: 100,
    reconnectUntil: 999
  });
  const originalNow = Date.now;
  try {
    Date.now = () => 1_000;
    const response = await send(instance, "/authorize", "POST", body);
    const payload = await response.json();
    assert.equal(response.status, 409);
    assert.equal(payload.code, "RECONNECT_EXPIRED");
    assert.equal(await storage.get("grant:" + body.grantHash), undefined);
  } finally {
    Date.now = originalNow;
  }
});

test("limits each player to five reconnects in one match", async () => {
  const { instance, storage } = makeInstance();
  const body = authorization({ grantHash: "f".repeat(43) });
  await storage.put("meta", {
    matchId: body.matchId,
    instanceId: body.instanceId,
    runtimeStatus: "active",
    createdAt: 1,
    startedAt: 1
  });
  await storage.put("player:" + body.playerId, {
    playerId: body.playerId,
    connected: false,
    reconnectCount: 5,
    reconnectUntil: Date.now() + 30_000
  });
  const response = await send(instance, "/authorize", "POST", body);
  const payload = await response.json();
  assert.equal(response.status, 409);
  assert.equal(payload.code, "RECONNECT_LIMIT_REACHED");
  assert.equal(await storage.get("grant:" + body.grantHash), undefined);
});

test("rejects new authorization grants after a match reaches results", async () => {
  const { instance, storage } = makeInstance();
  const body = authorization({ grantHash: "g".repeat(43) });
  await storage.put("meta", {
    matchId: body.matchId,
    instanceId: body.instanceId,
    runtimeStatus: "results",
    matchResults: { matchId: body.matchId, playerCount: 2 }
  });
  const response = await send(instance, "/authorize", "POST", body);
  const payload = await response.json();
  assert.equal(response.status, 409);
  assert.equal(payload.code, "MATCH_CLOSED");
  assert.equal(await storage.get("grant:" + body.grantHash), undefined);
});

test("a connection grant issued before match completion cannot open a results instance", async () => {
  const { instance, storage, state } = makeInstance();
  const grant = "h".repeat(43);
  const grantHash = createHash("sha256").update(grant).digest("base64url");
  const body = authorization({ grantHash });
  await storage.put("meta", {
    matchId: body.matchId,
    instanceId: body.instanceId,
    runtimeStatus: "results",
    matchResults: { matchId: body.matchId, playerCount: 2 }
  });
  await storage.put("grant:" + grantHash, {
    playerId: body.playerId,
    matchId: body.matchId,
    instanceId: body.instanceId,
    expiresAt: Date.now() + 30_000
  });
  await storage.put("pending:" + body.playerId, { grantHash, expiresAt: Date.now() + 30_000 });
  const response = await send(
    instance,
    "/v1/instances/" + body.instanceId + "/connect?grant=" + encodeURIComponent(grant),
    "GET",
    null,
    { upgrade: "websocket" }
  );
  const payload = await response.json();
  assert.equal(response.status, 409);
  assert.equal(payload.code, "MATCH_CLOSED");
  assert.equal(state.accepted.length, 0);
  assert.equal(await storage.get("grant:" + grantHash), undefined);
});

test("disconnect grace expiry eliminates the inactive player and creates a server-owned loot crate", async () => {
  const { instance, storage } = makeInstance();
  const playerId = "expired-disconnect-player";
  await storage.put("meta", {
    matchId: "zs_0123456789abcdefabcd",
    instanceId: "zsi_0123456789abcdefabcd",
    runtimeStatus: "active",
    startedAt: 100
  });
  await storage.put("player:" + playerId, {
    playerId,
    playerRef: "P-EXPIRED01",
    teamId: "zs_0123456789abcdefabcd_team_01",
    teamIndex: 1,
    position: { x: 8, y: 1.2, z: 12 },
    connected: false,
    reconnectUntil: 999,
    health: 200,
    shield: 25,
    eliminated: false,
    inventory: {
      items: { arc_tool: 1, field_kit: 2, energy_cell: 4 },
      equipped: { tool: "arc_tool", gadget: null },
      armorLevel: 3
    }
  });
  const originalNow = Date.now;
  try {
    Date.now = () => 1_000;
    await instance.expireDisconnectedPlayers(1_000);
    const player = await storage.get("player:" + playerId);
    assert.equal(player.eliminated, true);
    assert.equal(player.health, 0);
    assert.equal(player.lastDamageCause, "disconnect");
    assert.equal(player.reconnectUntil, null);
    assert.ok(player.lootCrate?.crateId);
    const crate = await storage.get("loot-crate:" + player.lootCrate.crateId);
    assert.equal(crate.ownerPlayerId, playerId);
    assert.equal(crate.itemCount, 6);
  } finally {
    Date.now = originalNow;
  }
});

test("abandons an unused reserved instance after five minutes and removes pending grants", async () => {
  const { instance, storage } = makeInstance();
  const body = authorization({ grantHash: "i".repeat(43), expiresAt: 600_000 });
  await storage.put("meta", {
    matchId: body.matchId,
    instanceId: body.instanceId,
    runtimeStatus: "reserved",
    createdAt: 1_000
  });
  await storage.put("grant:" + body.grantHash, {
    playerId: body.playerId,
    expiresAt: 600_000
  });
  await storage.put("pending:" + body.playerId, {
    grantHash: body.grantHash,
    expiresAt: 600_000
  });
  const originalNow = Date.now;
  try {
    Date.now = () => 301_000;
    await instance.alarm();
    const meta = await storage.get("meta");
    assert.equal(meta.runtimeStatus, "abandoned");
    assert.equal(meta.abandonedAt, 301_000);
    assert.equal(await storage.get("grant:" + body.grantHash), undefined);
    assert.equal(await storage.get("pending:" + body.playerId), undefined);
    assert.equal(await storage.getAlarm(), null);
  } finally {
    Date.now = originalNow;
  }
});

test("the match duration finalizes a one-player instance instead of leaving it active forever", async () => {
  const { instance, storage } = makeInstance();
  const matchId = "zs_0123456789abcdefabcd";
  await storage.put("meta", {
    matchId,
    instanceId: "zsi_0123456789abcdefabcd",
    runtimeStatus: "active",
    startedAt: 1_000,
    settlementStatus: "pending"
  });
  await storage.put("player:solo-survivor", {
    playerId: "solo-survivor",
    playerRef: "P-SOLO001",
    teamId: matchId + "_team_01",
    teamIndex: 1,
    position: { x: 0, y: 1.2, z: 0 },
    health: 100,
    eliminated: false,
    connected: true,
    joinedAt: 1_000,
    kills: 0,
    damageDealt: 0
  });
  const originalNow = Date.now;
  try {
    Date.now = () => 601_000;
    await instance.alarm();
    const meta = await storage.get("meta");
    assert.equal(meta.runtimeStatus, "results");
    assert.equal(meta.matchResults.playerCount, 1);
    assert.equal(meta.matchResults.players[0].winner, true);
  } finally {
    Date.now = originalNow;
  }
});

test("archives a fully settled match while retaining its final results record", async () => {
  const { instance, storage } = makeInstance();
  const matchId = "zs_0123456789abcdefabcd";
  await storage.put("meta", {
    matchId,
    runtimeStatus: "results",
    settlementStatus: "complete",
    matchResults: { matchId, playerCount: 1 },
    matchSettlement: [{ userId: "player-one" }],
    resultsExpiresAt: 10_000
  });
  await storage.put("player:player-one", { playerId: "player-one" });
  await storage.put("loot:seeded", { count: 30 });
  const archived = await instance.archiveFinishedMatch(await storage.get("meta"), 10_000);
  const meta = await storage.get("meta");
  assert.equal(archived, true);
  assert.equal(meta.runtimeStatus, "archived");
  assert.equal(meta.archivedAt, 10_000);
  assert.equal(meta.matchResults.playerCount, 1);
  assert.equal(Object.hasOwn(meta, "matchSettlement"), false);
  assert.equal(await storage.get("player:player-one"), undefined);
  assert.equal(await storage.get("loot:seeded"), undefined);
  assert.equal(await storage.getAlarm(), null);
});
