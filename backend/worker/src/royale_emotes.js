// Server-authoritative guaranteed emote unlocks for the Royale progression tracks.
import { ROYALE_EMOTE_TRACKS, getRoyaleTrack } from "./royale_emote_catalog.js";

function royaleError(code, message, status = 400) {
  return Object.assign(new Error(message), { code, status });
}

async function getVerifiedMatchCount(db, uid) {
  const result = await db.prepare(
    "SELECT COUNT(*) AS matchesPlayed FROM verified_match_results WHERE user_id = ?"
  ).bind(uid).first();
  return Math.max(0, Number(result?.matchesPlayed) || 0);
}

export async function getRoyaleEmoteProgress(env, uid) {
  if (!env?.DB) throw royaleError("DATABASE_UNAVAILABLE", "Royale emotes are not configured.", 503);
  const [matchesPlayed, claimsResult, equippedResult] = await Promise.all([
    getVerifiedMatchCount(env.DB, uid),
    env.DB.prepare(
      "SELECT track_id AS trackId, emote_id AS emoteId, claimed_at AS claimedAt FROM player_royale_emote_claims WHERE user_id = ?"
    ).bind(uid).all(),
    env.DB.prepare(
      "SELECT slot, emote_id AS emoteId, equipped_at AS equippedAt FROM player_equipped_royale_emote_slots WHERE user_id = ? ORDER BY slot"
    ).bind(uid).first()
  ]);
  const claims = new Map((claimsResult.results || []).map((claim) => [claim.trackId, claim]));
  return {
    verifiedMatchesPlayed: matchesPlayed,
    equippedEmoteId: (equippedResult.results || []).find((entry) => Number(entry.slot) === 1)?.emoteId || "",
    equippedSlots: (equippedResult.results || []).map((entry) => ({ slot: Number(entry.slot), emoteId: entry.emoteId, equippedAt: Number(entry.equippedAt) || 0 })),
    tracks: ROYALE_EMOTE_TRACKS.map((track) => {
      const claim = claims.get(track.trackId);
      return {
        trackId: track.trackId,
        label: track.label,
        emoteId: track.emoteId,
        emoteName: track.emoteName,
        description: track.description,
        requiredMatches: track.requiredMatches,
        currentMatches: matchesPlayed,
        claimed: Boolean(claim && claim.emoteId === track.emoteId),
        claimedAt: claim ? Number(claim.claimedAt) || 0 : 0,
        animationId: track.animationId
      };
    })
  };
}

export async function claimRoyaleEmote(env, uid, body) {
  if (!env?.DB) throw royaleError("DATABASE_UNAVAILABLE", "Royale emotes are not configured.", 503);
  const track = getRoyaleTrack(body?.trackId);
  if (!track) throw royaleError("INVALID_ROYALE_TRACK", "Choose a valid Royale reward track.");
  const matchesPlayed = await getVerifiedMatchCount(env.DB, uid);
  const existing = await env.DB.prepare(
    "SELECT emote_id AS emoteId, claimed_at AS claimedAt FROM player_royale_emote_claims WHERE user_id = ? AND track_id = ? LIMIT 1"
  ).bind(uid, track.trackId).first();
  if (existing?.emoteId === track.emoteId) {
    return {
      trackId: track.trackId,
      emoteId: track.emoteId,
      emoteName: track.emoteName,
      verifiedMatchesPlayed: matchesPlayed,
      requiredMatches: track.requiredMatches,
      claimedAt: Number(existing.claimedAt) || 0,
      alreadyClaimed: true
    };
  }
  if (matchesPlayed < track.requiredMatches) {
    throw royaleError(
      "ROYALE_EMOTE_LOCKED",
      `Complete ${track.requiredMatches - matchesPlayed} more verified match(es) to unlock this guaranteed emote.`,
      403
    );
  }

  const now = Math.floor(Date.now() / 1000);
  await env.DB.prepare(
    "INSERT OR IGNORE INTO player_royale_emote_claims (user_id, track_id, emote_id, verified_matches_at_claim, claimed_at) VALUES (?, ?, ?, ?, ?)"
  ).bind(uid, track.trackId, track.emoteId, matchesPlayed, now).run();
  const confirmed = await env.DB.prepare(
    "SELECT emote_id AS emoteId, claimed_at AS claimedAt FROM player_royale_emote_claims WHERE user_id = ? AND track_id = ? LIMIT 1"
  ).bind(uid, track.trackId).first();
  if (!confirmed || confirmed.emoteId !== track.emoteId) {
    throw royaleError("ROYALE_EMOTE_UNCONFIRMED", "The emote unlock could not be confirmed. Refresh and try again.", 503);
  }
  return {
    trackId: track.trackId,
    emoteId: track.emoteId,
    emoteName: track.emoteName,
    verifiedMatchesPlayed: matchesPlayed,
    requiredMatches: track.requiredMatches,
    claimedAt: Number(confirmed.claimedAt) || now,
    alreadyClaimed: false
  };
}

export async function equipRoyaleEmote(env, uid, body) {
  if (!env?.DB) throw royaleError("DATABASE_UNAVAILABLE", "Royale emotes are not configured.", 503);
  const track = ROYALE_EMOTE_TRACKS.find((entry) => entry.emoteId === body?.emoteId);
  if (!track) throw royaleError("INVALID_ROYALE_EMOTE", "Choose a valid Royale emote.");
  const slot = Number(body?.slot);
  if (!Number.isInteger(slot) || slot < 1 || slot > 4) {
    throw royaleError("INVALID_ROYALE_EMOTE_SLOT", "Choose an emote slot from 1 to 4.");
  }
  const claimed = await env.DB.prepare(
    "SELECT 1 AS owned FROM player_royale_emote_claims WHERE user_id = ? AND emote_id = ? LIMIT 1"
  ).bind(uid, track.emoteId).first();
  if (!claimed) throw royaleError("ROYALE_EMOTE_NOT_OWNED", "Unlock this emote before equipping it.", 403);
  const duplicate = await env.DB.prepare(
    "SELECT slot FROM player_equipped_royale_emote_slots WHERE user_id = ? AND emote_id = ? LIMIT 1"
  ).bind(uid, track.emoteId).first();
  if (duplicate && Number(duplicate.slot) !== slot) {
    throw royaleError("ROYALE_EMOTE_ALREADY_SLOTTED", "This emote is already assigned to another slot.", 409);
  }
  const now = Math.floor(Date.now() / 1000);
  await env.DB.prepare(
    "INSERT INTO player_equipped_royale_emote_slots (user_id, slot, emote_id, equipped_at) VALUES (?, ?, ?, ?) ON CONFLICT(user_id, slot) DO UPDATE SET emote_id = excluded.emote_id, equipped_at = excluded.equipped_at"
  ).bind(uid, slot, track.emoteId, now).run();
  const equipped = await env.DB.prepare(
    "SELECT slot, emote_id AS emoteId, equipped_at AS equippedAt FROM player_equipped_royale_emote_slots WHERE user_id = ? AND slot = ? LIMIT 1"
  ).bind(uid, slot).first();
  if (equipped?.emoteId !== track.emoteId) {
    throw royaleError("ROYALE_EMOTE_EQUIP_UNCONFIRMED", "The equipped emote could not be confirmed. Refresh and try again.", 503);
  }
  return { slot, emoteId: track.emoteId, equippedAt: Number(equipped.equippedAt) || now };
}
