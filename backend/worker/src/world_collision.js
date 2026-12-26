// Shared X/Z collision model for the Veyra Island greybox.
// Keep POI, bridge, channel and tree footprints aligned with scripts/veyra_island.gd.
export const WORLD_LIMIT = 106;
export const PLAYER_COLLISION_RADIUS = 0.55;
export const TREE_TRUNK_RADIUS = 0.4;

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

export const TREE_POSITIONS = [
  [80.95, 34.41],
  [-52.32, 19.43],
  [-16.14, -36.4],
  [93.19, 15.07],
  [-42.59, 27.57],
  [-1.98, -44.12],
  [-8.28, -90.59],
  [-87.02, 21.71],
  [1.81, 50.56],
  [-83.6, -20.34],
  [-71.08, 28.2],
  [-34.09, -9.64],
  [49.33, 81.66],
  [0.62, 56.54],
  [48.31, -86.82],
  [-4.11, 58.67],
  [-15.55, -26.86],
  [-23.23, -63.04],
  [6.21, -27.42],
  [53.18, -78.91],
  [-73.7, 39.71],
  [56.44, -35.57],
  [36.96, 22.9],
  [14.29, 75.11],
  [-31.87, 14.09],
  [-34.05, 84.37],
  [-20.13, 50.14],
  [47.98, -20.19],
  [68.02, 29.9],
  [27.83, -68.82],
  [38.95, -9.89],
  [-18.78, -102.91],
  [-38.63, 54.72],
  [48.44, 77.28],
  [49.92, -67.8],
  [12.42, -28.83],
  [62.93, -42.72],
  [75.01, -69.88],
  [-25.2, 16.64],
  [-76.53, -30.21],
  [83.37, -29.39],
  [-39.22, -61.29],
  [-37.41, -75.88],
  [32.31, 11.28],
  [-18.12, -58.41],
  [72.39, -56.51],
  [-33.46, 18.4],
  [51.95, 7.29],
  [43.9, -69.68],
  [69.65, -48.58],
  [95.42, -35.35],
  [29.18, 82.53],
  [26.26, -77.88],
  [-1.46, 62.28],
  [-8.16, 40.11],
  [32.33, -33.78],
  [-47.26, 55.4],
  [50.41, -47.63],
  [-43.44, 45.34],
  [22.84, 4.5],
  [31.86, 67.27],
  [-4.95, 45.02],
  [-20.89, 67.37],
  [-32.12, 53.39],
  [46.04, 14.29],
  [-2.23, 14.74],
  [0.29, -25.79],
  [-72.04, 11.63],
  [70.91, 73.98],
  [-40.92, -52.26],
  [-89.35, 32.56],
  [9.01, 26.94],
  [-40.65, 5.56],
  [-52.7, -73.12],
  [53.52, -57.94],
  [39.97, 94.65],
  [87.79, -45],
  [56.59, -11.49],
  [61.54, 11.24],
  [-81.41, 42.78],
  [87.33, -32.37],
  [4.84, 73.03],
  [-79.15, -2.22],
  [-44.57, -32.57],
  [15.7, -36.48],
  [-78.31, 69.49],
  [-0.08, 19.99],
  [-15.28, -99.85],
  [9.06, 69.61],
  [93.32, -19.62]
];

export const WATER_CHANNELS = [
  { startX: -35, startZ: -110, endX: -8, endZ: 110, width: 7 },
  { startX: 110, startZ: -30, endX: 45, endZ: 35, width: 5 },
  { startX: -8, startZ: -110, endX: 20, endZ: -70, width: 4 }
];

// Bridge axis is the long deck direction. Width spans across that axis.
export const BRIDGES = [
  { centerX: -23, centerZ: -12, axisX: 0.9926, axisZ: -0.1218, width: 10, length: 18 },
  { centerX: 90, centerZ: -10, axisX: 0.70710678, axisZ: 0.70710678, width: 10, length: 16 },
  { centerX: 6, centerZ: -91, axisX: 0.8192, axisZ: -0.5735, width: 10, length: 18 }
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

// The online character root is anchored at y=1.2 on the flat island floor.
// Building heights below are shifted by that same trusted spawn baseline.
export const BASE_PLAYER_GROUND_Y = 1.2;
export const SERVER_PLAYER_HEIGHT = 1.8;
const BUILDING_Y_OFFSET = BASE_PLAYER_GROUND_Y;
const STEP_UP_LIMIT = 0.48;

function buildingWall(minX, maxX, minZ, maxZ, minWorldY, maxWorldY) {
  return {
    minX, maxX, minZ, maxZ,
    minY: minWorldY + BUILDING_Y_OFFSET,
    maxY: maxWorldY + BUILDING_Y_OFFSET
  };
}

// Wall-only collision; doorway openings are deliberately left out of these
// rectangles. Floors and stair treads are represented by getWorldGroundHeight.
const BUILDING_WALLS = [
  // Greenfall residence: center (-3, 69), front doorway centered at x=-3.
  buildingWall(-9, 3, 63.86, 64.14, 0, 3.2),
  buildingWall(-9.14, -8.86, 64, 74, 0, 3.2),
  buildingWall(2.86, 3.14, 64, 74, 0, 3.2),
  buildingWall(-9, -4, 73.86, 74.14, 0, 3.2),
  buildingWall(-2, 3, 73.86, 74.14, 0, 3.2),
  buildingWall(-4, -2, 73.86, 74.14, 2.35, 3.2),

  // Rustyard garage: center (70, -70).
  buildingWall(61, 79, -78.15, -77.85, 0, 8),
  buildingWall(60.85, 61.15, -78, -62, 0, 8),
  buildingWall(78.85, 79.15, -78, -62, 0, 4),
  buildingWall(61, 64.6, -62.15, -61.85, 0, 4),
  buildingWall(75.4, 79, -62.15, -61.85, 0, 4),
  buildingWall(64.6, 75.4, -62.15, -61.85, 3.1, 4),
  // Upper-right wall has a stair doorway between z=-76 and z=-71.
  buildingWall(78.85, 79.15, -71, -66, 4, 8),
  buildingWall(78.85, 79.15, -78, -76, 4, 8)
];

function insideBoxWithRadius(x, z, radius, box) {
  const nearestX = clamp(x, box.minX, box.maxX);
  const nearestZ = clamp(z, box.minZ, box.maxZ);
  const dx = x - nearestX;
  const dz = z - nearestZ;
  return dx * dx + dz * dz < radius * radius;
}

export function isWorldPositionBlockedAtHeight(
  x, y, z, radius = PLAYER_COLLISION_RADIUS, height = SERVER_PLAYER_HEIGHT
) {
  if (!Number.isFinite(y) || !Number.isFinite(height) || height <= 0) return true;
  if (isWorldPositionBlocked(x, z, radius)) return true;
  const playerMinY = y;
  const playerMaxY = y + height;
  return BUILDING_WALLS.some((wall) =>
    playerMaxY > wall.minY && playerMinY < wall.maxY
      && insideBoxWithRadius(x, z, radius, wall)
  );
}

// Dynamic panels are separate from static wall geometry so the doorway gaps
// remain walkable only when the Durable Object's authoritative state is open.
// Missing or malformed state deliberately fails closed.
export function isBuildingDoorBlockedAtHeight(
  x, y, z, buildingStates = {}, radius = PLAYER_COLLISION_RADIUS, height = SERVER_PLAYER_HEIGHT
) {
  if (!Number.isFinite(x) || !Number.isFinite(y) || !Number.isFinite(z)
    || !Number.isFinite(radius) || radius < 0 || !Number.isFinite(height) || height <= 0) return true;

  const doors = [
    {
      id: "greenfall_house",
      minX: -4, maxX: -2, minZ: 73.86, maxZ: 74.14,
      minY: BASE_PLAYER_GROUND_Y, maxY: BASE_PLAYER_GROUND_Y + 2.35
    },
    {
      id: "rustyard_garage",
      minX: 64.6, maxX: 75.4, minZ: -62.15, maxZ: -61.85,
      minY: BASE_PLAYER_GROUND_Y, maxY: BASE_PLAYER_GROUND_Y + 3.1
    }
  ];
  const playerMaxY = y + height;
  return doors.some((door) => {
    const stored = buildingStates?.[door.id];
    const isOpen = stored === true || stored?.isOpen === true;
    if (isOpen) return false;
    const overlapsHeight = playerMaxY > door.minY && y < door.maxY;
    return overlapsHeight && insideBoxWithRadius(x, z, radius, door);
  });
}


// Server-side floor surfaces for the two enterable buildings. The upper garage
// office can only be reached through its outside stair/landing route; its height
// is not granted merely because a player submits an X/Z coordinate inside it.
export function getWorldGroundHeight(x, z, currentGroundY = BASE_PLAYER_GROUND_Y) {
  if (!Number.isFinite(x) || !Number.isFinite(z)) return BASE_PLAYER_GROUND_Y;

  const onGarageLanding = x >= 78.2 && x <= 81.0
    && z >= -76.2 && z <= -73.8;
  if (onGarageLanding && currentGroundY >= BASE_PLAYER_GROUND_Y + 3.9) {
    return BASE_PLAYER_GROUND_Y + 4.15;
  }

  const onGarageUpperFloor = x >= 61.0 && x <= 79.0
    && z >= -78.0 && z <= -66.0;
  if (onGarageUpperFloor && currentGroundY >= BASE_PLAYER_GROUND_Y + 3.9) {
    return BASE_PLAYER_GROUND_Y + 4.15;
  }

  // Ten physical treads rise by 0.4 m each. Their centers match city_garage.gd.
  if (x >= 78.2 && x <= 81.0) {
    for (let index = 9; index >= 0; index--) {
      const centerZ = -64.8 - index;
      if (Math.abs(z - centerZ) <= 0.675) {
        return BASE_PLAYER_GROUND_Y + 0.44 + index * 0.4;
      }
    }
  }

  // Ground-floor interior areas.
  const insideHouse = x >= -8.7 && x <= 2.7 && z >= 64.3 && z <= 73.7;
  const insideGarageGround = x >= 61.3 && x <= 78.7 && z >= -77.7 && z <= -62.3;
  if (insideHouse || insideGarageGround) return BASE_PLAYER_GROUND_Y;

  return BASE_PLAYER_GROUND_Y;
}


function clamp(value, minimum, maximum) {
  return Math.max(minimum, Math.min(maximum, value));
}

function distanceToSegment(x, z, startX, startZ, endX, endZ) {
  const dx = endX - startX;
  const dz = endZ - startZ;
  const lengthSquared = dx * dx + dz * dz;
  const t = lengthSquared === 0
    ? 0
    : clamp(((x - startX) * dx + (z - startZ) * dz) / lengthSquared, 0, 1);
  return Math.hypot(x - (startX + t * dx), z - (startZ + t * dz));
}

function insideBridgeDeck(x, z, playerRadius) {
  return BRIDGES.some((bridge) => {
    const dx = x - bridge.centerX;
    const dz = z - bridge.centerZ;
    const along = dx * bridge.axisX + dz * bridge.axisZ;
    const across = dx * bridge.axisZ - dz * bridge.axisX;
    return Math.abs(along) <= bridge.length / 2 - playerRadius
      && Math.abs(across) <= bridge.width / 2 - playerRadius;
  });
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

  const treeRadius = radius + TREE_TRUNK_RADIUS;
  for (const [treeX, treeZ] of TREE_POSITIONS) {
    const dx = x - treeX;
    const dz = z - treeZ;
    if (dx * dx + dz * dz < treeRadius * treeRadius) return true;
  }

  if (!insideBridgeDeck(x, z, radius)) {
    for (const channel of WATER_CHANNELS) {
      if (distanceToSegment(
        x, z, channel.startX, channel.startZ, channel.endX, channel.endZ
      ) < channel.width / 2 + radius) return true;
    }
  }

  return false;
}

export function isWorldPositionSafe(x, z, radius = PLAYER_COLLISION_RADIUS) {
  if (!Number.isFinite(x) || !Number.isFinite(z) || !Number.isFinite(radius) || radius < 0) return false;
  if (Math.abs(x) > WORLD_LIMIT - radius || Math.abs(z) > WORLD_LIMIT - radius) return false;
  return !isWorldPositionBlocked(x, z, radius);
}

export function isSafeTeamSpawnCenter(x, z) {
  const offsets = [[-1.5, -1.5], [1.5, -1.5], [-1.5, 1.5], [1.5, 1.5]];
  return offsets.every(([offsetX, offsetZ]) => isWorldPositionSafe(x + offsetX, z + offsetZ));
}

export function getCollisionBoxCount() {
  return COLLISION_BOXES.length;
}
