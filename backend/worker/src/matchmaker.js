const MODES = new Set(["solo", "duo", "squad"]);
const REGIONS = new Set(["asia", "europe", "north-america"]);
const PLAYERS_PER_MATCH = 50;
const MAX_WAITING_PER_QUEUE = 500;
const QUEUE_TTL_MS = 30 * 60 * 1000;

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

function buildTeams(matchId, playerIds, mode) {
  const capacity = teamCapacityFor(mode);
  const teams = [];
  for (let offset = 0; offset < playerIds.length; offset += capacity) {
    const members = playerIds.slice(offset, offset + capacity);
    const teamIndex = teams.length + 1;
    teams.push({
      teamId: `${matchId}_team_${String(teamIndex).padStart(2, "0")}`,
      teamIndex,
      teamSize: members.length,
      teamCapacity: capacity,
      isPartial: members.length < capacity,
      playerIds: members
    });
  }
  return teams;
}

/**
 * One Matchmaker Durable Object is assigned to each mode + broad region.
 * Its input gate serializes queue changes; storage transactions keep ticket
 * and waiting-list changes consistent across restarts.
 *
 * A "matched" ticket means 50 players have been grouped. It does NOT mean
 * a game simulation server is running or that a playable match has started.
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
    if (!validIdentity(playerId) || !MODES.has(mode) || !REGIONS.has(region)) {
      return json({ ok: false, code: "INVALID_QUEUE_REQUEST" }, 400);
    }

    const now = Date.now();
    try {
      const ticket = await this.storage.transaction(async (txn) => {
        await this.pruneExpired(txn, now);
        const ticketKey = `ticket:${playerId}`;
        const existing = await txn.get(ticketKey);
        if (existing && (existing.status === "queued" || existing.status === "matched")) return existing;

        const waitingKey = `waiting:${String(now).padStart(13, "0")}:${playerId}`;
        const current = await txn.list({ prefix: "waiting:", limit: MAX_WAITING_PER_QUEUE + 1 });
        if (current.size >= MAX_WAITING_PER_QUEUE) {
          throw new QueueCapacityError();
        }

        const created = {
          ticketId: crypto.randomUUID(),
          playerId,
          mode,
          region,
          status: "queued",
          queuedAt: now,
          matchId: null,
          playersPerMatch: PLAYERS_PER_MATCH
        };
        await txn.put(ticketKey, created);
        await txn.put(waitingKey, { playerId, ticketKey, queuedAt: now });

        const waiting = await txn.list({ prefix: "waiting:", limit: MAX_WAITING_PER_QUEUE });
        if (waiting.size < PLAYERS_PER_MATCH) {
          return { ...created, position: waiting.size };
        }

        const selected = [...waiting.entries()]
          .sort((a, b) => a[1].queuedAt - b[1].queuedAt || a[0].localeCompare(b[0]))
          .slice(0, PLAYERS_PER_MATCH);
        const matchId = `zs_${crypto.randomUUID().replace(/-/g, "").slice(0, 20)}`;
        const playerIds = selected.map(([, value]) => value.playerId);
        const teams = buildTeams(matchId, playerIds, mode);
        const playerTeam = new Map();
        for (const team of teams) {
          team.playerIds.forEach((playerId, index) => {
            playerTeam.set(playerId, {
              teamId: team.teamId,
              teamIndex: team.teamIndex,
              teamPosition: index + 1,
              teamSize: team.teamSize,
              teamCapacity: team.teamCapacity,
              teamIsPartial: team.isPartial
            });
          });
        }
        const match = {
          matchId,
          mode,
          region,
          status: "assembled",
          playerCount: playerIds.length,
          playersPerMatch: PLAYERS_PER_MATCH,
          teamCount: teams.length,
          teamCapacity: teamCapacityFor(mode),
          createdAt: now,
          playerIds,
          teams
        };
        await txn.put(`match:${matchId}`, match);
        for (const [key, value] of selected) {
          await txn.delete(key);
          const oldTicket = await txn.get(value.ticketKey);
          if (oldTicket) {
            await txn.put(value.ticketKey, {
              ...oldTicket,
              status: "matched",
              matchId,
              matchedAt: now,
              position: null,
              ...(playerTeam.get(value.playerId) || {})
            });
          }
        }
        return await txn.get(ticketKey);
      });
      return json({ ok: true, ticket });
    } catch (error) {
      if (error instanceof QueueCapacityError) {
        return json({ ok: false, code: "QUEUE_FULL", message: "This matchmaking queue is full. Try again shortly." }, 429);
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
      await this.pruneExpired(txn, Date.now());
      const ticketKey = `ticket:${playerId}`;
      const ticket = await txn.get(ticketKey);
      if (!ticket || ticket.status !== "queued") return ticket || null;
      const waiting = await txn.list({ prefix: "waiting:", limit: MAX_WAITING_PER_QUEUE });
      for (const [key, value] of waiting) {
        if (value.playerId === playerId) await txn.delete(key);
      }
      const cancelled = { ...ticket, status: "cancelled", cancelledAt: Date.now(), position: null };
      await txn.put(ticketKey, cancelled);
      return cancelled;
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
