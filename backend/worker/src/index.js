import { Matchmaker } from "./matchmaker.js";
import { MatchInstance } from "./match_instance.js";
import { SquadRoom } from "./squad_room.js";
import { SquadInbox } from "./squad_inbox.js";
import { getPlayerCollection, purchaseCollectionAsset, equipCollectionAsset } from "./collection.js";
import { claimMasteryMilestoneReward, equipMasteryCosmetic } from "./mastery_rewards.js";
import { claimRoyaleEmote, equipRoyaleEmote } from "./royale_emotes.js";
import { getMissionCatalog, claimMissionReward } from "./missions.js";
import { getMatchHistory } from "./match_history.js";
import { getPlayerProfile } from "./player_profile.js";
import { searchPlayers, getFriendsOverview, sendFriendRequest, respondToFriendRequest, updatePresence } from "./friends.js";
import { getSquadOverview, createSquad, inviteSquadFriend, respondSquadInvite, setSquadReady, leaveSquad, removeSquadMember } from "./squads.js";
import { publishSquadInvite } from "./squad_inbox_delivery.js";
import { invalidateMatchmakingQueues, invalidateSquadQueueTickets } from "./matchmaking_queue_invalidation.js";
import { createLiveKitJoinGrant } from "./voice.js";
export { Matchmaker, MatchInstance, SquadRoom, SquadInbox };

const SESSION_ISSUER = "https://zero-survivors-api";
const SESSION_AUDIENCE = "zero-survivors-client";
export const SESSION_TTL_SECONDS = 15 * 60;
const MAX_JSON_BYTES = 4096;
const FIREBASE_LOOKUP_BASE = "https://identitytoolkit.googleapis.com/v1/accounts:lookup";
const ALLOWED_BROWSER_ORIGINS = new Set(["https://zero-survivors.pages.dev", "https://zero-survivors-game.pages.dev"]);
const RESERVED_USERNAMES = new Set(["admin", "administrator", "moderator", "system", "support", "zero_survivors"]);

class ApiError extends Error {
  constructor(code, message, status) {
    super(message);
    this.name = "ApiError";
    this.code = code;
    this.status = status;
  }
}

function encodeBase64Url(value) {
  const bytes = typeof value === "string" ? new TextEncoder().encode(value) : new Uint8Array(value);
  let binary = "";
  for (let i = 0; i < bytes.length; i += 0x8000) {
    binary += String.fromCharCode(...bytes.subarray(i, i + 0x8000));
  }
  return btoa(binary).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/g, "");
}

function decodeBase64Url(value) {
  if (typeof value !== "string" || !/^[A-Za-z0-9_-]+$/.test(value)) {
    throw new Error("Invalid base64url value");
  }
  const padded = value.replace(/-/g, "+").replace(/_/g, "/") + "=".repeat((4 - value.length % 4) % 4);
  const binary = atob(padded);
  const bytes = new Uint8Array(binary.length);
  for (let i = 0; i < binary.length; i++) bytes[i] = binary.charCodeAt(i);
  return bytes;
}

function decodeJsonPart(value) {
  return JSON.parse(new TextDecoder().decode(decodeBase64Url(value)));
}

async function importSessionKey(secret) {
  if (typeof secret !== "string" || new TextEncoder().encode(secret).length < 32) {
    throw new ApiError("SERVER_NOT_CONFIGURED", "The game session signing secret is not configured.", 503);
  }
  return crypto.subtle.importKey(
    "raw",
    new TextEncoder().encode(secret),
    { name: "HMAC", hash: "SHA-256" },
    false,
    ["sign", "verify"]
  );
}

export async function signSessionToken(uid, secret, now = Math.floor(Date.now() / 1000)) {
  if (typeof uid !== "string" || uid.length < 1 || uid.length > 128) {
    throw new TypeError("A valid Firebase UID is required.");
  }
  const header = { alg: "HS256", typ: "JWT" };
  const payload = {
    iss: SESSION_ISSUER,
    aud: SESSION_AUDIENCE,
    sub: uid,
    iat: now,
    exp: now + SESSION_TTL_SECONDS,
    jti: crypto.randomUUID()
  };
  const signingInput = encodeBase64Url(JSON.stringify(header)) + "." + encodeBase64Url(JSON.stringify(payload));
  const key = await importSessionKey(secret);
  const signature = await crypto.subtle.sign("HMAC", key, new TextEncoder().encode(signingInput));
  return signingInput + "." + encodeBase64Url(signature);
}

export async function verifySessionToken(token, secret, now = Math.floor(Date.now() / 1000)) {
  try {
    if (typeof token !== "string" || token.length > 4096) return null;
    const parts = token.split(".");
    if (parts.length !== 3) return null;

    const header = decodeJsonPart(parts[0]);
    const payload = decodeJsonPart(parts[1]);
    if (!header || header.alg !== "HS256" || header.typ !== "JWT") return null;
    if (!payload || payload.iss !== SESSION_ISSUER || payload.aud !== SESSION_AUDIENCE) return null;
    if (typeof payload.sub !== "string" || payload.sub.length < 1) return null;
    if (!Number.isInteger(payload.iat) || !Number.isInteger(payload.exp)) return null;
    if (payload.iat > now + 30 || payload.exp <= now) return null;
    if (payload.exp <= payload.iat || payload.exp - payload.iat > SESSION_TTL_SECONDS) return null;
    if (typeof payload.jti !== "string" || payload.jti.length < 16) return null;

    const key = await importSessionKey(secret);
    const valid = await crypto.subtle.verify(
      "HMAC",
      key,
      decodeBase64Url(parts[2]),
      new TextEncoder().encode(parts[0] + "." + parts[1])
    );
    return valid ? payload : null;
  } catch {
    return null;
  }
}

export function normalizeUsername(value) {
  if (typeof value !== "string") throw new TypeError("Enter a username.");
  const username = value.trim();
  if (username.length < 3 || username.length > 20 || !/^[A-Za-z0-9_]+$/.test(username)) {
    throw new TypeError("Username must be 3–20 characters and use only letters, numbers or underscores.");
  }
  const normalized = username.toLowerCase();
  if (RESERVED_USERNAMES.has(normalized)) throw new TypeError("That username is reserved.");
  return { username, normalized };
}

export async function verifyFirebaseIdToken(idToken, apiKey, fetcher = fetch) {
  if (typeof idToken !== "string" || idToken.length < 20 || idToken.length > 8192) {
    throw new ApiError("INVALID_FIREBASE_TOKEN", "Sign in again to continue.", 401);
  }
  if (typeof apiKey !== "string" || apiKey.length < 10) {
    throw new ApiError("SERVER_NOT_CONFIGURED", "Firebase verification is not configured.", 503);
  }

  const endpoint = new URL(FIREBASE_LOOKUP_BASE);
  endpoint.searchParams.set("key", apiKey);

  let response;
  try {
    response = await fetcher(endpoint.toString(), {
      method: "POST",
      headers: { "content-type": "application/json" },
      body: JSON.stringify({ idToken }),
      redirect: "error"
    });
  } catch {
    throw new ApiError("FIREBASE_VERIFY_UNAVAILABLE", "Firebase verification is temporarily unavailable.", 503);
  }

  if (!response.ok) {
    if (response.status >= 500 || response.status === 429) {
      throw new ApiError("FIREBASE_VERIFY_UNAVAILABLE", "Firebase verification is temporarily unavailable.", 503);
    }
    throw new ApiError("INVALID_FIREBASE_TOKEN", "Your sign-in session is invalid or expired. Sign in again.", 401);
  }

  let result;
  try {
    result = await response.json();
  } catch {
    throw new ApiError("FIREBASE_VERIFY_UNAVAILABLE", "Firebase returned an unreadable verification response.", 503);
  }

  const user = Array.isArray(result?.users) ? result.users[0] : null;
  if (!user || typeof user.localId !== "string" || user.localId.length < 1 || user.disabled === true) {
    throw new ApiError("INVALID_FIREBASE_TOKEN", "Your sign-in session is invalid. Sign in again.", 401);
  }

  return {
    uid: user.localId,
    email: typeof user.email === "string" ? user.email : ""
  };
}

function bearerToken(request) {
  const value = request.headers.get("authorization") || "";
  const match = /^Bearer\s+([^\s]+)$/i.exec(value);
  return match ? match[1] : "";
}

function corsHeaders(request) {
  const headers = new Headers();
  const origin = request.headers.get("origin");
  if (origin && ALLOWED_BROWSER_ORIGINS.has(origin)) {
    headers.set("access-control-allow-origin", origin);
    headers.set("vary", "Origin");
  }
  headers.set("access-control-allow-methods", "GET, POST, OPTIONS");
  headers.set("access-control-allow-headers", "authorization, content-type");
  headers.set("access-control-max-age", "600");
  return headers;
}

function jsonResponse(request, body, status = 200) {
  const headers = corsHeaders(request);
  headers.set("content-type", "application/json; charset=utf-8");
  headers.set("cache-control", "no-store");
  headers.set("x-content-type-options", "nosniff");
  headers.set("referrer-policy", "no-referrer");
  return new Response(JSON.stringify(body), { status, headers });
}

async function readJson(request) {
  const contentType = request.headers.get("content-type") || "";
  if (!contentType.toLowerCase().includes("application/json")) {
    throw new ApiError("JSON_REQUIRED", "Send a JSON request body.", 415);
  }
  const declaredLength = Number(request.headers.get("content-length") || 0);
  if (declaredLength > MAX_JSON_BYTES) throw new ApiError("BODY_TOO_LARGE", "Request body is too large.", 413);
  const text = await request.text();
  if (new TextEncoder().encode(text).length > MAX_JSON_BYTES) {
    throw new ApiError("BODY_TOO_LARGE", "Request body is too large.", 413);
  }
  try {
    return JSON.parse(text);
  } catch {
    throw new ApiError("INVALID_JSON", "Request body must be valid JSON.", 400);
  }
}

async function requireSession(request, env) {
  const token = bearerToken(request);
  if (!token) throw new ApiError("AUTH_REQUIRED", "A game session is required.", 401);
  const payload = await verifySessionToken(token, env.SESSION_SIGNING_SECRET);
  if (!payload) throw new ApiError("SESSION_INVALID", "Your game session expired. Sign in again.", 401);
  return payload;
}

function decodeBase32(value) {
  if (typeof value !== "string" || !/^[A-Z2-7]+=*$/i.test(value)) return null;
  const clean = value.toUpperCase().replace(/=+$/g, "");
  let bits = "";
  for (const char of clean) {
    const index = "ABCDEFGHIJKLMNOPQRSTUVWXYZ234567".indexOf(char);
    if (index < 0) return null;
    bits += index.toString(2).padStart(5, "0");
  }
  const bytes = [];
  for (let offset = 0; offset + 8 <= bits.length; offset += 8) {
    bytes.push(parseInt(bits.slice(offset, offset + 8), 2));
  }
  return new Uint8Array(bytes);
}

export async function verifyTotpCode(secretBase32, code, nowMs = Date.now()) {
  if (typeof code !== "string" || !/^[0-9]{6}$/.test(code)) return false;
  const secret = decodeBase32(secretBase32);
  if (!secret || secret.length < 16) return false;
  const counter = Math.floor(nowMs / 30000);
  const key = await crypto.subtle.importKey("raw", secret, { name: "HMAC", hash: "SHA-1" }, false, ["sign"]);
  // Accept only the current 30-second step to reduce replay window.
  const message = new Uint8Array(8);
  let value = BigInt(counter);
  for (let i = 7; i >= 0; i--) { message[i] = Number(value & 255n); value >>= 8n; }
  const digest = new Uint8Array(await crypto.subtle.sign("HMAC", key, message));
  const offset = digest[digest.length - 1] & 15;
  const binary = ((digest[offset] & 127) << 24) | ((digest[offset + 1] & 255) << 16)
    | ((digest[offset + 2] & 255) << 8) | (digest[offset + 3] & 255);
  return String(binary % 1000000).padStart(6, "0") === code;
}

function requireAdminUid(env, adminUid) {
  const ids = String(env.ADMIN_UIDS || "").split(",").map((value) => value.trim()).filter(Boolean);
  if (!ids.includes(adminUid)) {
    throw new ApiError("ADMIN_FORBIDDEN", "This account is not authorized for admin actions.", 403);
  }
}

async function getCurrencyAdminAudit(env, adminUid, limitValue) {
  if (!env.DB) throw new ApiError("DATABASE_UNAVAILABLE", "Currency service is not configured.", 503);
  requireAdminUid(env, adminUid);
  const parsedLimit = Number(limitValue || 25);
  const limit = Number.isInteger(parsedLimit) ? Math.max(1, Math.min(100, parsedLimit)) : 25;
  const result = await env.DB.prepare(
    "SELECT audit_id AS auditId, action, target_user_id AS targetUserId, details_json AS detailsJson, created_at AS createdAt FROM currency_admin_audit WHERE admin_id = ? ORDER BY created_at DESC LIMIT ?"
  ).bind(adminUid, limit).all();
  return { entries: result.results || [], limit };
}

async function giftCurrency(env, adminUid, body) {
  if (!env.DB) throw new ApiError("DATABASE_UNAVAILABLE", "Currency service is not configured.", 503);
  const targetUserId = body?.targetUserId;
  const currency = body?.currency;
  const amount = body?.amount;
  const code = body?.totpCode;
  const requestKey = body?.idempotencyKey;
  if (typeof targetUserId !== "string" || targetUserId.length < 1 || targetUserId.length > 128
      || targetUserId === adminUid) throw new ApiError("INVALID_TARGET", "Choose a valid player account.", 400);
  if (!["diamonds", "gold_coins"].includes(currency)) throw new ApiError("INVALID_CURRENCY", "Choose Diamonds or Gold Coins.", 400);
  if (!Number.isSafeInteger(amount) || amount < 1 || amount > 100000) throw new ApiError("INVALID_AMOUNT", "Gift amount must be between 1 and 100,000.", 400);
  if (typeof requestKey !== "string" || !/^[A-Za-z0-9_-]{16,80}$/.test(requestKey)) {
    throw new ApiError("INVALID_IDEMPOTENCY_KEY", "A unique gift request ID is required.", 400);
  }
  let adminIds = [];
  let secrets = {};
  try {
    adminIds = String(env.ADMIN_UIDS || "").split(",").map((v) => v.trim()).filter(Boolean);
    secrets = JSON.parse(env.ADMIN_TOTP_SECRETS_JSON || "{}");
  } catch {
    throw new ApiError("ADMIN_NOT_CONFIGURED", "Admin security is not configured.", 503);
  }
  if (!adminIds.includes(adminUid) || typeof secrets[adminUid] !== "string") {
    throw new ApiError("ADMIN_FORBIDDEN", "This account is not authorized for admin actions.", 403);
  }
  if (!await verifyTotpCode(secrets[adminUid], code)) {
    throw new ApiError("ADMIN_STEP_UP_REQUIRED", "The second-factor code is invalid or expired.", 401);
  }
  // Consume each 30-second TOTP step once, including concurrent requests.
  const totpStep = Math.floor(Date.now() / 30000);
  const stepResult = await env.DB.prepare(
    "INSERT OR IGNORE INTO currency_admin_totp_steps (admin_id, time_step, created_at) VALUES (?, ?, ?)"
  ).bind(adminUid, totpStep, Math.floor(Date.now() / 1000)).run();
  if (Number(stepResult?.meta?.changes || 0) !== 1) {
    throw new ApiError("ADMIN_TOTP_REPLAY", "This second-factor code has already been used. Wait for a new code.", 409);
  }

  const idempotencyKey = "admin_gift_" + adminUid.slice(0, 32) + "_" + requestKey;
  const prior = await env.DB.prepare(
    "SELECT transaction_id AS transactionId, currency, amount_delta AS amountDelta, balance_after AS balanceAfter FROM currency_transactions WHERE user_id = ? AND idempotency_key = ? LIMIT 1"
  ).bind(targetUserId, idempotencyKey).first();
  if (prior) return { replayed: true, transaction: prior };

  const now = Math.floor(Date.now() / 1000);
  await env.DB.prepare(
    "INSERT OR IGNORE INTO player_wallets (user_id, diamonds, gold_coins, updated_at) VALUES (?, 0, 0, ?)"
  ).bind(targetUserId, now).run();
  const transactionId = crypto.randomUUID();
  const column = currency === "diamonds" ? "diamonds" : "gold_coins";
  const statements = [
    env.DB.prepare(
      `UPDATE player_wallets SET ${column} = ${column} + ?, updated_at = ? WHERE user_id = ? AND ${column} <= 9000000000000000 - ?`
    ).bind(amount, now, targetUserId, amount),
    env.DB.prepare(
      "INSERT INTO currency_transactions (transaction_id, user_id, currency, amount_delta, balance_after, reason, reference_id, idempotency_key, created_at) SELECT ?, ?, ?, ?, " + column + ", 'admin_gift', ?, ?, ? FROM player_wallets WHERE user_id = ? AND changes() = 1"
    ).bind(transactionId, targetUserId, currency, amount, "admin:" + adminUid, idempotencyKey, now, targetUserId),
    env.DB.prepare(
      "INSERT INTO currency_admin_audit (audit_id, admin_id, action, target_user_id, details_json, created_at) SELECT ?, ?, 'currency_gift', ?, ?, ? WHERE EXISTS (SELECT 1 FROM currency_transactions WHERE transaction_id = ?)"
    ).bind(crypto.randomUUID(), adminUid, targetUserId, JSON.stringify({ currency, amount, transactionId }), now, transactionId)
  ];
  try {
    await env.DB.batch(statements);
  } catch {
    const replay = await env.DB.prepare(
      "SELECT transaction_id AS transactionId, currency, amount_delta AS amountDelta, balance_after AS balanceAfter FROM currency_transactions WHERE user_id = ? AND idempotency_key = ? LIMIT 1"
    ).bind(targetUserId, idempotencyKey).first();
    if (replay) return { replayed: true, transaction: replay };
    throw new ApiError("ADMIN_GIFT_CONFLICT", "The gift could not be recorded. No success was reported.", 409);
  }
  const transaction = await env.DB.prepare(
    "SELECT transaction_id AS transactionId, currency, amount_delta AS amountDelta, balance_after AS balanceAfter FROM currency_transactions WHERE transaction_id = ? LIMIT 1"
  ).bind(transactionId).first();
  if (!transaction) throw new ApiError("ADMIN_GIFT_CONFLICT", "The gift could not be confirmed.", 409);
  return { replayed: false, transaction };
}

async function claimUsername(env, uid, value) {
  if (!env.DB) throw new ApiError("DATABASE_UNAVAILABLE", "Username service is not configured.", 503);
  let usernameData;
  try {
    usernameData = normalizeUsername(value);
  } catch (error) {
    throw new ApiError("INVALID_USERNAME", error instanceof Error ? error.message : "Enter a valid username.", 400);
  }
  const { username, normalized } = usernameData;
  const now = Math.floor(Date.now() / 1000);

  // A single INSERT is the atomic uniqueness gate. The primary key and UNIQUE user_id
  // constraint decide races safely, even when two clients submit at the same time.
  await env.DB.prepare(
    "INSERT OR IGNORE INTO player_usernames (normalized_username, username, user_id, created_at) VALUES (?, ?, ?, ?)"
  ).bind(normalized, username, uid, now).run();

  const owned = await env.DB.prepare(
    "SELECT username, normalized_username FROM player_usernames WHERE user_id = ? LIMIT 1"
  ).bind(uid).first();

  if (owned) {
    if (owned.normalized_username === normalized) {
      return { username: owned.username, normalizedUsername: normalized, alreadyOwned: true };
    }
    throw new ApiError("USERNAME_ALREADY_CLAIMED", "This account already has a different username.", 409);
  }

  const owner = await env.DB.prepare(
    "SELECT user_id FROM player_usernames WHERE normalized_username = ? LIMIT 1"
  ).bind(normalized).first();

  if (owner) throw new ApiError("USERNAME_TAKEN", "That username is already taken.", 409);
  throw new ApiError("USERNAME_CLAIM_FAILED", "The username could not be reserved. Please try again.", 503);
}


async function getCurrencyWallet(env, uid) {
  if (!env.DB) throw new ApiError("DATABASE_UNAVAILABLE", "Wallet service is not configured.", 503);
  const now = Math.floor(Date.now() / 1000);
  await env.DB.prepare(
    "INSERT OR IGNORE INTO player_wallets (user_id, diamonds, gold_coins, updated_at) VALUES (?, 0, 0, ?)"
  ).bind(uid, now).run();
  const wallet = await env.DB.prepare(
    "SELECT diamonds, gold_coins, updated_at FROM player_wallets WHERE user_id = ? LIMIT 1"
  ).bind(uid).first();
  if (!wallet) throw new ApiError("WALLET_UNAVAILABLE", "Your wallet could not be loaded.", 503);
  const packs = await env.DB.prepare(
    "SELECT pack_id AS packId, store, store_product_id AS productId, diamonds, gold_coins AS goldCoins FROM currency_shop_packs WHERE active = 1 ORDER BY pack_id"
  ).all();
  const items = await env.DB.prepare(
    "SELECT item_id AS itemId, currency, cost FROM currency_spend_items WHERE active = 1 ORDER BY currency, cost, item_id"
  ).all();
  const ownedItems = await env.DB.prepare(
    "SELECT item_id AS itemId, quantity FROM player_item_inventory WHERE user_id = ? ORDER BY item_id"
  ).bind(uid).all();
  return {
    diamonds: Number(wallet.diamonds),
    goldCoins: Number(wallet.gold_coins),
    updatedAt: Number(wallet.updated_at),
    shopPacks: packs.results || [],
    shopItems: items.results || [],
    ownedItems: ownedItems.results || []
  };
}

async function spendCurrencyItem(env, uid, body) {
  if (!env.DB) throw new ApiError("DATABASE_UNAVAILABLE", "Wallet service is not configured.", 503);
  const itemId = body?.itemId;
  const idempotencyKey = body?.idempotencyKey;
  if (typeof itemId !== "string" || !/^[a-z0-9_]{2,48}$/.test(itemId)) {
    throw new ApiError("INVALID_ITEM", "Choose a valid shop item.", 400);
  }
  if (typeof idempotencyKey !== "string" || !/^[A-Za-z0-9_-]{16,80}$/.test(idempotencyKey)) {
    throw new ApiError("INVALID_IDEMPOTENCY_KEY", "A unique purchase request ID is required.", 400);
  }

  const previous = await env.DB.prepare(
    "SELECT transaction_id AS transactionId, currency, amount_delta AS amountDelta, balance_after AS balanceAfter, reference_id AS itemId FROM currency_transactions WHERE user_id = ? AND idempotency_key = ? LIMIT 1"
  ).bind(uid, idempotencyKey).first();
  if (previous) {
    return { replayed: true, transaction: previous };
  }

  const item = await env.DB.prepare(
    "SELECT item_id AS itemId, currency, cost, active FROM currency_spend_items WHERE item_id = ? LIMIT 1"
  ).bind(itemId).first();
  if (!item || Number(item.active) !== 1 || !["diamonds", "gold_coins"].includes(item.currency)
      || !Number.isSafeInteger(Number(item.cost)) || Number(item.cost) <= 0) {
    throw new ApiError("ITEM_UNAVAILABLE", "This shop item is not available.", 404);
  }

  const now = Math.floor(Date.now() / 1000);
  await env.DB.prepare(
    "INSERT OR IGNORE INTO player_wallets (user_id, diamonds, gold_coins, updated_at) VALUES (?, 0, 0, ?)"
  ).bind(uid, now).run();
  const transactionId = crypto.randomUUID();
  const balanceColumn = item.currency === "diamonds" ? "diamonds" : "gold_coins";
  const delta = -Number(item.cost);
  const statements = [
    env.DB.prepare(
      `UPDATE player_wallets SET ${balanceColumn} = ${balanceColumn} - ?, updated_at = ? WHERE user_id = ? AND ${balanceColumn} >= ?`
    ).bind(Number(item.cost), now, uid, Number(item.cost)),
    env.DB.prepare(
      "INSERT INTO currency_transactions (transaction_id, user_id, currency, amount_delta, balance_after, reason, reference_id, idempotency_key, created_at) SELECT ?, ?, ?, ?, " + balanceColumn + ", 'spend', ?, ?, ? FROM player_wallets WHERE user_id = ? AND changes() = 1"
    ).bind(transactionId, uid, item.currency, delta, itemId, idempotencyKey, now, uid),
    env.DB.prepare(
      "INSERT INTO player_item_inventory (user_id, item_id, quantity, updated_at) SELECT ?, ?, 1, ? WHERE EXISTS (SELECT 1 FROM currency_transactions WHERE transaction_id = ?) ON CONFLICT(user_id, item_id) DO UPDATE SET quantity = player_item_inventory.quantity + 1, updated_at = excluded.updated_at"
    ).bind(uid, itemId, now, transactionId)
  ];

  try {
    await env.DB.batch(statements);
  } catch {
    const replay = await env.DB.prepare(
      "SELECT transaction_id AS transactionId, currency, amount_delta AS amountDelta, balance_after AS balanceAfter, reference_id AS itemId FROM currency_transactions WHERE user_id = ? AND idempotency_key = ? LIMIT 1"
    ).bind(uid, idempotencyKey).first();
    if (replay) return { replayed: true, transaction: replay };
    throw new ApiError("SPEND_CONFLICT", "This purchase could not be completed. Check your balance and try again.", 409);
  }

  const transaction = await env.DB.prepare(
    "SELECT transaction_id AS transactionId, currency, amount_delta AS amountDelta, balance_after AS balanceAfter, reference_id AS itemId FROM currency_transactions WHERE transaction_id = ? AND user_id = ? LIMIT 1"
  ).bind(transactionId, uid).first();
  if (!transaction) {
    const wallet = await env.DB.prepare(
      "SELECT " + balanceColumn + " AS balance FROM player_wallets WHERE user_id = ? LIMIT 1"
    ).bind(uid).first();
    if (!wallet || Number(wallet.balance) < Number(item.cost)) {
      throw new ApiError("INSUFFICIENT_FUNDS", "You do not have enough currency for this item.", 409);
    }
    throw new ApiError("SPEND_FAILED", "The purchase could not be completed.", 503);
  }
  return { replayed: false, transaction };
}

async function publishSquadRefresh(env, squadId, reason) {
  if (!squadId || !env.SQUAD_ROOMS || !env.SESSION_SIGNING_SECRET) return;
  const room = env.SQUAD_ROOMS.get(env.SQUAD_ROOMS.idFromName(squadId));
  try {
    await room.fetch("https://squad-room/broadcast", {
      method: "POST",
      headers: {
        "content-type": "application/json",
        "x-squad-internal-secret": env.SESSION_SIGNING_SECRET
      },
      body: JSON.stringify({ type: "squad.refresh", reason })
    });
  } catch {
    // A transient push failure must not turn a committed squad action into an API failure.
    // The Squad Hub can recover the latest state through GET /v1/squad.
  }
}

export default {
  async fetch(request, env) {
    const url = new URL(request.url);

    if (request.method === "OPTIONS") {
      const origin = request.headers.get("origin");
      if (origin && !ALLOWED_BROWSER_ORIGINS.has(origin)) {
        return new Response(null, { status: 403, headers: { "cache-control": "no-store" } });
      }
      return new Response(null, { status: 204, headers: corsHeaders(request) });
    }

    try {
      if (url.pathname === "/health" && request.method === "GET") {
        return jsonResponse(request, {
          ok: true,
          service: "ZERO SURVIVORS API",
          version: "0.2.0-session-foundation",
          authentication: env.FIREBASE_API_KEY && env.SESSION_SIGNING_SECRET ? "configured" : "setup_required",
          database: env.DB ? "bound" : "missing",
          matchRooms: env.MATCH_ROOMS ? "bound" : "missing",
          matchInstances: env.MATCH_INSTANCES ? "bound" : "missing",
          onlineGameplay: env.MATCH_INSTANCES ? "prototype_source_configured" : "not_enabled"
        });
      }

      if (url.pathname === "/v1/sessions" && request.method === "POST") {
        const idToken = bearerToken(request);
        if (!idToken) throw new ApiError("FIREBASE_TOKEN_REQUIRED", "Sign in with Firebase before requesting a game session.", 401);
        if (!env.SESSION_SIGNING_SECRET) throw new ApiError("SERVER_NOT_CONFIGURED", "Game sessions are not configured yet.", 503);

        const firebaseUser = await verifyFirebaseIdToken(idToken, env.FIREBASE_API_KEY);
        const sessionToken = await signSessionToken(firebaseUser.uid, env.SESSION_SIGNING_SECRET);
        const expiresAt = Math.floor(Date.now() / 1000) + SESSION_TTL_SECONDS;
        return jsonResponse(request, {
          ok: true,
          sessionToken,
          expiresAt,
          expiresIn: SESSION_TTL_SECONDS
        });
      }

      if (url.pathname === "/v1/voice/join" && request.method === "POST") {
        const session = await requireSession(request, env);
        if (!env.MATCHMAKERS || !env.MATCH_INSTANCES) {
          throw new ApiError("VOICE_MATCHMAKING_UNAVAILABLE", "Team voice is unavailable because live match verification is not configured.", 503);
        }
        if (!env.LIVEKIT_URL || !env.LIVEKIT_API_KEY || !env.LIVEKIT_API_SECRET) {
          throw new ApiError("VOICE_NOT_CONFIGURED", "Team voice has not been configured on this server yet.", 503);
        }

        const body = await readJson(request);
        const mode = body?.mode;
        const region = body?.region;
        const matchId = body?.matchId;
        if (!["duo", "squad"].includes(mode) || !["asia", "europe", "north-america"].includes(region)
          || typeof matchId !== "string" || !/^zs_[A-Za-z0-9]{10,30}$/.test(matchId)) {
          throw new ApiError("INVALID_VOICE_REQUEST", "A valid active team match is required to join voice.", 400);
        }

        const matcher = env.MATCHMAKERS.get(env.MATCHMAKERS.idFromName(region + ":" + mode));
        const statusResponse = await matcher.fetch(
          "https://matchmaker/status?playerId=" + encodeURIComponent(session.sub),
          { method: "GET" }
        );
        let statusBody;
        try { statusBody = await statusResponse.json(); }
        catch { throw new ApiError("VOICE_ASSIGNMENT_UNAVAILABLE", "The team assignment could not be verified.", 503); }
        const ticket = statusBody?.ticket;
        if (!statusResponse.ok || !ticket || ticket.status !== "matched"
          || ticket.matchId !== matchId || ticket.playerId !== session.sub
          || typeof ticket.teamId !== "string" || !/^zs_[A-Za-z0-9]{10,30}_team_\d{2}$/.test(ticket.teamId)
          || !Number.isInteger(ticket.teamSize) || ticket.teamSize < 1 || ticket.teamSize > 4
          || !Number.isInteger(ticket.teamCapacity) || ticket.teamCapacity < 2 || ticket.teamCapacity > 4
          || ticket.teamSize > ticket.teamCapacity) {
          throw new ApiError("VOICE_TEAM_ACCESS_DENIED", "Your account does not have an active team voice assignment.", 403);
        }

        const instanceId = ticket.instance?.instanceId;
        if (typeof instanceId !== "string" || !/^zsi_[A-Za-z0-9]{10,30}$/.test(instanceId)) {
          throw new ApiError("VOICE_ASSIGNMENT_INVALID", "Your live match assignment is invalid.", 403);
        }
        const instance = env.MATCH_INSTANCES.get(env.MATCH_INSTANCES.idFromName(instanceId));
        const eligibilityResponse = await instance.fetch("https://match-instance/voice/eligibility", {
          method: "POST",
          headers: { "content-type": "application/json" },
          body: JSON.stringify({ userId: session.sub, matchId: ticket.matchId, teamId: ticket.teamId })
        });
        let eligibility;
        try { eligibility = await eligibilityResponse.json(); }
        catch { throw new ApiError("VOICE_CHECK_UNAVAILABLE", "Your live team membership could not be verified.", 503); }
        if (!eligibilityResponse.ok || eligibility?.eligible !== true) {
          throw new ApiError("VOICE_TEAM_ACCESS_DENIED", "Join the active match before connecting to team voice.", 403);
        }

        let grant;
        try {
          grant = await createLiveKitJoinGrant({
            apiKey: env.LIVEKIT_API_KEY,
            apiSecret: env.LIVEKIT_API_SECRET,
            serverUrl: env.LIVEKIT_URL,
            userId: session.sub,
            matchId: ticket.matchId,
            teamId: ticket.teamId,
            playerRef: "P-" + String(ticket.ticketId || "").replace(/-/g, "").slice(0, 8).toUpperCase()
          });
        } catch {
          throw new ApiError("VOICE_NOT_CONFIGURED", "Team voice provider configuration is invalid.", 503);
        }
        return jsonResponse(request, {
          ok: true,
          provider: "livekit",
          serverUrl: grant.serverUrl,
          token: grant.token,
          room: grant.room,
          expiresAt: grant.expiresAt,
          expiresIn: grant.expiresIn
        });
      }

      if (url.pathname === "/v1/admin/currency/audit" && request.method === "GET") {
        const session = await requireSession(request, env);
        const result = await getCurrencyAdminAudit(env, session.sub, url.searchParams.get("limit"));
        return jsonResponse(request, { ok: true, ...result });
      }

      if (url.pathname === "/v1/admin/currency/gift" && request.method === "POST") {
        const session = await requireSession(request, env);
        const body = await readJson(request);
        const result = await giftCurrency(env, session.sub, body);
        return jsonResponse(request, { ok: true, ...result }, result.replayed ? 200 : 201);
      }

      if (url.pathname === "/v1/matches/history" && request.method === "GET") {
        const session = await requireSession(request, env);
        const history = await getMatchHistory(env, session.sub, url.searchParams.get("limit") || 25);
        return jsonResponse(request, { ok: true, ...history });
      }

      if (url.pathname === "/v1/missions" && request.method === "GET") {
        const session = await requireSession(request, env);
        const missions = await getMissionCatalog(env, session.sub);
        return jsonResponse(request, { ok: true, ...missions });
      }

      if (url.pathname === "/v1/missions/claim" && request.method === "POST") {
        const session = await requireSession(request, env);
        const body = await readJson(request);
        const result = await claimMissionReward(env, session.sub, body?.missionId);
        return jsonResponse(request, { ok: true, ...result }, result.replayed ? 200 : 201);
      }

      if (url.pathname === "/v1/collection" && request.method === "GET") {
        const session = await requireSession(request, env);
        const collection = await getPlayerCollection(env, session.sub);
        return jsonResponse(request, { ok: true, collection });
      }

      if (url.pathname === "/v1/collection/mastery/claim" && request.method === "POST") {
        const session = await requireSession(request, env);
        const body = await readJson(request);
        const result = await claimMasteryMilestoneReward(env, session.sub, body);
        return jsonResponse(request, { ok: true, ...result }, result.alreadyClaimed ? 200 : 201);
      }

      if (url.pathname === "/v1/collection/mastery/equip" && request.method === "POST") {
        const session = await requireSession(request, env);
        const body = await readJson(request);
        const result = await equipMasteryCosmetic(env, session.sub, body);
        return jsonResponse(request, { ok: true, ...result });
      }

      if (url.pathname === "/v1/royale/emotes/claim" && request.method === "POST") {
        const session = await requireSession(request, env);
        const body = await readJson(request);
        const result = await claimRoyaleEmote(env, session.sub, body);
        return jsonResponse(request, { ok: true, ...result }, result.alreadyClaimed ? 200 : 201);
      }

      if (url.pathname === "/v1/royale/emotes/equip" && request.method === "POST") {
        const session = await requireSession(request, env);
        const body = await readJson(request);
        const result = await equipRoyaleEmote(env, session.sub, body);
        const membership = await env.DB.prepare("SELECT squad_id AS squadId FROM player_squad_members WHERE user_id = ? LIMIT 1").bind(session.sub).first();
        if (membership?.squadId) await publishSquadRefresh(env, membership.squadId, "loadout");
        return jsonResponse(request, { ok: true, ...result });
      }

      if (url.pathname === "/v1/collection/purchase" && request.method === "POST") {
        const session = await requireSession(request, env);
        const body = await readJson(request);
        const result = await purchaseCollectionAsset(env, session.sub, body);
        return jsonResponse(request, { ok: true, ...result }, result.replayed ? 200 : 201);
      }

      if (url.pathname === "/v1/collection/equip" && request.method === "POST") {
        const session = await requireSession(request, env);
        const body = await readJson(request);
        const result = await equipCollectionAsset(env, session.sub, body);
        const membership = await env.DB.prepare("SELECT squad_id AS squadId FROM player_squad_members WHERE user_id = ? LIMIT 1").bind(session.sub).first();
        if (membership?.squadId) await publishSquadRefresh(env, membership.squadId, "loadout");
        return jsonResponse(request, { ok: true, ...result });
      }

      if (url.pathname === "/v1/wallet" && request.method === "GET") {
        const session = await requireSession(request, env);
        const wallet = await getCurrencyWallet(env, session.sub);
        return jsonResponse(request, { ok: true, wallet });
      }

      if (url.pathname === "/v1/wallet/spend" && request.method === "POST") {
        const session = await requireSession(request, env);
        const body = await readJson(request);
        const result = await spendCurrencyItem(env, session.sub, body);
        return jsonResponse(request, { ok: true, ...result }, result.replayed ? 200 : 201);
      }

      if (url.pathname === "/v1/presence/heartbeat" && request.method === "POST") {
        const session = await requireSession(request, env);
        return jsonResponse(request, { ok: true, ...(await updatePresence(env, session.sub)) });
      }

      if (url.pathname === "/v1/friends" && request.method === "GET") {
        const session = await requireSession(request, env);
        const q = url.searchParams.get("q");
        if (q !== null) return jsonResponse(request, { ok: true, ...(await searchPlayers(env, session.sub, q)) });
        return jsonResponse(request, { ok: true, ...(await getFriendsOverview(env, session.sub)) });
      }

      if (url.pathname === "/v1/friends/request" && request.method === "POST") {
        const session = await requireSession(request, env);
        const body = await readJson(request);
        return jsonResponse(request, { ok: true, ...(await sendFriendRequest(env, session.sub, body?.username)) }, 201);
      }

      if (url.pathname === "/v1/friends/respond" && request.method === "POST") {
        const session = await requireSession(request, env);
        const body = await readJson(request);
        return jsonResponse(request, { ok: true, ...(await respondToFriendRequest(env, session.sub, body?.requestId, body?.accept)) });
      }

      if (url.pathname === "/v1/squad/invitations/live") {
        if (request.method !== "GET" || (request.headers.get("upgrade") || "").toLowerCase() !== "websocket") {
          throw new ApiError("WEBSOCKET_REQUIRED", "Use a WebSocket connection for squad invitation updates.", 426);
        }
        const session = await requireSession(request, env);
        if (!env.SQUAD_INBOXES) throw new ApiError("SQUAD_INBOX_UNAVAILABLE", "Squad invitations are not configured.", 503);
        const inbox = env.SQUAD_INBOXES.get(env.SQUAD_INBOXES.idFromName(session.sub));
        return inbox.fetch(request);
      }

      if (url.pathname === "/v1/squad/live") {
        if (request.method !== "GET" || (request.headers.get("upgrade") || "").toLowerCase() !== "websocket") {
          throw new ApiError("WEBSOCKET_REQUIRED", "Use a WebSocket connection for squad lobby updates.", 426);
        }
        const session = await requireSession(request, env);
        if (!env.SQUAD_ROOMS) throw new ApiError("SQUAD_LIVE_UNAVAILABLE", "Squad live updates are not configured.", 503);
        const membership = await env.DB.prepare(
          "SELECT squad_id AS squadId FROM player_squad_members WHERE user_id = ? LIMIT 1"
        ).bind(session.sub).first();
        if (!membership?.squadId) throw new ApiError("SQUAD_REQUIRED", "Join a squad before opening live updates.", 409);
        const room = env.SQUAD_ROOMS.get(env.SQUAD_ROOMS.idFromName(membership.squadId));
        return room.fetch(request);
      }

      if (url.pathname === "/v1/squad" && request.method === "GET") {
        const session = await requireSession(request, env);
        return jsonResponse(request, { ok: true, ...(await getSquadOverview(env, session.sub)) });
      }
      if (url.pathname === "/v1/squad/create" && request.method === "POST") {
        const session = await requireSession(request, env);
        const result = await createSquad(env, session.sub);
        if (result.created) {
          await invalidateMatchmakingQueues(env, [session.sub]);
          await publishSquadRefresh(env, result.squadId, "created");
        }
        return jsonResponse(request, { ok: true, ...result }, 201);
      }
      if (url.pathname === "/v1/squad/invite" && request.method === "POST") {
        const session = await requireSession(request, env);
        const body = await readJson(request);
        const membership = await env.DB.prepare("SELECT squad_id AS squadId FROM player_squad_members WHERE user_id = ? LIMIT 1").bind(session.sub).first();
        const result = await inviteSquadFriend(env, session.sub, body?.username);
        if (result.sent && membership?.squadId) await publishSquadRefresh(env, membership.squadId, "invite");
        if (result.sent && !result.alreadyPending && result.targetUserId) {
          const inviter = await env.DB.prepare("SELECT username FROM player_usernames WHERE user_id = ? LIMIT 1").bind(session.sub).first();
          await publishSquadInvite(env, result.targetUserId, inviter?.username || "A squad leader");
        }
        const { targetUserId: _privateTargetUserId, ...publicResult } = result;
        return jsonResponse(request, { ok: true, ...publicResult }, 201);
      }
      if (url.pathname === "/v1/squad/respond" && request.method === "POST") {
        const session = await requireSession(request, env);
        const body = await readJson(request);
        const invite = await env.DB.prepare("SELECT squad_id AS squadId FROM player_squad_invites WHERE invite_id = ? AND to_user_id = ? LIMIT 1").bind(body?.inviteId || "", session.sub).first();
        const result = await respondSquadInvite(env, session.sub, body?.inviteId, body?.accept);
        if (result.accepted && invite?.squadId) {
          await publishSquadRefresh(env, invite.squadId, "joined");
          await invalidateSquadQueueTickets(env, invite.squadId, [session.sub]);
        }
        return jsonResponse(request, { ok: true, ...result });
      }
      if (url.pathname === "/v1/squad/ready" && request.method === "POST") {
        const session = await requireSession(request, env);
        const body = await readJson(request);
        const membership = await env.DB.prepare("SELECT squad_id AS squadId FROM player_squad_members WHERE user_id = ? LIMIT 1").bind(session.sub).first();
        const result = await setSquadReady(env, session.sub, body?.ready);
        if (membership?.squadId) {
          await publishSquadRefresh(env, membership.squadId, "ready");
          await invalidateSquadQueueTickets(env, membership.squadId);
        }
        return jsonResponse(request, { ok: true, ...result });
      }
      if (url.pathname === "/v1/squad/remove" && request.method === "POST") {
        const session = await requireSession(request, env);
        const body = await readJson(request);
        const membership = await env.DB.prepare("SELECT squad_id AS squadId FROM player_squad_members WHERE user_id = ? LIMIT 1").bind(session.sub).first();
        const targetUsername = typeof body?.username === "string" ? body.username.trim().toLowerCase() : "";
        const targetMember = targetUsername
          ? await env.DB.prepare("SELECT user_id AS userId FROM player_usernames WHERE normalized_username = ? LIMIT 1").bind(targetUsername).first()
          : null;
        const result = await removeSquadMember(env, session.sub, body?.username);
        if (membership?.squadId) {
          await publishSquadRefresh(env, membership.squadId, "removed");
          await invalidateSquadQueueTickets(env, membership.squadId, targetMember?.userId ? [targetMember.userId] : []);
        }
        return jsonResponse(request, { ok: true, ...result });
      }
      if (url.pathname === "/v1/squad/leave" && request.method === "POST") {
        const session = await requireSession(request, env);
        const membership = await env.DB.prepare("SELECT squad_id AS squadId FROM player_squad_members WHERE user_id = ? LIMIT 1").bind(session.sub).first();
        const result = await leaveSquad(env, session.sub);
        if (result.left && membership?.squadId) {
          await publishSquadRefresh(env, membership.squadId, "left");
          await invalidateSquadQueueTickets(env, membership.squadId, [session.sub]);
        }
        return jsonResponse(request, { ok: true, ...result });
      }

      if (url.pathname === "/v1/profile" && request.method === "GET") {
        const session = await requireSession(request, env);
        const profile = await getPlayerProfile(env, session.sub);
        return jsonResponse(request, { ok: true, profile });
      }

      if (url.pathname === "/v1/me" && request.method === "GET") {
        const session = await requireSession(request, env);
        return jsonResponse(request, { ok: true, playerId: session.sub, expiresAt: session.exp });
      }

      if (url.pathname === "/v1/usernames/claim" && request.method === "POST") {
        const session = await requireSession(request, env);
        const body = await readJson(request);
        const claim = await claimUsername(env, session.sub, body?.username);
        return jsonResponse(request, { ok: true, ...claim });
      }

      if (url.pathname.startsWith("/v1/matchmaking/")) {
        const session = await requireSession(request, env);
        if (!env.MATCHMAKERS) {
          throw new ApiError("MATCHMAKING_NOT_CONFIGURED", "Matchmaking is not configured on this server yet.", 503);
        }

        let mode;
        let region;
        let internalPath;
        let internalBody;

        if (url.pathname === "/v1/matchmaking/queue" && request.method === "POST") {
          const body = await readJson(request);
          mode = body?.mode;
          region = body?.region;
          if (!["solo", "duo", "squad"].includes(mode)) {
            throw new ApiError("INVALID_MATCH_MODE", "Choose Solo, Duo or Squad.", 400);
          }
          if (!["asia", "europe", "north-america"].includes(region)) {
            throw new ApiError("INVALID_REGION", "Choose a supported matchmaking region.", 400);
          }
          let partyMembers = [session.sub];
          if (mode !== "solo") {
            const ownMembership = await env.DB.prepare(
              "SELECT s.squad_id AS squadId, s.leader_user_id AS leaderUserId FROM player_squad_members m JOIN player_squads s ON s.squad_id = m.squad_id WHERE m.user_id = ? LIMIT 1"
            ).bind(session.sub).first();
            if (ownMembership) {
              if (ownMembership.leaderUserId !== session.sub) {
                throw new ApiError("SQUAD_LEADER_REQUIRED", "Only your squad leader can start party matchmaking.", 403);
              }
              const roster = await env.DB.prepare(
                "SELECT user_id AS userId, ready FROM player_squad_members WHERE squad_id = ? ORDER BY joined_at"
              ).bind(ownMembership.squadId).all();
              partyMembers = (roster.results || []).map((member) => member.userId);
              if (partyMembers.length > (mode === "duo" ? 2 : 4)) {
                throw new ApiError("PARTY_TOO_LARGE", "Your squad has too many players for this mode.", 409);
              }
              if (!partyMembers.length || (roster.results || []).some((member) => Number(member.ready) !== 1)) {
                throw new ApiError("SQUAD_NOT_READY", "Every squad member must be READY before matchmaking.", 409);
              }
            }
          }
          internalPath = "/queue";
          internalBody = {
            playerId: session.sub, playerIds: partyMembers,
            partyId: "party_" + crypto.randomUUID().replace(/-/g, "").slice(0, 20),
            mode, region
          };
        } else if (url.pathname === "/v1/matchmaking/leave" && request.method === "POST") {
          const body = await readJson(request);
          mode = body?.mode;
          region = body?.region;
          if (!["solo", "duo", "squad"].includes(mode) || !["asia", "europe", "north-america"].includes(region)) {
            throw new ApiError("INVALID_QUEUE_REQUEST", "A valid mode and region are required.", 400);
          }
          internalPath = "/leave";
          internalBody = { playerId: session.sub };
        } else if (url.pathname === "/v1/matchmaking/status" && request.method === "GET") {
          mode = url.searchParams.get("mode");
          region = url.searchParams.get("region");
          if (!["solo", "duo", "squad"].includes(mode) || !["asia", "europe", "north-america"].includes(region)) {
            throw new ApiError("INVALID_QUEUE_REQUEST", "A valid mode and region are required.", 400);
          }
          internalPath = "/status?playerId=" + encodeURIComponent(session.sub);
        } else {
          throw new ApiError("NOT_FOUND", "Matchmaking endpoint not found.", 404);
        }

        const id = env.MATCHMAKERS.idFromName(region + ":" + mode);
        const stub = env.MATCHMAKERS.get(id);
        const matchResponse = await stub.fetch("https://matchmaker" + internalPath, {
          method: request.method === "GET" ? "GET" : "POST",
          headers: { "content-type": "application/json" },
          body: internalBody ? JSON.stringify(internalBody) : undefined
        });
        let matchBody;
        try { matchBody = await matchResponse.json(); }
        catch { throw new ApiError("MATCHMAKING_UNAVAILABLE", "Matchmaking returned an invalid response.", 503); }
        return jsonResponse(request, matchBody, matchResponse.status);
      }

      const matchConnect = /^\/v1\/matches\/(zs_[A-Za-z0-9]{10,30})\/connect$/.exec(url.pathname);
      if (matchConnect && request.method === "POST") {
        const session = await requireSession(request, env);
        if (!env.MATCHMAKERS || !env.MATCH_INSTANCES) {
          throw new ApiError("MATCH_RUNTIME_NOT_CONFIGURED", "The match runtime is not configured on this server yet.", 503);
        }

        const body = await readJson(request);
        const mode = body?.mode;
        const region = body?.region;
        if (!["solo", "duo", "squad"].includes(mode) || !["asia", "europe", "north-america"].includes(region)) {
          throw new ApiError("INVALID_MATCH_OPTIONS", "A valid mode and region are required.", 400);
        }

        const matcherId = env.MATCHMAKERS.idFromName(region + ":" + mode);
        const matcher = env.MATCHMAKERS.get(matcherId);
        const statusResponse = await matcher.fetch(
          "https://matchmaker/status?playerId=" + encodeURIComponent(session.sub),
          { method: "GET" }
        );
        let statusBody;
        try { statusBody = await statusResponse.json(); }
        catch { throw new ApiError("MATCHMAKING_UNAVAILABLE", "Matchmaking returned an invalid response.", 503); }
        const ticket = statusBody?.ticket;
        if (!statusResponse.ok || !ticket || ticket.status !== "matched"
          || ticket.matchId !== matchConnect[1] || ticket.playerId !== session.sub
          || !ticket.instance?.instanceId || !ticket.team || !ticket.spawn) {
          throw new ApiError("MATCH_ASSIGNMENT_NOT_FOUND", "No matching player assignment was found for this account.", 409);
        }

        const instanceId = ticket.instance.instanceId;
        if (!/^zsi_[A-Za-z0-9]{10,30}$/.test(instanceId)) {
          throw new ApiError("MATCH_ASSIGNMENT_INVALID", "The match instance assignment is invalid.", 503);
        }
        const grant = encodeBase64Url(crypto.getRandomValues(new Uint8Array(32)));
        const grantDigest = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(grant));
        const grantHash = encodeBase64Url(grantDigest);
        const expiresAt = Date.now() + 2 * 60 * 1000;
        const playerRef = "P-" + String(ticket.ticketId || "").replace(/-/g, "").slice(0, 8).toUpperCase();
        if (playerRef.length < 5) {
          throw new ApiError("MATCH_ASSIGNMENT_INVALID", "The match ticket is invalid.", 503);
        }

        // Resolve the equipped character from the authenticated player's database
        // record. Never accept a character ID supplied by the game client.
        let characterId = "kael_vanguard";
        let petId = "";
        if (env.DB) {
          try {
            const loadout = await env.DB.prepare(
              "SELECT character_id AS characterId, pet_id AS petId FROM player_collection_loadouts WHERE user_id = ? LIMIT 1"
            ).bind(session.sub).first();
            const candidate = String(loadout?.characterId || "");
            if (["kael_vanguard", "nyra_flux", "orion_spark"].includes(candidate)) characterId = candidate;
            const petCandidate = String(loadout?.petId || "");
            if (["emberling", "holo_fox", "skyfinch"].includes(petCandidate)) {
              const owned = await env.DB.prepare(
                "SELECT 1 AS owned FROM player_collection_ownership WHERE user_id = ? AND asset_id = ? AND asset_type = 'pet' LIMIT 1"
              ).bind(session.sub, petCandidate).first();
              if (owned) petId = petCandidate;
            }
          } catch {
            // Collection migrations must never prevent matchmaking.
            characterId = "kael_vanguard";
            petId = "";
          }
        }

        const instance = env.MATCH_INSTANCES.get(env.MATCH_INSTANCES.idFromName(instanceId));
        const authorizationResponse = await instance.fetch("https://match-instance/authorize", {
          method: "POST",
          headers: { "content-type": "application/json" },
          body: JSON.stringify({
            grantHash,
            playerId: session.sub,
            playerRef,
            matchId: ticket.matchId,
            instanceId,
            ticketId: ticket.ticketId,
            characterId,
            petId,
            team: {
              teamId: ticket.teamId,
              teamIndex: ticket.teamIndex,
              teamPosition: ticket.teamPosition,
              teamSize: ticket.teamSize,
              teamCapacity: ticket.teamCapacity
            },
            spawn: ticket.spawn,
            expiresAt
          })
        });
        let authorizationBody;
        try { authorizationBody = await authorizationResponse.json(); }
        catch { throw new ApiError("MATCH_INSTANCE_UNAVAILABLE", "The match instance could not authorize this connection.", 503); }
        if (!authorizationResponse.ok || authorizationBody?.ok !== true) {
          throw new ApiError("MATCH_INSTANCE_UNAVAILABLE", "The match instance could not authorize this connection.", authorizationResponse.status >= 400 && authorizationResponse.status < 500 ? 409 : 503);
        }

        const connectUrl = new URL("/v1/instances/" + encodeURIComponent(instanceId) + "/connect", url.origin);
        connectUrl.protocol = "wss:";
        connectUrl.searchParams.set("grant", grant);
        return jsonResponse(request, {
          ok: true,
          matchId: ticket.matchId,
          instanceId,
          connectUrl: connectUrl.toString(),
          grantExpiresAt: expiresAt,
          playerRef,
          teamIndex: ticket.teamIndex,
          spawn: ticket.spawn,
          runtimeStatus: "reserved_until_first_connection"
        }, 201);
      }

      const instanceConnect = /^\/v1\/instances\/(zsi_[A-Za-z0-9]{10,30})\/connect$/.exec(url.pathname);
      if (instanceConnect) {
        if (request.method !== "GET" || (request.headers.get("upgrade") || "").toLowerCase() !== "websocket") {
          throw new ApiError("WEBSOCKET_REQUIRED", "Use a WebSocket connection for this match instance.", 426);
        }
        if (!env.MATCH_INSTANCES) {
          throw new ApiError("MATCH_RUNTIME_NOT_CONFIGURED", "The match runtime is not configured on this server yet.", 503);
        }
        const instance = env.MATCH_INSTANCES.get(env.MATCH_INSTANCES.idFromName(instanceConnect[1]));
        return instance.fetch(request);
      }

      const roomMatch = /^\/v1\/rooms\/([A-Za-z0-9_-]{3,48})$/.exec(url.pathname);
      if (roomMatch) {
        if (request.method !== "GET" || (request.headers.get("upgrade") || "").toLowerCase() !== "websocket") {
          throw new ApiError("WEBSOCKET_REQUIRED", "Use a WebSocket connection for this room endpoint.", 426);
        }
        if (!env.MATCH_ROOMS) throw new ApiError("ROOM_SERVICE_UNAVAILABLE", "Room service is not configured.", 503);

        // Validate before forwarding. Keep the original WebSocket Request intact:
        // cloning an Upgrade request with new headers is not portable.
        await requireSession(request, env);
        const room = env.MATCH_ROOMS.getByName(roomMatch[1]);
        return room.fetch(request);
      }

      if (url.pathname.startsWith("/v1/")) {
        throw new ApiError("NOT_FOUND", "API endpoint not found.", 404);
      }

      return jsonResponse(request, {
        name: "ZERO SURVIVORS",
        service: "multiplayer backend",
        apiVersion: "v1",
        health: "/health"
      });
    } catch (error) {
      if (error instanceof ApiError || (error && typeof error.status === "number" && typeof error.code === "string")) {
        return jsonResponse(request, { ok: false, code: error.code, message: error.message }, error.status);
      }
      return jsonResponse(request, {
        ok: false,
        code: "INTERNAL_ERROR",
        message: "The server could not complete the request."
      }, 500);
    }
  }
};
