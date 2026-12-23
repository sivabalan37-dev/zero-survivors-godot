import test from "node:test";
import assert from "node:assert/strict";
import { ENERGY_WALL, createEnergyWall, isEnergyWallActive, damageEnergyWall } from "../src/energy_wall_rules.js";

test("creates a bounded, time-limited Energy Wall", () => {
  const wall = createEnergyWall({ wallId: "w1", ownerId: "p1", x: 2, z: -3, facing: Math.PI / 2, now: 1000 });
  assert.equal(wall.durability, ENERGY_WALL.durability);
  assert.equal(wall.expiresAt, 1000 + ENERGY_WALL.lifetimeMs);
  assert.equal(isEnergyWallActive(wall, 1001), true);
  assert.equal(isEnergyWallActive(wall, wall.expiresAt), false);
});

test("rejects invalid identities and out-of-world placement", () => {
  assert.equal(createEnergyWall({ wallId: "", ownerId: "p1", x: 0, z: 0, facing: 0 }), null);
  assert.equal(createEnergyWall({ wallId: "w1", ownerId: "p1", x: 107, z: 0, facing: 0 }), null);
  assert.equal(createEnergyWall({ wallId: "w1", ownerId: "p1", x: 0, z: 0, facing: NaN }), null);
});

test("wall durability decreases and zero durability destroys it", () => {
  const wall = createEnergyWall({ wallId: "w1", ownerId: "p1", x: 0, z: 0, facing: 0, now: 1000 });
  const damaged = damageEnergyWall(wall, 50, 1001);
  assert.equal(damaged.durability, 130);
  const destroyed = damageEnergyWall(damaged, 500, 1002);
  assert.equal(destroyed.durability, 0);
  assert.equal(destroyed.destroyed, true);
  assert.equal(isEnergyWallActive(destroyed, 1003), false);
});
