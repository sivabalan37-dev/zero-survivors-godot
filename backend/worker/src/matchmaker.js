import { isSafeTeamSpawnCenter } from "./world_collision.js";

const MODES = new Set(["solo", "duo", "squad"]);
const REGIONS = new Set(["asia", "europe", "north-america"]);
const PLAYERS_PER_MATCH = 50;
const MAX_WAITING_PER_QUEUE = 500;
const QUEUE_TTL_MS = 30 * 60 * 1000;
const MATCHED_TICKET_TTL_MS = 2 * 60 * 60 * 1000;
const MAP_ID = "veyra_island";
const MAP_VERSION = "greybox-220-v1";
const SPAWN_PLAN_VERSION = "veyra-grid-v1";
const SPAWN_HEIGHT = 1.2;
const SPAWN_POIS = [
  [0, 0], [-62, -48], [55, -58], [-82, 55], [78, 55], [-20, 76],
  [20, 30], [72, -4], [-8, -78], [-82, -5], [40, 82], [98, 18]
];
const SPAWN_RIVERS = [
  [-35, -110, -8, 110, 8],
  [110, -30, 45, 35, 6],
  [-8, -110, 20, -70, 5]
];
const TEAM_SPAWN_OFFSETS = [
  [-1.5, -1.5], [1.5, -1.5], [-1.5, 1.5], [1.5, 1.5]
];

function json(body, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "content-type": "application/json; charset=utf-8", "cache-control": "no-store" }
  });
}

function validIdentity(value) {
  return typeof value === "string" && value.length >= 1 && value.length <= 128;
}

function teamCapacityFor(mode) {
  return mode === "solo" ? 1 : mode === "duo" ? 2 : 4;
}

function buildTeams(matchId, playerIds, mode, partyGroups = null) {
  const capacity = teamCapacityFor(mode);
  const groups = Array.isArray(partyGroups) && partyGroups.length
    ? partyGroups : playerIds.map((playerId) => [playerId]);
  const teams = [];
  let current = [];
  const flush = () => {
    if (!current.length) return;
    const teamIndex = teams.length + 1;
    teams.push({
      teamId: `${matchId}_team_${String(teamIndex).padStart(2, "0")}`,
      teamIndex, teamSize: current.length, teamCapacity: capacity,
      isPartial: current.length < capacity, playerIds: current
    });
    current = [];
  };
  for (const group of groups) {
    if (!Array.isArray(group) || group.length > capacity) throw new Error("Invalid party group for team capacity.");
    if (current.length + group.length > capacity) flush();
    current.push(...group);
    if (current.length === capacity) flush();
  }
  flush();
  return teams;
}

function distanceToSegment(x, z, ax, az, bx, bz) {
  const dx = bx - ax;
  const dz = bz - az;
  const lengthSquared = dx * dx + dz * dz;
  const t = lengthSquared === 0 ? 0 : Math.max(0, Math.min(1, ((x - ax) * dx + (z - az) * dz) / lengthSquared));
  return Math.hypot(x - (ax + t * dx), z - (az + t * dz));
}

function isSpawnPointAllowed(x, z) {
  if (x * x + z * z > 104 * 104) return false;
  if (SPAWN_POIS.some(([px, pz]) => Math.hypot(x - px, z - pz) < 17)) return false;
  if (SPAWN_RIVERS.some(([ax, az, bx, bz, exclusion]) =>
    distanceToSegment(x, z, ax, az, bx, bz) < exclusion
  )) return false;
  if (!isSafeTeamSpawnCenter(x, z)) return false;
  return true;
}

function seededRandom(seedText) {
  let seed = 2166136261;
  for (let i = 0; i < seedText.length; i++) {
    seed = Math.imul(seed ^ seedText.charCodeAt(i), 16777619) >>> 0;
  }
  return () => {
    seed = (Math.imul(seed, 1664525) + 1013904223) >>> 0;
    return seed / 0x100000000;
  };
}

function buildSpawnSlots(instanceId, count) {
  const candidates = [];
  for (let x = -96; x <= 96; x += 12) {
    for (let z = -96; z <= 96; z += 12) {
      if (isSpawnPointAllowed(x, z)) candidates.push({ x, z });
    }
  }
  if (candidates.length < count) {
    throw new Error("The Veyra spawn grid does not contain enough clear prototype slots.");
  }

  const random = seededRandom(instanceId);
  for (let index = candidates.length - 1; index > 0; index--) {
    const swapIndex = Math.floor(random() * (index + 1));
    [candidates[index], candidates[swapIndex]] = [candidates[swapIndex], candidates[index]];
  }
  return candidates.slice(0, count).map((point, index) => ({
    zoneId: `spawn_${String(index + 1).padStart(2, "0")}`,
    center: { x: point.x, y: 0, z: point.z }
  }));
}

function buildInstance(matchId, region, playerCount, now) {
  const instanceId = `zsi_${crypto.randomUUID().replace(/-/g, "").slice(0, 20)}`;
  return {
    instanceId,
    matchId,
    region,
    mapId: MAP_ID,
    mapVersion: MAP_VERSION,
    spawnPlanVersion: SPAWN_PLAN_VERSION,
    status: "reserved",
    runtimeStatus: "not_provisioned",
    expectedPlayers: playerCount,
    createdAt: now
  };
}

function makePlayerHandoff(instance, team, memberIndex, slot) {
  const [offsetX, offsetZ] = TEAM_SPAWN_OFFSETS[memberIndex] || [0, 0];
  return {
    teamId: team.teamId,
    teamIndex: team.teamIndex,
    teamPosition: memberIndex + 1,
    teamSize: team.teamSize,
    teamCapacity: team.teamCapacity,
    teamIsPartial: team.isPartial,
    instance: {
      instanceId: instance.instanceId,
      mapId: instance.mapId,
      mapVersion: instance.mapVersion,
      region: instance.region,
      runtimeStatus: instance.runtimeStatus
    },
    team: {
      teamId: team.teamId,
      teamIndex: team.teamIndex,
      teamPosition: memberIndex + 1,
      teamSize: team.teamSize,
      teamCapacity: team.teamCapacity,
      teamIsPartial: team.isPartial
    },
    spawn: {
      zoneId: slot.zoneId,
      position: {
        x: slot.center.x + offsetX,
        y: SPAWN_HEIGHT,
        z: slot.center.z + offsetZ
      },
      rotationY: 0
    }
  };
}

/**
 * One Matchmaker Durable Object is assigned to each mode + broad region.
 * Its input gate serializes queue changes; storage transactions keep ticket
 * and waiting-list changes consistent across restarts.
 *
 * A "matched" ticket includes a logical match/instance reservation and a
 * prototype spawn transform. It does NOT mean a runtime server is running
 * or that a playable match has started.
 */
export class Matchmaker {
  constructor(state, env) {
    this.state = state;
    this.env = env;
    this.storage = state.storage;
  }

  async pruneExpired(txn, now) {
    const waiting = await txn.list({ prefix: "waiting:", limit: MAX_WAITING_PER_QUEUE });
    for (const [key, value] of waiting) {
      if (!Number.isFinite(value.queuedAt) || now - value.queuedAt < QUEUE_TTL_MS) continue;
      await txn.delete(key);
      const ticket = await txn.get(value.ticketKey);
      if (ticket && ticket.status === "queued") {
        await txn.put(value.ticketKey, { ...ticket, status: "expired", expiredAt: now, position: null });
      }
    }

    // Matched tickets are a reconnect/status handoff, not permanent queue locks.
    // Expire the lock after the maximum expected match session window.
    const tickets = await txn.list({ prefix: "ticket:", limit: MAX_WAITING_PER_QUEUE });
    for (const [key, ticket] of tickets) {
      if (ticket?.status !== "matched" || !Number.isFinite(ticket.matchedAt)) continue;
      if (now - ticket.matchedAt < MATCHED_TICKET_TTL_MS) continue;
      await txn.put(key, {
        ...ticket,
        status: "match_expired",
        expiredAt: now,
        position: null
      });
    }
  }

  async fetch(request) {
    const url = new URL(request.url);
    if (request.method === "POST" && url.pathname === "/queue") return this.join(request);
    if (request.method === "POST" && url.pathname === "/leave") return this.leave(request);
    if (request.method === "GET" && url.pathname === "/status") return this.status(url);
    return json({ ok: false, code: "NOT_FOUND" }, 404);
  }

  async join(request) {
    let body;
    try { body = await request.json(); } catch { return json({ ok: false, code: "INVALID_JSON" }, 400); }
    const { playerId, mode, region } = body || {};
    const playerIds = Array.isArray(body?.playerIds) ? body.playerIds : [playerId];
    const partyId = typeof body?.partyId === "string" && /^[A-Za-z0-9_-]{8,64}$/.test(body.partyId)
      ? body.partyId : "party_" + crypto.randomUUID().replace(/-/g, "").slice(0, 20);
    const capacity = teamCapacityFor(mode);
    if (!validIdentity(playerId) || !MODES.has(mode) || !REGIONS.has(region)
      || !Array.isArray(playerIds) || playerIds.length < 1 || playerIds.length > capacity
      || new Set(playerIds).size !== playerIds.length || !playerIds.includes(playerId)
      || !playerIds.every(validIdentity)) {
      return json({ ok: false, code: "INVALID_QUEUE_REQUEST" }, 400);
    }

    const now = Date.now();
    try {
      const ticket = await this.storage.transaction(async (txn) => {
        await this.pruneExpired(txn, now);
        const existingTickets = [];
        for (const memberId of playerIds) {
          const existing = await txn.get("ticket:" + memberId);
          if (existing && (existing.status === "queued" || existing.status === "matched")) {
            existingTickets.push(existing);
          }
        }
        if (existingTickets.length) {
          if (existingTickets.length === playerIds.length
            && existingTickets.every((entry) => (
              (entry.partyLeaderId === playerId && entry.partySize === playerIds.length)
              || (playerIds.length === 1 && entry.playerId === playerId && !entry.partyId)
            ) && entry.mode === mode && entry.region === region)) {
            return txn.get("ticket:" + playerId);
          }
          throw new QueueCapacityError("One or more squad members already have an active queue ticket.");
        }

        const current = await txn.list({ prefix: "waiting:", limit: MAX_WAITING_PER_QUEUE + 1 });
        if (current.size + playerIds.length > MAX_WAITING_PER_QUEUE) throw new QueueCapacityError();
        const createdTickets = [];
        for (let index = 0; index < playerIds.length; index++) {
          const memberId = playerIds[index];
          const ticketKey = "ticket:" + memberId;
          const waitingKey = "waiting:" + String(now + index).padStart(13, "0") + ":" + memberId;
          const created = {
            ticketId: crypto.randomUUID(), playerId: memberId, partyId,
            partySize: playerIds.length, partyLeaderId: playerId,
            mode, region, status: "queued", queuedAt: now + index,
            matchId: null, playersPerMatch: PLAYERS_PER_MATCH
          };
          await txn.put(ticketKey, created);
          await txn.put(waitingKey, { playerId: memberId, ticketKey, partyId, partySize: playerIds.length, queuedAt: now + index });
          createdTickets.push(created);
        }

        const waiting = await txn.list({ prefix: "waiting:", limit: MAX_WAITING_PER_QUEUE });
        const ordered = [...waiting.entries()].sort((a, b) => a[1].queuedAt - b[1].queuedAt || a[0].localeCompare(b[0]));
        const groups = new Map();
        for (const entry of ordered) {
          const value = entry[1];
          const key = value.partyId || "solo_" + value.playerId;
          if (!groups.has(key)) groups.set(key, []);
          groups.get(key).push(entry);
        }
        const selected = [];
        const selectedGroups = [];
        let selectedCount = 0;
        for (const group of groups.values()) {
          const groupSize = group.length;
          if (groupSize > capacity || selectedCount + groupSize > PLAYERS_PER_MATCH) continue;
          selected.push(...group);
          selectedGroups.push(group);
          selectedCount += groupSize;
          if (selectedCount === PLAYERS_PER_MATCH) break;
        }
        if (selectedCount !== PLAYERS_PER_MATCH) {
          const ownTicket = await txn.get("ticket:" + playerId);
          return { ...ownTicket, position: ordered.findIndex(([, value]) => value.playerId === playerId) + 1 };
        }

        const matchId = "zs_" + crypto.randomUUID().replace(/-/g, "").slice(0, 20);
        const matchedPlayerIds = selected.map(([, value]) => value.playerId);
        const teams = buildTeams(matchId, matchedPlayerIds, mode, selectedGroups.map((group) => group.map(([, value]) => value.playerId)));
        const instance = buildInstance(matchId, region, matchedPlayerIds.length, now);
        const spawnSlots = buildSpawnSlots(instance.instanceId, teams.length);
        const playerAssignments = new Map();
        for (let teamIndex = 0; teamIndex < teams.length; teamIndex++) {
          const team = teams[teamIndex];
          const slot = spawnSlots[teamIndex];
          team.spawnZoneId = slot.zoneId;
          team.spawnCenter = slot.center;
          team.playerIds.forEach((memberId, memberIndex) => {
            playerAssignments.set(memberId, makePlayerHandoff(instance, team, memberIndex, slot));
          });
        }
        const match = {
          matchId, mode, region, status: "assembled",
          playerCount: matchedPlayerIds.length, playersPerMatch: PLAYERS_PER_MATCH,
          teamCount: teams.length, teamCapacity: capacity, instance,
          createdAt: now, playerIds: matchedPlayerIds, teams
        };
        await txn.put("match:" + matchId, match);
        for (const [key, value] of selected) {
          await txn.delete(key);
          const oldTicket = await txn.get(value.ticketKey);
          if (oldTicket) {
            await txn.put(value.ticketKey, {
              ...oldTicket, status: "matched", matchId, matchedAt: now,
              position: null, ...(playerAssignments.get(value.playerId) || {})
            });
          }
        }
        return await txn.get("ticket:" + playerId);
      });
      return json({ ok: true, ticket });
    } catch (error) {
      if (error instanceof QueueCapacityError) {
        return json({ ok: false, code: "QUEUE_FULL", message: error.message || "This matchmaking queue is full. Try again shortly." }, 429);
      }
      throw error;
    }
  }

  async leave(request) {
    let body;
    try { body = await request.json(); } catch { return json({ ok: false, code: "INVALID_JSON" }, 400); }
    const playerId = body?.playerId;
    if (!validIdentity(playerId)) return json({ ok: false, code: "INVALID_QUEUE_REQUEST" }, 400);
    const result = await this.storage.transaction(async (txn) => {
      const now = Date.now();
      await this.pruneExpired(txn, now);
      const ticketKey = "ticket:" + playerId;
      const ticket = await txn.get(ticketKey);
      if (!ticket || ticket.status !== "queued") return ticket || null;
      const waiting = await txn.list({ prefix: "waiting:", limit: MAX_WAITING_PER_QUEUE });
      const partyMembers = [...waiting.entries()].filter(([, value]) => ticket.partyId ? value.partyId === ticket.partyId : value.playerId === playerId);
      let ownResult = null;
      for (const [key, value] of partyMembers) {
        await txn.delete(key);
        const memberTicket = await txn.get(value.ticketKey);
        if (memberTicket && memberTicket.status === "queued") {
          const cancelled = { ...memberTicket, status: "cancelled", cancelledAt: now, position: null };
          await txn.put(value.ticketKey, cancelled);
          if (value.playerId === playerId) ownResult = cancelled;
        }
      }
      return ownResult || { ...ticket, status: "cancelled", cancelledAt: now, position: null };
    });
    return json({ ok: true, ticket: result });
  }

  async status(url) {
    const playerId = url.searchParams.get("playerId");
    if (!validIdentity(playerId)) return json({ ok: false, code: "INVALID_PLAYER" }, 400);
    const result = await this.storage.transaction(async (txn) => {
      const now = Date.now();
      await this.pruneExpired(txn, now);
      const ticket = await txn.get(`ticket:${playerId}`);
      if (!ticket) return null;
      if (ticket.status !== "queued") return ticket;

      const waiting = await txn.list({ prefix: "waiting:", limit: MAX_WAITING_PER_QUEUE });
      const ordered = [...waiting.entries()].sort((a, b) => a[1].queuedAt - b[1].queuedAt || a[0].localeCompare(b[0]));
      const index = ordered.findIndex(([, value]) => value.playerId === playerId);
      return { ...ticket, position: index < 0 ? null : index + 1 };
    });
    return json({ ok: true, ticket: result });
  }
}

class QueueCapacityError extends Error {}
