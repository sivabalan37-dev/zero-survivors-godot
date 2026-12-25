import test from "node:test";
import assert from "node:assert/strict";
import { getStormState, isOutsideStorm, STORM_DAMAGE_PER_TICK } from "../src/storm_rules.js";
import { MatchInstance } from "../src/match_instance.js";

class MemoryStorage {
  constructor() { this.data = new Map(); this.alarmTime = null; this.tail = Promise.resolve(); }
  async get(key) { return this.data.get(key); }
  async put(key, value) { this.data.set(key, structuredClone(value)); }
  async list({ prefix = "", limit = 1000 } = {}) {
    return new Map([...this.data.entries()].filter(([key]) => key.startsWith(prefix)).slice(0, limit));
  }
  async setAlarm(time) { this.alarmTime = time; }
  async transaction(callback) {
    const run = this.tail.then(async () => {
      const working = new Map(this.data);
      const tx = {
        get: async (key) => working.get(key),
        put: async (key, value) => working.set(key, structuredClone(value)),
        delete: async (key) => working.delete(key),
        list: async ({ prefix = "", limit = 1000 } = {}) =>
          new Map([...working.entries()].filter(([key]) => key.startsWith(prefix)).slice(0, limit))
      };
      const result = await callback(tx);
      this.data = working;
      return result;
    });
    this.tail = run.catch(() => {});
    return run;
  }
}

function makeInstance() {
  const storage = new MemoryStorage();
  const state = { storage, sockets: [], getWebSockets() { return this.sockets; } };
  return { instance: new MatchInstance(state, {}), storage, state };
}

test("storm schedule advances through six deterministic 100-second phases", () => {
  const start = 1_000_000;
  assert.equal(getStormState(start, start + 1).radius, 95);
  assert.equal(getStormState(start, start + 100_000).radius, 82);
  assert.equal(getStormState(start, start + 200_000).radius, 68);
  assert.equal(getStormState(start, start + 300_000).radius, 52);
  assert.equal(getStormState(start, start + 400_000).radius, 35);
  assert.equal(getStormState(start, start + 500_000).radius, 18);
  assert.equal(getStormState(start, start + 600_000).matchComplete, true);
});

test("storm boundary uses server-owned center and radius", () => {
  const storm = getStormState(10_000, 110_000);
  assert.equal(storm.radius, 82);
  assert.equal(isOutsideStorm({ x: 81, z: 0 }, storm), false);
  assert.equal(isOutsideStorm({ x: 87, z: 0 }, storm), true);
});

test("safe-zone center moves deterministically during each phase", () => {
  const start = 1_000_000;
  const beginning = getStormState(start, start);
  const middle = getStormState(start, start + 50_000);
  const nextPhase = getStormState(start, start + 100_000);
  assert.deepEqual(beginning.center, { x: 0, z: 0 });
  assert.ok(middle.center.x > 0);
  assert.ok(middle.center.z < 0);
  assert.deepEqual(nextPhase.center, { x: 4, z: -3 });
  assert.equal(isOutsideStorm({ x: 4, z: 78 }, nextPhase), false);
  assert.equal(isOutsideStorm({ x: 90, z: 0 }, nextPhase), true);
});

test("Durable Object alarm damages players outside the safe zone and broadcasts state", async () => {
  const { instance, storage, state } = makeInstance();
  const now = Date.now();
  await storage.put("meta", {
    matchId: "zs_0123456789abcdefabcd",
    runtimeStatus: "active",
    startedAt: now - 105_000,
    stormLastTickAt: now - 5_001
  });
  await storage.put("player:outside", {
    playerId: "outside", playerRef: "P-OUTSIDE01", teamId: "team-out",
    teamIndex: 1, position: { x: 90, y: 1.2, z: 0 }, health: 100,
    shield: 0, eliminated: false, connected: true, inventory: { items: {}, equipped: {} }
  });
  await storage.put("player:inside", {
    playerId: "inside", playerRef: "P-INSIDE001", teamId: "team-in",
    teamIndex: 2, position: { x: 20, y: 1.2, z: 0 }, health: 100,
    shield: 0, eliminated: false, connected: true, inventory: { items: {}, equipped: {} }
  });
  const packets = [];
  state.sockets.push({ send: (raw) => packets.push(JSON.parse(raw)) });

  await instance.alarm();

  assert.equal((await storage.get("player:outside")).health, 100 - STORM_DAMAGE_PER_TICK);
  assert.equal((await storage.get("player:inside")).health, 100);
  const stormPacket = packets.find((packet) => packet.type === "storm_state");
  assert.ok(stormPacket);
  assert.equal(stormPacket.phaseIndex, 1);
  assert.equal(stormPacket.radius, 82);
  assert.ok(storage.alarmTime > Date.now());
});

test("ten-minute server clock finalizes a match even when multiple teams remain", async () => {
  const { instance, storage, state } = makeInstance();
  const now = Date.now();
  await storage.put("meta", {
    matchId: "zs_0123456789abcdefabcd",
    runtimeStatus: "active",
    startedAt: now - 600_001,
    stormLastTickAt: now - 1
  });
  await storage.put("player:one", {
    playerId: "one", playerRef: "P-PLAYER001", teamId: "team-one", teamIndex: 1,
    position: { x: 0, y: 1.2, z: 0 }, health: 100, eliminated: false, joinedAt: now - 600_000
  });
  await storage.put("player:two", {
    playerId: "two", playerRef: "P-PLAYER002", teamId: "team-two", teamIndex: 2,
    position: { x: 2, y: 1.2, z: 0 }, health: 80, eliminated: false, joinedAt: now - 600_000
  });
  const packets = [];
  state.sockets.push({ send: (raw) => packets.push(JSON.parse(raw)) });

  await instance.alarm();

  const meta = await storage.get("meta");
  assert.equal(meta.runtimeStatus, "results");
  assert.equal(meta.matchResults.players[0].playerRef, "P-PLAYER001");
  assert.equal(meta.matchResults.players[0].winner, true);
  assert.equal(meta.matchResults.players[1].winner, false);
  assert.ok(packets.some((packet) => packet.type === "match_results"));
});

test("storm boundary treats the exact radius as safe and ignores invalid positions", () => {
  const storm = { center: { x: 4, z: -3 }, radius: 18 };
  assert.equal(isOutsideStorm({ x: 22, z: -3 }, storm), false);
  assert.equal(isOutsideStorm({ x: 22.001, z: -3 }, storm), true);
  assert.equal(isOutsideStorm({ x: 4, z: -3 }, storm), false);
  assert.equal(isOutsideStorm({ x: Number.NaN, z: 0 }, storm), false);
  assert.equal(isOutsideStorm({ x: 0, z: Number.POSITIVE_INFINITY }, storm), false);
  assert.equal(isOutsideStorm(null, storm), false);
});

test("storm clock clamps before-start time and caps elapsed time after match duration", () => {
  const start = 2_000_000;
  const beforeStart = getStormState(start, start - 10_000);
  assert.equal(beforeStart.elapsedMs, 0);
  assert.equal(beforeStart.phaseIndex, 0);
  assert.deepEqual(beforeStart.center, { x: 0, z: 0 });

  const longAfterEnd = getStormState(start, start + 900_000);
  assert.equal(longAfterEnd.elapsedMs, 600_000);
  assert.equal(longAfterEnd.remainingMs, 0);
  assert.equal(longAfterEnd.matchComplete, true);
  assert.equal(longAfterEnd.phaseIndex, 5);
  assert.deepEqual(longAfterEnd.center, { x: 0, z: 0 });
});
