function decodeBase64Url(value) {
  if (typeof value !== "string" || !/^[A-Za-z0-9_-]+$/.test(value)) return null;
  try {
    const padded = value.replace(/-/g, "+").replace(/_/g, "/") + "=".repeat((4 - value.length % 4) % 4);
    const binary = atob(padded);
    return Uint8Array.from(binary, (char) => char.charCodeAt(0));
  } catch { return null; }
}

async function verifySquadSession(request, secret) {
  const match = /^Bearer\s+([^\s]+)$/i.exec(request.headers.get("authorization") || "");
  if (!match || typeof secret !== "string" || new TextEncoder().encode(secret).length < 32) return null;
  const parts = match[1].split(".");
  if (parts.length !== 3) return null;
  const headerBytes = decodeBase64Url(parts[0]);
  const payloadBytes = decodeBase64Url(parts[1]);
  const signature = decodeBase64Url(parts[2]);
  if (!headerBytes || !payloadBytes || !signature) return null;
  try {
    const header = JSON.parse(new TextDecoder().decode(headerBytes));
    const payload = JSON.parse(new TextDecoder().decode(payloadBytes));
    const now = Math.floor(Date.now() / 1000);
    if (header.alg !== "HS256" || header.typ !== "JWT"
      || payload.iss !== "https://zero-survivors-api"
      || payload.aud !== "zero-survivors-client"
      || typeof payload.sub !== "string" || !payload.sub
      || !Number.isInteger(payload.exp) || payload.exp <= now
      || !Number.isInteger(payload.iat) || payload.iat > now + 30
      || payload.exp <= payload.iat || payload.exp - payload.iat > 15 * 60
      || typeof payload.jti !== "string" || payload.jti.length < 16) return null;
    const key = await crypto.subtle.importKey(
      "raw", new TextEncoder().encode(secret), { name: "HMAC", hash: "SHA-256" }, false, ["verify"]
    );
    const valid = await crypto.subtle.verify(
      "HMAC", key, signature, new TextEncoder().encode(parts[0] + "." + parts[1])
    );
    return valid ? payload.sub : null;
  } catch { return null; }
}

export class SquadRoom {
  constructor(ctx, env) {
    this.ctx = ctx;
    this.env = env;
  }

  async fetch(request) {
    if (request.method === "POST" && new URL(request.url).pathname === "/broadcast") {
      const internalSecret = request.headers.get("x-squad-internal-secret") || "";
      if (!internalSecret || internalSecret !== this.env.SESSION_SIGNING_SECRET) {
        return new Response("Forbidden", { status: 403 });
      }
      let event;
      try { event = await request.json(); } catch { return new Response("Invalid event", { status: 400 }); }
      if (!event || event.type !== "squad.refresh" || !["created", "invite", "joined", "ready", "removed", "left", "loadout"].includes(event.reason)) {
        return new Response("Invalid event", { status: 400 });
      }
      const sockets = this.ctx.getWebSockets();
      let delivered = 0;
      for (const socket of sockets) {
        const attachment = socket.deserializeAttachment() || {};
        const membership = await this.env.DB.prepare(
          "SELECT squad_id AS squadId FROM player_squad_members WHERE user_id = ? LIMIT 1"
        ).bind(attachment.userId || "").first();
        if (!membership?.squadId || membership.squadId !== attachment.squadId) {
          try { socket.close(4001, "Squad membership changed"); } catch {}
          continue;
        }
        try { socket.send(JSON.stringify({ ...event, serverTime: Date.now() })); delivered += 1; } catch {}
      }
      return Response.json({ ok: true, delivered });
    }
    if (request.method !== "GET" || (request.headers.get("upgrade") || "").toLowerCase() !== "websocket") {
      return new Response("WebSocket upgrade required", { status: 426 });
    }
    const userId = await verifySquadSession(request, this.env.SESSION_SIGNING_SECRET);
    if (!userId) return new Response("Unauthorized", { status: 401 });
    const membership = await this.env.DB.prepare(
      "SELECT squad_id AS squadId FROM player_squad_members WHERE user_id = ? LIMIT 1"
    ).bind(userId).first();
    if (!membership?.squadId) return new Response("Squad membership required", { status: 403 });
    const pair = new WebSocketPair();
    const client = pair[0];
    const server = pair[1];
    this.ctx.acceptWebSocket(server, [userId]);
    server.serializeAttachment({ userId, squadId: membership.squadId });
    server.send(JSON.stringify({ type: "squad.connected", squadId: membership.squadId, serverTime: Date.now() }));
    return new Response(null, { status: 101, webSocket: client });
  }
  async webSocketMessage(socket, message) {
    // Lobby sockets are receive-only for clients. State changes must use
    // authenticated HTTP endpoints so clients cannot forge squad events.
    if (typeof message === "string" && message.length <= 32 && message === "ping") {
      try { socket.send(JSON.stringify({ type: "pong", serverTime: Date.now() })); } catch {}
    } else {
      try { socket.close(1008, "Client messages are not supported"); } catch {}
    }
  }

  async webSocketClose(socket) {
    try { socket.close(1000, "Connection closed"); } catch {}
  }

  async webSocketError(socket) {
    try { socket.close(1011, "Connection error"); } catch {}
  }
}
