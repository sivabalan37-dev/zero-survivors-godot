import test from "node:test";
import assert from "node:assert/strict";
import { normalizeUsername, signSessionToken, verifySessionToken, verifyFirebaseIdToken, SESSION_TTL_SECONDS } from "../src/index.js";

const secret = "test-only-secret-that-is-at-least-32-bytes-long";
const now = 1_800_000_000;

test("normalizes username case but preserves display spelling", () => {
  assert.deepEqual(normalizeUsername("SkyRunner_7"), {
    username: "SkyRunner_7",
    normalized: "skyrunner_7"
  });
});

test("rejects invalid and reserved usernames", () => {
  assert.throws(() => normalizeUsername("ab"));
  assert.throws(() => normalizeUsername("bad name"));
  assert.throws(() => normalizeUsername("admin"));
  assert.throws(() => normalizeUsername("name-with-dash"));
});

test("signs and verifies a short-lived session for a Firebase UID", async () => {
  const token = await signSessionToken("firebase-user-123", secret, now);
  const claims = await verifySessionToken(token, secret, now + 1);
  assert.equal(claims.sub, "firebase-user-123");
  assert.equal(claims.exp - claims.iat, SESSION_TTL_SECONDS);
});

test("rejects a modified session token", async () => {
  const token = await signSessionToken("firebase-user-123", secret, now);
  const parts = token.split(".");
  const signature = parts[2];
  parts[2] = (signature[0] === "A" ? "B" : "A") + signature.slice(1);
  const altered = parts.join(".");
  assert.equal(await verifySessionToken(altered, secret, now + 1), null);
});

test("rejects expired sessions", async () => {
  const token = await signSessionToken("firebase-user-123", secret, now);
  assert.equal(await verifySessionToken(token, secret, now + SESSION_TTL_SECONDS + 1), null);
});

test("asks Firebase to validate the ID token and uses the returned localId", async () => {
  let called = false;
  const user = await verifyFirebaseIdToken(
    "sample.firebase.id.token",
    "public-test-api-key",
    async (url, options) => {
      called = true;
      assert.match(url, /accounts:lookup/);
      assert.equal(options.method, "POST");
      assert.deepEqual(JSON.parse(options.body), { idToken: "sample.firebase.id.token" });
      return new Response(JSON.stringify({ users: [{ localId: "firebase-uid-987", email: "player@example.test" }] }), { status: 200 });
    }
  );
  assert.equal(called, true);
  assert.equal(user.uid, "firebase-uid-987");
  assert.equal(user.email, "player@example.test");
});

test("rejects an invalid Firebase token", async () => {
  await assert.rejects(
    verifyFirebaseIdToken("sample.firebase.id.token", "public-test-api-key", async () =>
      new Response(JSON.stringify({ error: { message: "INVALID_ID_TOKEN" } }), { status: 400 })
    ),
    /invalid or expired/i
  );
});
