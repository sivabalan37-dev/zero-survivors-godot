import test from "node:test";
import assert from "node:assert/strict";
import { SquadInbox } from "../src/squad_inbox.js";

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
