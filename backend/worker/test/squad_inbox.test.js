import test from "node:test";
import assert from "node:assert/strict";
import { SquadInbox, verifyInboxSession } from "../src/squad_inbox.js";
import { webcrypto } from "node:crypto";

const SECRET = "test-session-signing-secret-with-at-least-32-bytes";

test("SquadInbox rejects unauthenticated WebSocket upgrades", async () => {
  const inbox = new SquadInbox({ getWebSockets: () => [] }, { SESSION_SIGNING_SECRET: SECRET });
  const response = await inbox.fetch(new Request("https://squad-inbox/live", {
    headers: { upgrade: "websocket" }
  }));
  assert.equal(response.status, 401);
});

test("SquadInbox only accepts internal invitation notifications with the server secret", async () => {
  const sent = [];
  const socket = { send: (value) => sent.push(JSON.parse(value)) };
  const inbox = new SquadInbox({ getWebSockets: () => [socket] }, { SESSION_SIGNING_SECRET: SECRET });
  const denied = await inbox.fetch(new Request("https://squad-inbox/invite", {
    method: "POST",
    headers: { "content-type": "application/json", "x-squad-internal-secret": "wrong-secret" },
    body: JSON.stringify({ type: "squad.invite", fromUsername: "Leader" })
  }));
  assert.equal(denied.status, 403);
  assert.equal(sent.length, 0);

  const accepted = await inbox.fetch(new Request("https://squad-inbox/invite", {
    method: "POST",
    headers: { "content-type": "application/json", "x-squad-internal-secret": SECRET },
    body: JSON.stringify({ type: "squad.invite", fromUsername: "Leader" })
  }));
  assert.equal(accepted.status, 200);
  assert.equal((await accepted.json()).delivered, 1);
  assert.equal(sent[0].type, "squad.invite");
  assert.equal(sent[0].fromUsername, "Leader");
  assert.equal(typeof sent[0].serverTime, "number");
});

test("SquadInbox rejects malformed or unsupported notification events", async () => {
  const inbox = new SquadInbox({ getWebSockets: () => [] }, { SESSION_SIGNING_SECRET: SECRET });
  const response = await inbox.fetch(new Request("https://squad-inbox/invite", {
    method: "POST",
    headers: { "content-type": "application/json", "x-squad-internal-secret": SECRET },
    body: JSON.stringify({ type: "arbitrary.broadcast", fromUsername: "Leader" })
  }));
  assert.equal(response.status, 400);
});


function base64url(value) {
  return Buffer.from(value).toString("base64url");
}

async function signedSessionToken(overrides = {}, signingSecret = SECRET) {
  const now = Math.floor(Date.now() / 1000);
  const header = base64url(JSON.stringify({ alg: "HS256", typ: "JWT" }));
  const payload = base64url(JSON.stringify({
    iss: "https://zero-survivors-api",
    aud: "zero-survivors-client",
    sub: "recipient-user-123",
    exp: now + 600,
    iat: now,
    jti: "session-id-123456789",
    ...overrides
  }));
  const signingInput = header + "." + payload;
  const key = await webcrypto.subtle.importKey(
    "raw",
    new TextEncoder().encode(signingSecret),
    { name: "HMAC", hash: "SHA-256" },
    false,
    ["sign"]
  );
  const signature = await webcrypto.subtle.sign(
    "HMAC",
    key,
    new TextEncoder().encode(signingInput)
  );
  return signingInput + "." + Buffer.from(signature).toString("base64url");
}

function bearerRequest(token) {
  return new Request("https://squad-inbox/live", {
    headers: { authorization: "Bearer " + token, upgrade: "websocket" }
  });
}

test("SquadInbox accepts a valid signed session and returns its subject", async () => {
  const token = await signedSessionToken();
  assert.equal(await verifyInboxSession(bearerRequest(token), SECRET), "recipient-user-123");
});

test("SquadInbox rejects a forged token even when the claims look valid", async () => {
  const token = await signedSessionToken();
  const parts = token.split(".");
  const claims = JSON.parse(Buffer.from(parts[1], "base64url").toString("utf8"));
  claims.sub = "another-player";
  parts[1] = base64url(JSON.stringify(claims));
  assert.equal(await verifyInboxSession(bearerRequest(parts.join(".")), SECRET), null);
});

test("SquadInbox rejects a signed token with the wrong audience", async () => {
  const token = await signedSessionToken({ aud: "another-service" });
  assert.equal(await verifyInboxSession(bearerRequest(token), SECRET), null);
});

test("SquadInbox rejects expired and overlong sessions", async () => {
  const now = Math.floor(Date.now() / 1000);
  const expired = await signedSessionToken({ exp: now - 1, iat: now - 600 });
  const overlong = await signedSessionToken({ exp: now + 1800, iat: now });
  assert.equal(await verifyInboxSession(bearerRequest(expired), SECRET), null);
  assert.equal(await verifyInboxSession(bearerRequest(overlong), SECRET), null);
});

test("SquadInbox rejects a missing or undersized signing secret", async () => {
  const token = await signedSessionToken();
  assert.equal(await verifyInboxSession(bearerRequest(token), ""), null);
  assert.equal(await verifyInboxSession(bearerRequest(token), "too-short"), null);
});
