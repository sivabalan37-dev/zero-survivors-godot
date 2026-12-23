// Shared X/Z collision model for the Veyra Island greybox.
// Keep these box centers/dimensions aligned with scripts/veyra_island.gd.
export const WORLD_LIMIT = 106;
export const PLAYER_COLLISION_RADIUS = 0.55;

const LOCATIONS = [
  [0, 0, "tower"],
  [-62, -48, "lab"],
  [55, -58, "yard"],
  [-82, 55, "fort"],
  [78, 55, "harbor"],
  [-20, 76, "village"],
  [20, 30, "market"],
  [72, -4, "airstrip"],
  [-8, -78, "dam"],
  [-82, -5, "quarry"],
  [40, 82, "marsh"],
  [98, 18, "lighthouse"]
];

function addBox(boxes, centerX, centerZ, width, depth) {
  const halfWidth = width / 2;
  const halfDepth = depth / 2;
  boxes.push({
    minX: centerX - halfWidth,
    maxX: centerX + halfWidth,
    minZ: centerZ - halfDepth,
    maxZ: centerZ + halfDepth
  });
}

function buildCollisionBoxes() {
  const boxes = [];
  for (const [poiX, poiZ, kind] of LOCATIONS) {
    const count = kind === "village" || kind === "market" ? 6 : kind === "lab" ? 4 : 3;
    for (let index = 0; index < count; index++) {
      const localX = (index % 3) * 9 - 9;
      const localZ = Math.floor(index / 3) * 10 + 8;
      addBox(boxes, poiX + localX, poiZ + localZ, 7, 7);
    }

    if (kind === "tower" || kind === "lighthouse") {
      addBox(boxes, poiX, poiZ, 8, 8);
    } else if (kind === "airstrip") {
      // The runway is a thin ground slab; only the solid hangar blocks movement.
      addBox(boxes, poiX - 12, poiZ - 18, 16, 12);
    } else if (kind === "dam") {
      addBox(boxes, poiX, poiZ, 34, 5);
    } else if (kind === "fort" || kind === "quarry") {
      for (const localX of [-12, 12]) {
        for (const localZ of [-8, 8]) {
          addBox(boxes, poiX + localX, poiZ + localZ, 9, 8);
        }
      }
    }
  }
  return boxes;
}

const COLLISION_BOXES = buildCollisionBoxes();

function clamp(value, minimum, maximum) {
  return Math.max(minimum, Math.min(maximum, value));
}

export function isWorldPositionBlocked(x, z, radius = PLAYER_COLLISION_RADIUS) {
  if (!Number.isFinite(x) || !Number.isFinite(z) || !Number.isFinite(radius) || radius < 0) return true;
  for (const box of COLLISION_BOXES) {
    const nearestX = clamp(x, box.minX, box.maxX);
    const nearestZ = clamp(z, box.minZ, box.maxZ);
    const dx = x - nearestX;
    const dz = z - nearestZ;
    if (dx * dx + dz * dz < radius * radius) return true;
  }
  return false;
}

export function isWorldPositionSafe(x, z, radius = PLAYER_COLLISION_RADIUS) {
  if (!Number.isFinite(x) || !Number.isFinite(z) || !Number.isFinite(radius) || radius < 0) return false;
  if (Math.abs(x) > WORLD_LIMIT - radius || Math.abs(z) > WORLD_LIMIT - radius) return false;
  return !isWorldPositionBlocked(x, z, radius);
}

// Spawn a full team only where all four possible member offsets are clear.
// Solo/Duo use only a subset, but the same zones remain reusable by every mode.
export function isSafeTeamSpawnCenter(x, z) {
  const offsets = [[-1.5, -1.5], [1.5, -1.5], [-1.5, 1.5], [1.5, 1.5]];
  return offsets.every(([offsetX, offsetZ]) => isWorldPositionSafe(x + offsetX, z + offsetZ));
}

export function getCollisionBoxCount() {
  return COLLISION_BOXES.length;
}
