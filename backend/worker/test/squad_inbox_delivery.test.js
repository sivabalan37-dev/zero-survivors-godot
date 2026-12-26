import test from "node:test";
import assert from "node:assert/strict";
import { publishSquadInvite } from "../src/squad_inbox_delivery.js";

const SECRET = "test-session-signing-secret-with-at-least-32-bytes";

test("squad invitation delivery targets only the recipient inbox", async () => {
  const calls = [];
  const env = {
    SESSION_SIGNING_SECRET: SECRET,
    SQUAD_INBOXES: {
      idFromName(userId) {
        calls.push({ kind: "idFromName", userId });
        return { name: userId };
      },
      get(id) {
        calls.push({ kind: "get", id });
        return {
          async fetch(url, init) {
            calls.push({ kind: "fetch", url, init });
            return new Response(JSON.stringify({ ok: true, delivered: 1 }), { status: 200 });
          }
        };
      }
    }
  };

  await publishSquadInvite(env, "recipient-uid", "ALPHA");

  assert.deepEqual(calls[0], { kind: "idFromName", userId: "recipient-uid" });
  assert.deepEqual(calls[1], { kind: "get", id: { name: "recipient-uid" } });
  assert.equal(calls[2].url, "https://squad-inbox/invite");
  assert.equal(calls[2].init.method, "POST");
  assert.equal(calls[2].init.headers["x-squad-internal-secret"], SECRET);
  assert.deepEqual(JSON.parse(calls[2].init.body), {
    type: "squad.invite",
    fromUsername: "ALPHA"
  });
});

test("squad invitation delivery is skipped when inbox configuration is absent", async () => {
  let called = false;
  await publishSquadInvite({ SESSION_SIGNING_SECRET: SECRET }, "recipient-uid", "ALPHA");
  await publishSquadInvite({
    SESSION_SIGNING_SECRET: SECRET,
    SQUAD_INBOXES: { get() { called = true; } }
  }, "", "ALPHA");
  assert.equal(called, false);
});

test("a transient inbox delivery failure does not undo the durable invitation", async () => {
  const env = {
    SESSION_SIGNING_SECRET: SECRET,
    SQUAD_INBOXES: {
      idFromName: (userId) => userId,
      get: () => ({ fetch: async () => { throw new Error("inbox temporarily unavailable"); } })
    }
  };

  await assert.doesNotReject(() => publishSquadInvite(env, "recipient-uid", "ALPHA"));
});
