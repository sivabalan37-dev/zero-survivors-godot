const TOKEN_TTL_SECONDS = 60;

function encodeBase64Url(value) {
  const bytes = typeof value === "string" ? new TextEncoder().encode(value) : new Uint8Array(value);
  let binary = "";
  for (let i = 0; i < bytes.length; i += 0x8000) binary += String.fromCharCode(...bytes.subarray(i, i + 0x8000));
  return btoa(binary).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/g, "");
}

async function sha256Hex(value) {
  const digest = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(value));
  return [...new Uint8Array(digest)].map((byte) => byte.toString(16).padStart(2, "0")).join("");
}

function validateLiveKitUrl(value) {
  if (typeof value !== "string" || value.length > 512) return false;
  try {
    const url = new URL(value);
    return url.protocol === "wss:" && !!url.hostname && !url.username && !url.password
      && !url.search && !url.hash && (url.pathname === "/" || url.pathname === "");
  } catch {
    return false;
  }
}

export async function createLiveKitJoinGrant({ apiKey, apiSecret, serverUrl, userId, matchId, teamId, playerRef, now = Math.floor(Date.now() / 1000) }) {
  if (typeof apiKey !== "string" || apiKey.length < 4 || apiKey.length > 128
    || typeof apiSecret !== "string" || new TextEncoder().encode(apiSecret).length < 32
    || !validateLiveKitUrl(serverUrl)
    || typeof userId !== "string" || userId.length < 1 || userId.length > 128
    || typeof matchId !== "string" || !/^zs_[A-Za-z0-9]{10,30}$/.test(matchId)
    || typeof teamId !== "string" || teamId !== matchId + "_team_" + teamId.slice(-2)
    || !/^zs_[A-Za-z0-9]{10,30}_team_\d{2}$/.test(teamId)
    || typeof playerRef !== "string" || !/^P-[A-F0-9]{1,8}$/.test(playerRef)) {
    throw new TypeError("LiveKit voice grant inputs are invalid.");
  }

  // Hash server identifiers so provider logs contain no Firebase UID or match/team IDs.
  const roomDigest = await sha256Hex(matchId + ":" + teamId);
  const identityDigest = await sha256Hex(userId);
  const room = "zs_" + roomDigest.slice(0, 32);
  const identity = "p_" + identityDigest.slice(0, 24);
  const header = { alg: "HS256", typ: "JWT" };
  const payload = {
    iss: apiKey,
    sub: identity,
    name: playerRef,
    nbf: now - 5,
    exp: now + TOKEN_TTL_SECONDS,
    jti: crypto.randomUUID(),
    video: {
      room,
      roomJoin: true,
      canPublish: true,
      canPublishSources: ["microphone"],
      canSubscribe: true,
      canPublishData: false
    }
  };
  const signingInput = encodeBase64Url(JSON.stringify(header)) + "." + encodeBase64Url(JSON.stringify(payload));
  const key = await crypto.subtle.importKey(
    "raw",
    new TextEncoder().encode(apiSecret),
    { name: "HMAC", hash: "SHA-256" },
    false,
    ["sign"]
  );
  const signature = await crypto.subtle.sign("HMAC", key, new TextEncoder().encode(signingInput));
  return {
    token: signingInput + "." + encodeBase64Url(signature),
    room,
    identity,
    serverUrl: serverUrl.replace(/\/$/, ""),
    expiresAt: (now + TOKEN_TTL_SECONDS) * 1000,
    expiresIn: TOKEN_TTL_SECONDS
  };
}

export async function removeLiveKitParticipant({ apiKey, apiSecret, serverUrl, userId, matchId, teamId, fetchImpl = fetch, now = Math.floor(Date.now() / 1000) }) {
  if (typeof apiKey !== "string" || apiKey.length < 4 || apiKey.length > 128
    || typeof apiSecret !== "string" || new TextEncoder().encode(apiSecret).length < 32
    || !validateLiveKitUrl(serverUrl)
    || typeof userId !== "string" || userId.length < 1 || userId.length > 128
    || typeof matchId !== "string" || !/^zs_[A-Za-z0-9]{10,30}$/.test(matchId)
    || typeof teamId !== "string" || !teamId.startsWith(matchId + "_team_")
    || !/^zs_[A-Za-z0-9]{10,30}_team_\d{2}$/.test(teamId)) {
    throw new TypeError("LiveKit participant removal inputs are invalid.");
  }
  const roomDigest = await sha256Hex(matchId + ":" + teamId);
  const identityDigest = await sha256Hex(userId);
  const room = "zs_" + roomDigest.slice(0, 32);
  const identity = "p_" + identityDigest.slice(0, 24);
  const header = { alg: "HS256", typ: "JWT" };
  const payload = { iss: apiKey, sub: "zero-survivors-worker", nbf: now - 5, exp: now + 60, jti: crypto.randomUUID(), video: { room, roomAdmin: true } };
  const signingInput = encodeBase64Url(JSON.stringify(header)) + "." + encodeBase64Url(JSON.stringify(payload));
  const key = await crypto.subtle.importKey("raw", new TextEncoder().encode(apiSecret), { name: "HMAC", hash: "SHA-256" }, false, ["sign"]);
  const signature = await crypto.subtle.sign("HMAC", key, new TextEncoder().encode(signingInput));
  const token = signingInput + "." + encodeBase64Url(signature);
  const response = await fetchImpl(serverUrl.replace(/^wss:/, "https:") + "/twirp/livekit.RoomService/RemoveParticipant", {
    method: "POST",
    headers: { authorization: "Bearer " + token, "content-type": "application/json" },
    body: JSON.stringify({ room, identity })
  });
  if (!response.ok) throw new Error("LiveKit participant removal failed with status " + response.status + ".");
  return { ok: true, room, identity };
}


export async function deleteLiveKitTeamRoom({ apiKey, apiSecret, serverUrl, matchId, teamId, fetchImpl = fetch, now = Math.floor(Date.now() / 1000) }) {
  if (typeof apiKey !== "string" || apiKey.length < 4 || apiKey.length > 128
    || typeof apiSecret !== "string" || new TextEncoder().encode(apiSecret).length < 32
    || !validateLiveKitUrl(serverUrl)
    || typeof matchId !== "string" || !/^zs_[A-Za-z0-9]{10,30}$/.test(matchId)
    || typeof teamId !== "string" || !/^zs_[A-Za-z0-9]{10,30}_team_\d{2}$/.test(teamId)
    || !teamId.startsWith(matchId + "_team_")) {
    throw new TypeError("LiveKit room deletion inputs are invalid.");
  }
  const roomDigest = await sha256Hex(matchId + ":" + teamId);
  const room = "zs_" + roomDigest.slice(0, 32);
  const header = { alg: "HS256", typ: "JWT" };
  const payload = { iss: apiKey, sub: "zero-survivors-worker", nbf: now - 5, exp: now + 60, jti: crypto.randomUUID(), video: { room, roomAdmin: true } };
  const signingInput = encodeBase64Url(JSON.stringify(header)) + "." + encodeBase64Url(JSON.stringify(payload));
  const key = await crypto.subtle.importKey("raw", new TextEncoder().encode(apiSecret), { name: "HMAC", hash: "SHA-256" }, false, ["sign"]);
  const signature = await crypto.subtle.sign("HMAC", key, new TextEncoder().encode(signingInput));
  const token = signingInput + "." + encodeBase64Url(signature);
  const response = await fetchImpl(serverUrl.replace(/^wss:/, "https:") + "/twirp/livekit.RoomService/DeleteRoom", {
    method: "POST",
    headers: { authorization: "Bearer " + token, "content-type": "application/json" },
    body: JSON.stringify({ room })
  });
  if (!response.ok) throw new Error("LiveKit room deletion failed with status " + response.status + ".");
  return { ok: true, room };
}
