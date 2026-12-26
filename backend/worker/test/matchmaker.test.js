import test from "node:test";
import assert from "node:assert/strict";
import { Matchmaker } from "../src/matchmaker.js";
import { isSafeTeamSpawnCenter, isWorldPositionBlocked } from "../src/world_collision.js";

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
  const match = [...matches.values()][0];
  assert.equal(match.playerCount, 50);
  assert.equal(match.teams.length, 50);
  assert.equal(match.teams.every((team) => team.teamSize === 1 && !team.isPartial), true);
  assert.equal(match.teams.every((team) =>
    isSafeTeamSpawnCenter(team.spawnCenter.x, team.spawnCenter.z)
  ), true);
  assert.equal(new Set(match.teams.map((team) => team.teamId)).size, 50);
  assert.equal(tickets.every((ticket) => ticket.teamSize === 1 && ticket.teamPosition === 1), true);
  for (const ticket of tickets) {
    const spawn = ticket.spawn.position;
    assert.equal(isWorldPositionBlocked(spawn.x, spawn.z), false);
  }
  assert.equal(match.instance.status, "reserved");
  assert.equal(match.instance.runtimeStatus, "not_provisioned");
  assert.equal(match.instance.mapId, "veyra_island");
  assert.equal(match.instance.spawnPlanVersion, "veyra-grid-v1");
  assert.equal(tickets.every((ticket) => ticket.instance.instanceId === match.instance.instanceId), true);
  assert.equal(tickets.every((ticket) => ticket.spawn.zoneId && ticket.spawn.position.y === 1.2), true);
  assert.equal(new Set(tickets.map((ticket) => JSON.stringify(ticket.spawn.position))).size, 50);
  assert.equal(tickets.every((ticket) =>
    Math.abs(ticket.spawn.position.x) <= 98 && Math.abs(ticket.spawn.position.z) <= 98
  ), true);
});

test("assigns 50 Duo players into 25 complete teams", async () => {
  const { matchmaker, storage } = makeMatchmaker();
  await Promise.all(Array.from({ length: 50 }, (_, i) =>
    send(matchmaker, "/queue", "POST", { playerId: "duo-player-" + i, mode: "duo", region: "asia" })
  ));
  const statuses = await Promise.all(Array.from({ length: 50 }, (_, i) =>
    send(matchmaker, "/status?playerId=duo-player-" + i, "GET")
  ));
  const tickets = await Promise.all(statuses.map(async (response) => (await response.json()).ticket));
  const matches = await storage.list({ prefix: "match:" });
  const match = [...matches.values()][0];

  assert.equal(match.teams.length, 25);
  assert.equal(match.teams.every((team) => team.teamSize === 2 && team.teamCapacity === 2 && !team.isPartial), true);
  assert.equal(new Set(tickets.map((ticket) => ticket.teamId)).size, 25);
  assert.equal(tickets.every((ticket) => ticket.teamSize === 2 && ticket.teamPosition >= 1 && ticket.teamPosition <= 2), true);
  assert.equal(new Set(tickets.map((ticket) => JSON.stringify(ticket.spawn.position))).size, 50);
  for (const team of match.teams) {
    assert.equal(team.playerIds.length, 2);
    const members = tickets.filter((ticket) => ticket.teamId === team.teamId);
    assert.equal(members.length, 2);
    assert.equal(members.every((ticket) => ticket.spawn.zoneId === team.spawnZoneId), true);
    assert.equal(new Set(members.map((ticket) => JSON.stringify(ticket.spawn.position))).size, 2);
    assert.equal(team.playerIds.every((playerId) =>
      tickets.some((ticket) => ticket.playerId === playerId && ticket.teamId === team.teamId)
    ), true);
  }
});

test("marks the final underfilled Squad team instead of inventing bot players", async () => {
  const { matchmaker, storage } = makeMatchmaker();
  await Promise.all(Array.from({ length: 50 }, (_, i) =>
    send(matchmaker, "/queue", "POST", { playerId: "squad-player-" + i, mode: "squad", region: "asia" })
  ));
  const statuses = await Promise.all(Array.from({ length: 50 }, (_, i) =>
    send(matchmaker, "/status?playerId=squad-player-" + i, "GET")
  ));
  const tickets = await Promise.all(statuses.map(async (response) => (await response.json()).ticket));
  const matches = await storage.list({ prefix: "match:" });
  const match = [...matches.values()][0];
  const sizes = match.teams.map((team) => team.teamSize);

  assert.equal(match.teams.length, 13);
  assert.deepEqual(sizes, [...Array(12).fill(4), 2]);
  assert.equal(match.teams.slice(0, 12).every((team) => !team.isPartial), true);
  assert.equal(match.teams[12].isPartial, true);
  assert.equal(match.teams[12].teamCapacity, 4);
  assert.equal(tickets.filter((ticket) => ticket.teamIsPartial).length, 2);
  assert.equal(tickets.filter((ticket) => !ticket.teamIsPartial).length, 48);
  assert.equal(new Set(match.teams.flatMap((team) => team.playerIds)).size, 50);
  assert.equal(tickets.every((ticket) => ticket.status === "matched" && ticket.teamId && ticket.teamIndex), true);
  assert.equal(new Set(tickets.map((ticket) => JSON.stringify(ticket.spawn.position))).size, 50);
  for (const team of match.teams) {
    const members = tickets.filter((ticket) => ticket.teamId === team.teamId);
    assert.equal(members.length, team.teamSize);
    assert.equal(members.every((ticket) => ticket.spawn.zoneId === team.spawnZoneId), true);
  }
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

test("leaving a queued party cancels every member ticket", async () => {
  const { matchmaker, storage } = makeMatchmaker();
  await send(matchmaker, "/queue", "POST", {
    playerId: "party-leader",
    playerIds: ["party-leader", "party-member"],
    partyId: "party_cancel_123",
    mode: "squad",
    region: "asia"
  });

  const left = await (await send(matchmaker, "/leave", "POST", { playerId: "party-member" })).json();
  assert.equal(left.ticket.status, "cancelled");
  const leader = await (await send(matchmaker, "/status?playerId=party-leader", "GET")).json();
  const member = await (await send(matchmaker, "/status?playerId=party-member", "GET")).json();
  assert.equal(leader.ticket.status, "cancelled");
  assert.equal(member.ticket.status, "cancelled");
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


test("expires old matched handoff tickets so a player can queue for a new match", async () => {
  const { matchmaker, storage } = makeMatchmaker();
  const matchedAt = Date.now() - 3 * 60 * 60 * 1000;
  storage.data.set("ticket:player-returning", {
    ticketId: "old-match-ticket",
    playerId: "player-returning",
    partyId: "old-party",
    partyLeaderId: "player-returning",
    partySize: 1,
    mode: "solo",
    region: "asia",
    status: "matched",
    matchedAt,
    matchId: "zs_old_match"
  });

  const statusResponse = await send(matchmaker, "/status?playerId=player-returning", "GET");
  const statusPayload = await statusResponse.json();
  assert.equal(statusPayload.ticket.status, "match_expired");

  const joinResponse = await send(matchmaker, "/queue", "POST", {
    playerId: "player-returning",
    mode: "solo",
    region: "asia"
  });
  const joinPayload = await joinResponse.json();
  assert.equal(joinPayload.ok, true);
  assert.equal(joinPayload.ticket.status, "queued");
  assert.notEqual(joinPayload.ticket.ticketId, "old-match-ticket");
  assert.equal((await storage.list({ prefix: "waiting:" })).size, 1);
});

test("does not expire a recent matched ticket during reconnect window", async () => {
  const { matchmaker, storage } = makeMatchmaker();
  storage.data.set("ticket:player-reconnecting", {
    ticketId: "recent-match-ticket",
    playerId: "player-reconnecting",
    mode: "duo",
    region: "asia",
    status: "matched",
    matchedAt: Date.now() - 5 * 60 * 1000,
    matchId: "zs_recent_match"
  });

  const response = await send(matchmaker, "/status?playerId=player-reconnecting", "GET");
  const payload = await response.json();
  assert.equal(payload.ticket.status, "matched");
});

test("keeps an invited Duo party together when assembling a Squad match", async () => {
  const { matchmaker, storage } = makeMatchmaker();
  const partyId = "party_alpha_123";
  const partyResponse = await send(matchmaker, "/queue", "POST", {
    playerId: "party-leader",
    playerIds: ["party-leader", "party-member"],
    partyId,
    mode: "squad",
    region: "asia"
  });
  assert.equal(partyResponse.status, 200);

  await Promise.all(Array.from({ length: 48 }, (_, index) =>
    send(matchmaker, "/queue", "POST", {
      playerId: "fill-player-" + index,
      mode: "squad",
      region: "asia"
    })
  ));

  const leader = await (await send(matchmaker, "/status?playerId=party-leader", "GET")).json();
  const member = await (await send(matchmaker, "/status?playerId=party-member", "GET")).json();
  assert.equal(leader.ticket.status, "matched");
  assert.equal(member.ticket.status, "matched");
  assert.equal(leader.ticket.matchId, member.ticket.matchId);
  assert.equal(leader.ticket.teamId, member.ticket.teamId);
  assert.notEqual(leader.ticket.teamPosition, member.ticket.teamPosition);

  const matches = await storage.list({ prefix: "match:" });
  const match = [...matches.values()][0];
  const partyTeam = match.teams.find((team) => team.teamId === leader.ticket.teamId);
  assert.deepEqual(partyTeam.playerIds.slice(0, 2), ["party-leader", "party-member"]);
  assert.equal(partyTeam.playerIds.length, 4);
});

test("rejects a new party queue request when one member already has an active ticket", async () => {
  const { matchmaker, storage } = makeMatchmaker();
  await send(matchmaker, "/queue", "POST", {
    playerId: "already-queued",
    mode: "duo",
    region: "asia"
  });
  const response = await send(matchmaker, "/queue", "POST", {
    playerId: "new-leader",
    playerIds: ["new-leader", "already-queued"],
    partyId: "party_conflict_123",
    mode: "duo",
    region: "asia"
  });
  const payload = await response.json();
  assert.equal(response.status, 429);
  assert.equal(payload.code, "QUEUE_FULL");
  assert.equal((await storage.list({ prefix: "waiting:" })).size, 1);
  assert.equal((await storage.get("ticket:already-queued")).status, "queued");
  assert.equal(await storage.get("ticket:new-leader"), undefined);
});
