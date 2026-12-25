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
    position: Object.freeze({ x, z }),
    facing: Math.atan2(Math.sin(facing), Math.cos(facing)),
    width: ENERGY_WALL.width,
    height: ENERGY_WALL.height,
    thickness: ENERGY_WALL.thickness,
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
  const applied = Math.min(wall.durability, damage);
  const durability = Math.max(0, wall.durability - applied);
  return { ...wall, durability, destroyed: durability === 0 };
}

export function isEnergyWallBlocked(x, z, radius = 0.55, walls = [], now = Date.now()) {
  if (![x, z, radius, now].every(Number.isFinite) || radius < 0 || !Array.isArray(walls)) return true;
  for (const wall of walls) {
    if (!isEnergyWallActive(wall, now)) continue;
    const dx = x - wall.position.x;
    const dz = z - wall.position.z;
    const facing = wall.facing;
    const localX = dx * Math.cos(facing) + dz * Math.sin(facing);
    const localZ = -dx * Math.sin(facing) + dz * Math.cos(facing);
    const halfWidth = wall.width / 2;
    const halfThickness = wall.thickness / 2;
    const nearestX = Math.max(-halfWidth, Math.min(halfWidth, localX));
    const nearestZ = Math.max(-halfThickness, Math.min(halfThickness, localZ));
    const offsetX = localX - nearestX;
    const offsetZ = localZ - nearestZ;
    if (offsetX * offsetX + offsetZ * offsetZ < radius * radius) return true;
  }
  return false;
}

export function findEnergyWallOnSegment(start, end, walls = [], now = Date.now()) {
  if (!start || !end || ![start.x, start.z, end.x, end.z, now].every(Number.isFinite) || !Array.isArray(walls)) return null;
  let nearest = null;
  for (const wall of walls) {
    if (!isEnergyWallActive(wall, now)) continue;
    const dx = end.x - start.x;
    const dz = end.z - start.z;
    const cos = Math.cos(wall.facing);
    const sin = Math.sin(wall.facing);
    const sx = (start.x - wall.position.x) * cos + (start.z - wall.position.z) * sin;
    const sz = -(start.x - wall.position.x) * sin + (start.z - wall.position.z) * cos;
    const vx = dx * cos + dz * sin;
    const vz = -dx * sin + dz * cos;
    const hx = wall.width / 2;
    const hz = wall.thickness / 2;
    let tMin = 0;
    let tMax = 1;
    for (const [origin, velocity, half] of [[sx, vx, hx], [sz, vz, hz]]) {
      if (Math.abs(velocity) < 1e-9) {
        if (origin < -half || origin > half) { tMin = 2; break; }
        continue;
      }
      let t1 = (-half - origin) / velocity;
      let t2 = (half - origin) / velocity;
      if (t1 > t2) [t1, t2] = [t2, t1];
      tMin = Math.max(tMin, t1);
      tMax = Math.min(tMax, t2);
      if (tMin > tMax) break;
    }
    if (tMin <= tMax && tMin >= 0 && tMin <= 1 && (!nearest || tMin < nearest.t)) {
      nearest = { wall, t: tMin };
    }
  }
  return nearest?.wall || null;
}
