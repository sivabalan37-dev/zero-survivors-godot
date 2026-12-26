import test from "node:test";
import assert from "node:assert/strict";
import {
  WORLD_LIMIT,
  PLAYER_COLLISION_RADIUS,
  isWorldPositionBlocked,
  isWorldPositionBlockedAtHeight,
  isBuildingDoorBlockedAtHeight,
  getWorldGroundHeight,
  BASE_PLAYER_GROUND_Y,
  isWorldPositionSafe,
  isSafeTeamSpawnCenter,
  getCollisionBoxCount,
  TREE_POSITIONS,
  TREE_TRUNK_RADIUS,
  WATER_CHANNELS,
  BRIDGES
} from "../src/world_collision.js";
import { stepPlayerPosition } from "../src/match_instance.js";

test("shared Veyra collision model covers buildings and the map boundary", () => {
  assert.ok(getCollisionBoxCount() > 0);
  assert.equal(isWorldPositionBlocked(0, 0), true);
  assert.equal(isWorldPositionSafe(0, 0), false);
  assert.equal(isWorldPositionSafe(-96, -96), true);
  assert.equal(isWorldPositionSafe(WORLD_LIMIT, 0), false);
  assert.equal(isWorldPositionSafe(Number.NaN, 0), false);
});

test("team spawn centers reserve room for all four squad member offsets", () => {
  assert.equal(isSafeTeamSpawnCenter(0, 0), false);
  assert.equal(isSafeTeamSpawnCenter(-96, -96), true);
  assert.equal(isSafeTeamSpawnCenter(105, 0), false);
});

test("server movement stops before a building collision and preserves wall sliding", () => {
  const start = { x: -5, y: 1.2, z: 0 };
  const blocked = stepPlayerPosition(start, { moveX: 1, moveZ: 0, yaw: 0 }, 0.1);
  assert.ok(blocked.x < -4.5);
  assert.ok(blocked.x > -4.8);
  assert.equal(blocked.z, 0);
  assert.equal(isWorldPositionBlocked(blocked.x, blocked.z), false);

  const slide = stepPlayerPosition(start, { moveX: 1, moveZ: 1, yaw: 0 }, 0.1);
  assert.ok(slide.x < -4.5);
  assert.ok(slide.z > 0);
  assert.equal(isWorldPositionBlocked(slide.x, slide.z), false);
  assert.equal(PLAYER_COLLISION_RADIUS, 0.55);
});


test("the fixed tree layout blocks trunks on both the client map and server model", () => {
  assert.equal(TREE_POSITIONS.length, 90);
  const [treeX, treeZ] = TREE_POSITIONS[0];
  assert.equal(isWorldPositionBlocked(treeX, treeZ), true);
  assert.equal(isWorldPositionSafe(treeX + 1.1, treeZ), true);
  assert.equal(TREE_TRUNK_RADIUS, 0.4);
});

test("water channels are blocked except for the three clear bridge decks", () => {
  assert.equal(WATER_CHANNELS.length, 3);
  assert.equal(BRIDGES.length, 3);

  // Representative points on each channel, away from the bridge decks.
  assert.equal(isWorldPositionBlocked(-19.05, 20), true);
  assert.equal(isWorldPositionBlocked(65, 15), true);
  assert.equal(isWorldPositionBlocked(-1, -100), true);

  for (const bridge of BRIDGES) {
    assert.equal(
      isWorldPositionSafe(bridge.centerX, bridge.centerZ),
      true,
      "A player-sized footprint should fit on every bridge deck"
    );
  }
});

test("server movement stops at a river bank but can cross the channel on its bridge", () => {
  let bankPosition = { x: -28.5, y: 1.2, z: 20 };
  for (let step = 0; step < 20; step++) {
    bankPosition = stepPlayerPosition(bankPosition, { moveX: 1, moveZ: 0 }, 0.1);
  }
  assert.equal(isWorldPositionBlocked(bankPosition.x, bankPosition.z), false);
  assert.ok(bankPosition.x < -22.5, "The player must remain on the near bank");

  const bridge = BRIDGES[0];
  const start = {
    x: bridge.centerX - bridge.axisX * 7,
    y: 1.2,
    z: bridge.centerZ - bridge.axisZ * 7
  };
  const finish = {
    x: bridge.centerX + bridge.axisX * 7,
    y: 1.2,
    z: bridge.centerZ + bridge.axisZ * 7
  };
  assert.equal(isWorldPositionSafe(start.x, start.z), true);
  assert.equal(isWorldPositionSafe(finish.x, finish.z), true);

  let crossing = start;
  for (let step = 0; step < 30; step++) {
    crossing = stepPlayerPosition(crossing, { moveX: bridge.axisX, moveZ: bridge.axisZ }, 0.1);
  }
  assert.equal(isWorldPositionSafe(crossing.x, crossing.z), true);
  assert.ok(crossing.x > start.x, "The player should progress across the bridge");
});


test("enterable buildings preserve doorways and block wall penetration at each floor height", () => {
  assert.equal(isWorldPositionBlockedAtHeight(-3, BASE_PLAYER_GROUND_Y, 69), false);
  assert.equal(isWorldPositionBlockedAtHeight(-3, BASE_PLAYER_GROUND_Y, 74), false, "house entrance remains passable");
  assert.equal(isWorldPositionBlockedAtHeight(-8.9, BASE_PLAYER_GROUND_Y, 69), true, "house side wall blocks entry");
  assert.equal(isWorldPositionBlockedAtHeight(-3, 5.35, 69), false, "house wall does not block a player above the roof");

  assert.equal(isWorldPositionBlockedAtHeight(70, BASE_PLAYER_GROUND_Y, -70), false);
  assert.equal(isWorldPositionBlockedAtHeight(70, BASE_PLAYER_GROUND_Y, -78), true, "garage rear wall blocks movement");
  assert.equal(isWorldPositionBlockedAtHeight(70, 5.35, -70), false, "upper office interior is walkable");
  assert.equal(isWorldPositionBlockedAtHeight(79, 5.35, -68), true, "upper right wall blocks movement");
  assert.equal(isWorldPositionBlockedAtHeight(79, 5.35, -74), false, "stair doorway remains open");
});

test("server floor model follows the garage stairs and retains the upper office floor", () => {
  assert.equal(getWorldGroundHeight(80, -64.8), 1.64);
  assert.equal(getWorldGroundHeight(80, -65.8), 2.04);
  assert.equal(getWorldGroundHeight(80, -73.8), 5.24);
  assert.ok(Math.abs(getWorldGroundHeight(70, -70, 5.24) - 5.35) < 1e-9);
  assert.equal(getWorldGroundHeight(70, -70, BASE_PLAYER_GROUND_Y), BASE_PLAYER_GROUND_Y);
});


test("closed house door and garage shutter block server movement; open doors allow passage", () => {
  const closed = {};
  const house = { x: -3, y: BASE_PLAYER_GROUND_Y, z: 73.3 };
  assert.equal(isBuildingDoorBlockedAtHeight(house.x, house.y, house.z, closed), false);
  assert.equal(isBuildingDoorBlockedAtHeight(-3, BASE_PLAYER_GROUND_Y, 73.4, closed), true);
  const stoppedAtHouse = stepPlayerPosition(house, { moveX: 0, moveZ: 1 }, 0.1, 1, [], Date.now(), house.y, closed);
  assert.ok(stoppedAtHouse.z < 73.5 && stoppedAtHouse.z >= house.z, "closed house door blocks the entrance");

  const openedHouse = { greenfall_house: true };
  let houseInside = house;
  for (let step = 0; step < 5; step++) {
    houseInside = stepPlayerPosition(houseInside, { moveX: 0, moveZ: 1 }, 0.1, 1, [], Date.now(), houseInside.y, openedHouse);
  }
  assert.ok(houseInside.z > 75, "open house door permits crossing");

  const garage = { x: 70, y: BASE_PLAYER_GROUND_Y, z: -63.3 };
  assert.equal(isBuildingDoorBlockedAtHeight(70, BASE_PLAYER_GROUND_Y, -62.6, closed), true);
  const stoppedAtGarage = stepPlayerPosition(garage, { moveX: 0, moveZ: -1 }, 0.1, 1, [], Date.now(), garage.y, closed);
  assert.ok(stoppedAtGarage.z > -63.5 && stoppedAtGarage.z <= garage.z, "closed shutter blocks the garage entrance");

  const openedGarage = { rustyard_garage: true };
  let garageInside = garage;
  for (let step = 0; step < 5; step++) {
    garageInside = stepPlayerPosition(garageInside, { moveX: 0, moveZ: -1 }, 0.1, 1, [], Date.now(), garageInside.y, openedGarage);
  }
  assert.ok(garageInside.z < -65, "open garage shutter permits crossing");
  assert.equal(isBuildingDoorBlockedAtHeight(70, 5.35, -62, closed), false, "upper-floor player is above the garage shutter panel");
});
