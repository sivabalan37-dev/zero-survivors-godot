import test from "node:test";
import assert from "node:assert/strict";
import { Matchmaker } from "../src/matchmaker.js";

class MemoryStorage {
  constructor() {
    this.data = new Map();
    this.tail = Promise.resolve();
  }
  async get(key) { return this.data.get(key); }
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

function makeMatchmaker() {
  const storage = new MemoryStorage();
  return { matchmaker: new Matchmaker({ storage }, {}), storage };
}

async function send(matchmaker, path, method, body) {
  return matchmaker.fetch(new Request("https://matchmaker" + path, {
    method,
    headers: body ? { "content-type": "application/json" } : {},
    body: body ? JSON.stringify(body) : undefined
  }));
}

test("queues players and assembles a match at exactly 50 players", async () => {
  const { matchmaker, storage } = makeMatchmaker();
  const responses = await Promise.all(Array.from({ length: 50 }, (_, i) =>
    send(matchmaker, "/queue", "POST", { playerId: "player-" + i, mode: "solo", region: "asia" })
  ));
  const payloads = await Promise.all(responses.map((response) => response.json()));
  assert.equal(payloads.every((item) => item.ok), true);
  // The first 49 join responses correctly reflect their state at join time.
  // Read every ticket after player 50 triggers the group assembly.
  const statuses = await Promise.all(Array.from({ length: 50 }, (_, i) =>
    send(matchmaker, "/status?playerId=player-" + i, "GET")
  ));
  const tickets = await Promise.all(statuses.map(async (response) => (await response.json()).ticket));
  assert.equal(tickets.every((ticket) => ticket.status === "matched"), true);
  assert.equal(new Set(tickets.map((ticket) => ticket.matchId)).size, 1);
  const matches = await storage.list({ prefix: "match:" });
  assert.equal(matches.size, 1);
  assert.equal([...matches.values()][0].playerCount, 50);
});

test("joining twice is idempotent and does not create two queue entries", async () => {
  const { matchmaker, storage } = makeMatchmaker();
  const first = await (await send(matchmaker, "/queue", "POST", { playerId: "player-one", mode: "duo", region: "asia" })).json();
  const second = await (await send(matchmaker, "/queue", "POST", { playerId: "player-one", mode: "duo", region: "asia" })).json();
  assert.equal(first.ticket.ticketId, second.ticket.ticketId);
  assert.equal((await storage.list({ prefix: "waiting:" })).size, 1);
});

test("leaving removes a queued ticket from the waiting list", async () => {
  const { matchmaker, storage } = makeMatchmaker();
  await send(matchmaker, "/queue", "POST", { playerId: "player-two", mode: "squad", region: "asia" });
  const left = await (await send(matchmaker, "/leave", "POST", { playerId: "player-two" })).json();
  assert.equal(left.ticket.status, "cancelled");
  assert.equal((await storage.list({ prefix: "waiting:" })).size, 0);
});

test("rejects malformed queue requests", async () => {
  const { matchmaker } = makeMatchmaker();
  const response = await send(matchmaker, "/queue", "POST", { playerId: "x", mode: "ranked", region: "mars" });
  assert.equal(response.status, 400);
});

test("expires abandoned queue tickets after the queue TTL", async () => {
  const { matchmaker, storage } = makeMatchmaker();
  const queuedAt = Date.now() - 31 * 60 * 1000;
  const ticket = {
    ticketId: "ticket-old",
    playerId: "player-old",
    mode: "solo",
    region: "asia",
    status: "queued",
    queuedAt,
    matchId: null,
    playersPerMatch: 50
  };
  storage.data.set("ticket:player-old", ticket);
  storage.data.set(`waiting:${String(queuedAt).padStart(13, "0")}:player-old`, {
    playerId: "player-old",
    ticketKey: "ticket:player-old",
    queuedAt
  });

  const response = await send(matchmaker, "/status?playerId=player-old", "GET");
  const payload = await response.json();
  assert.equal(payload.ticket.status, "expired");
  assert.equal((await storage.list({ prefix: "waiting:" })).size, 0);
});
