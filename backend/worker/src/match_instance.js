import { WORLD_LIMIT, PLAYER_COLLISION_RADIUS, BASE_PLAYER_GROUND_Y, isWorldPositionBlocked, isWorldPositionBlockedAtHeight, isBuildingDoorBlockedAtHeight, isWorldPositionSafe, getWorldGroundHeight } from "./world_collision.js";
import { deleteLiveKitTeamRoom, removeLiveKitParticipant } from "./voice.js";
import { CHARACTER_SKILLS, activateCharacterSkill, absorbShieldDamage } from "./character_skills.js";
import { masteryXpForVerifiedMatch } from "./character_mastery.js";
import { GAME_ITEMS, addInventoryItem, consumeInventoryItem, createPlayerInventory, equipInventoryItem, getPublicEquipment, publicInventory, splitInventoryForLoot, transferInventoryContents } from "./game_items.js";
import { ARC_TOOL, WEAPONS, normalizeCombatMessage, findArcToolTarget } from "./combat_rules.js";
import { STORM_DAMAGE_PER_TICK, STORM_TICK_MS, getStormState, isOutsideStorm } from "./storm_rules.js";
import { ENERGY_WALL, createEnergyWall, damageEnergyWall, findEnergyWallOnSegment, isEnergyWallActive, isEnergyWallBlocked } from "./energy_wall_rules.js";

const MAX_PLAYERS = 50;
const GRANT_TTL_MAX_MS = 2 * 60 * 1000;
const PLAYER_RECONNECT_GRACE_MS = 90_000;
const MAX_PLAYER_RECONNECTS = 5;
const RESERVED_INSTANCE_TTL_MS = 5 * 60 * 1000;
const MATCH_RESULTS_RETENTION_MS = 24 * 60 * 60 * 1000;
const PLAYER_SPEED = 5.5;
const JUMP_SPEED = 5.2;
const WORLD_GRAVITY = 9.8;
const STEP_UP_LIMIT = 0.48;
const MIN_INPUT_INTERVAL_MS = 20;
const MAX_MESSAGE_BYTES = 2048;
const MAX_HEALTH = 200;
const MAX_MP = 200;
const MP_TO_HP_RATE = 0.5;
const MAX_DAMAGE_PER_EVENT = 100;
const MAX_LOOT_DROPS = 30;
const BASE_WORLD_LOOT_DROPS = 24;
const LOOT_PICKUP_RADIUS = 4.5;
const LOOT_SPAWN_MIN_SPACING = 16;
const LOOT_CONTENTS = [
  ["field_kit", 1], ["armor_plate", 1], ["pulse_carbine", 1], ["pulse_cell", 36],
  ["field_kit", 2], ["armor_plate", 1], ["nova_repeater", 1], ["nova_charge", 18],
  ["vehicle_repair_kit", 1], ["barrier_pod", 1], ["pulse_cell", 42], ["field_kit", 1],
  ["pulse_carbine", 1], ["armor_plate", 1], ["nova_charge", 24], ["barrier_pod", 1],
  ["nova_repeater", 1], ["field_kit", 1], ["pulse_cell", 30], ["energy_cell", 16],
  ["barrier_pod", 1], ["pulse_carbine", 1], ["nova_charge", 20], ["armor_plate", 1]
];

function buildLootSeeds() {
  const candidates = [];
  for (let x = -96; x <= 96; x += 12) {
    for (let z = -96; z <= 96; z += 12) {
      if (isWorldPositionSafe(x, z, 1.0)) candidates.push({ x, z });
    }
  }
  const selected = [];
  const target = Math.min(BASE_WORLD_LOOT_DROPS, candidates.length);
  for (let slot = 0; slot < target; slot++) {
    const centerIndex = Math.floor(slot * (candidates.length - 1) / Math.max(1, target - 1));
    let chosen = null;
    for (let offset = 0; offset < candidates.length; offset++) {
      const index = (centerIndex + offset) % candidates.length;
      const candidate = candidates[index];
      if (selected.every((entry) => Math.hypot(entry.x - candidate.x, entry.z - candidate.z) >= LOOT_SPAWN_MIN_SPACING)) {
        chosen = candidate;
        break;
      }
    }
    if (!chosen) continue;
    selected.push(chosen);
  }
  return selected.map((point, index) => {
    const [itemId, amount] = LOOT_CONTENTS[index % LOOT_CONTENTS.length];
    return {
      dropId: "loot_" + String(index + 1).padStart(2, "0"),
      itemId,
      amount,
      position: { x: point.x, y: 0.25, z: point.z },
      claimed: false,
      createdAt: 0
    };
  });
}

// Fixed indoor supply points match the walkable ground floors in the Greenfall
// residence and Rustyard garage. The server owns these IDs, items and positions.
const BUILDING_LOOT_SEEDS = [
  { dropId: "loot_25", itemId: "pulse_cell", amount: 36, position: { x: -4.3, y: 0.25, z: 65.9 }, claimed: false, createdAt: 0 },
  { dropId: "loot_26", itemId: "field_kit", amount: 1, position: { x: -1.5, y: 0.25, z: 65.7 }, claimed: false, createdAt: 0 },
  { dropId: "loot_27", itemId: "barrier_pod", amount: 1, position: { x: -4.2, y: 0.25, z: 72.1 }, claimed: false, createdAt: 0 },
  { dropId: "loot_28", itemId: "energy_cell", amount: 24, position: { x: 66.0, y: 0.25, z: -65.5 }, claimed: false, createdAt: 0 },
  { dropId: "loot_29", itemId: "armor_plate", amount: 1, position: { x: 75.0, y: 0.25, z: -72.5 }, claimed: false, createdAt: 0 },
  { dropId: "loot_30", itemId: "nova_repeater", amount: 1, position: { x: 75.0, y: 0.25, z: -65.5 }, claimed: false, createdAt: 0 }
];
const LOOT_SEEDS = [...buildLootSeeds(), ...BUILDING_LOOT_SEEDS];
const AIRDROP_SCHEDULE = [
  { id: "loot_90", atMs: 120_000, seedIndex: 3, itemId: "nova_repeater", amount: 1 },
  { id: "loot_91", atMs: 300_000, seedIndex: 11, itemId: "pulse_carbine", amount: 1 },
  { id: "loot_92", atMs: 450_000, seedIndex: 19, itemId: "barrier_pod", amount: 2 }
];
const AIRDROP_AIRCRAFT_DURATION_MS = 12_000;
const AIRDROP_RELEASE_AFTER_MS = 6_000;
const AIRDROP_LANDING_AFTER_MS = 18_000;
const AIRDROP_ALTITUDE = 32;
const AIRDROP_FLIGHT_HALF_LENGTH = 42;
const MAX_VEHICLES = 8;
const VEHICLE_INTERACT_RADIUS = 7.0;
const VEHICLE_COLLISION_RADIUS = 1.9;
const VEHICLE_MAX_FORWARD_SPEED = 12.0;
const VEHICLE_MAX_REVERSE_SPEED = 4.5;
const VEHICLE_ACCELERATION = 8.5;
const VEHICLE_BRAKE_RATE = 15.0;
const VEHICLE_STEER_RATE = 1.5;
const VEHICLE_MAX_HEALTH = 300;
const VEHICLE_REPAIR_AMOUNT = 125;
const VEHICLE_REPAIR_RADIUS = 6.0;
const VEHICLE_REPAIR_COOLDOWN_MS = 1500;
const BUILDING_INTERACTION_COOLDOWN_MS = 450;
const EMOTE_ACTION_COOLDOWN_MS = 3500;
const ROYALE_EMOTE_IDS = new Set(["royale_lucky_wave", "royale_diamond_salute"]);
const BUILDING_DOORS = {
  greenfall_house: { x: -3, z: 74, radius: 6.5 },
  rustyard_garage: { x: 70, z: -62, radius: 8.0 }
};

function buildVehicleSeeds() {
  const candidates = [];
  for (let x = -90; x <= 90; x += 15) {
    for (let z = -90; z <= 90; z += 15) {
      if (isWorldPositionSafe(x, z, VEHICLE_COLLISION_RADIUS)) candidates.push({ x, z });
    }
  }
  const selected = [];
  const target = Math.min(MAX_VEHICLES, candidates.length);
  for (let slot = 0; slot < target; slot++) {
    const centerIndex = Math.floor(slot * (candidates.length - 1) / Math.max(1, target - 1));
    let chosen = null;
    for (let offset = 0; offset < candidates.length; offset++) {
      const candidate = candidates[(centerIndex + offset) % candidates.length];
      if (selected.every((entry) => Math.hypot(entry.x - candidate.x, entry.z - candidate.z) >= 28)) {
        chosen = candidate;
        break;
      }
    }
    if (chosen) selected.push(chosen);
  }
  return selected.map((position, index) => ({
    vehicleId: (index % 2 === 0 ? "rover_" : "buggy_") + String(Math.floor(index / 2) + 1).padStart(2, "0"),
    vehicleType: index % 2 === 0 ? "trail_rover" : "sand_buggy",
    position: { x: position.x, y: 1.0, z: position.z },
    rotationY: index % 4 * Math.PI / 2
  }));
}

const VEHICLE_SEEDS = buildVehicleSeeds();

function publicVehicle(vehicle) {
  return {
    vehicleId: vehicle.vehicleId,
    vehicleType: vehicle.vehicleType,
    position: vehicle.position,
    rotationY: vehicle.rotationY,
    speed: Number.isFinite(vehicle.speed) ? vehicle.speed : 0,
    health: Number.isFinite(vehicle.health) ? Math.max(0, Math.min(VEHICLE_MAX_HEALTH, vehicle.health)) : VEHICLE_MAX_HEALTH,
    maxHealth: VEHICLE_MAX_HEALTH,
    destroyed: vehicle.destroyed === true,
    headlights: vehicle.headlights === true,
    brakeLights: vehicle.brakeLights === true,
    reverseLights: vehicle.reverseLights === true,
    steer: Number.isFinite(vehicle.steer) ? Math.max(-1, Math.min(1, vehicle.steer)) : 0,
    driverRef: vehicle.driverRef || "",
    passengerRef: vehicle.passengerRef || "",
    seatCount: 2
  };
}

function stepVehicleMotion(vehicle, steer, throttle, elapsedSeconds) {
  const dt = Math.max(0, Math.min(0.1, isFiniteNumber(elapsedSeconds) ? elapsedSeconds : 0));
  let speed = isFiniteNumber(vehicle.speed) ? vehicle.speed : 0;
  if (Math.abs(throttle) > 0.04) {
    speed += throttle * VEHICLE_ACCELERATION * dt;
  } else {
    speed = Math.sign(speed) * Math.max(0, Math.abs(speed) - VEHICLE_BRAKE_RATE * dt);
  }
  speed = Math.max(-VEHICLE_MAX_REVERSE_SPEED, Math.min(VEHICLE_MAX_FORWARD_SPEED, speed));
  if (Math.abs(speed) < 0.035) speed = 0;
  const steerScale = Math.min(1, Math.abs(speed) / 2.2);
  let yaw = vehicle.rotationY - steer * VEHICLE_STEER_RATE * steerScale * (speed < 0 ? -1 : 1) * dt;
  yaw = Math.atan2(Math.sin(yaw), Math.cos(yaw));
  const distance = speed * dt;
  const deltaX = -Math.sin(yaw) * distance;
  const deltaZ = -Math.cos(yaw) * distance;
  const steps = Math.max(1, Math.ceil(Math.hypot(deltaX, deltaZ) / 0.35));
  let x = vehicle.position.x;
  let z = vehicle.position.z;
  let blocked = false;
  for (let index = 0; index < steps; index++) {
    const nextX = x + deltaX / steps;
    const nextZ = z + deltaZ / steps;
    if (!isWorldPositionSafe(nextX, nextZ, VEHICLE_COLLISION_RADIUS)) {
      blocked = true;
      speed = 0;
      break;
    }
    x = nextX;
    z = nextZ;
  }
  return {
    position: { x, y: vehicle.position.y, z },
    rotationY: yaw,
    speed,
    blocked
  };
}

function json(body, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: {
      "content-type": "application/json; charset=utf-8",
      "cache-control": "no-store",
      "x-content-type-options": "nosniff"
    }
  });
}

function validText(value, min, max) {
  return typeof value === "string" && value.length >= min && value.length <= max;
}

function isFiniteNumber(value) {
  return typeof value === "number" && Number.isFinite(value);
}

function validSpawn(spawn) {
  if (!spawn || typeof spawn !== "object") return false;
  if (!validText(spawn.zoneId, 1, 32)) return false;
  const p = spawn.position;
  return !!p && typeof p === "object"
    && isFiniteNumber(p.x) && isFiniteNumber(p.y) && p.y >= 0 && p.y <= 20
    && isFiniteNumber(p.z) && isFiniteNumber(spawn.rotationY)
    && isWorldPositionSafe(p.x, p.z);
}

export function normalizeMovementInput(payload) {
  if (!payload || typeof payload !== "object" || payload.type !== "input") return null;
  if (!Number.isSafeInteger(payload.seq) || payload.seq < 1) return null;
  if (!isFiniteNumber(payload.moveX) || !isFiniteNumber(payload.moveZ)) return null;
  if (Math.abs(payload.moveX) > 1 || Math.abs(payload.moveZ) > 1) return null;

  let moveX = payload.moveX;
  let moveZ = payload.moveZ;
  const magnitude = Math.hypot(moveX, moveZ);
  if (magnitude > 1) {
    moveX /= magnitude;
    moveZ /= magnitude;
  }

  const yaw = payload.yaw === undefined ? 0 : payload.yaw;
  if (!isFiniteNumber(yaw) || Math.abs(yaw) > Math.PI * 100) return null;
  if (payload.jump !== undefined && typeof payload.jump !== "boolean") return null;
  return { seq: payload.seq, moveX, moveZ, yaw, jump: payload.jump === true };
}

function moveAxisWithCollision(position, amount, axis, walls = [], now = Date.now(), worldY = BASE_PLAYER_GROUND_Y, buildingStates = {}) {
  const maxCoordinate = WORLD_LIMIT - PLAYER_COLLISION_RADIUS;
  const delta = Math.max(-maxCoordinate * 2, Math.min(maxCoordinate * 2, amount));
  const stepCount = Math.max(1, Math.ceil(Math.abs(delta) / 0.1));
  const increment = delta / stepCount;
  let coordinate = position[axis];

  for (let index = 0; index < stepCount; index++) {
    const next = Math.max(-maxCoordinate, Math.min(maxCoordinate, coordinate + increment));
    const candidateX = axis === "x" ? next : position.x;
    const candidateZ = axis === "z" ? next : position.z;
    if (isWorldPositionBlockedAtHeight(candidateX, worldY, candidateZ)
      || isBuildingDoorBlockedAtHeight(candidateX, worldY, candidateZ, buildingStates)
      || isEnergyWallBlocked(candidateX, candidateZ, PLAYER_COLLISION_RADIUS, walls, now)) break;
    coordinate = next;
  }
  return coordinate;
}

export function stepPlayerPosition(position, input, elapsedSeconds, speedMultiplier = 1, walls = [], now = Date.now(), worldY = BASE_PLAYER_GROUND_Y, buildingStates = {}) {
  const dt = Math.max(0, Math.min(0.1, isFiniteNumber(elapsedSeconds) ? elapsedSeconds : 0));
  const safeMultiplier = isFiniteNumber(speedMultiplier) ? Math.max(0.5, Math.min(2.5, speedMultiplier)) : 1;
  const deltaX = input.moveX * PLAYER_SPEED * safeMultiplier * dt;
  const deltaZ = input.moveZ * PLAYER_SPEED * safeMultiplier * dt;
  // Resolve axes separately so a blocked direction can still slide along a wall.
  const nextX = moveAxisWithCollision(position, deltaX, "x", walls, now, worldY, buildingStates);
  const afterX = { x: nextX, y: position.y, z: position.z };
  const nextZ = moveAxisWithCollision(afterX, deltaZ, "z", walls, now, worldY, buildingStates);
  return { x: nextX, y: position.y, z: nextZ };
}

// The greybox uses a flat ground plane. groundY is fixed from the trusted spawn;
// the client can request a jump but cannot submit a vertical position or velocity.
// MP is a reserve that restores missing HP at a steady, intentionally modest rate.
export function convertMPToHealth(health, mp, elapsedSeconds) {
  const dt = Math.max(0, Math.min(0.1, isFiniteNumber(elapsedSeconds) ? elapsedSeconds : 0));
  const safeHealth = isFiniteNumber(health) ? Math.max(0, Math.min(MAX_HEALTH, health)) : MAX_HEALTH;
  const safeMP = isFiniteNumber(mp) ? Math.max(0, Math.min(MAX_MP, mp)) : 0;
  if (safeHealth >= MAX_HEALTH || safeMP <= 0 || dt <= 0) {
    return { health: safeHealth, mp: safeMP, converted: 0 };
  }
  const converted = Math.round(Math.min(safeMP, MP_TO_HP_RATE * dt, MAX_HEALTH - safeHealth) * 100) / 100;
  return {
    health: Math.min(MAX_HEALTH, safeHealth + converted),
    mp: Math.max(0, safeMP - converted),
    converted
  };
}

export function stepPlayerPhysics(position, input, elapsedSeconds, verticalState = {}, movementModifiers = {}, walls = [], now = Date.now(), buildingStates = {}) {
  const dt = Math.max(0, Math.min(0.1, isFiniteNumber(elapsedSeconds) ? elapsedSeconds : 0));
  const savedGroundY = isFiniteNumber(verticalState.groundY)
    ? verticalState.groundY
    : getWorldGroundHeight(position.x, position.z, BASE_PLAYER_GROUND_Y);
  let verticalVelocity = isFiniteNumber(verticalState.verticalVelocity) ? verticalState.verticalVelocity : 0;
  let grounded = verticalState.grounded !== false;
  const wasJumping = verticalState.previousJump === true;
  const jumpStarted = input.jump && !wasJumping && grounded;
  if (jumpStarted) {
    const jumpMultiplier = isFiniteNumber(movementModifiers.jumpMultiplier) ? Math.max(0.75, Math.min(2.0, movementModifiers.jumpMultiplier)) : 1;
    verticalVelocity = JUMP_SPEED * jumpMultiplier;
    grounded = false;
  }

  const horizontal = stepPlayerPosition(
    position, input, dt, movementModifiers.speedMultiplier || 1, walls, now, position.y, buildingStates
  );
  const targetGroundY = getWorldGroundHeight(horizontal.x, horizontal.z, savedGroundY);
  let y = position.y;

  if (grounded && !jumpStarted) {
    const rise = targetGroundY - position.y;
    // Follow the server-defined stair treads, but do not snap up onto the upper
    // floor from below. A lower target is a ledge and must be descended by gravity.
    if (rise >= -0.48 && rise <= STEP_UP_LIMIT) {
      y = targetGroundY;
      verticalVelocity = 0;
      grounded = true;
    } else {
      grounded = false;
      verticalVelocity = 0;
    }
  }

  if (!grounded) {
    verticalVelocity -= WORLD_GRAVITY * dt;
    y += verticalVelocity * dt;
    if (y <= targetGroundY) {
      y = targetGroundY;
      verticalVelocity = 0;
      grounded = true;
    }
  }

  return {
    position: { x: horizontal.x, y, z: horizontal.z },
    verticalVelocity,
    grounded,
    groundY: targetGroundY,
    previousJump: input.jump === true
  };
}

function publicPlayer(player) {
  return {
    playerRef: player.playerRef,
    teamIndex: player.teamIndex,
    teamPosition: player.teamPosition,
    position: player.position,
    rotationY: player.rotationY,
    vehicleId: player.vehicleId || "",
    vehicleSeat: player.vehicleSeat || "",
    connected: player.connected,
    kills: Number.isSafeInteger(player.kills) ? player.kills : 0,
    damageDealt: Number.isFinite(player.damageDealt) ? Math.max(0, player.damageDealt) : 0,
    health: Number.isFinite(player.health) ? player.health : MAX_HEALTH,
    maxHealth: MAX_HEALTH,
    mp: Number.isFinite(player.mp) ? player.mp : 0,
    maxMp: MAX_MP,
    eliminated: player.eliminated === true,
    lootCrate: player.lootCrate ? {
      crateId: player.lootCrate.crateId,
      position: player.lootCrate.position,
      itemCount: player.lootCrate.itemCount,
      createdAt: player.lootCrate.createdAt
    } : null,
    characterId: player.characterId || "kael_vanguard",
    petId: player.petId || "",
    shield: Number.isFinite(player.shield) ? player.shield : 0,
    masteryLevel: Number.isSafeInteger(player.masteryLevel) ? Math.max(1, Math.min(100, player.masteryLevel)) : 1,
    masteryXp: Number.isSafeInteger(player.masteryXp) ? Math.max(0, player.masteryXp) : 0,
    skillCooldownUntil: player.skillCooldownUntil || 0,
    skillActive: player.activeSkill && player.activeSkill.expiresAt > Date.now() ? player.activeSkill : null,
    equipment: getPublicEquipment(player.inventory),
    arcAmmo: Number.isSafeInteger(player.weaponAmmo?.arc_tool) ? player.weaponAmmo.arc_tool : (Number.isSafeInteger(player.arcAmmo) ? player.arcAmmo : ARC_TOOL.magazineSize),
    weaponAmmo: player.weaponAmmo && typeof player.weaponAmmo === "object" ? { ...player.weaponAmmo } : { arc_tool: ARC_TOOL.magazineSize, pulse_carbine: WEAPONS.pulse_carbine.magazine, nova_repeater: WEAPONS.nova_repeater.magazine },
    equippedWeapon: player.inventory?.equipped?.tool || "arc_tool",
    arcMagazineSize: ARC_TOOL.magazineSize,
    arcReloadingUntil: Number.isFinite(player.weaponReloadingUntil) && (player.inventory?.equipped?.tool || "arc_tool") === "arc_tool" ? player.weaponReloadingUntil : (Number.isFinite(player.arcReloadingUntil) ? player.arcReloadingUntil : 0)
  };
}

export class MatchInstance {
  constructor(state, env) {
    this.state = state;
    this.env = env;
    this.storage = state.storage;
  }

  async fetch(request) {
    const url = new URL(request.url);
    if (request.method === "POST" && url.pathname === "/authorize") {
      return this.authorize(request);
    }
    if (request.method === "POST" && url.pathname === "/voice/eligibility") {
      return this.checkVoiceEligibility(request);
    }
    if (request.method === "GET" && url.pathname === "/health") {
      const meta = await this.storage.get("meta");
      const players = await this.storage.list({ prefix: "player:", limit: MAX_PLAYERS });
      return json({
        ok: true,
        matchId: meta?.matchId || null,
        runtimeStatus: meta?.runtimeStatus || "reserved",
        playerCount: players.size,
        onlineCount: [...players.values()].filter((player) => player.connected).length
      });
    }
    const connectPath = /^\/v1\/instances\/[A-Za-z0-9_-]{3,48}\/connect$/.test(url.pathname);
    if (request.method === "GET" && connectPath
      && (request.headers.get("upgrade") || "").toLowerCase() === "websocket") {
      return this.connect(url);
    }
    return json({ ok: false, code: "NOT_FOUND" }, 404);
  }

  async checkVoiceEligibility(request) {
    let body;
    try {
      const raw = await request.text();
      if (new TextEncoder().encode(raw).length > 1024) return json({ ok: false, eligible: false }, 413);
      body = JSON.parse(raw);
    } catch {
      return json({ ok: false, eligible: false }, 400);
    }
    const userId = body?.userId;
    const matchId = body?.matchId;
    const teamId = body?.teamId;
    if (!validText(userId, 1, 128) || !/^zs_[A-Za-z0-9]{10,30}$/.test(matchId || "")
      || !/^zs_[A-Za-z0-9]{10,30}_team_\d{2}$/.test(teamId || "")
      || !teamId.startsWith(matchId + "_team_")) {
      return json({ ok: false, eligible: false }, 400);
    }
    const meta = await this.storage.get("meta");
    if (!meta || meta.matchId !== matchId || meta.runtimeStatus !== "active" || meta.matchResults) {
      return json({ ok: true, eligible: false }, 200);
    }
    const player = await this.storage.get("player:" + userId);
    const eligible = !!player && player.connected === true && player.eliminated !== true
      && player.teamId === teamId;
    return json({ ok: true, eligible }, 200);
  }

  async authorize(request) {
    let body;
    try {
      const raw = await request.text();
      if (new TextEncoder().encode(raw).length > 4096) return json({ ok: false, code: "BODY_TOO_LARGE" }, 413);
      body = JSON.parse(raw);
    } catch {
      return json({ ok: false, code: "INVALID_JSON" }, 400);
    }

    const {
      grantHash, playerId, playerRef, matchId, instanceId, ticketId,
      characterId, petId = "", team, spawn, expiresAt
    } = body || {};
    if (!["kael_vanguard", "nyra_flux", "orion_spark"].includes(characterId)
      || (petId !== "" && !["emberling", "holo_fox", "skyfinch"].includes(petId))
      || !validText(grantHash, 40, 64) || !/^[A-Za-z0-9_-]+$/.test(grantHash)
      || !validText(playerId, 1, 128) || !validText(playerRef, 3, 32)
      || !/^zs_[A-Za-z0-9]{10,30}$/.test(matchId || "")
      || !/^zsi_[A-Za-z0-9]{10,30}$/.test(instanceId || "")
      || !validText(ticketId, 8, 64)
      || !team || typeof team !== "object"
      || !validText(team.teamId, 8, 128)
      || !Number.isSafeInteger(team.teamIndex) || team.teamIndex < 1
      || !Number.isSafeInteger(team.teamPosition) || team.teamPosition < 1
      || !Number.isSafeInteger(team.teamSize) || team.teamSize < 1 || team.teamSize > 4
      || !Number.isSafeInteger(team.teamCapacity) || team.teamCapacity < 1 || team.teamCapacity > 4
      || team.teamPosition > team.teamSize || team.teamSize > team.teamCapacity
      || !validSpawn(spawn)
      || !Number.isSafeInteger(expiresAt) || expiresAt <= Date.now()
      || expiresAt > Date.now() + GRANT_TTL_MAX_MS + 5000) {
      return json({ ok: false, code: "INVALID_AUTHORIZATION" }, 400);
    }

    // Load mastery from the verified D1 match ledger. Never accept a level from
    // the authorization request; missing/unmigrated data safely defaults to level 1.
    let masteryLevel = 1;
    let masteryXp = 0;
    if (this.env.DB) {
      try {
        const mastery = await this.env.DB.prepare(
          "SELECT COALESCE(SUM(xp_earned), 0) AS totalXp FROM player_character_mastery_matches WHERE user_id = ? AND character_id = ?"
        ).bind(playerId, characterId).first();
        const totalXp = Number(mastery?.totalXp) || 0;
        if (Number.isSafeInteger(totalXp) && totalXp >= 0) {
          masteryXp = totalXp;
          masteryLevel = Math.min(100, Math.floor(totalXp / 500) + 1);
        }
      } catch {
        // Migration may not yet be applied. Do not block matchmaking.
      }
    }

    const grantKey = "grant:" + grantHash;
    const result = await this.storage.transaction(async (txn) => {
      const existingMeta = await txn.get("meta");
      if (existingMeta && (existingMeta.matchId !== matchId || existingMeta.instanceId !== instanceId)) return "INSTANCE_CONFLICT";
      if (existingMeta && ["results", "abandoned", "archived", "expired"].includes(existingMeta.runtimeStatus)) return "MATCH_CLOSED";
      const existingGrant = await txn.get(grantKey);
      if (existingGrant) return "GRANT_EXISTS";
      const player = await txn.get("player:" + playerId);
      if (player && player.connected !== true) {
        if ((Number.isSafeInteger(player.reconnectCount) ? player.reconnectCount : 0) >= MAX_PLAYER_RECONNECTS) return "RECONNECT_LIMIT_REACHED";
        const reconnectUntil = Number.isSafeInteger(player.reconnectUntil)
          ? player.reconnectUntil
          : (Number.isFinite(player.lastSeenAt) ? player.lastSeenAt + PLAYER_RECONNECT_GRACE_MS : null);
        if (reconnectUntil !== null && reconnectUntil <= Date.now()) return "RECONNECT_EXPIRED";
      }
      const pendingKey = "pending:" + playerId;
      const previousPending = await txn.get(pendingKey);
      if (previousPending?.grantHash) {
        await txn.delete("grant:" + previousPending.grantHash);
      }
      const roster = await txn.list({ prefix: "player:", limit: MAX_PLAYERS + 1 });
      if (!player && roster.size >= MAX_PLAYERS) return "INSTANCE_FULL";

      if (!existingMeta) {
        await txn.put("meta", {
          matchId,
          instanceId,
          mapId: "veyra_island",
          mapVersion: "greybox-220-v1",
          runtimeStatus: "reserved",
          createdAt: Date.now()
        });
      }
      await txn.put(grantKey, {
        playerId,
        playerRef,
        matchId,
        instanceId,
        ticketId,
        characterId,
        masteryLevel,
        masteryXp,
        team,
        spawn,
        expiresAt,
        createdAt: Date.now()
      });
      await txn.put(pendingKey, { grantHash, expiresAt });
      return "OK";
    });

    if (result !== "OK") {
      return json({ ok: false, code: result }, 409);
    }
    const reservedMeta = await this.storage.get("meta");
    if (reservedMeta?.runtimeStatus === "reserved" && !reservedMeta.startedAt) {
      const reservedUntil = (Number.isFinite(reservedMeta.createdAt) ? reservedMeta.createdAt : Date.now())
        + RESERVED_INSTANCE_TTL_MS;
      const currentAlarm = await this.storage.getAlarm();
      if (!Number.isFinite(currentAlarm) || currentAlarm > reservedUntil) {
        await this.storage.setAlarm(reservedUntil);
      }
    }
    return json({ ok: true, authorized: true, expiresAt });
  }

  async claimShopItemsForMatch(userId, matchId) {
    const db = this.env.DB;
    if (!db || typeof userId !== "string" || typeof matchId !== "string") return [];
    const existing = await db.prepare(
      "SELECT item_id AS itemId, quantity FROM player_match_item_grants WHERE user_id = ? AND match_id = ? ORDER BY item_id"
    ).bind(userId, matchId).all();
    if ((existing.results || []).length > 0) return existing.results;

    const owned = await db.prepare(
      "SELECT item_id AS itemId, quantity FROM player_item_inventory WHERE user_id = ? AND quantity > 0 ORDER BY item_id"
    ).bind(userId).all();
    const statements = [];
    for (const row of (owned.results || [])) {
      const itemId = String(row.itemId || "");
      const definition = GAME_ITEMS[itemId];
      const quantity = Number(row.quantity);
      // Only items understood by the authoritative match inventory can enter a match.
      if (!definition || itemId === "arc_tool" || !Number.isSafeInteger(quantity) || quantity < 1) continue;
      const grantQuantity = Math.min(quantity, definition.maxStack);
      statements.push(db.prepare(
        "UPDATE player_item_inventory SET quantity = quantity - ?, updated_at = ? WHERE user_id = ? AND item_id = ? AND quantity >= ? AND NOT EXISTS (SELECT 1 FROM player_match_item_grants WHERE user_id = ? AND match_id = ? AND item_id = ?)"
      ).bind(grantQuantity, Date.now(), userId, itemId, grantQuantity, userId, matchId, itemId));
      statements.push(db.prepare(
        "INSERT INTO player_match_item_grants (user_id, match_id, item_id, quantity, created_at) SELECT ?, ?, ?, ?, ? WHERE changes() = 1 ON CONFLICT(user_id, match_id, item_id) DO NOTHING"
      ).bind(userId, matchId, itemId, grantQuantity, Date.now()));
    }
    if (statements.length > 0) await db.batch(statements);
    const claimed = await db.prepare(
      "SELECT item_id AS itemId, quantity FROM player_match_item_grants WHERE user_id = ? AND match_id = ? ORDER BY item_id"
    ).bind(userId, matchId).all();
    return claimed.results || [];
  }

  async connect(url) {
    const grant = url.searchParams.get("grant") || "";
    if (!/^[A-Za-z0-9_-]{40,64}$/.test(grant)) {
      return json({ ok: false, code: "CONNECTION_GRANT_REQUIRED" }, 401);
    }
    const digest = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(grant));
    const bytes = new Uint8Array(digest);
    let binary = "";
    for (const byte of bytes) binary += String.fromCharCode(byte);
    const grantHash = btoa(binary).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/g, "");
    const grantKey = "grant:" + grantHash;

    const reservation = await this.storage.transaction(async (txn) => {
      const entry = await txn.get(grantKey);
      if (!entry || entry.expiresAt <= Date.now()) {
        if (entry) await txn.delete(grantKey);
        return null;
      }
      const meta = await txn.get("meta");
      if (!meta || meta.matchId !== entry.matchId || meta.instanceId !== entry.instanceId) return null;
      if (["results", "abandoned", "archived", "expired"].includes(meta.runtimeStatus)) {
        await txn.delete(grantKey);
        const pending = await txn.get("pending:" + entry.playerId);
        if (pending?.grantHash === grantHash) await txn.delete("pending:" + entry.playerId);
        return { rejected: "MATCH_CLOSED" };
      }
      const existing = await txn.get("player:" + entry.playerId);
      if (existing && existing.connected !== true) {
        if ((Number.isSafeInteger(existing.reconnectCount) ? existing.reconnectCount : 0) >= MAX_PLAYER_RECONNECTS) {
          await txn.delete(grantKey);
          const pending = await txn.get("pending:" + entry.playerId);
          if (pending?.grantHash === grantHash) await txn.delete("pending:" + entry.playerId);
          return { rejected: "RECONNECT_LIMIT_REACHED" };
        }
        const reconnectUntil = Number.isSafeInteger(existing.reconnectUntil)
          ? existing.reconnectUntil
          : (Number.isFinite(existing.lastSeenAt) ? existing.lastSeenAt + PLAYER_RECONNECT_GRACE_MS : null);
        if (reconnectUntil !== null && reconnectUntil <= Date.now()) {
          await txn.delete(grantKey);
          const pending = await txn.get("pending:" + entry.playerId);
          if (pending?.grantHash === grantHash) await txn.delete("pending:" + entry.playerId);
          return { rejected: "RECONNECT_EXPIRED" };
        }
      }
      const roster = await txn.list({ prefix: "player:", limit: MAX_PLAYERS + 1 });
      if (!existing && roster.size >= MAX_PLAYERS) return null;
      await txn.delete(grantKey);
      const pendingKey = "pending:" + entry.playerId;
      const pending = await txn.get(pendingKey);
      if (pending?.grantHash === grantHash) await txn.delete(pendingKey);

      const initialPosition = existing?.position || entry.spawn.position;
      const connectionId = crypto.randomUUID();
      const player = {
        playerId: entry.playerId,
        connectionId,
        playerRef: entry.playerRef,
        ticketId: entry.ticketId,
        masteryLevel: Number.isSafeInteger(entry.masteryLevel) ? Math.max(1, Math.min(100, entry.masteryLevel)) : 1,
        masteryXp: Number.isSafeInteger(entry.masteryXp) ? Math.max(0, entry.masteryXp) : 0,
        characterId: existing?.characterId || entry.characterId || "kael_vanguard",
        petId: existing?.petId ?? entry.petId ?? "",
        teamId: entry.team.teamId,
        teamIndex: entry.team.teamIndex,
        teamPosition: entry.team.teamPosition,
        spawnZoneId: entry.spawn.zoneId,
        position: initialPosition,
        vehicleId: "",
        vehicleSeat: "",
        health: existing?.health ?? MAX_HEALTH,
        mp: existing?.mp ?? 0,
        eliminated: existing?.eliminated ?? false,
        kills: Number.isSafeInteger(existing?.kills) ? existing.kills : 0,
        damageDealt: Number.isFinite(existing?.damageDealt) ? existing.damageDealt : 0,
        lootCrate: existing?.lootCrate ?? null,
        inventory: createPlayerInventory(existing?.inventory),
        shopItemsProvisioned: existing?.shopItemsProvisioned === true,
        arcAmmo: Number.isSafeInteger(existing?.arcAmmo) ? existing.arcAmmo : ARC_TOOL.magazineSize,
        arcReloadingUntil: Number.isFinite(existing?.arcReloadingUntil) ? existing.arcReloadingUntil : 0,
        lastCombatAt: Number.isFinite(existing?.lastCombatAt) ? existing.lastCombatAt : 0,
        lastCombatSeq: Number.isSafeInteger(existing?.lastCombatSeq) ? existing.lastCombatSeq : 0,
        groundY: existing?.groundY ?? entry.spawn.position.y,
        verticalVelocity: existing?.verticalVelocity ?? 0,
        grounded: existing?.grounded ?? true,
        previousJump: false,
        rotationY: existing?.rotationY ?? entry.spawn.rotationY,
        connected: true,
        disconnectedAt: null,
        reconnectUntil: null,
        reconnectCount: Number.isSafeInteger(existing?.reconnectCount)
          ? existing.reconnectCount + (existing && existing.connected !== true ? 1 : 0)
          : (existing && existing.connected !== true ? 1 : 0),
        joinedAt: existing?.joinedAt || Date.now(),
        lastSeenAt: Date.now(),
        lastInputSeq: 0,
        lastMessageAt: 0,
        lastInputAt: Date.now(),
        lastSimulatedAt: Date.now(),
        input: { moveX: 0, moveZ: 0, yaw: existing?.rotationY ?? entry.spawn.rotationY, jump: false }
      };
      await txn.put("player:" + entry.playerId, player);
      const startedAt = Number.isFinite(meta.startedAt) ? meta.startedAt : Date.now();
      await txn.put("meta", { ...meta, runtimeStatus: "active", startedAt, stormLastTickAt: meta.stormLastTickAt || startedAt, lastActivityAt: Date.now() });
      return { player, meta };
    });

    if (reservation?.rejected) {
      return json({ ok: false, code: reservation.rejected },
        reservation.rejected === "RECONNECT_EXPIRED" ? 401 : 409);
    }
    if (!reservation) return json({ ok: false, code: "GRANT_INVALID_OR_USED" }, 401);

    // Purchased consumables are moved from the persistent account inventory into
    // this match exactly once. D1 grants are keyed by match and player so a
    // reconnect can safely retry if the Durable Object write was interrupted.
    if (!reservation.player.shopItemsProvisioned && this.env.DB) {
      try {
        const grants = await this.claimShopItemsForMatch(reservation.player.playerId, reservation.meta.matchId);
        const provisioned = await this.storage.transaction(async (txn) => {
          const key = "player:" + reservation.player.playerId;
          const current = await txn.get(key);
          if (!current || current.connectionId !== reservation.player.connectionId) return null;
          if (current.shopItemsProvisioned === true) return current;
          let inventory = createPlayerInventory(current.inventory);
          for (const grant of grants) {
            const itemId = String(grant.itemId || "");
            const amount = Number(grant.quantity);
            if (!GAME_ITEMS[itemId] || !Number.isSafeInteger(amount) || amount < 1) continue;
            const added = addInventoryItem(inventory, itemId, Math.min(amount, GAME_ITEMS[itemId].maxStack));
            // Never mark provisioning complete if even one purchased item cannot fit.
            // Throwing aborts the Durable Object transaction, so the player can retry
            // after making room instead of silently losing a purchased consumable.
            if (!added.ok) throw new Error("SHOP_INVENTORY_CAPACITY");
            inventory = added.inventory;
          }
          const updated = { ...current, inventory, shopItemsProvisioned: true };
          await txn.put(key, updated);
          return updated;
        });
        if (!provisioned) throw new Error("SHOP_PLAYER_CHANGED");
        reservation.player = provisioned;
      } catch {
        // Do not open a match with an uncertain shop grant. The grant ledger makes
        // retrying on a newly issued connection grant safe.
        return json({ ok: false, code: "SHOP_INVENTORY_SYNC_FAILED" }, 503);
      }
    }

    const pair = new WebSocketPair();
    const [client, server] = Object.values(pair);
    this.state.acceptWebSocket(server);
    server.serializeAttachment({
      playerId: reservation.player.playerId,
      playerRef: reservation.player.playerRef,
      ticketId: reservation.player.ticketId,
      connectionId: reservation.player.connectionId
    });

    // A fresh connection replaces an older socket for the same player.
    // The connectionId guard prevents an old close callback changing new presence.
    for (const existingSocket of this.state.getWebSockets()) {
      if (existingSocket === server) continue;
      const oldAttachment = existingSocket.deserializeAttachment();
      if (oldAttachment?.playerId === reservation.player.playerId
        && oldAttachment.connectionId !== reservation.player.connectionId) {
        try { existingSocket.close(4001, "Reconnected from another session"); } catch {}
      }
    }

    await this.storage.setAlarm(Date.now() + STORM_TICK_MS);
    const liveMeta = await this.storage.get("meta");
    const initialTime = Date.now();
    const storm = { ...getStormState(liveMeta?.startedAt || initialTime, initialTime), serverTime: initialTime };
    const airdrops = this.getAirdropStates(liveMeta, initialTime);
    const loot = await this.getLootSnapshot();
    const crates = await this.getLootCrateSnapshot();
    const vehicles = await this.getVehicleSnapshot();
    const energyWalls = await this.getEnergyWallSnapshot();
    const buildingStates = await this.getBuildingStateSnapshot();
    server.send(JSON.stringify({
      type: "welcome",
      matchId: reservation.meta.matchId,
      instanceId: reservation.meta.instanceId,
      mapId: reservation.meta.mapId,
      mapVersion: reservation.meta.mapVersion,
      player: publicPlayer(reservation.player),
      storm,
      airdrops,
      inventory: publicInventory(reservation.player.inventory),
      loot,
      crates,
      vehicles,
      buildingStates
    }));
    await this.broadcastSnapshot(reservation.meta.matchId);
    return new Response(null, { status: 101, webSocket: client });
  }

  async webSocketMessage(ws, message) {
    const attachment = ws.deserializeAttachment();
    if (!attachment || !validText(attachment.playerId, 1, 128)) return;
    const raw = typeof message === "string"
      ? message
      : message instanceof ArrayBuffer
        ? new TextDecoder().decode(message)
        : "";
    if (!raw || new TextEncoder().encode(raw).length > MAX_MESSAGE_BYTES) {
      ws.send(JSON.stringify({ type: "error", code: "INVALID_MESSAGE" }));
      return;
    }

    let payload;
    try { payload = JSON.parse(raw); } catch {
      ws.send(JSON.stringify({ type: "error", code: "INVALID_JSON" }));
      return;
    }

    if (payload?.type === "ping") {
      ws.send(JSON.stringify({ type: "pong", serverTime: Date.now() }));
      return;
    }
    if (payload?.type === "building_interact") {
      await this.handleBuildingInteraction(ws, attachment, payload);
      return;
    }
    if (payload?.type === "emote_play") {
      await this.handleEmoteAction(ws, attachment, payload);
      return;
    }
    if (payload?.type === "vehicle_enter" || payload?.type === "vehicle_exit") {
      await this.handleVehicleAction(ws, attachment, payload);
      return;
    }
    if (payload?.type === "vehicle_input") {
      await this.handleVehicleInput(ws, attachment, payload);
      return;
    }
    if (payload?.type === "vehicle_repair") {
      await this.handleVehicleRepair(ws, attachment, payload);
      return;
    }
    if (payload?.type === "vehicle_lights") {
      await this.handleVehicleLights(ws, attachment, payload);
      return;
    }
    if (payload?.type === "vehicle_horn") {
      await this.handleVehicleHorn(ws, attachment, payload);
      return;
    }
    if (payload?.type === "squad_ping") {
      await this.handleSquadPing(ws, attachment, payload);
      return;
    }
    if (payload?.type === "team_chat") {
      await this.handleTeamChat(ws, attachment, payload);
      return;
    }

    const combatMessage = normalizeCombatMessage(payload);
    if (combatMessage) {
      await this.handleCombatMessage(ws, attachment, combatMessage);
      return;
    }
    if (payload?.type === "character_select" || payload?.type === "skill_activate") {
      await this.handleCharacterMessage(ws, attachment, payload);
      return;
    }
    if (payload?.type === "loot_claim") {
      await this.handleLootClaim(ws, attachment, payload);
      return;
    }
    if (payload?.type === "crate_claim") {
      await this.handleCrateClaim(ws, attachment, payload);
      return;
    }
    if (payload?.type === "equip_item") {
      await this.handleEquipItem(ws, attachment, payload);
      return;
    }
    if (payload?.type === "use_item") {
      await this.handleUseItem(ws, attachment, payload);
      return;
    }
    if (payload?.type === "energy_wall_deploy") {
      await this.handleEnergyWallDeploy(ws, attachment);
      return;
    }

    const input = normalizeMovementInput(payload);
    if (!input) {
      ws.send(JSON.stringify({ type: "error", code: "INVALID_INPUT" }));
      return;
    }
    const now = Date.now();
    const result = await this.storage.transaction(async (txn) => {
      const playerKey = "player:" + attachment.playerId;
      const player = await txn.get(playerKey);
      if (!player || !player.connected || player.connectionId !== attachment.connectionId) {
        return { code: "PLAYER_NOT_ACTIVE" };
      }
      if (player.eliminated === true) return { code: "PLAYER_ELIMINATED" };
      if (player.vehicleId) return { code: "IN_VEHICLE" };
      const lastInputSeq = Number.isSafeInteger(player.lastInputSeq) ? player.lastInputSeq : 0;
      if (input.seq <= lastInputSeq) return { code: "STALE_INPUT" };
      if (player.lastMessageAt > 0 && now - player.lastMessageAt < MIN_INPUT_INTERVAL_MS) {
        return { code: "RATE_LIMITED" };
      }

      // The storage transaction serializes sequence validation and movement
      // updates. Advance the previous input using server time; ignore stale
      // input after 250 ms. Client coordinates and client delta are ignored.
      const simulatedAt = Number.isFinite(player.lastSimulatedAt) ? player.lastSimulatedAt : now;
      const elapsed = Math.min(0.1, Math.max(0, (now - simulatedAt) / 1000));
      const previousInputFresh = Number.isFinite(player.lastInputAt)
        && now - player.lastInputAt <= 250;
      const previousInput = previousInputFresh && player.input
        ? player.input
        : { moveX: 0, moveZ: 0, yaw: player.rotationY };
      const activeSkill = player.activeSkill && player.activeSkill.expiresAt > now ? player.activeSkill : null;
      let speedMultiplier = 1;
      let jumpMultiplier = 1;
      if (activeSkill) {
        if (["speed", "dash", "team_speed"].includes(activeSkill.type)) {
          speedMultiplier = activeSkill.type === "dash" ? 2.4 : activeSkill.value;
        } else if (activeSkill.type === "balanced") {
          speedMultiplier = activeSkill.value;
          jumpMultiplier = activeSkill.value;
        } else if (activeSkill.type === "jump") {
          jumpMultiplier = activeSkill.value;
        }
      }
      if (player.teamIndex && activeSkill?.type !== "team_speed") {
        const roster = await txn.list({ prefix: "player:", limit: MAX_PLAYERS });
        for (const teammate of roster.values()) {
          if (teammate.playerId === player.playerId || teammate.teamIndex !== player.teamIndex) continue;
          const aura = teammate.activeSkill;
          if (aura?.type !== "team_speed" || aura.expiresAt <= now) continue;
          const dx = teammate.position.x - player.position.x;
          const dz = teammate.position.z - player.position.z;
          if (dx * dx + dz * dz <= 18 * 18) speedMultiplier = Math.max(speedMultiplier, aura.value);
        }
      }
      const activeEnergyWalls = [...(await txn.list({ prefix: "energy-wall:", limit: MAX_PLAYERS * 2 })).values()]
        .filter((wall) => isEnergyWallActive(wall, now));
      // Read both door records in this same serialized transaction as movement.
      // Missing records are closed by design, preventing a client-side bypass.
      const buildingStates = {};
      for (const buildingId of Object.keys(BUILDING_DOORS)) {
        const doorState = await txn.get("building:" + buildingId);
        buildingStates[buildingId] = doorState?.isOpen === true;
      }
      const physics = stepPlayerPhysics(player.position, previousInput, elapsed, {
        groundY: player.groundY,
        verticalVelocity: player.verticalVelocity,
        grounded: player.grounded,
        previousJump: player.previousJump
      }, { speedMultiplier, jumpMultiplier }, activeEnergyWalls, now, buildingStates);
      const vitals = convertMPToHealth(player.health, player.mp, elapsed);
      const updated = {
        ...player,
        position: physics.position,
        health: vitals.health,
        mp: vitals.mp,
        groundY: physics.groundY,
        verticalVelocity: physics.verticalVelocity,
        grounded: physics.grounded,
        previousJump: physics.previousJump,
        rotationY: previousInput.yaw,
        lastSeenAt: now,
        lastInputSeq: input.seq,
        lastMessageAt: now,
        lastInputAt: now,
        lastSimulatedAt: now,
        input: {
          moveX: input.moveX,
          moveZ: input.moveZ,
          yaw: input.yaw,
          jump: input.jump
        }
      };
      await txn.put(playerKey, updated);
      return { player: updated };
    });

    if (result.code === "STALE_INPUT" || result.code === "PLAYER_ELIMINATED" || result.code === "IN_VEHICLE") {
      ws.send(JSON.stringify({ type: "error", code: result.code }));
      return;
    }
    if (!result.player) return;
    await this.broadcastPlayerUpdate(result.player);
  }


  async getBuildingStateSnapshot() {
    const now = Date.now();
    await this.storage.transaction(async (txn) => {
      for (const buildingId of Object.keys(BUILDING_DOORS)) {
        const key = "building:" + buildingId;
        if (await txn.get(key)) continue;
        await txn.put(key, {
          buildingId,
          isOpen: false,
          revision: 0,
          updatedAt: now
        });
      }
    });
    const stored = await this.storage.list({ prefix: "building:", limit: Object.keys(BUILDING_DOORS).length });
    return Object.keys(BUILDING_DOORS).map((buildingId) => {
      const value = stored.get("building:" + buildingId);
      return value ? {
        buildingId,
        isOpen: value.isOpen === true,
        revision: Number.isSafeInteger(value.revision) ? value.revision : 0,
        updatedAt: Number.isFinite(value.updatedAt) ? value.updatedAt : now
      } : { buildingId, isOpen: false, revision: 0, updatedAt: now };
    });
  }

  async broadcastBuildingState(state) {
    const packet = JSON.stringify({
      type: "building_state",
      state,
      serverTime: Date.now()
    });
    for (const socket of this.state.getWebSockets()) {
      try { socket.send(packet); } catch {}
    }
  }

  async handleBuildingInteraction(ws, attachment, payload) {
    const buildingId = payload.buildingId;
    if (typeof buildingId !== "string" || !Object.hasOwn(BUILDING_DOORS, buildingId)
      || typeof payload.isOpen !== "boolean") {
      ws.send(JSON.stringify({ type: "error", code: "INVALID_BUILDING_ACTION" }));
      return;
    }

    const door = BUILDING_DOORS[buildingId];
    const now = Date.now();
    const result = await this.storage.transaction(async (txn) => {
      const playerKey = "player:" + attachment.playerId;
      const player = await txn.get(playerKey);
      if (!player || player.connected !== true || player.connectionId !== attachment.connectionId) {
        return { code: "PLAYER_NOT_ACTIVE" };
      }
      if (player.eliminated === true) return { code: "PLAYER_ELIMINATED" };
      if (player.vehicleId) return { code: "IN_VEHICLE" };
      const position = player.position;
      if (!position || !isFiniteNumber(position.x) || !isFiniteNumber(position.y) || !isFiniteNumber(position.z)) {
        return { code: "INVALID_PLAYER_POSITION" };
      }
      if (Math.abs(position.y - BASE_PLAYER_GROUND_Y) > 2.0) {
        return { code: "BUILDING_TOO_FAR" };
      }
      const distance = Math.hypot(position.x - door.x, position.z - door.z);
      if (!Number.isFinite(distance) || distance > door.radius) {
        return { code: "BUILDING_TOO_FAR" };
      }

      const buildingKey = "building:" + buildingId;
      const current = await txn.get(buildingKey) || {
        buildingId,
        isOpen: false,
        revision: 0,
        updatedAt: now
      };
      const requestedOpen = payload.isOpen;
      if (current.isOpen === requestedOpen) {
        return {
          state: {
            buildingId,
            isOpen: current.isOpen === true,
            revision: Number.isSafeInteger(current.revision) ? current.revision : 0,
            updatedAt: Number.isFinite(current.updatedAt) ? current.updatedAt : now
          },
          changed: false
        };
      }
      if (Number.isFinite(player.lastBuildingInteractionAt)
        && now - player.lastBuildingInteractionAt < BUILDING_INTERACTION_COOLDOWN_MS) {
        return { code: "BUILDING_ACTION_RATE_LIMITED" };
      }

      const state = {
        buildingId,
        isOpen: requestedOpen,
        revision: (Number.isSafeInteger(current.revision) ? current.revision : 0) + 1,
        updatedAt: now
      };
      await txn.put(buildingKey, state);
      await txn.put(playerKey, { ...player, lastBuildingInteractionAt: now });
      return { state, changed: true };
    });

    if (!result.state) {
      ws.send(JSON.stringify({ type: "error", code: result.code || "BUILDING_ACTION_REJECTED" }));
      return;
    }
    if (result.changed) {
      await this.broadcastBuildingState(result.state);
    } else {
      ws.send(JSON.stringify({ type: "building_state", state: result.state, serverTime: now }));
    }
  }

  async handleEmoteAction(ws, attachment, payload = {}) {
    const slot = Number(payload.slot);
    if (!Number.isInteger(slot) || slot < 1 || slot > 4) {
      ws.send(JSON.stringify({ type: "emote_action_error", code: "INVALID_EMOTE_SLOT" }));
      return;
    }
    if (!this.env?.DB) {
      ws.send(JSON.stringify({ type: "emote_action_error", code: "EMOTE_SERVICE_UNAVAILABLE" }));
      return;
    }

    let equippedEmote;
    try {
      equippedEmote = await this.env.DB.prepare(
        "SELECT emote_id AS emoteId FROM player_equipped_royale_emote_slots WHERE user_id = ? AND slot = ? LIMIT 1"
      ).bind(attachment.playerId, slot).first();
    } catch {
      ws.send(JSON.stringify({ type: "error", code: "EMOTE_SERVICE_UNAVAILABLE" }));
      return;
    }
    const emoteId = equippedEmote?.emoteId;
    if (!ROYALE_EMOTE_IDS.has(emoteId)) {
      ws.send(JSON.stringify({ type: "emote_action_error", code: "EMOTE_NOT_EQUIPPED" }));
      return;
    }

    const now = Date.now();
    const result = await this.storage.transaction(async (txn) => {
      const playerKey = "player:" + attachment.playerId;
      const player = await txn.get(playerKey);
      if (!player || player.connected !== true || player.connectionId !== attachment.connectionId) {
        return { code: "PLAYER_NOT_ACTIVE" };
      }
      if (player.eliminated === true) return { code: "PLAYER_ELIMINATED" };
      if (player.vehicleId) return { code: "IN_VEHICLE" };
      if (Number.isFinite(player.lastEmoteAt)
        && now - player.lastEmoteAt < EMOTE_ACTION_COOLDOWN_MS) {
        return { code: "EMOTE_COOLDOWN" };
      }
      const updated = { ...player, lastEmoteAt: now };
      await txn.put(playerKey, updated);
      return { player: updated };
    });

    if (!result.player) {
      ws.send(JSON.stringify({ type: "emote_action_error", code: result.code || "EMOTE_ACTION_REJECTED" }));
      return;
    }

    const packet = JSON.stringify({
      type: "emote_played",
      playerRef: result.player.playerRef,
      emoteId,
      slot,
      serverTime: now
    });
    for (const socket of this.state.getWebSockets()) {
      try { socket.send(packet); } catch {}
    }
  }
  async getVehicleSnapshot() {
    await this.storage.transaction(async (txn) => {
      if (await txn.get("vehicles:seeded")) return;
      const createdAt = Date.now();
      for (const seed of VEHICLE_SEEDS) {
        await txn.put("vehicle:" + seed.vehicleId, {
          ...seed,
          speed: 0,
          health: VEHICLE_MAX_HEALTH,
          destroyed: false,
          headlights: false,
          brakeLights: false,
          reverseLights: false,
          steer: 0,
          driverId: "",
          passengerId: "",
          driverRef: "",
          passengerRef: "",
          lastInputAt: 0,
          lastSimulatedAt: createdAt,
          lastInputSeq: 0,
          createdAt
        });
      }
      await txn.put("vehicles:seeded", { createdAt, count: VEHICLE_SEEDS.length });
    });
    const stored = await this.storage.list({ prefix: "vehicle:", limit: MAX_VEHICLES });
    return [...stored.values()]
      .filter((vehicle) => vehicle && typeof vehicle.vehicleId === "string")
      .sort((a, b) => a.vehicleId.localeCompare(b.vehicleId))
      .map(publicVehicle);
  }

  async broadcastVehicleSnapshot() {
    const packet = JSON.stringify({
      type: "vehicle_state",
      vehicles: await this.getVehicleSnapshot(),
      serverTime: Date.now()
    });
    for (const socket of this.state.getWebSockets()) {
      try { socket.send(packet); } catch {}
    }
  }

  async handleVehicleAction(ws, attachment, payload) {
    const action = payload.type === "vehicle_enter" ? "enter" : "exit";
    if (action === "enter" && (typeof payload.vehicleId !== "string" || !/^((rover|buggy)_[0-9]{2})$/.test(payload.vehicleId))) {
      ws.send(JSON.stringify({ type: "vehicle_action", action, ok: false, code: "INVALID_VEHICLE_ID" }));
      return;
    }
    await this.getVehicleSnapshot();
    const now = Date.now();
    const result = await this.storage.transaction(async (txn) => {
      const playerKey = "player:" + attachment.playerId;
      const player = await txn.get(playerKey);
      if (!player || !player.connected || player.connectionId !== attachment.connectionId) return { code: "PLAYER_NOT_ACTIVE" };
      if (player.eliminated === true) return { code: "PLAYER_ELIMINATED" };

      if (action === "enter") {
        if (player.vehicleId) return { code: "ALREADY_IN_VEHICLE" };
        const vehicleKey = "vehicle:" + payload.vehicleId;
        const vehicle = await txn.get(vehicleKey);
        if (!vehicle) return { code: "VEHICLE_NOT_FOUND" };
        if (vehicle.destroyed === true || (Number.isFinite(vehicle.health) && vehicle.health <= 0)) return { code: "VEHICLE_DESTROYED" };
        const distance = Math.hypot(player.position.x - vehicle.position.x, player.position.z - vehicle.position.z);
        if (!Number.isFinite(distance) || distance > VEHICLE_INTERACT_RADIUS) return { code: "VEHICLE_TOO_FAR" };
        const seat = !vehicle.driverId ? "driver" : (!vehicle.passengerId ? "passenger" : "");
        if (!seat) return { code: "VEHICLE_FULL" };
        const updatedVehicle = {
          ...vehicle,
          [seat === "driver" ? "driverId" : "passengerId"]: player.playerId,
          [seat === "driver" ? "driverRef" : "passengerRef"]: player.playerRef,
          lastInputAt: seat === "driver" ? 0 : vehicle.lastInputAt
        };
        const updatedPlayer = {
          ...player,
          vehicleId: vehicle.vehicleId,
          vehicleSeat: seat,
          position: { x: vehicle.position.x, y: player.groundY ?? 1.2, z: vehicle.position.z },
          rotationY: vehicle.rotationY,
          input: { moveX: 0, moveZ: 0, yaw: vehicle.rotationY, jump: false },
          lastInputAt: now,
          lastSimulatedAt: now
        };
        await txn.put(vehicleKey, updatedVehicle);
        await txn.put(playerKey, updatedPlayer);
        return { player: updatedPlayer, vehicle: updatedVehicle, seat };
      }

      if (!player.vehicleId) return { code: "NOT_IN_VEHICLE" };
      const vehicleKey = "vehicle:" + player.vehicleId;
      const vehicle = await txn.get(vehicleKey);
      if (!vehicle) return { code: "VEHICLE_NOT_FOUND" };
      if (Math.abs(Number(vehicle.speed) || 0) > 1.5) return { code: "VEHICLE_MOVING" };

      const side = player.vehicleSeat === "driver" ? -1 : 1;
      const yaw = Number.isFinite(vehicle.rotationY) ? vehicle.rotationY : 0;
      const rightX = Math.cos(yaw);
      const rightZ = -Math.sin(yaw);
      const candidates = [
        { x: vehicle.position.x + rightX * side * 2.8, z: vehicle.position.z + rightZ * side * 2.8 },
        { x: vehicle.position.x - rightX * side * 2.8, z: vehicle.position.z - rightZ * side * 2.8 },
        { x: vehicle.position.x - Math.sin(yaw) * 3.0, z: vehicle.position.z - Math.cos(yaw) * 3.0 },
        { x: vehicle.position.x + Math.sin(yaw) * 3.0, z: vehicle.position.z + Math.cos(yaw) * 3.0 }
      ];
      const exitPoint = candidates.find((point) => isWorldPositionSafe(point.x, point.z, 0.8));
      if (!exitPoint) return { code: "VEHICLE_EXIT_BLOCKED" };

      const updatedVehicle = {
        ...vehicle,
        driverId: player.vehicleSeat === "driver" ? "" : vehicle.driverId,
        driverRef: player.vehicleSeat === "driver" ? "" : vehicle.driverRef,
        passengerId: player.vehicleSeat === "passenger" ? "" : vehicle.passengerId,
        passengerRef: player.vehicleSeat === "passenger" ? "" : vehicle.passengerRef,
        speed: player.vehicleSeat === "driver" ? 0 : vehicle.speed,
        lastInputAt: player.vehicleSeat === "driver" ? 0 : vehicle.lastInputAt
      };
      const updatedPlayer = {
        ...player,
        vehicleId: "",
        vehicleSeat: "",
        position: { x: exitPoint.x, y: player.groundY ?? 1.2, z: exitPoint.z },
        rotationY: yaw,
        input: { moveX: 0, moveZ: 0, yaw, jump: false },
        lastInputAt: now,
        lastSimulatedAt: now
      };
      await txn.put(vehicleKey, updatedVehicle);
      await txn.put(playerKey, updatedPlayer);
      return { player: updatedPlayer, vehicle: updatedVehicle, seat: "on_foot" };
    });

    if (!result.player) {
      ws.send(JSON.stringify({ type: "vehicle_action", action, ok: false, code: result.code }));
      return;
    }
    ws.send(JSON.stringify({
      type: "vehicle_action",
      action,
      ok: true,
      seat: result.seat,
      vehicle: publicVehicle(result.vehicle),
      player: publicPlayer(result.player)
    }));
    await this.broadcastPlayerUpdate(result.player);
    await this.broadcastVehicleSnapshot();
  }

  async handleVehicleInput(ws, attachment, payload) {
    if (!Number.isSafeInteger(payload.seq) || payload.seq < 1
      || !isFiniteNumber(payload.steer) || Math.abs(payload.steer) > 1
      || !isFiniteNumber(payload.throttle) || Math.abs(payload.throttle) > 1) {
      ws.send(JSON.stringify({ type: "error", code: "INVALID_VEHICLE_INPUT" }));
      return;
    }
    const now = Date.now();
    const result = await this.storage.transaction(async (txn) => {
      const playerKey = "player:" + attachment.playerId;
      const player = await txn.get(playerKey);
      if (!player || !player.connected || player.connectionId !== attachment.connectionId) return { code: "PLAYER_NOT_ACTIVE" };
      if (player.eliminated === true) return { code: "PLAYER_ELIMINATED" };
      if (player.vehicleSeat !== "driver" || !player.vehicleId) return { code: "DRIVER_SEAT_REQUIRED" };
      if (payload.seq <= (player.lastVehicleInputSeq || 0)) return { code: "STALE_VEHICLE_INPUT" };
      if (Number.isFinite(player.lastVehicleMessageAt) && now - player.lastVehicleMessageAt < MIN_INPUT_INTERVAL_MS) {
        return { code: "RATE_LIMITED" };
      }
      const vehicleKey = "vehicle:" + player.vehicleId;
      const vehicle = await txn.get(vehicleKey);
      if (!vehicle || vehicle.driverId !== player.playerId) return { code: "DRIVER_SEAT_REQUIRED" };
      if (vehicle.destroyed === true || (Number.isFinite(vehicle.health) && vehicle.health <= 0)) return { code: "VEHICLE_DESTROYED" };
      const previousTime = Number.isFinite(vehicle.lastSimulatedAt) ? vehicle.lastSimulatedAt : now;
      const elapsed = Math.min(0.1, Math.max(0, (now - previousTime) / 1000));
      const impactSpeed = Math.abs(Number(vehicle.speed) || 0);
      const motion = stepVehicleMotion(vehicle, payload.steer, payload.throttle, elapsed);
      const fleet = await txn.list({ prefix: "vehicle:", limit: MAX_VEHICLES });
      let collisionVehicle = null;
      for (const other of fleet.values()) {
        if (!other || other.vehicleId === vehicle.vehicleId || !other.position) continue;
        if (Math.hypot(motion.position.x - other.position.x, motion.position.z - other.position.z) < 4.4) {
          motion.position = { ...vehicle.position };
          motion.speed = 0;
          motion.blocked = true;
          collisionVehicle = other;
          break;
        }
      }
      const impactDamage = motion.blocked
        ? Math.min(75, Math.max(0, Math.round((impactSpeed - 2.0) * 6.0)))
        : 0;
      const currentVehicleHealth = Number.isFinite(vehicle.health)
        ? Math.max(0, Math.min(VEHICLE_MAX_HEALTH, vehicle.health))
        : VEHICLE_MAX_HEALTH;
      const nextVehicleHealth = Math.max(0, currentVehicleHealth - impactDamage);
      const updatedVehicle = {
        ...vehicle,
        position: motion.position,
        rotationY: motion.rotationY,
        speed: nextVehicleHealth <= 0 ? 0 : motion.speed,
        steer: payload.steer,
        brakeLights: Math.abs(Number(vehicle.speed) || 0) > 0.35 && Math.abs(payload.throttle) < 0.04,
        reverseLights: payload.throttle < -0.04,
        health: nextVehicleHealth,
        destroyed: nextVehicleHealth <= 0,
        lastImpactAt: impactDamage > 0 ? now : (vehicle.lastImpactAt || 0),
        lastImpactDamage: impactDamage,
        lastInputAt: now,
        lastSimulatedAt: now,
        lastInputSeq: payload.seq
      };
      let updatedCollisionVehicle = null;
      if (collisionVehicle && impactDamage > 0) {
        const otherHealth = Number.isFinite(collisionVehicle.health)
          ? Math.max(0, Math.min(VEHICLE_MAX_HEALTH, collisionVehicle.health))
          : VEHICLE_MAX_HEALTH;
        const collisionDamage = Math.max(1, Math.round(impactDamage * 0.5));
        const nextOtherHealth = Math.max(0, otherHealth - collisionDamage);
        updatedCollisionVehicle = {
          ...collisionVehicle,
          health: nextOtherHealth,
          destroyed: nextOtherHealth <= 0,
          speed: nextOtherHealth <= 0 ? 0 : collisionVehicle.speed,
          lastImpactAt: now,
          lastImpactDamage: collisionDamage
        };
        await txn.put("vehicle:" + collisionVehicle.vehicleId, updatedCollisionVehicle);
      }
      await txn.put(vehicleKey, updatedVehicle);
      const updatedPlayers = [];
      for (const occupantId of [updatedVehicle.driverId, updatedVehicle.passengerId]) {
        if (!occupantId) continue;
        const occupantKey = "player:" + occupantId;
        const occupant = await txn.get(occupantKey);
        if (!occupant || occupant.vehicleId !== updatedVehicle.vehicleId) continue;
        const updatedOccupant = {
          ...occupant,
          position: { x: motion.position.x, y: occupant.groundY ?? 1.2, z: motion.position.z },
          rotationY: motion.rotationY,
          lastSeenAt: now,
          lastSimulatedAt: now
        };
        await txn.put(occupantKey, updatedOccupant);
        updatedPlayers.push(updatedOccupant);
      }
      const updatedDriver = updatedPlayers.find((entry) => entry.playerId === player.playerId);
      if (updatedDriver) {
        updatedDriver.lastVehicleInputSeq = payload.seq;
        updatedDriver.lastVehicleMessageAt = now;
        await txn.put(playerKey, updatedDriver);
      }
      return {
        vehicle: updatedVehicle,
        collisionVehicle: updatedCollisionVehicle,
        players: updatedPlayers,
        blocked: motion.blocked,
        impactDamage
      };
    });
    if (!result.vehicle) {
      ws.send(JSON.stringify({ type: "error", code: result.code }));
      return;
    }
    for (const occupant of result.players) await this.broadcastPlayerUpdate(occupant);
    if (result.impactDamage > 0) {
      const impactPacket = JSON.stringify({
        type: "vehicle_impact",
        vehicleId: result.vehicle.vehicleId,
        damage: result.impactDamage,
        health: result.vehicle.health,
        destroyed: result.vehicle.destroyed,
        position: result.vehicle.position,
        serverTime: Date.now()
      });
      for (const socket of this.state.getWebSockets()) {
        try { socket.send(impactPacket); } catch {}
      }
    }
    await this.broadcastVehicleSnapshot();
  }

  async handleVehicleLights(ws, attachment, payload) {
    if (typeof payload.enabled !== "boolean") {
      ws.send(JSON.stringify({ type: "vehicle_action", action: "lights", ok: false, code: "INVALID_LIGHT_STATE" }));
      return;
    }
    const now = Date.now();
    const result = await this.storage.transaction(async (txn) => {
      const player = await txn.get("player:" + attachment.playerId);
      if (!player || !player.connected || player.connectionId !== attachment.connectionId) return { code: "PLAYER_NOT_ACTIVE" };
      if (player.eliminated === true) return { code: "PLAYER_ELIMINATED" };
      if (player.vehicleSeat !== "driver" || !player.vehicleId) return { code: "DRIVER_SEAT_REQUIRED" };
      const key = "vehicle:" + player.vehicleId;
      const vehicle = await txn.get(key);
      if (!vehicle || vehicle.driverId !== player.playerId) return { code: "DRIVER_SEAT_REQUIRED" };
      if (vehicle.destroyed === true) return { code: "VEHICLE_DESTROYED" };
      const updated = { ...vehicle, headlights: payload.enabled, lastLightsAt: now };
      await txn.put(key, updated);
      return { vehicle: updated };
    });
    if (!result.vehicle) {
      ws.send(JSON.stringify({ type: "vehicle_action", action: "lights", ok: false, code: result.code }));
      return;
    }
    ws.send(JSON.stringify({ type: "vehicle_action", action: "lights", ok: true, enabled: result.vehicle.headlights }));
    await this.broadcastVehicleSnapshot();
  }

  async handleVehicleHorn(ws, attachment, payload) {
    const now = Date.now();
    const result = await this.storage.transaction(async (txn) => {
      const player = await txn.get("player:" + attachment.playerId);
      if (!player || !player.connected || player.connectionId !== attachment.connectionId) return { code: "PLAYER_NOT_ACTIVE" };
      if (player.eliminated === true) return { code: "PLAYER_ELIMINATED" };
      if (!player.vehicleId || !["driver", "passenger"].includes(player.vehicleSeat)) return { code: "IN_VEHICLE_REQUIRED" };
      const vehicle = await txn.get("vehicle:" + player.vehicleId);
      if (!vehicle || vehicle.destroyed === true) return { code: "VEHICLE_UNAVAILABLE" };
      if (now - (player.lastVehicleHornAt || 0) < 1200) return { code: "HORN_COOLDOWN" };
      await txn.put("player:" + player.playerId, { ...player, lastVehicleHornAt: now });
      return { vehicle };
    });
    if (!result.vehicle) {
      ws.send(JSON.stringify({ type: "vehicle_action", action: "horn", ok: false, code: result.code }));
      return;
    }
    const packet = JSON.stringify({
      type: "vehicle_horn",
      vehicleId: result.vehicle.vehicleId,
      playerRef: (await this.storage.get("player:" + attachment.playerId))?.playerRef || "",
      serverTime: now
    });
    for (const socket of this.state.getWebSockets()) {
      try { socket.send(packet); } catch {}
    }
    ws.send(JSON.stringify({ type: "vehicle_action", action: "horn", ok: true }));
  }

  async handleVehicleRepair(ws, attachment, payload) {
    if (typeof payload.vehicleId !== "string" || !/^(rover|buggy)_[0-9]{2}$/.test(payload.vehicleId)) {
      ws.send(JSON.stringify({ type: "vehicle_action", action: "repair", ok: false, code: "INVALID_VEHICLE_ID" }));
      return;
    }
    const now = Date.now();
    const result = await this.storage.transaction(async (txn) => {
      const playerKey = "player:" + attachment.playerId;
      const player = await txn.get(playerKey);
      if (!player || !player.connected || player.connectionId !== attachment.connectionId) return { code: "PLAYER_NOT_ACTIVE" };
      if (player.eliminated === true) return { code: "PLAYER_ELIMINATED" };
      if (player.vehicleId) return { code: "EXIT_VEHICLE_TO_REPAIR" };
      const vehicleKey = "vehicle:" + payload.vehicleId;
      const vehicle = await txn.get(vehicleKey);
      if (!vehicle) return { code: "VEHICLE_NOT_FOUND" };
      const distance = Math.hypot(player.position.x - vehicle.position.x, player.position.z - vehicle.position.z);
      if (!Number.isFinite(distance) || distance > VEHICLE_REPAIR_RADIUS) return { code: "VEHICLE_TOO_FAR" };
      const health = Number.isFinite(vehicle.health)
        ? Math.max(0, Math.min(VEHICLE_MAX_HEALTH, vehicle.health))
        : VEHICLE_MAX_HEALTH;
      if (health >= VEHICLE_MAX_HEALTH) return { code: "VEHICLE_HEALTH_FULL" };
      if (now - (player.lastVehicleRepairAt || 0) < VEHICLE_REPAIR_COOLDOWN_MS) return { code: "REPAIR_COOLDOWN" };
      const consumed = consumeInventoryItem(player.inventory, "vehicle_repair_kit");
      if (!consumed.ok) return { code: "NO_REPAIR_KIT" };
      const restored = Math.min(VEHICLE_REPAIR_AMOUNT, VEHICLE_MAX_HEALTH - health);
      const nextHealth = health + restored;
      const updatedVehicle = {
        ...vehicle,
        health: nextHealth,
        destroyed: nextHealth <= 0,
        lastRepairAt: now,
        lastRepairBy: player.playerId,
        lastRepairAmount: restored
      };
      const updatedPlayer = {
        ...player,
        inventory: consumed.inventory,
        lastVehicleRepairAt: now
      };
      await txn.put(vehicleKey, updatedVehicle);
      await txn.put(playerKey, updatedPlayer);
      return { player: updatedPlayer, vehicle: updatedVehicle, restored };
    });
    if (!result.player) {
      ws.send(JSON.stringify({ type: "vehicle_action", action: "repair", ok: false, code: result.code }));
      return;
    }
    ws.send(JSON.stringify({
      type: "vehicle_repaired",
      ok: true,
      action: "repair",
      restored: result.restored,
      vehicle: publicVehicle(result.vehicle),
      inventory: publicInventory(result.player.inventory),
      player: publicPlayer(result.player)
    }));
    await this.broadcastPlayerUpdate(result.player);
    await this.broadcastVehicleSnapshot();
  }

  async getLootSnapshot() {
    // Idempotently backfill new loot points into matches initialized by an older
    // Worker version, without resetting claimed drops or refreshing inventory.
    await this.storage.transaction(async (txn) => {
      const seeded = await txn.get("loot:seeded");
      const createdAt = Number.isSafeInteger(seeded?.createdAt) ? seeded.createdAt : Date.now();
      for (const seed of LOOT_SEEDS) {
        const key = "loot:drop:" + seed.dropId;
        if (!(await txn.get(key))) {
          await txn.put(key, { ...seed, createdAt });
        }
      }
      if (!seeded || seeded.count !== LOOT_SEEDS.length) {
        await txn.put("loot:seeded", { createdAt, count: LOOT_SEEDS.length });
      }
    });
    const stored = await this.storage.list({ prefix: "loot:drop:", limit: MAX_LOOT_DROPS + AIRDROP_SCHEDULE.length });
    return [...stored.values()]
      .filter((drop) => drop && drop.claimed !== true)
      .map((drop) => ({
        dropId: drop.dropId,
        itemId: drop.itemId,
        amount: drop.amount,
        position: drop.position,
        ...(drop.airdrop === true ? { airdrop: true, spawnedAt: drop.spawnedAt } : {})
      }));
  }

  getAirdropStates(meta, now = Date.now()) {
    if (!meta?.startedAt) return [];
    const elapsed = Math.max(0, now - meta.startedAt);
    const states = [];
    for (const schedule of AIRDROP_SCHEDULE) {
      const eventElapsed = elapsed - schedule.atMs;
      if (eventElapsed < 0 || eventElapsed >= AIRDROP_LANDING_AFTER_MS) continue;
      const seed = LOOT_SEEDS[schedule.seedIndex % LOOT_SEEDS.length];
      if (!seed) continue;
      const landing = seed.position;
      const flightProgress = Math.max(0, Math.min(1, eventElapsed / AIRDROP_AIRCRAFT_DURATION_MS));
      const aircraftActive = eventElapsed < AIRDROP_AIRCRAFT_DURATION_MS;
      const parachuteActive = eventElapsed >= AIRDROP_RELEASE_AFTER_MS;
      const parachuteProgress = Math.max(0, Math.min(1,
        (eventElapsed - AIRDROP_RELEASE_AFTER_MS) /
        (AIRDROP_LANDING_AFTER_MS - AIRDROP_RELEASE_AFTER_MS)
      ));
      states.push({
        airdropId: schedule.id,
        dropId: schedule.id,
        itemId: schedule.itemId,
        amount: schedule.amount,
        eventStartedAt: meta.startedAt + schedule.atMs,
        releaseAt: meta.startedAt + schedule.atMs + AIRDROP_RELEASE_AFTER_MS,
        landedAt: meta.startedAt + schedule.atMs + AIRDROP_LANDING_AFTER_MS,
        aircraftActive,
        aircraftPosition: {
          x: landing.x - AIRDROP_FLIGHT_HALF_LENGTH + AIRDROP_FLIGHT_HALF_LENGTH * 2 * flightProgress,
          y: AIRDROP_ALTITUDE,
          z: landing.z
        },
        aircraftRotationY: -Math.PI / 2,
        parachuteActive,
        parachuteProgress,
        parachutePosition: {
          x: landing.x,
          y: AIRDROP_ALTITUDE - (AIRDROP_ALTITUDE - 1.15) * parachuteProgress,
          z: landing.z
        },
        landingPosition: { x: landing.x, y: 0.25, z: landing.z },
        serverTime: now
      });
    }
    return states;
  }

  async spawnScheduledAirdrops(meta, now) {
    if (!meta?.startedAt) return false;
    const elapsed = Math.max(0, now - meta.startedAt);
    let changed = false;
    for (const schedule of AIRDROP_SCHEDULE) {
      if (elapsed < schedule.atMs + AIRDROP_LANDING_AFTER_MS
        || await this.storage.get("loot:drop:" + schedule.id)) continue;
      const seed = LOOT_SEEDS[schedule.seedIndex % LOOT_SEEDS.length];
      if (!seed) continue;
      const point = seed.position;
      if (!isWorldPositionSafe(point.x, point.z, 1.0)) continue;
      const replacedDropId = "loot_" + String(schedule.seedIndex + 1).padStart(2, "0");
      const replacedDrop = await this.storage.get("loot:drop:" + replacedDropId);
      if (replacedDrop && replacedDrop.claimed !== true) {
        await this.storage.put("loot:drop:" + replacedDropId, { ...replacedDrop, claimed: true, claimedBy: "airdrop_replaced", claimedAt: now });
      }
      await this.storage.put("loot:drop:" + schedule.id, {
        dropId: schedule.id,
        itemId: schedule.itemId,
        amount: schedule.amount,
        position: { x: point.x, y: 0.25, z: point.z },
        claimed: false,
        airdrop: true,
        spawnedAt: now,
        scheduledAt: meta.startedAt + schedule.atMs,
        createdAt: now
      });
      changed = true;
    }
    return changed;
  }

  async getLootCrateSnapshot() {
    const stored = await this.storage.list({ prefix: "loot-crate:", limit: MAX_PLAYERS });
    return [...stored.values()]
      .filter((crate) => crate && Number.isSafeInteger(crate.itemCount) && crate.itemCount >= 0 && crate.contents && typeof crate.contents === "object")
      .map((crate) => ({
        crateId: crate.crateId,
        position: crate.position,
        itemCount: crate.itemCount,
        createdAt: crate.createdAt
      }));
  }

  async broadcastLootSnapshot() {
    const packet = JSON.stringify({
      type: "loot_state",
      drops: await this.getLootSnapshot(),
      crates: await this.getLootCrateSnapshot(),
      serverTime: Date.now()
    });
    for (const socket of this.state.getWebSockets()) {
      try { socket.send(packet); } catch {}
    }
  }

  async handleCombatMessage(ws, attachment, payload) {
    const now = Date.now();
    if (payload.type === "combat_reload") {
      const result = await this.storage.transaction(async (txn) => {
        const key = "player:" + attachment.playerId;
        const player = await txn.get(key);
        if (!player || !player.connected || player.connectionId !== attachment.connectionId) return { code: "PLAYER_NOT_ACTIVE" };
        if (player.eliminated) return { code: "PLAYER_ELIMINATED" };
        const weaponId = player.inventory?.equipped?.tool || "arc_tool";
        const weapon = WEAPONS[weaponId];
        if (!weapon) return { code: "WEAPON_NOT_EQUIPPED" };
        const ammo = player.weaponAmmo?.[weaponId] ?? (weaponId === "arc_tool" && Number.isSafeInteger(player.arcAmmo) ? player.arcAmmo : weapon.magazine);
        const reloadId = player.weaponReloadingId || (Number.isFinite(player.weaponReloadingUntil) && player.weaponReloadingUntil > 0 ? weaponId : (weaponId === "arc_tool" ? "arc_tool" : ""));
        const reloadUntil = reloadId === weaponId ? (player.weaponReloadingUntil ?? player.arcReloadingUntil ?? 0) : 0;
        if (reloadUntil > now) return { code: "RELOAD_IN_PROGRESS", retryAt: reloadUntil };
        if (ammo >= weapon.magazine) return { code: "MAGAZINE_FULL" };
        if (weapon.ammo && (player.inventory?.items?.[weapon.ammo] || 0) < 1) return { code: "NO_RESERVE_AMMO" };
        const updated = { ...player, weaponReloadingId: weaponId, weaponReloadingUntil: now + weapon.reloadMs, arcReloadingUntil: weaponId === "arc_tool" ? now + weapon.reloadMs : (player.arcReloadingUntil || 0) };
        await txn.put(key, updated);
        return { code: "OK", player: updated, weapon };
      });
      if (result.code !== "OK") {
        ws.send(JSON.stringify({ type: "error", code: result.code, retryAt: result.retryAt || null }));
        return;
      }
      const reloadEvent = {
        type: "combat_event",
        event: "reload",
        shooterRef: result.player.playerRef,
        weaponId: result.weapon.id,
        position: result.player.position,
        rotationY: result.player.rotationY,
        reloadUntil: result.player.weaponReloadingUntil,
        serverTime: Date.now()
      };
      ws.send(JSON.stringify({ type: "combat_reloading", weaponId: result.weapon.id, reloadUntil: result.player.weaponReloadingUntil, player: publicPlayer(result.player) }));
      await this.broadcastCombatEvent(reloadEvent);
      await this.broadcastPlayerUpdate(result.player);
      return;
    }

    const result = await this.storage.transaction(async (txn) => {
      const attackerKey = "player:" + attachment.playerId;
      const attacker = await txn.get(attackerKey);
      if (!attacker || !attacker.connected || attacker.connectionId !== attachment.connectionId) return { code: "PLAYER_NOT_ACTIVE" };
      if (attacker.eliminated) return { code: "PLAYER_ELIMINATED" };
      const weaponId = attacker.inventory?.equipped?.tool || "arc_tool";
      const weapon = WEAPONS[weaponId];
      if (!weapon || !attacker.inventory?.items?.[weaponId]) return { code: "WEAPON_NOT_EQUIPPED" };
      if (payload.seq <= (attacker.lastCombatSeq || 0)) return { code: "STALE_COMBAT_INPUT" };
      const reloadId = attacker.weaponReloadingId || (Number.isFinite(attacker.weaponReloadingUntil) && attacker.weaponReloadingUntil > 0 ? weaponId : (weaponId === "arc_tool" ? "arc_tool" : ""));
      const reloadUntil = reloadId === weaponId ? (attacker.weaponReloadingUntil ?? attacker.arcReloadingUntil ?? 0) : 0;
      if (reloadUntil > now) return { code: "RELOAD_IN_PROGRESS", retryAt: reloadUntil };
      if (now - (attacker.lastCombatAt || 0) < weapon.cooldownMs) return { code: "FIRE_RATE_LIMITED" };
      const reloadFinished = Number.isFinite(reloadUntil) && reloadUntil > 0 && reloadUntil <= now;
      const weaponAmmo = { ...(attacker.weaponAmmo || {}) };
      let ammo = Number.isSafeInteger(weaponAmmo[weaponId]) ? weaponAmmo[weaponId] : (weaponId === "arc_tool" && Number.isSafeInteger(attacker.arcAmmo) ? attacker.arcAmmo : weapon.magazine);
      let inventory = createPlayerInventory(attacker.inventory);
      if (reloadFinished) {
        if (weapon.ammo) {
          const reserve = inventory.items[weapon.ammo] || 0;
          if (reserve < 1) return { code: "NO_RESERVE_AMMO" };
          const needed = weapon.magazine - ammo;
          const loaded = Math.min(needed, reserve);
          inventory.items[weapon.ammo] = reserve - loaded;
          if (inventory.items[weapon.ammo] <= 0) delete inventory.items[weapon.ammo];
          ammo += loaded;
        } else {
          ammo = weapon.magazine;
        }
      }
      if (ammo <= 0) return { code: "MAGAZINE_EMPTY" };
      const roster = await txn.list({ prefix: "player:", limit: MAX_PLAYERS });
      const target = findArcToolTarget(attacker, [...roster.values()], weapon);
      weaponAmmo[weaponId] = ammo - 1;
      const updated = {
        ...attacker,
        inventory,
        weaponAmmo,
        arcAmmo: weaponId === "arc_tool" ? ammo - 1 : (attacker.arcAmmo ?? ARC_TOOL.magazineSize),
        weaponReloadingId: reloadFinished ? "" : (reloadId || ""),
        weaponReloadingUntil: reloadFinished ? 0 : reloadUntil,
        arcReloadingUntil: weaponId === "arc_tool" ? (reloadFinished ? 0 : reloadUntil) : (attacker.arcReloadingUntil || 0),
        lastCombatAt: now,
        lastCombatSeq: payload.seq
      };
      await txn.put(attackerKey, updated);
      return { code: "OK", attacker: updated, targetId: target?.playerId || null, targetRef: target?.playerRef || null, weapon };
    });

    if (result.code !== "OK") {
      ws.send(JSON.stringify({ type: "error", code: result.code, retryAt: result.retryAt || null }));
      return;
    }
    let hit = false;
    let targetHealth = null;
    let wallHit = null;
    if (result.targetId) {
      const targetPlayer = await this.storage.get("player:" + result.targetId);
      if (targetPlayer?.position) {
        const walls = await this.getEnergyWallSnapshot(now);
        const blockingWall = findEnergyWallOnSegment(result.attacker.position, targetPlayer.position, walls, now);
        if (blockingWall) {
          wallHit = await this.applyEnergyWallDamage(blockingWall.wallId, result.weapon.damage, now);
        }
      }
      if (!wallHit) {
        const damage = await this.applyServerDamage(
          result.targetId,
          result.weapon.damage,
          "arc_" + result.attacker.playerId.replace(/[^A-Za-z0-9_-]/g, "").slice(0, 48) + "_" + String(payload.seq),
          "gameplay",
          result.attacker.playerId
        );
        hit = damage.ok;
        targetHealth = damage.ok ? damage.player.health : null;
      }
    }
    const ammo = result.attacker.weaponAmmo[result.weapon.id];
    ws.send(JSON.stringify({
      type: "combat_result",
      action: result.weapon.id + "_pulse",
      weaponId: result.weapon.id,
      hit,
      wallHit: Boolean(wallHit),
      targetRef: hit ? result.targetRef : null,
      targetHealth,
      damage: hit ? result.weapon.damage : (wallHit ? result.weapon.damage : 0),
      ammo,
      magazineSize: result.weapon.magazine,
      player: publicPlayer(result.attacker)
    }));
    const yaw = Number.isFinite(result.attacker.rotationY) ? result.attacker.rotationY : 0;
    const origin = {
      x: result.attacker.position.x,
      y: result.attacker.position.y + 1.25,
      z: result.attacker.position.z
    };
    const direction = { x: -Math.sin(yaw), y: 0, z: -Math.cos(yaw) };
    const hitPosition = hit && result.targetId
      ? (await this.storage.get("player:" + result.targetId))?.position || null
      : null;
    if (wallHit) {
      await this.broadcastCombatEvent({
        type: "combat_event",
        event: wallHit.destroyed ? "energy_wall_destroyed" : "energy_wall_hit",
        wallId: wallHit.wallId,
        durability: wallHit.durability,
        shooterRef: result.attacker.playerRef,
        serverTime: now
      });
      await this.broadcastEnergyWalls();
    }
    await this.broadcastCombatEvent({
      type: "combat_event",
      event: "shot",
      shooterRef: result.attacker.playerRef,
      weaponId: result.weapon.id,
      origin,
      direction,
      hit,
      targetRef: hit ? result.targetRef : null,
      hitPosition: hitPosition ? { x: hitPosition.x, y: hitPosition.y + 1.0, z: hitPosition.z } : null,
      serverTime: Date.now()
    });
    await this.broadcastPlayerUpdate(result.attacker);
  }

  async broadcastCombatEvent(event) {
    const packet = JSON.stringify(event);
    for (const socket of this.state.getWebSockets()) {
      try { socket.send(packet); } catch {}
    }
  }

  async handleLootClaim(ws, attachment, payload) {
    const dropId = payload.dropId;
    if (typeof dropId !== "string" || !/^loot_[0-9]{2}$/.test(dropId)) {
      ws.send(JSON.stringify({ type: "error", code: "INVALID_LOOT_ID" }));
      return;
    }
    const now = Date.now();
    const result = await this.storage.transaction(async (txn) => {
      const key = "player:" + attachment.playerId;
      const player = await txn.get(key);
      if (!player || !player.connected || player.connectionId !== attachment.connectionId) {
        return { code: "PLAYER_NOT_ACTIVE" };
      }
      if (player.eliminated === true) return { code: "PLAYER_ELIMINATED" };
      const lootKey = "loot:drop:" + dropId;
      const drop = await txn.get(lootKey);
      if (!drop) return { code: "LOOT_NOT_FOUND" };
      if (drop.claimed === true) return { code: "LOOT_ALREADY_CLAIMED" };
      if (Number.isFinite(player.lastLootClaimAt) && now - player.lastLootClaimAt < 120) {
        return { code: "LOOT_RATE_LIMITED" };
      }
      const distance = Math.hypot(
        player.position.x - drop.position.x,
        player.position.z - drop.position.z
      );
      if (!Number.isFinite(distance) || distance > LOOT_PICKUP_RADIUS) {
        return { code: "LOOT_TOO_FAR" };
      }
      const inventoryResult = addInventoryItem(player.inventory, drop.itemId, drop.amount);
      if (!inventoryResult.ok) return { code: inventoryResult.code };
      const updated = {
        ...player,
        inventory: inventoryResult.inventory,
        lastLootClaimAt: now
      };
      await txn.put(key, updated);
      await txn.put(lootKey, { ...drop, claimed: true, claimedBy: player.playerId, claimedAt: now });
      return { code: "OK", player: updated, drop };
    });

    if (result.code !== "OK") {
      ws.send(JSON.stringify({ type: "error", code: result.code }));
      return;
    }
    ws.send(JSON.stringify({
      type: "loot_claimed",
      dropId,
      itemId: result.drop.itemId,
      amount: result.drop.amount,
      inventory: publicInventory(result.player.inventory),
      player: publicPlayer(result.player)
    }));
    await this.broadcastPlayerUpdate(result.player);
    await this.broadcastLootSnapshot();
  }

  async handleCrateClaim(ws, attachment, payload) {
    const crateId = payload.crateId;
    if (typeof crateId !== "string" || !/^crate_[A-Za-z0-9_-]{12,96}$/.test(crateId)) {
      ws.send(JSON.stringify({ type: "error", code: "INVALID_CRATE_ID" }));
      return;
    }
    const result = await this.storage.transaction(async (txn) => {
      const playerKey = "player:" + attachment.playerId;
      const player = await txn.get(playerKey);
      if (!player || !player.connected || player.connectionId !== attachment.connectionId) {
        return { code: "PLAYER_NOT_ACTIVE" };
      }
      if (player.eliminated === true) return { code: "PLAYER_ELIMINATED" };
      const crateKey = "loot-crate:" + crateId;
      const crate = await txn.get(crateKey);
      if (!crate || !crate.contents || crate.itemCount < 1) return { code: "CRATE_EMPTY_OR_GONE" };
      const distance = Math.hypot(
        player.position.x - crate.position.x,
        player.position.z - crate.position.z
      );
      if (!Number.isFinite(distance) || distance > LOOT_PICKUP_RADIUS) return { code: "CRATE_TOO_FAR" };
      const transfer = transferInventoryContents(player.inventory, crate.contents);
      if (transfer.acceptedCount <= 0) return { code: "INVENTORY_FULL" };
      const updated = { ...player, inventory: transfer.inventory };
      await txn.put(playerKey, updated);
      const remainingCount = Object.values(transfer.remaining).reduce((sum, count) => sum + count, 0);
      if (remainingCount > 0) {
        await txn.put(crateKey, {
          ...crate,
          contents: transfer.remaining,
          itemCount: remainingCount,
          lastClaimedAt: Date.now()
        });
      } else {
        await txn.delete(crateKey);
      }

      const ownerKey = "player:" + crate.ownerPlayerId;
      const owner = await txn.get(ownerKey);
      if (owner?.lootCrate?.crateId === crateId) {
        const ownerUpdated = {
          ...owner,
          lootCrate: remainingCount > 0 ? {
            crateId,
            position: crate.position,
            itemCount: remainingCount,
            createdAt: crate.createdAt
          } : null
        };
        await txn.put(ownerKey, ownerUpdated);
      }
      return {
        code: "OK",
        player: updated,
        transferred: transfer.transferred,
        remainingCount
      };
    });
    if (result.code !== "OK") {
      ws.send(JSON.stringify({ type: "error", code: result.code }));
      return;
    }
    ws.send(JSON.stringify({
      type: "crate_claimed",
      crateId,
      transferred: result.transferred,
      remainingCount: result.remainingCount,
      inventory: publicInventory(result.player.inventory),
      player: publicPlayer(result.player)
    }));
    await this.broadcastPlayerUpdate(result.player);
    await this.broadcastLootSnapshot();
  }

  async getEnergyWallSnapshot(now = Date.now()) {
    const stored = await this.storage.list({ prefix: "energy-wall:", limit: MAX_PLAYERS * 2 });
    return [...stored.values()]
      .filter((wall) => isEnergyWallActive(wall, now))
      .map((wall) => ({
        wallId: wall.wallId,
        ownerId: wall.ownerId,
        position: wall.position,
        facing: wall.facing,
        width: wall.width,
        height: wall.height,
        thickness: wall.thickness,
        durability: wall.durability,
        createdAt: wall.createdAt,
        expiresAt: wall.expiresAt
      }));
  }

  async broadcastEnergyWalls() {
    const packet = JSON.stringify({
      type: "energy_wall_state",
      walls: await this.getEnergyWallSnapshot(),
      serverTime: Date.now()
    });
    for (const socket of this.state.getWebSockets()) {
      try { socket.send(packet); } catch {}
    }
  }

  async applyEnergyWallDamage(wallId, amount, now = Date.now()) {
    if (typeof wallId !== "string" || !Number.isFinite(amount) || amount <= 0) return null;
    const updated = await this.storage.transaction(async (txn) => {
      const key = "energy-wall:" + wallId;
      const wall = await txn.get(key);
      if (!isEnergyWallActive(wall, now)) return null;
      const damaged = damageEnergyWall(wall, amount, now);
      if (!damaged) return null;
      if (damaged.durability <= 0) {
        await txn.delete(key);
        return { wallId, durability: 0, destroyed: true };
      }
      await txn.put(key, damaged);
      return { wallId, durability: damaged.durability, destroyed: false };
    });
    return updated;
  }

  async handleEnergyWallDeploy(ws, attachment) {
    const now = Date.now();
    const result = await this.storage.transaction(async (txn) => {
      const key = "player:" + attachment.playerId;
      const player = await txn.get(key);
      if (!player || !player.connected || player.connectionId !== attachment.connectionId) return { code: "PLAYER_NOT_ACTIVE" };
      if (player.eliminated === true) return { code: "PLAYER_ELIMINATED" };
      if (player.vehicleId) return { code: "EXIT_VEHICLE_TO_DEPLOY" };
      if (player.inventory?.equipped?.gadget !== "barrier_pod") return { code: "ENERGY_WALL_NOT_EQUIPPED" };
      const lastDeployAt = Number.isFinite(player.lastEnergyWallAt) ? player.lastEnergyWallAt : 0;
      if (now - lastDeployAt < ENERGY_WALL.cooldownMs) {
        return { code: "ENERGY_WALL_COOLDOWN", retryAt: lastDeployAt + ENERGY_WALL.cooldownMs };
      }
      const walls = await txn.list({ prefix: "energy-wall:", limit: MAX_PLAYERS * 2 + 1 });
      const activeWalls = [...walls.values()].filter((wall) => isEnergyWallActive(wall, now));
      if (activeWalls.length >= MAX_PLAYERS * 2) return { code: "ENERGY_WALL_LIMIT" };
      const facing = Number.isFinite(player.rotationY) ? player.rotationY : 0;
      const distance = 2.2;
      const x = player.position.x - Math.sin(facing) * distance;
      const z = player.position.z - Math.cos(facing) * distance;
      if (!isWorldPositionSafe(x, z, 2.8)) return { code: "ENERGY_WALL_BLOCKED" };
      const consumed = consumeInventoryItem(player.inventory, "barrier_pod");
      if (!consumed.ok) return { code: "NO_ENERGY_WALL" };
      const wallId = "ew_" + String(now) + "_" + String(attachment.playerId).replace(/[^A-Za-z0-9_-]/g, "").slice(0, 24);
      const wall = createEnergyWall({ wallId, ownerId: player.playerId, x, z, facing, now });
      if (!wall) return { code: "ENERGY_WALL_BLOCKED" };
      const storedWall = { ...wall, position: { x, y: 1.4, z } };
      const updatedPlayer = { ...player, inventory: consumed.inventory, lastEnergyWallAt: now };
      await txn.put("energy-wall:" + wallId, storedWall);
      await txn.put(key, updatedPlayer);
      return { code: "OK", player: updatedPlayer, wall: storedWall };
    });
    if (result.code !== "OK") {
      ws.send(JSON.stringify({ type: "error", code: result.code, retryAt: result.retryAt || null }));
      return;
    }
    ws.send(JSON.stringify({
      type: "energy_wall_deployed",
      wall: result.wall,
      inventory: publicInventory(result.player.inventory),
      player: publicPlayer(result.player),
      serverTime: now
    }));
    await this.broadcastPlayerUpdate(result.player);
    await this.broadcastEnergyWalls();
  }

  async handleUseItem(ws, attachment, payload) {
    if (typeof payload.itemId !== "string" || payload.itemId.length > 32) {
      ws.send(JSON.stringify({ type: "error", code: "INVALID_ITEM" }));
      return;
    }
    const result = await this.storage.transaction(async (txn) => {
      const key = "player:" + attachment.playerId;
      const player = await txn.get(key);
      if (!player || !player.connected || player.connectionId !== attachment.connectionId) {
        return { code: "PLAYER_NOT_ACTIVE" };
      }
      if (player.eliminated === true) return { code: "PLAYER_ELIMINATED" };
      const health = Number.isFinite(player.health) ? Math.max(0, Math.min(MAX_HEALTH, player.health)) : MAX_HEALTH;
      const mp = Number.isFinite(player.mp) ? Math.max(0, Math.min(MAX_MP, player.mp)) : 0;
      let restored = 0;
      let updatedVitals = {};
      if (payload.itemId === "field_kit") {
        restored = Math.min(35, MAX_HEALTH - health);
        if (restored <= 0) return { code: "NO_EFFECT" };
        updatedVitals = { health: health + restored };
      } else if (payload.itemId === "energy_cell") {
        restored = Math.min(20, MAX_MP - mp);
        if (restored <= 0) return { code: "NO_EFFECT" };
        updatedVitals = { mp: mp + restored };
      } else {
        return { code: "ITEM_NOT_USABLE" };
      }
      const consumed = consumeInventoryItem(player.inventory, payload.itemId);
      if (!consumed.ok) return { code: consumed.code };
      const updated = {
        ...player,
        ...updatedVitals,
        inventory: consumed.inventory,
        lastItemUsedAt: Date.now()
      };
      await txn.put(key, updated);
      return { code: "OK", player: updated, restored };
    });
    if (result.code !== "OK") {
      ws.send(JSON.stringify({ type: "error", code: result.code }));
      return;
    }
    ws.send(JSON.stringify({
      type: "item_used",
      itemId: payload.itemId,
      restored: result.restored,
      player: publicPlayer(result.player),
      inventory: publicInventory(result.player.inventory)
    }));
    await this.broadcastPlayerUpdate(result.player);
  }

  async handleEquipItem(ws, attachment, payload) {
    if (typeof payload.itemId !== "string" || payload.itemId.length > 32) {
      ws.send(JSON.stringify({ type: "error", code: "INVALID_ITEM" }));
      return;
    }
    const result = await this.storage.transaction(async (txn) => {
      const key = "player:" + attachment.playerId;
      const player = await txn.get(key);
      if (!player || !player.connected || player.connectionId !== attachment.connectionId) {
        return { code: "PLAYER_NOT_ACTIVE" };
      }
      if (player.eliminated === true) return { code: "PLAYER_ELIMINATED" };
      const equipped = equipInventoryItem(player.inventory, payload.itemId);
      if (!equipped.ok) return { code: equipped.code };
      const updated = { ...player, inventory: equipped.inventory };
      await txn.put(key, updated);
      return { code: "OK", player: updated };
    });
    if (result.code !== "OK") {
      ws.send(JSON.stringify({ type: "error", code: result.code }));
      return;
    }
    ws.send(JSON.stringify({
      type: "equipment_updated",
      inventory: publicInventory(result.player.inventory),
      player: publicPlayer(result.player)
    }));
    await this.broadcastPlayerUpdate(result.player);
  }

  async handleTeamChat(ws, attachment, payload) {
    const now = Date.now();
    const rawText = typeof payload.text === "string" ? payload.text : "";
    const message = rawText.replace(/[\u0000-\u001f\u007f]/g, " ").replace(/\s+/g, " ").trim();
    if (!message || message.length > 120) {
      ws.send(JSON.stringify({ type: "error", code: "INVALID_CHAT_MESSAGE" }));
      return;
    }
    const result = await this.storage.transaction(async (txn) => {
      const key = "player:" + attachment.playerId;
      const player = await txn.get(key);
      if (!player || !player.connected || player.connectionId !== attachment.connectionId) return { code: "PLAYER_NOT_ACTIVE" };
      if (player.eliminated === true) return { code: "PLAYER_ELIMINATED" };
      if (!Number.isSafeInteger(player.teamIndex) || player.teamIndex < 1 || !validText(player.teamId, 8, 128)) return { code: "NO_SQUAD" };
      if (Number.isFinite(player.lastTeamChatAt) && now - player.lastTeamChatAt < 1200) {
        return { code: "CHAT_RATE_LIMITED" };
      }
      await txn.put(key, { ...player, lastTeamChatAt: now });
      return { code: "OK", message: {
        messageId: "tc_" + now + "_" + attachment.playerId.slice(0, 12),
        playerRef: player.playerRef,
        teamId: player.teamId,
        text: message,
        createdAt: now
      } };
    });
    if (result.code !== "OK") {
      ws.send(JSON.stringify({ type: "error", code: result.code }));
      return;
    }
    const packet = JSON.stringify({ type: "team_chat", message: result.message, serverTime: now });
    for (const socket of this.state.getWebSockets()) {
      try {
        const recipient = socket.deserializeAttachment();
        if (!recipient?.playerId) continue;
        const teammate = await this.storage.get("player:" + recipient.playerId);
        if (teammate?.connected && teammate.teamId === result.message.teamId) socket.send(packet);
      } catch {}
    }
  }

  async handleSquadPing(ws, attachment, payload) {
    const now = Date.now();
    const x = payload.x;
    const z = payload.z;
    const pingType = typeof payload.pingType === "string" ? payload.pingType : "location";
    const allowedPingTypes = new Set(["location", "danger", "loot"]);
    if (!allowedPingTypes.has(pingType)) {
      ws.send(JSON.stringify({ type: "error", code: "INVALID_PING_TYPE" }));
      return;
    }
    if (!Number.isFinite(x) || !Number.isFinite(z) || Math.abs(x) > 110 || Math.abs(z) > 110) {
      ws.send(JSON.stringify({ type: "error", code: "INVALID_PING_POSITION" }));
      return;
    }
    const result = await this.storage.transaction(async (txn) => {
      const key = "player:" + attachment.playerId;
      const player = await txn.get(key);
      if (!player || !player.connected || player.connectionId !== attachment.connectionId) return { code: "PLAYER_NOT_ACTIVE" };
      if (player.eliminated === true) return { code: "PLAYER_ELIMINATED" };
      if (!Number.isSafeInteger(player.teamIndex) || player.teamIndex < 1 || !validText(player.teamId, 8, 128)) return { code: "NO_SQUAD" };
      if (Number.isFinite(player.lastSquadPingAt) && now - player.lastSquadPingAt < 2500) {
        return { code: "PING_RATE_LIMITED", retryAt: player.lastSquadPingAt + 2500 };
      }
      const updated = { ...player, lastSquadPingAt: now };
      await txn.put(key, updated);
      return {
        code: "OK",
        ping: {
          pingId: "sp_" + attachment.playerId.replace(/[^A-Za-z0-9_-]/g, "").slice(0, 32) + "_" + now,
          playerRef: player.playerRef,
          teamId: player.teamId,
          teamIndex: player.teamIndex,
          pingType,
          x,
          z,
          createdAt: now,
          expiresAt: now + 12000
        }
      };
    });
    if (result.code !== "OK") {
      ws.send(JSON.stringify({ type: "error", code: result.code, retryAt: result.retryAt || null }));
      return;
    }
    const packet = JSON.stringify({ type: "squad_ping", ping: result.ping, serverTime: now });
    for (const socket of this.state.getWebSockets()) {
      try {
        const recipient = socket.deserializeAttachment();
        if (!recipient?.playerId) continue;
        const teammate = await this.storage.get("player:" + recipient.playerId);
        if (teammate?.connected && teammate.eliminated !== true && teammate.teamId === result.ping.teamId) {
          socket.send(packet);
        }
      } catch {}
    }
  }

  async handleCharacterMessage(ws, attachment, payload) {
    const now = Date.now();
    const result = await this.storage.transaction(async (txn) => {
      const key = "player:" + attachment.playerId;
      const player = await txn.get(key);
      if (!player || !player.connected || player.connectionId !== attachment.connectionId) return { code: "PLAYER_NOT_ACTIVE" };
      if (player.eliminated === true) return { code: "PLAYER_ELIMINATED" };
      if (payload.type === "character_select") {
        // Equipped characters are fixed by the authenticated D1 loadout at match
        // authorization. WebSocket clients cannot replace that server-owned choice.
        if (typeof payload.characterId !== "string" || payload.characterId !== (player.characterId || "kael_vanguard")) {
          return { code: "CHARACTER_LOADOUT_LOCKED" };
        }
        return { code: "OK", player, selected: true };
      }
      if (payload.type === "skill_activate") {
        const activated = activateCharacterSkill(player, now);
        if (!activated.ok) return { code: activated.code, retryAt: activated.retryAt };
        await txn.put(key, activated.player);
        return { code: "OK", player: activated.player, skill: { ...activated.skill, range: activated.player.activeSkill?.value || 0 } };
      }
      return { code: "INVALID_ACTION" };
    });
    if (result.code !== "OK") {
      ws.send(JSON.stringify({ type: "error", code: result.code, retryAt: result.retryAt || null }));
      return;
    }
    ws.send(JSON.stringify({
      type: result.selected ? "character_selected" : "skill_activated",
      characterId: result.player.characterId,
      skill: result.skill || null,
      player: publicPlayer(result.player)
    }));
    if (!result.selected && result.skill?.type === "scan") {
      const roster = await this.storage.list({ prefix: "player:", limit: MAX_PLAYERS });
      const radius = result.skill.range || 44;
      const targets = [...roster.values()].filter((candidate) => {
        if (candidate.playerId === result.player.playerId || !candidate.connected || candidate.eliminated) return false;
        const dx = candidate.position.x - result.player.position.x;
        const dz = candidate.position.z - result.player.position.z;
        return dx * dx + dz * dz <= radius * radius;
      }).map((candidate) => ({
        playerRef: candidate.playerRef,
        teamIndex: candidate.teamIndex,
        distance: Math.round(Math.hypot(candidate.position.x - result.player.position.x, candidate.position.z - result.player.position.z))
      }));
      ws.send(JSON.stringify({ type: "scan_results", targets, expiresAt: now + 4000 }));
    }
    await this.broadcastPlayerUpdate(result.player);
  }

  // Trusted server-side gameplay systems only. This method is deliberately
  // not exposed as an HTTP route or accepted as a WebSocket client message.
  // Future server-validated hazards/interactions must call this method after
  // determining a legitimate event; clients never choose damage values.
  async applyServerDamage(targetPlayerId, amount, eventId, cause = "gameplay", sourcePlayerId = null) {
    const allowedCauses = new Set(["gameplay", "storm", "fall", "disconnect"]);
    if (!validText(targetPlayerId, 1, 128)
      || !isFiniteNumber(amount) || amount <= 0 || amount > MAX_DAMAGE_PER_EVENT
      || !validText(eventId, 12, 96) || !/^[A-Za-z0-9_-]+$/.test(eventId)
      || !allowedCauses.has(cause)) {
      return { ok: false, code: "INVALID_DAMAGE_EVENT" };
    }

    const result = await this.storage.transaction(async (txn) => {
      const eventKey = "damage-event:" + eventId;
      if (await txn.get(eventKey)) return { code: "DUPLICATE_EVENT" };
      const playerKey = "player:" + targetPlayerId;
      const player = await txn.get(playerKey);
      if (!player) return { code: "PLAYER_NOT_FOUND" };
      if (player.eliminated === true) return { code: "PLAYER_ALREADY_ELIMINATED" };

      const healthBefore = Number.isFinite(player.health)
        ? Math.max(0, Math.min(MAX_HEALTH, player.health))
        : MAX_HEALTH;
      const disconnectElimination = cause === "disconnect";
      const shieldResult = disconnectElimination
        ? { shield: 0, absorbed: Number.isFinite(player.shield) ? Math.max(0, player.shield) : 0, remainingDamage: healthBefore }
        : absorbShieldDamage(player, amount);
      const armorLevel = Number.isSafeInteger(player.inventory?.armorLevel)
        ? Math.max(0, Math.min(3, player.inventory.armorLevel))
        : Math.max(0, Math.min(3, Number.isSafeInteger(player.inventory?.items?.armor_plate)
          ? player.inventory.items.armor_plate : 0));
      const armorReductionRate = disconnectElimination ? 0 : Math.min(0.30, armorLevel * 0.10);
      const armorAbsorbed = shieldResult.remainingDamage * armorReductionRate;
      const healthDamage = disconnectElimination
        ? healthBefore
        : shieldResult.remainingDamage - armorAbsorbed;
      const healthAfter = Math.max(0, healthBefore - healthDamage);
      const eliminated = healthAfter <= 0;
      const now = Date.now();
      let lootCrate = player.lootCrate || null;
      let remainingInventory = player.inventory;
      let vehicleChanged = false;
      if (eliminated && player.vehicleId) {
        const vehicleKey = "vehicle:" + player.vehicleId;
        const vehicle = await txn.get(vehicleKey);
        if (vehicle) {
          const wasDriver = vehicle.driverId === player.playerId;
          await txn.put(vehicleKey, {
            ...vehicle,
            driverId: wasDriver ? "" : vehicle.driverId,
            driverRef: wasDriver ? "" : vehicle.driverRef,
            passengerId: vehicle.passengerId === player.playerId ? "" : vehicle.passengerId,
            passengerRef: vehicle.passengerId === player.playerId ? "" : vehicle.passengerRef,
            speed: wasDriver ? 0 : vehicle.speed,
            lastInputAt: wasDriver ? 0 : vehicle.lastInputAt
          });
          vehicleChanged = true;
        }
      }
      if (eliminated && !player.eliminated) {
        const extracted = splitInventoryForLoot(player.inventory);
        remainingInventory = extracted.remainingInventory;
        const itemCount = Object.values(extracted.contents).reduce((sum, count) => sum + count, 0);
        lootCrate = {
          crateId: "crate_" + eventId,
          ownerPlayerId: player.playerId,
          position: { ...player.position },
          contents: extracted.contents,
          itemCount,
          createdAt: now
        };
        await txn.put("loot-crate:" + lootCrate.crateId, lootCrate);
      }
      const updated = {
        ...player,
        health: healthAfter,
        shield: shieldResult.shield,
        inventory: remainingInventory,
        eliminated,
        lootCrate,
        vehicleId: eliminated ? "" : (player.vehicleId || ""),
        vehicleSeat: eliminated ? "" : (player.vehicleSeat || ""),
        eliminatedAt: eliminated ? now : (player.eliminatedAt || null),
        lastDamageAt: now,
        lastDamageCause: cause,
        ...(eliminated ? { reconnectUntil: null } : {})
      };

      await txn.put(playerKey, updated);
      let attacker = null;
      if (validText(sourcePlayerId, 1, 128) && sourcePlayerId !== targetPlayerId) {
        const attackerKey = "player:" + sourcePlayerId;
        const storedAttacker = await txn.get(attackerKey);
        if (storedAttacker) {
          attacker = {
            ...storedAttacker,
            kills: (Number.isSafeInteger(storedAttacker.kills) ? storedAttacker.kills : 0) + (eliminated ? 1 : 0),
            damageDealt: (Number.isFinite(storedAttacker.damageDealt) ? storedAttacker.damageDealt : 0) + amount
          };
          await txn.put(attackerKey, attacker);
        }
      }
      await txn.put(eventKey, {
        targetPlayerId,
        sourcePlayerId: validText(sourcePlayerId, 1, 128) ? sourcePlayerId : null,
        amount,
        cause,
        createdAt: now
      });
      return { code: "OK", player: updated, attacker, vehicleChanged, damageApplied: healthBefore - healthAfter, shieldAbsorbed: shieldResult.absorbed, armorAbsorbed: Math.round(armorAbsorbed * 1000) / 1000 };
    });

    if (result.code !== "OK") return { ok: false, code: result.code };
    await this.broadcastPlayerUpdate(result.player);
    if (result.attacker) await this.broadcastPlayerUpdate(result.attacker);
    if (result.vehicleChanged) await this.broadcastVehicleSnapshot();
    await this.broadcastCombatEvent({
      type: "damage_state",
      targetRef: result.player.playerRef || "",
      health: result.player.health,
      shield: result.player.shield,
      shieldAbsorbed: result.shieldAbsorbed,
      armorAbsorbed: result.armorAbsorbed,
      damageApplied: result.damageApplied,
      eliminated: result.player.eliminated === true,
      position: result.player.position,
      serverTime: Date.now()
    });
    if (result.player.eliminated) await this.broadcastLootSnapshot();
    const matchResults = await this.finalizeMatchIfComplete();
    return {
      ok: true,
      damageApplied: result.damageApplied,
      matchResults,
      shieldAbsorbed: result.shieldAbsorbed,
      armorAbsorbed: result.armorAbsorbed,
      player: publicPlayer(result.player)
    };
  }

  async persistMatchSettlement(matchId) {
    if (!this.env.DB || !validText(matchId, 8, 40)) return false;
    const meta = await this.storage.get("meta");
    if (!meta || meta.matchId !== matchId || !meta.matchResults || meta.settlementStatus === "complete") return meta?.settlementStatus === "complete";
    const rows = Array.isArray(meta.matchSettlement) ? meta.matchSettlement : [];
    if (!rows.length) return false;
    const statements = rows.filter((row) => validText(row.userId, 1, 128))
      .flatMap((row) => {
        const characterId = validText(row.characterId, 2, 48) ? row.characterId : "kael_vanguard";
        const masteryXp = masteryXpForVerifiedMatch(row);
        return [
          this.env.DB.prepare(
            "INSERT OR IGNORE INTO verified_match_results (match_id, user_id, placement, kills, damage_dealt, survival_seconds, winner, completed_at) VALUES (?, ?, ?, ?, ?, ?, ?, ?)"
          ).bind(
            matchId,
            row.userId,
            row.placement,
            row.kills,
            row.damageDealt,
            row.survivalSeconds,
            row.winner ? 1 : 0,
            meta.matchResults.completedAt
          ),
          this.env.DB.prepare(
            "INSERT OR IGNORE INTO player_character_mastery_matches (match_id, user_id, character_id, xp_earned, completed_at) VALUES (?, ?, ?, ?, ?)"
          ).bind(matchId, row.userId, characterId, masteryXp, meta.matchResults.completedAt)
        ];
      });
    if (!statements.length) return false;
    try {
      await this.env.DB.batch(statements);
      await this.storage.put("meta", { ...meta, settlementStatus: "complete", settlementSavedAt: Date.now() });
      return true;
    } catch {
      // Keep the private settlement payload in Durable Object storage. The alarm
      // retries the idempotent D1 inserts; no client can submit or alter these rows.
      await this.storage.setAlarm(Date.now() + 30_000);
      return false;
    }
  }


  async cleanupLiveKitRooms(matchId) {
    if (!this.env?.LIVEKIT_URL || !this.env?.LIVEKIT_API_KEY || !this.env?.LIVEKIT_API_SECRET) return false;
    const meta = await this.storage.get("meta");
    if (!meta || meta.matchId !== matchId || !meta.matchResults) return false;
    const roster = await this.storage.list({ prefix: "player:", limit: MAX_PLAYERS });
    const teamIds = [...new Set([...roster.values()]
      .map((player) => player?.teamId)
      .filter((teamId) => validText(teamId, 1, 96)))];
    const pending = new Set(Array.isArray(meta.voiceCleanupPending) ? meta.voiceCleanupPending : teamIds);
    let changed = false;
    for (const teamId of pending) {
      try {
        await deleteLiveKitTeamRoom({
          apiKey: this.env.LIVEKIT_API_KEY,
          apiSecret: this.env.LIVEKIT_API_SECRET,
          serverUrl: this.env.LIVEKIT_URL,
          matchId,
          teamId
        });
        pending.delete(teamId);
        changed = true;
      } catch {
        // Keep failed rooms pending; alarm() retries with bounded backoff.
      }
    }
    const freshMeta = await this.storage.get("meta");
    if (freshMeta?.matchId === matchId) {
      await this.storage.put("meta", {
        ...freshMeta,
        voiceCleanupPending: [...pending],
        voiceCleanupCompletedAt: pending.size === 0 ? Date.now() : (freshMeta.voiceCleanupCompletedAt || 0)
      });
    }
    return pending.size === 0;
  }

  async finalizeMatchIfComplete(force = false) {
    const completed = await this.storage.transaction(async (txn) => {
      const meta = await txn.get("meta");
      if (!meta) return null;
      if (meta.matchResults) {
        return { result: meta.matchResults, newlyFinalized: false };
      }
      const roster = await txn.list({ prefix: "player:", limit: MAX_PLAYERS });
      const players = [...roster.values()];
      if (!players.length || (players.length < 2 && !force)) return null;

      const teams = new Map();
      for (const player of players) {
        const teamId = player.teamId || player.playerId;
        if (!teams.has(teamId)) teams.set(teamId, []);
        teams.get(teamId).push(player);
      }
      const rankedTeams = [...teams.entries()].map(([teamId, members]) => {
        const active = members.some((member) => member.eliminated !== true);
        const eliminatedTimes = members
          .filter((member) => member.eliminated === true && Number.isFinite(member.eliminatedAt))
          .map((member) => member.eliminatedAt);
        return {
          teamId,
          members,
          active,
          lastEliminatedAt: eliminatedTimes.length ? Math.max(...eliminatedTimes) : 0
        };
      });
      const activeTeams = rankedTeams.filter((team) => team.active);
      if (activeTeams.length > 1 && !force) return null;

      rankedTeams.sort((a, b) => {
        if (a.active !== b.active) return a.active ? -1 : 1;
        if (force && a.active && b.active) {
          const aHealth = Math.max(...a.members.filter((member) => member.eliminated !== true).map((member) => Number.isFinite(member.health) ? member.health : 0));
          const bHealth = Math.max(...b.members.filter((member) => member.eliminated !== true).map((member) => Number.isFinite(member.health) ? member.health : 0));
          if (aHealth !== bHealth) return bHealth - aHealth;
          const aKills = a.members.reduce((sum, member) => sum + (Number.isSafeInteger(member.kills) ? member.kills : 0), 0);
          const bKills = b.members.reduce((sum, member) => sum + (Number.isSafeInteger(member.kills) ? member.kills : 0), 0);
          if (aKills !== bKills) return bKills - aKills;
        }
        if (a.lastEliminatedAt !== b.lastEliminatedAt) return b.lastEliminatedAt - a.lastEliminatedAt;
        return String(a.teamId).localeCompare(String(b.teamId));
      });
      const completedAt = Date.now();
      const resultPlayers = [];
      const settlementPlayers = [];
      rankedTeams.forEach((team, teamIndex) => {
        const teamPlacement = teamIndex + 1;
        for (const member of team.members) {
          const startAt = Number.isFinite(member.joinedAt) ? member.joinedAt : completedAt;
          const endAt = Number.isFinite(member.eliminatedAt) ? member.eliminatedAt : completedAt;
          const row = {
            placement: teamPlacement,
            kills: Number.isSafeInteger(member.kills) ? member.kills : 0,
            damageDealt: Math.round((Number.isFinite(member.damageDealt) ? member.damageDealt : 0) * 10) / 10,
            survivalSeconds: Math.max(0, Math.floor((endAt - startAt) / 1000)),
            winner: teamIndex === 0 && (team.active || force)
          };
          resultPlayers.push({
            playerRef: member.playerRef || "",
            teamIndex: Number.isSafeInteger(member.teamIndex) ? member.teamIndex : 0,
            teamPlacement,
            placement: teamPlacement,
            kills: row.kills,
            damageDealt: row.damageDealt,
            survivalSeconds: row.survivalSeconds,
            eliminated: member.eliminated === true,
            winner: row.winner
          });
          if (validText(member.playerId, 1, 128)) {
            settlementPlayers.push({
              userId: member.playerId,
              characterId: member.characterId || "kael_vanguard",
              ...row
            });
          }
        }
      });
      resultPlayers.sort((a, b) => a.teamPlacement - b.teamPlacement || a.teamIndex - b.teamIndex || a.playerRef.localeCompare(b.playerRef));
      const result = {
        matchId: meta.matchId || "",
        completedAt,
        playerCount: players.length,
        teamCount: rankedTeams.length,
        winnerTeamIndex: Number.isSafeInteger(rankedTeams[0]?.members[0]?.teamIndex) ? rankedTeams[0].members[0].teamIndex : 0,
        players: resultPlayers
      };
      await txn.put("meta", {
        ...meta,
        runtimeStatus: "results",
        matchResults: result,
        matchSettlement: settlementPlayers,
        settlementStatus: "pending",
        resultsExpiresAt: completedAt + MATCH_RESULTS_RETENTION_MS
      });
      return { result, newlyFinalized: true };
    });
    if (!completed) return null;
    await this.persistMatchSettlement(completed.result.matchId);
    if (completed.newlyFinalized) {
      await this.broadcastCombatEvent({ type: "match_results", results: completed.result });
      if (this.env?.LIVEKIT_URL && this.env?.LIVEKIT_API_KEY && this.env?.LIVEKIT_API_SECRET) {
        const roster = await this.storage.list({ prefix: "player:", limit: MAX_PLAYERS });
        const teamIds = [...new Set([...roster.values()].map((player) => player?.teamId)
          .filter((teamId) => validText(teamId, 1, 96)))];
        await this.storage.put("meta", {
          ...(await this.storage.get("meta")),
          voiceCleanupPending: teamIds,
          voiceCleanupCompletedAt: 0
        });
        const complete = await this.cleanupLiveKitRooms(completed.result.matchId);
        if (!complete) await this.storage.setAlarm(Date.now() + 30_000);
      }
    }
    return completed.result;
  }

  // MP rewards can only be issued by trusted server-side pickup/objective
  // validation. No player-controlled WebSocket message can award MP.
  async addServerMP(targetPlayerId, amount, eventId, cause = "pickup") {
    const allowedCauses = new Set(["pickup", "objective", "bonus", "system"]);
    if (!validText(targetPlayerId, 1, 128)
      || !isFiniteNumber(amount) || amount <= 0 || amount > MAX_MP
      || !validText(eventId, 12, 96) || !/^[A-Za-z0-9_-]+$/.test(eventId)
      || !allowedCauses.has(cause)) {
      return { ok: false, code: "INVALID_MP_EVENT" };
    }

    const result = await this.storage.transaction(async (txn) => {
      const eventKey = "mp-event:" + eventId;
      if (await txn.get(eventKey)) return { code: "DUPLICATE_EVENT" };
      const playerKey = "player:" + targetPlayerId;
      const player = await txn.get(playerKey);
      if (!player) return { code: "PLAYER_NOT_FOUND" };
      if (player.eliminated === true) return { code: "PLAYER_ELIMINATED" };
      const before = Number.isFinite(player.mp)
        ? Math.max(0, Math.min(MAX_MP, player.mp))
        : 0;
      const after = Math.min(MAX_MP, before + amount);
      const awarded = after - before;
      const now = Date.now();
      const updated = { ...player, mp: after, lastMPGainAt: now, lastMPGainCause: cause };
      await txn.put(playerKey, updated);
      await txn.put(eventKey, { targetPlayerId, amount, awarded, cause, createdAt: now });
      return { code: "OK", player: updated, awarded };
    });

    if (result.code !== "OK") return { ok: false, code: result.code };
    await this.broadcastPlayerUpdate(result.player);
    return { ok: true, awarded: result.awarded, player: publicPlayer(result.player) };
  }

  async archiveFinishedMatch(meta, now) {
    if (!meta || meta.settlementStatus !== "complete"
      || (Array.isArray(meta.voiceCleanupPending) && meta.voiceCleanupPending.length > 0)) {
      return false;
    }
    const stored = await this.storage.list({ limit: 1000 });
    for (const key of stored.keys()) {
      if (key !== "meta") await this.storage.delete(key);
    }
    const latest = await this.storage.get("meta");
    if (latest?.matchId !== meta.matchId || !latest.matchResults) return false;
    const archived = { ...latest, runtimeStatus: "archived", archivedAt: now };
    delete archived.matchSettlement;
    delete archived.voiceCleanupPending;
    await this.storage.put("meta", archived);
    await this.storage.deleteAlarm();
    return true;
  }

  async expireDisconnectedPlayers(now) {
    const roster = await this.storage.list({ prefix: "player:", limit: MAX_PLAYERS });
    for (const player of roster.values()) {
      if (!player || player.connected === true || player.eliminated === true) continue;
      const reconnectUntil = Number.isSafeInteger(player.reconnectUntil)
        ? player.reconnectUntil
        : (Number.isFinite(player.lastSeenAt) ? player.lastSeenAt + PLAYER_RECONNECT_GRACE_MS : null);
      if (reconnectUntil === null || reconnectUntil > now) continue;
      const safePlayerId = String(player.playerId || "").replace(/[^A-Za-z0-9_-]/g, "").slice(0, 40);
      if (!safePlayerId) continue;
      await this.applyServerDamage(
        player.playerId,
        MAX_DAMAGE_PER_EVENT,
        "disconnect_" + safePlayerId + "_" + String(reconnectUntil),
        "disconnect"
      );
    }
  }

  async alarm() {
    const meta = await this.storage.get("meta");
    const now = Date.now();
    if (meta?.matchResults || meta?.runtimeStatus === "results") {
      let retryNeeded = false;
      if (meta.settlementStatus !== "complete") {
        const saved = await this.persistMatchSettlement(meta.matchId);
        if (!saved) retryNeeded = true;
      }
      const latest = await this.storage.get("meta");
      if (Array.isArray(latest?.voiceCleanupPending) && latest.voiceCleanupPending.length > 0) {
        const complete = await this.cleanupLiveKitRooms(latest.matchId);
        if (!complete) retryNeeded = true;
      }
      const refreshed = await this.storage.get("meta");
      if (retryNeeded || refreshed?.settlementStatus !== "complete") {
        await this.storage.setAlarm(now + 30_000);
      } else {
        const archiveAt = Number.isFinite(refreshed.resultsExpiresAt)
          ? refreshed.resultsExpiresAt
          : now + MATCH_RESULTS_RETENTION_MS;
        if (archiveAt <= now) {
          await this.archiveFinishedMatch(refreshed, now);
        } else {
          await this.storage.setAlarm(archiveAt);
        }
      }
      return;
    }

    if (meta?.runtimeStatus === "reserved" && !meta.startedAt) {
      const createdAt = Number.isFinite(meta.createdAt) ? meta.createdAt : now;
      const reservedUntil = createdAt + RESERVED_INSTANCE_TTL_MS;
      const storedGrants = await this.storage.list({ prefix: "grant:", limit: MAX_PLAYERS });
      for (const [key, grant] of storedGrants.entries()) {
        if (!Number.isFinite(grant?.expiresAt) || grant.expiresAt <= now) {
          await this.storage.delete(key);
          const pending = await this.storage.get("pending:" + (grant?.playerId || ""));
          if (pending?.grantHash === key.slice("grant:".length)) {
            await this.storage.delete("pending:" + grant.playerId);
          }
        }
      }
      if (reservedUntil <= now) {
        const pendingEntries = await this.storage.list({ prefix: "pending:", limit: MAX_PLAYERS });
        const remainingGrants = await this.storage.list({ prefix: "grant:", limit: MAX_PLAYERS });
        for (const key of pendingEntries.keys()) await this.storage.delete(key);
        for (const key of remainingGrants.keys()) await this.storage.delete(key);
        await this.storage.put("meta", {
          ...meta,
          runtimeStatus: "abandoned",
          abandonedAt: now
        });
        await this.storage.deleteAlarm();
      } else {
        await this.storage.setAlarm(reservedUntil);
      }
      return;
    }

    if (!meta?.startedAt) return;
    await this.expireDisconnectedPlayers(now);
    const afterDisconnects = await this.storage.get("meta");
    if (afterDisconnects?.matchResults || afterDisconnects?.runtimeStatus === "results") {
      await this.storage.setAlarm(now + 30_000);
      return;
    }
    const airdropsChanged = await this.spawnScheduledAirdrops(meta, now);
    const storedWalls = await this.storage.list({ prefix: "energy-wall:", limit: MAX_PLAYERS * 2 });
    let expiredWallsChanged = false;
    for (const [key, wall] of storedWalls.entries()) {
      if (!isEnergyWallActive(wall, now)) {
        await this.storage.delete(key);
        expiredWallsChanged = true;
      }
    }
    if (expiredWallsChanged) await this.broadcastEnergyWalls();
    if (airdropsChanged) await this.broadcastLootSnapshot();
    const storm = getStormState(meta.startedAt, now);
    if (storm.matchComplete) {
      await this.finalizeMatchIfComplete(true);
      const completedMeta = await this.storage.get("meta");
      if (completedMeta?.matchResults) {
        if (completedMeta.settlementStatus === "complete") {
          await this.storage.setAlarm(Number.isFinite(completedMeta.resultsExpiresAt)
            ? completedMeta.resultsExpiresAt
            : now + MATCH_RESULTS_RETENTION_MS);
        } else {
          await this.storage.setAlarm(now + 30_000);
        }
      }
      return;
    }

    const lastTickAt = Number.isFinite(meta.stormLastTickAt) ? meta.stormLastTickAt : meta.startedAt;
    if (now - lastTickAt >= STORM_TICK_MS) {
      const roster = await this.storage.list({ prefix: "player:", limit: MAX_PLAYERS });
      for (const player of roster.values()) {
        if (!player || player.eliminated === true || !isOutsideStorm(player.position, storm)) continue;
        const eventBucket = Math.floor(now / STORM_TICK_MS);
        const safePlayerId = String(player.playerId || "").replace(/[^A-Za-z0-9_-]/g, "").slice(0, 40);
        await this.applyServerDamage(
          player.playerId,
          STORM_DAMAGE_PER_TICK,
          "storm_" + safePlayerId + "_" + String(eventBucket),
          "storm"
        );
      }
      const freshMeta = await this.storage.get("meta");
      if (freshMeta && !freshMeta.matchResults) {
        await this.storage.put("meta", { ...freshMeta, stormLastTickAt: now });
      }
    }

    await this.broadcastCombatEvent({
      type: "storm_state",
      ...storm,
      airdrops: this.getAirdropStates(meta, now),
      serverTime: now,
      damagePerTick: STORM_DAMAGE_PER_TICK,
      tickIntervalMs: STORM_TICK_MS
    });
    await this.storage.setAlarm(now + STORM_TICK_MS);
  }

  async webSocketClose(ws, code, reason) {
    await this.markDisconnected(ws);
    if (code >= 1000 && code < 5000 && ![1004, 1005, 1006, 1015].includes(code)) {
      ws.close(code, reason);
    } else {
      ws.close();
    }
  }

  async webSocketError(ws) {
    await this.markDisconnected(ws);
  }

  async markDisconnected(ws) {
    const attachment = ws.deserializeAttachment();
    if (!attachment?.playerId) return;
    const key = "player:" + attachment.playerId;
    const player = await this.storage.get(key);
    if (!player || player.connectionId !== attachment.connectionId || player.connected !== true) return;
    const now = Date.now();
    let vehicleChanged = false;
    if (player.vehicleId) {
      const vehicleKey = "vehicle:" + player.vehicleId;
      const vehicle = await this.storage.get(vehicleKey);
      if (vehicle) {
        const wasDriver = vehicle.driverId === player.playerId;
        const updatedVehicle = {
          ...vehicle,
          driverId: wasDriver ? "" : vehicle.driverId,
          driverRef: wasDriver ? "" : vehicle.driverRef,
          passengerId: vehicle.passengerId === player.playerId ? "" : vehicle.passengerId,
          passengerRef: vehicle.passengerId === player.playerId ? "" : vehicle.passengerRef,
          speed: wasDriver ? 0 : vehicle.speed,
          lastInputAt: wasDriver ? 0 : vehicle.lastInputAt
        };
        await this.storage.put(vehicleKey, updatedVehicle);
        vehicleChanged = true;
      }
    }
    const updated = {
      ...player,
      connected: false,
      lastSeenAt: now,
      disconnectedAt: now,
      reconnectUntil: now + PLAYER_RECONNECT_GRACE_MS,
      vehicleId: "",
      vehicleSeat: ""
    };
    await this.storage.put(key, updated);
    await this.broadcastPlayerUpdate(updated);
    if (vehicleChanged) await this.broadcastVehicleSnapshot();
    // A stale socket exits above on connectionId mismatch; only the active
    // player disconnect can revoke that player\u2019s existing team voice session.
    if (this.env?.LIVEKIT_URL && this.env?.LIVEKIT_API_KEY && this.env?.LIVEKIT_API_SECRET
      && validText(player.teamId, 1, 96)) {
      const matchId = (await this.storage.get("meta"))?.matchId;
      if (validText(matchId, 1, 64)) {
        try {
          await removeLiveKitParticipant({
            apiKey: this.env.LIVEKIT_API_KEY,
            apiSecret: this.env.LIVEKIT_API_SECRET,
            serverUrl: this.env.LIVEKIT_URL,
            userId: player.playerId,
            matchId,
            teamId: player.teamId
          });
        } catch {
          // Provider cleanup must not interrupt authoritative match handling.
        }
      }
    }
  }

  async broadcastPlayerUpdate(player) {
    const matchId = (await this.storage.get("meta"))?.matchId || "";
    const packet = JSON.stringify({
      type: "player_update",
      matchId,
      serverTime: Date.now(),
      player: publicPlayer(player)
    });
    for (const socket of this.state.getWebSockets()) {
      try { socket.send(packet); } catch {}
    }
  }

  async broadcastSnapshot(matchId) {
    const roster = await this.storage.list({ prefix: "player:", limit: MAX_PLAYERS });
    const players = [...roster.values()].map(publicPlayer);
    const packet = JSON.stringify({
      type: "state",
      matchId,
      serverTime: Date.now(),
      players
    });
    for (const socket of this.state.getWebSockets()) {
      try {
        socket.send(packet);
      } catch {
        // A broken socket is cleaned up by the runtime close/error callback.
      }
    }
  }
}
