export const ENERGY_WALL = Object.freeze({
  lifetimeMs: 18000,
  durability: 180,
  maxPlacementDistance: 3.5,
  width: 5,
  height: 2.8,
  thickness: 0.35,
  cooldownMs: 12000
});

export function createEnergyWall({ wallId, ownerId, x, z, facing, now = Date.now() }) {
  if (typeof wallId !== "string" || wallId.length < 1 || wallId.length > 96) return null;
  if (typeof ownerId !== "string" || ownerId.length < 1 || ownerId.length > 128) return null;
  if (![x, z, facing, now].every(Number.isFinite)) return null;
  if (Math.abs(x) > 106 || Math.abs(z) > 106) return null;
  return Object.freeze({
    wallId,
    ownerId,
    position: { x, z },
    facing: Math.atan2(Math.sin(facing), Math.cos(facing)),
    width: ENERGY_WALL.width,
    height: ENERGY_WALL.height,
    durability: ENERGY_WALL.durability,
    createdAt: now,
    expiresAt: now + ENERGY_WALL.lifetimeMs
  });
}

export function isEnergyWallActive(wall, now = Date.now()) {
  return Boolean(wall && Number.isFinite(wall.expiresAt) && wall.expiresAt > now &&
    Number.isFinite(wall.durability) && wall.durability > 0);
}

export function damageEnergyWall(wall, damage, now = Date.now()) {
  if (!isEnergyWallActive(wall, now) || !Number.isFinite(damage) || damage <= 0) return null;
  const applied = Math.min(ENERGY_WALL.durability, damage);
  const durability = Math.max(0, wall.durability - applied);
  return { ...wall, durability, destroyed: durability === 0 };
}
