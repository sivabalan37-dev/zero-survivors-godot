const MODES = ["solo", "duo", "squad"];
const REGIONS = ["asia", "europe", "north-america"];

function queueSyncError() {
  return Object.assign(
    new Error("The server could not safely synchronize the squad with matchmaking. Retry the squad action."),
    { code: "MATCH_QUEUE_SYNC_FAILED", status: 503 }
  );
}

function validPlayerId(value) {
  return typeof value === "string" && value.length >= 1 && value.length <= 128;
}

/**
 * Cancels a player's queued tickets across every mode and region.
 * Matchmaker.leave() cancels the whole party for a queued party ticket,
 * while leaving already-matched tickets untouched.
 */
export async function invalidateMatchmakingQueues(env, playerIds) {
  const namespace = env?.MATCHMAKERS;
  if (!namespace) return { checked: 0 };

  const ids = [...new Set((Array.isArray(playerIds) ? playerIds : []).filter(validPlayerId))];
  if (!ids.length) return { checked: 0 };

  const requests = [];
  for (const playerId of ids) {
    for (const region of REGIONS) {
      for (const mode of MODES) {
        requests.push((async () => {
          const stub = namespace.get(namespace.idFromName(region + ":" + mode));
          const response = await stub.fetch("https://matchmaker/leave", {
            method: "POST",
            headers: { "content-type": "application/json" },
            body: JSON.stringify({ playerId })
          });
          if (!response.ok) throw queueSyncError();

          let payload;
          try {
            payload = await response.json();
          } catch {
            throw queueSyncError();
          }
          if (!payload || payload.ok !== true) throw queueSyncError();
        })());
      }
    }
  }

  const outcomes = await Promise.allSettled(requests);
  if (outcomes.some((outcome) => outcome.status === "rejected")) throw queueSyncError();
  return { checked: requests.length };
}

/**
 * Invalidates the current roster plus any members who just joined or left.
 * The extra IDs let membership-change routes cover the pre-change roster.
 */
export async function invalidateSquadQueueTickets(env, squadId, additionalPlayerIds = []) {
  let memberIds = [];
  if (squadId && env?.DB) {
    try {
      const roster = await env.DB.prepare(
        "SELECT user_id AS userId FROM player_squad_members WHERE squad_id = ?"
      ).bind(squadId).all();
      memberIds = (roster.results || []).map((member) => member.userId);
    } catch {
      throw queueSyncError();
    }
  }
  return invalidateMatchmakingQueues(env, [...memberIds, ...(Array.isArray(additionalPlayerIds) ? additionalPlayerIds : [])]);
}
