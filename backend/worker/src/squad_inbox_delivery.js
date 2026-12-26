export async function publishSquadInvite(env, targetUserId, fromUsername) {
  if (!targetUserId || !env.SQUAD_INBOXES || !env.SESSION_SIGNING_SECRET) return;
  try {
    const inbox = env.SQUAD_INBOXES.get(env.SQUAD_INBOXES.idFromName(targetUserId));
    await inbox.fetch("https://squad-inbox/invite", {
      method: "POST",
      headers: {
        "content-type": "application/json",
        "x-squad-internal-secret": env.SESSION_SIGNING_SECRET
      },
      body: JSON.stringify({ type: "squad.invite", fromUsername })
    });
  } catch {
    // The invitation is durable in D1; clients recover it through GET /v1/squad.
  }
}
