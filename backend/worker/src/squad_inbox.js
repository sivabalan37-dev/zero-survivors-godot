function decodeBase64Url(value) {
  if (typeof value !== "string" || !/^[A-Za-z0-9_-]+$/.test(value)) return null;
  try {
    const padded = value.replace(/-/g, "+").replace(/_/g, "/") + "=".repeat((4 - value.length % 4) % 4);
    const binary = atob(padded);
    return Uint8Array.from(binary, (char) => char.charCodeAt(0));
  } catch { return null; }
}

export async function verifyInboxSession(request, secret) {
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

export class SquadInbox {
  constructor(ctx, env) {
    this.ctx = ctx;
    this.env = env;
  }

  async fetch(request) {
    if (request.method === "POST" && new URL(request.url).pathname === "/invite") {
      const secret = request.headers.get("x-squad-internal-secret") || "";
      if (!secret || secret !== this.env.SESSION_SIGNING_SECRET) return new Response("Forbidden", { status: 403 });
      let body;
      try { body = await request.json(); } catch { return new Response("Invalid event", { status: 400 }); }
      if (!body || body.type !== "squad.invite" || typeof body.fromUsername !== "string") {
        return new Response("Invalid event", { status: 400 });
      }
      let delivered = 0;
      for (const socket of this.ctx.getWebSockets()) {
        try {
          socket.send(JSON.stringify({
            type: "squad.invite",
            fromUsername: body.fromUsername,
            serverTime: Date.now()
          }));
          delivered += 1;
        } catch {}
      }
      return Response.json({ ok: true, delivered });
    }
    if (request.method !== "GET" || (request.headers.get("upgrade") || "").toLowerCase() !== "websocket") {
      return new Response("WebSocket upgrade required", { status: 426 });
    }
    const userId = await verifyInboxSession(request, this.env.SESSION_SIGNING_SECRET);
    if (!userId) return new Response("Unauthorized", { status: 401 });
    const pair = new WebSocketPair();
    const client = pair[0];
    const server = pair[1];
    this.ctx.acceptWebSocket(server, [userId]);
    server.serializeAttachment({ userId });
    server.send(JSON.stringify({ type: "squad.inbox.connected", serverTime: Date.now() }));
    return new Response(null, { status: 101, webSocket: client });
  }

  async webSocketMessage(socket, message) {
    if (typeof message === "string" && message === "ping") {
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
