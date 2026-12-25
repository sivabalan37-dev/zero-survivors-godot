function friendError(code, message, status = 400) {
  return Object.assign(new Error(message), { code, status });
}

export async function searchPlayers(env, userId, query) {
  if (!env?.DB) throw friendError("DATABASE_UNAVAILABLE", "Friends service is unavailable.", 503);
  const term = typeof query === "string" ? query.trim().toLowerCase() : "";
  if (term.length < 3 || term.length > 20 || !/^[a-z0-9_]+$/.test(term)) {
    throw friendError("INVALID_SEARCH", "Enter at least 3 letters or numbers from a username.");
  }
  const rows = await env.DB.prepare(
    "SELECT username FROM player_usernames WHERE normalized_username LIKE ? ESCAPE '\\' AND user_id <> ? ORDER BY normalized_username LIMIT 20"
  ).bind(term.replace(/[\\%_]/g, "\\$&") + "%", userId).all();
  return { players: (rows.results || []).map((row) => ({ username: row.username })) };
}

export async function getFriendsOverview(env, userId) {
  if (!env?.DB) throw friendError("DATABASE_UNAVAILABLE", "Friends service is unavailable.", 503);
  const onlineCutoff = Date.now() - 60_000;
  const [friends, incoming, outgoing] = await Promise.all([
    env.DB.prepare(
      "SELECT u.username, CASE WHEN p.last_seen >= ? THEN 1 ELSE 0 END AS online FROM player_friends f JOIN player_usernames u ON u.user_id = f.friend_user_id LEFT JOIN player_presence p ON p.user_id = f.friend_user_id WHERE f.user_id = ? ORDER BY u.normalized_username"
    ).bind(onlineCutoff, userId).all(),
    env.DB.prepare(
      "SELECT r.request_id AS requestId, u.username, r.created_at AS createdAt FROM player_friend_requests r JOIN player_usernames u ON u.user_id = r.from_user_id WHERE r.to_user_id = ? AND r.status = 'pending' ORDER BY r.created_at DESC LIMIT 50"
    ).bind(userId).all(),
    env.DB.prepare(
      "SELECT r.request_id AS requestId, u.username, r.created_at AS createdAt FROM player_friend_requests r JOIN player_usernames u ON u.user_id = r.to_user_id WHERE r.from_user_id = ? AND r.status = 'pending' ORDER BY r.created_at DESC LIMIT 50"
    ).bind(userId).all()
  ]);
  return {
    friends: (friends.results || []).map((row) => ({ username: row.username, online: Number(row.online) === 1 })),
    incomingRequests: incoming.results || [],
    outgoingRequests: outgoing.results || []
  };
}

export async function sendFriendRequest(env, userId, username) {
  if (!env?.DB) throw friendError("DATABASE_UNAVAILABLE", "Friends service is unavailable.", 503);
  if (typeof username !== "string" || !/^[A-Za-z0-9_]{3,20}$/.test(username.trim())) {
    throw friendError("INVALID_USERNAME", "Enter a valid player username.");
  }
  const target = await env.DB.prepare(
    "SELECT user_id AS userId, username FROM player_usernames WHERE normalized_username = ? LIMIT 1"
  ).bind(username.trim().toLowerCase()).first();
  if (!target) throw friendError("PLAYER_NOT_FOUND", "No player has that username.", 404);
  if (target.userId === userId) throw friendError("SELF_REQUEST", "You cannot send a friend request to yourself.");
  const alreadyFriends = await env.DB.prepare(
    "SELECT 1 AS found FROM player_friends WHERE user_id = ? AND friend_user_id = ? LIMIT 1"
  ).bind(userId, target.userId).first();
  if (alreadyFriends) return { sent: false, alreadyFriends: true, username: target.username };
  const incoming = await env.DB.prepare(
    "SELECT request_id AS requestId FROM player_friend_requests WHERE from_user_id = ? AND to_user_id = ? AND status = 'pending' LIMIT 1"
  ).bind(target.userId, userId).first();
  if (incoming) throw friendError("INCOMING_REQUEST_EXISTS", "This player has already requested you. Accept it in Incoming Requests.", 409);
  const existing = await env.DB.prepare(
    "SELECT request_id AS requestId FROM player_friend_requests WHERE from_user_id = ? AND to_user_id = ? AND status = 'pending' LIMIT 1"
  ).bind(userId, target.userId).first();
  if (existing) return { sent: true, alreadyPending: true, username: target.username };
  const now = Date.now();
  const requestId = crypto.randomUUID();
  await env.DB.prepare(
    "INSERT INTO player_friend_requests (request_id, from_user_id, to_user_id, status, created_at, updated_at) VALUES (?, ?, ?, 'pending', ?, ?)"
  ).bind(requestId, userId, target.userId, now, now).run();
  return { sent: true, username: target.username };
}

export async function respondToFriendRequest(env, userId, requestId, accept) {
  if (!env?.DB) throw friendError("DATABASE_UNAVAILABLE", "Friends service is unavailable.", 503);
  if (typeof requestId !== "string" || !/^[0-9a-f-]{36}$/i.test(requestId)) {
    throw friendError("INVALID_REQUEST", "That friend request is invalid.");
  }
  if (typeof accept !== "boolean") throw friendError("INVALID_ACTION", "Choose accept or decline.");
  const request = await env.DB.prepare(
    "SELECT from_user_id AS fromUserId, to_user_id AS toUserId, status FROM player_friend_requests WHERE request_id = ? LIMIT 1"
  ).bind(requestId).first();
  if (!request || request.toUserId !== userId) throw friendError("REQUEST_NOT_FOUND", "Friend request not found.", 404);
  if (request.status !== "pending") {
    if (request.status === "accepted" && accept) return { accepted: true, replayed: true };
    throw friendError("REQUEST_ALREADY_HANDLED", "This friend request has already been handled.", 409);
  }
  const now = Date.now();
  if (!accept) {
    await env.DB.prepare(
      "UPDATE player_friend_requests SET status = 'declined', updated_at = ? WHERE request_id = ? AND to_user_id = ? AND status = 'pending'"
    ).bind(now, requestId, userId).run();
    return { accepted: false };
  }
  await env.DB.batch([
    env.DB.prepare(
      "UPDATE player_friend_requests SET status = 'accepted', updated_at = ? WHERE request_id = ? AND to_user_id = ? AND status = 'pending'"
    ).bind(now, requestId, userId),
    env.DB.prepare(
      "INSERT OR IGNORE INTO player_friends (user_id, friend_user_id, created_at) SELECT ?, ?, ? WHERE EXISTS (SELECT 1 FROM player_friend_requests WHERE request_id = ? AND status = 'accepted')"
    ).bind(userId, request.fromUserId, now, requestId),
    env.DB.prepare(
      "INSERT OR IGNORE INTO player_friends (user_id, friend_user_id, created_at) SELECT ?, ?, ? WHERE EXISTS (SELECT 1 FROM player_friend_requests WHERE request_id = ? AND status = 'accepted')"
    ).bind(request.fromUserId, userId, now, requestId)
  ]);
  const finalState = await env.DB.prepare(
    "SELECT status FROM player_friend_requests WHERE request_id = ? AND to_user_id = ? LIMIT 1"
  ).bind(requestId, userId).first();
  if (finalState?.status !== "accepted") {
    throw friendError("REQUEST_ALREADY_HANDLED", "This friend request was already handled.", 409);
  }
  return { accepted: true };
}

export async function updatePresence(env, userId) {
  if (!env?.DB) throw friendError("DATABASE_UNAVAILABLE", "Presence service is unavailable.", 503);
  const now = Date.now();
  await env.DB.prepare(
    "INSERT INTO player_presence (user_id, last_seen) VALUES (?, ?) ON CONFLICT(user_id) DO UPDATE SET last_seen = excluded.last_seen"
  ).bind(userId, now).run();
  return { online: true, lastSeen: now };
}
