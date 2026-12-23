import test from "node:test";
import assert from "node:assert/strict";
import {
  WORLD_LIMIT,
  PLAYER_COLLISION_RADIUS,
  isWorldPositionBlocked,
  isWorldPositionSafe,
  isSafeTeamSpawnCenter,
  getCollisionBoxCount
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
