function squadError(code, message, status = 400) {
  return Object.assign(new Error(message), { code, status });
}
const SQUAD_LIMIT = 4;

async function currentSquad(env, userId) {
  return env.DB.prepare(
    "SELECT s.squad_id AS squadId, s.leader_user_id AS leaderUserId FROM player_squad_members m JOIN player_squads s ON s.squad_id = m.squad_id WHERE m.user_id = ? LIMIT 1"
  ).bind(userId).first();
}

export async function getSquadOverview(env, userId) {
  const squad = await currentSquad(env, userId);
  const [members, invites] = await Promise.all([
    squad ? env.DB.prepare(
      "SELECT m.user_id AS userId, u.username, m.ready, CASE WHEN p.last_seen >= ? THEN 1 ELSE 0 END AS online, m.user_id = ? AS isLeader, m.user_id = ? AS isSelf FROM player_squad_members m JOIN player_usernames u ON u.user_id = m.user_id LEFT JOIN player_presence p ON p.user_id = m.user_id WHERE m.squad_id = ? ORDER BY m.joined_at"
    ).bind(Date.now() - 60_000, squad.leaderUserId, userId, squad.squadId).all() : Promise.resolve({ results: [] }),
    env.DB.prepare(
      "SELECT i.invite_id AS inviteId, u.username, i.created_at AS createdAt FROM player_squad_invites i JOIN player_usernames u ON u.user_id = i.from_user_id WHERE i.to_user_id = ? AND i.status = 'pending' ORDER BY i.created_at DESC LIMIT 30"
    ).bind(userId).all()
  ]);
  const publicMembers = await Promise.all((members.results || []).map(async (member) => {
    const [loadout, emotes] = await Promise.all([
      env.DB.prepare(
        "SELECT character_id AS characterId FROM player_collection_loadouts WHERE user_id = ? LIMIT 1"
      ).bind(member.userId).first(),
      env.DB.prepare(
        "SELECT slot, emote_id AS emoteId FROM player_equipped_royale_emote_slots WHERE user_id = ? ORDER BY slot"
      ).bind(member.userId).all()
    ]);
    return {
      username: member.username,
      ready: Number(member.ready) === 1,
      online: Number(member.online) === 1,
      isLeader: Number(member.isLeader) === 1,
      isSelf: Number(member.isSelf) === 1,
      characterId: loadout?.characterId || "kael_vanguard",
      equippedEmotes: (emotes.results || []).map((entry) => ({
        slot: Number(entry.slot),
        emoteId: entry.emoteId
      }))
    };
  }));
  return {
    squad: squad ? {
      squadId: squad.squadId,
      isLeader: squad.leaderUserId === userId,
      members: publicMembers,
      capacity: SQUAD_LIMIT
    } : null,
    incomingInvites: invites.results || []
  };
}

export async function createSquad(env, userId) {
  const existing = await currentSquad(env, userId);
  if (existing) return { created: false, squadId: existing.squadId };
  const now = Date.now();
  const squadId = "sqd_" + crypto.randomUUID().replace(/-/g, "").slice(0, 20);
  await env.DB.batch([
    env.DB.prepare("INSERT INTO player_squads (squad_id, leader_user_id, created_at, updated_at) VALUES (?, ?, ?, ?)").bind(squadId, userId, now, now),
    env.DB.prepare("INSERT OR IGNORE INTO player_squad_members (squad_id, user_id, ready, joined_at) VALUES (?, ?, 0, ?)").bind(squadId, userId, now)
  ]);
  const member = await env.DB.prepare("SELECT squad_id FROM player_squad_members WHERE user_id = ? LIMIT 1").bind(userId).first();
  if (member?.squad_id !== squadId) {
    await env.DB.prepare("DELETE FROM player_squads WHERE squad_id = ? AND NOT EXISTS (SELECT 1 FROM player_squad_members WHERE squad_id = ?)").bind(squadId, squadId).run();
    throw squadError("ALREADY_IN_SQUAD", "You are already in another squad.", 409);
  }
  return { created: true, squadId };
}

export async function inviteSquadFriend(env, userId, username) {
  if (typeof username !== "string" || !/^[A-Za-z0-9_]{2,20}$/.test(username.trim())) {
    throw squadError("INVALID_USERNAME", "Enter a valid player username.");
  }
  const squad = await currentSquad(env, userId);
  if (!squad) throw squadError("SQUAD_REQUIRED", "Create or join a squad first.", 409);
  if (squad.leaderUserId !== userId) throw squadError("LEADER_ONLY", "Only the squad leader can invite players.", 403);
  const target = await env.DB.prepare(
    "SELECT user_id AS userId, username FROM player_usernames WHERE normalized_username = ? LIMIT 1"
  ).bind(username.trim().toLowerCase()).first();
  if (!target) throw squadError("PLAYER_NOT_FOUND", "No player has that username.", 404);
  if (target.userId === userId) throw squadError("SELF_INVITE", "You are already in this squad.");
  const friendship = await env.DB.prepare(
    "SELECT 1 AS found FROM player_friends WHERE user_id = ? AND friend_user_id = ? LIMIT 1"
  ).bind(userId, target.userId).first();
  if (!friendship) throw squadError("FRIEND_REQUIRED", "You can invite accepted friends only.", 403);
  const targetSquad = await currentSquad(env, target.userId);
  if (targetSquad) throw squadError("PLAYER_IN_SQUAD", "That player is already in a squad.", 409);
  const count = await env.DB.prepare("SELECT COUNT(*) AS total FROM player_squad_members WHERE squad_id = ?").bind(squad.squadId).first();
  if (Number(count?.total || 0) >= SQUAD_LIMIT) throw squadError("SQUAD_FULL", "Your squad already has four players.", 409);
  const pendingInvite = await env.DB.prepare(
    "SELECT invite_id AS inviteId FROM player_squad_invites WHERE squad_id = ? AND to_user_id = ? AND status = 'pending' LIMIT 1"
  ).bind(squad.squadId, target.userId).first();
  if (pendingInvite) return { sent: true, alreadyPending: true, username: target.username, targetUserId: target.userId };
  const now = Date.now();
  const inviteId = crypto.randomUUID();
  await env.DB.prepare(
    "INSERT INTO player_squad_invites (invite_id, squad_id, from_user_id, to_user_id, status, created_at, updated_at) VALUES (?, ?, ?, ?, 'pending', ?, ?)"
  ).bind(inviteId, squad.squadId, userId, target.userId, now, now).run();
  return { sent: true, username: target.username, targetUserId: target.userId };
}

export async function respondSquadInvite(env, userId, inviteId, accept) {
  if (typeof inviteId !== "string" || !/^[0-9a-f-]{36}$/i.test(inviteId) || typeof accept !== "boolean") {
    throw squadError("INVALID_INVITE", "That squad invitation is invalid.");
  }
  const invite = await env.DB.prepare(
    "SELECT squad_id AS squadId, status FROM player_squad_invites WHERE invite_id = ? AND to_user_id = ? LIMIT 1"
  ).bind(inviteId, userId).first();
  if (!invite) throw squadError("INVITE_NOT_FOUND", "Squad invitation not found.", 404);
  if (invite.status !== "pending") throw squadError("INVITE_HANDLED", "This invitation has already been handled.", 409);
  if (!accept) {
    await env.DB.prepare("UPDATE player_squad_invites SET status = 'declined', updated_at = ? WHERE invite_id = ? AND to_user_id = ? AND status = 'pending'").bind(Date.now(), inviteId, userId).run();
    return { accepted: false };
  }
  if (await currentSquad(env, userId)) throw squadError("ALREADY_IN_SQUAD", "Leave your current squad before joining another.", 409);
  const now = Date.now();
  await env.DB.batch([
    env.DB.prepare(
      "INSERT OR IGNORE INTO player_squad_members (squad_id, user_id, ready, joined_at) SELECT ?, ?, 0, ? WHERE (SELECT COUNT(*) FROM player_squad_members WHERE squad_id = ?) < 4 AND NOT EXISTS (SELECT 1 FROM player_squad_members WHERE user_id = ?) AND EXISTS (SELECT 1 FROM player_squad_invites WHERE invite_id = ? AND to_user_id = ? AND status = 'pending')"
    ).bind(invite.squadId, userId, now, invite.squadId, userId, inviteId, userId),
    env.DB.prepare(
      "UPDATE player_squad_invites SET status = 'accepted', updated_at = ? WHERE invite_id = ? AND to_user_id = ? AND status = 'pending' AND EXISTS (SELECT 1 FROM player_squad_members WHERE squad_id = ? AND user_id = ?)"
    ).bind(now, inviteId, userId, invite.squadId, userId)
  ]);
  const membership = await currentSquad(env, userId);
  if (membership?.squadId !== invite.squadId) throw squadError("SQUAD_UNAVAILABLE", "The squad is full or you joined another squad.", 409);
  return { accepted: true };
}

export async function setSquadReady(env, userId, ready) {
  if (typeof ready !== "boolean") throw squadError("INVALID_READY_STATE", "Ready state must be true or false.");
  const squad = await currentSquad(env, userId);
  if (!squad) throw squadError("SQUAD_REQUIRED", "You are not in a squad.", 409);
  await env.DB.prepare("UPDATE player_squad_members SET ready = ? WHERE squad_id = ? AND user_id = ?").bind(ready ? 1 : 0, squad.squadId, userId).run();
  return { ready };
}

export async function leaveSquad(env, userId, targetUserId = null) {
  const squad = await currentSquad(env, userId);
  if (!squad) return { left: false };
  if (targetUserId !== null && targetUserId !== userId) {
    if (squad.leaderUserId !== userId) throw squadError("LEADER_ONLY", "Only the leader can remove a member.", 403);
    const target = await env.DB.prepare("SELECT user_id FROM player_squad_members WHERE squad_id = ? AND user_id = ?").bind(squad.squadId, targetUserId).first();
    if (!target) throw squadError("MEMBER_NOT_FOUND", "That player is not in your squad.", 404);
    await env.DB.batch([
      env.DB.prepare("DELETE FROM player_squad_members WHERE squad_id = ? AND user_id = ?").bind(squad.squadId, targetUserId),
      env.DB.prepare("UPDATE player_squads SET updated_at = ? WHERE squad_id = ?").bind(Date.now(), squad.squadId)
    ]);
    return { removed: true };
  }
  const remaining = await env.DB.prepare("SELECT user_id AS userId FROM player_squad_members WHERE squad_id = ? AND user_id <> ? ORDER BY joined_at LIMIT 1").bind(squad.squadId, userId).first();
  await env.DB.batch([
    env.DB.prepare("DELETE FROM player_squad_members WHERE squad_id = ? AND user_id = ?").bind(squad.squadId, userId),
    remaining
      ? env.DB.prepare("UPDATE player_squads SET leader_user_id = ?, updated_at = ? WHERE squad_id = ? AND leader_user_id = ?").bind(remaining.userId, Date.now(), squad.squadId, userId)
      : env.DB.prepare("DELETE FROM player_squads WHERE squad_id = ? AND leader_user_id = ?").bind(squad.squadId, userId)
  ]);
  return { left: true, newLeader: remaining ? true : false };
}

export async function removeSquadMember(env, userId, username) {
  if (typeof username !== "string" || !/^[A-Za-z0-9_]{2,20}$/.test(username.trim())) {
    throw squadError("INVALID_USERNAME", "Enter a valid squad member username.");
  }
  const squad = await currentSquad(env, userId);
  if (!squad || squad.leaderUserId !== userId) throw squadError("LEADER_ONLY", "Only the squad leader can remove members.", 403);
  const target = await env.DB.prepare(
    "SELECT user_id AS userId FROM player_usernames WHERE normalized_username = ? LIMIT 1"
  ).bind(username.trim().toLowerCase()).first();
  if (!target || target.userId === userId) throw squadError("MEMBER_NOT_FOUND", "That squad member was not found.", 404);
  const result = await env.DB.prepare(
    "DELETE FROM player_squad_members WHERE squad_id = ? AND user_id = ?"
  ).bind(squad.squadId, target.userId).run();
  if (!result.meta?.changes) throw squadError("MEMBER_NOT_FOUND", "That player is not in your squad.", 404);
  return { removed: true };
}
