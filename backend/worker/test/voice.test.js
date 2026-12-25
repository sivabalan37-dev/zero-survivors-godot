import test from "node:test";
import assert from "node:assert/strict";
import { webcrypto } from "node:crypto";
import { createLiveKitJoinGrant, removeLiveKitParticipant, deleteLiveKitTeamRoom } from "../src/voice.js";

if (!globalThis.crypto) globalThis.crypto = webcrypto;

const secret = "voice-test-secret-with-at-least-thirty-two-bytes";
const matchId = "zs_AbCdEf0123456789";
const teamId = matchId + "_team_02";

function decodePart(part) {
  return JSON.parse(Buffer.from(part.replace(/-/g, "+").replace(/_/g, "/"), "base64").toString("utf8"));
}

test("creates a short-lived LiveKit grant scoped to one opaque team room", async () => {
  const grant = await createLiveKitJoinGrant({
    apiKey: "LK_test_key",
    apiSecret: secret,
    serverUrl: "wss://zero-survivors-test.livekit.cloud",
    userId: "firebase-user-private-id",
    matchId,
    teamId,
    playerRef: "P-ABC12345",
    now: 1_800_000_000
  });
  const [headerPart, payloadPart, signaturePart] = grant.token.split(".");
  const header = decodePart(headerPart);
  const payload = decodePart(payloadPart);
  assert.deepEqual(header, { alg: "HS256", typ: "JWT" });
  assert.equal(payload.iss, "LK_test_key");
  assert.match(payload.sub, /^p_[a-f0-9]{24}$/);
  assert.equal(payload.name, "P-ABC12345");
  assert.equal(payload.exp - payload.nbf, 65);
  assert.equal(payload.video.roomJoin, true);
  assert.equal(payload.video.canPublish, true);
  assert.deepEqual(payload.video.canPublishSources, ["microphone"]);
  assert.equal(payload.video.canSubscribe, true);
  assert.equal(payload.video.canPublishData, false);
  assert.match(payload.video.room, /^zs_[a-f0-9]{32}$/);
  const signingInput = headerPart + "." + payloadPart;
  const signingKey = await webcrypto.subtle.importKey(
    "raw", new TextEncoder().encode(secret), { name: "HMAC", hash: "SHA-256" }, false, ["verify"]
  );
  const signatureBytes = Buffer.from(signaturePart.replace(/-/g, "+").replace(/_/g, "/"), "base64");
  assert.equal(await webcrypto.subtle.verify(
    "HMAC", signingKey, signatureBytes, new TextEncoder().encode(signingInput)
  ), true);
  assert.equal(grant.expiresAt, 1_800_000_060_000);
  assert.equal(grant.expiresIn, 60);
  assert.equal(grant.serverUrl, "wss://zero-survivors-test.livekit.cloud");
  assert.equal(grant.room.includes(matchId), false);
  assert.equal(grant.token.includes("firebase-user-private-id"), false);
});

test("rejects malformed team assignments and non-secure provider URLs", async () => {
  const base = {
    apiKey: "LK_test_key",
    apiSecret: secret,
    serverUrl: "wss://zero-survivors-test.livekit.cloud",
    userId: "firebase-user-private-id",
    matchId,
    teamId,
    playerRef: "P-ABC12345"
  };
  await assert.rejects(createLiveKitJoinGrant({ ...base, teamId: matchId + "_team_99X" }), /invalid/i);
  await assert.rejects(createLiveKitJoinGrant({ ...base, serverUrl: "ws://insecure.example.test" }), /invalid/i);
  await assert.rejects(createLiveKitJoinGrant({ ...base, playerRef: "real-player-name" }), /invalid/i);
  await assert.rejects(createLiveKitJoinGrant({ ...base, apiSecret: "short" }), /invalid/i);
});

test("removes a participant from only the matching hashed team room", async () => {
  let captured;
  const result = await removeLiveKitParticipant({
    apiKey: "LK_test_key", apiSecret: secret,
    serverUrl: "wss://zero-survivors-test.livekit.cloud",
    userId: "firebase-user-private-id", matchId, teamId, now: 1_800_000_000,
    fetchImpl: async (url, init) => { captured = { url, init }; return new Response("{}", { status: 200 }); }
  });
  assert.equal(result.ok, true);
  assert.equal(captured.url, "https://zero-survivors-test.livekit.cloud/twirp/livekit.RoomService/RemoveParticipant");
  assert.equal(captured.init.method, "POST");
  const body = JSON.parse(captured.init.body);
  assert.equal(body.room, result.room);
  assert.equal(body.identity, result.identity);
  assert.match(body.room, /^zs_[a-f0-9]{32}$/);
  assert.match(body.identity, /^p_[a-f0-9]{24}$/);
  const token = captured.init.headers.authorization.slice("Bearer ".length);
  const payload = decodePart(token.split(".")[1]);
  assert.equal(payload.video.room, body.room);
  assert.equal(payload.video.roomAdmin, true);
});

test("rejects cross-match removal and reports LiveKit provider errors", async () => {
  const base = { apiKey: "LK_test_key", apiSecret: secret, serverUrl: "wss://zero-survivors-test.livekit.cloud", userId: "firebase-user-private-id", matchId, teamId };
  await assert.rejects(removeLiveKitParticipant({ ...base, teamId: "zs_ZyXwVu9876543210_team_02" }), /invalid/i);
  await assert.rejects(removeLiveKitParticipant({ ...base, fetchImpl: async () => new Response("{}", { status: 503 }) }), /status 503/i);
});

test("deletes only the hashed room for the specified match team", async () => {
  let captured;
  const result = await deleteLiveKitTeamRoom({
    apiKey: "LK_test_key", apiSecret: secret,
    serverUrl: "wss://zero-survivors-test.livekit.cloud",
    matchId, teamId, now: 1_800_000_000,
    fetchImpl: async (url, init) => { captured = { url, init }; return new Response("{}", { status: 200 }); }
  });
  assert.equal(result.ok, true);
  assert.equal(captured.url, "https://zero-survivors-test.livekit.cloud/twirp/livekit.RoomService/DeleteRoom");
  assert.equal(captured.init.method, "POST");
  const body = JSON.parse(captured.init.body);
  assert.equal(body.room, result.room);
  assert.match(body.room, /^zs_[a-f0-9]{32}$/);
  const token = captured.init.headers.authorization.slice("Bearer ".length);
  const payload = decodePart(token.split(".")[1]);
  assert.equal(payload.video.room, body.room);
  assert.equal(payload.video.roomAdmin, true);
});

test("rejects cross-match room deletion and provider failures", async () => {
  const base = { apiKey: "LK_test_key", apiSecret: secret, serverUrl: "wss://zero-survivors-test.livekit.cloud", matchId, teamId };
  await assert.rejects(deleteLiveKitTeamRoom({ ...base, teamId: "zs_ZyXwVu9876543210_team_02" }), /invalid/i);
  await assert.rejects(deleteLiveKitTeamRoom({ ...base, fetchImpl: async () => new Response("{}", { status: 503 }) }), /status 503/i);
});
