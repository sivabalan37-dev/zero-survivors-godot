import test from "node:test";
import assert from "node:assert/strict";
import { ENERGY_WALL, createEnergyWall, isEnergyWallActive, damageEnergyWall, findEnergyWallOnSegment } from "../src/energy_wall_rules.js";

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

test("Energy Wall collision uses its oriented rectangular footprint", async () => {
  const { isEnergyWallBlocked } = await import("../src/energy_wall_rules.js");
  const wall = createEnergyWall({ wallId: "w2", ownerId: "p1", x: 0, z: 0, facing: 0, now: 1000 });
  assert.equal(isEnergyWallBlocked(0, 0, 0.55, [wall], 1001), true);
  assert.equal(isEnergyWallBlocked(0, 1, 0.55, [wall], 1001), false);
  assert.equal(isEnergyWallBlocked(3.2, 0, 0.55, [wall], 1001), false);
  assert.equal(isEnergyWallBlocked(0, 0, 0.55, [wall], wall.expiresAt), false);
});

test("shot segment finds the nearest active Energy Wall", () => {
  const near = createEnergyWall({ wallId: "near", ownerId: "p1", x: 0, z: 0, facing: 0, now: 1000 });
  const far = createEnergyWall({ wallId: "far", ownerId: "p1", x: 0, z: -3, facing: 0, now: 1000 });
  assert.equal(findEnergyWallOnSegment({ x: 0, z: 4 }, { x: 0, z: -6 }, [far, near], 1001).wallId, "near");
  assert.equal(findEnergyWallOnSegment({ x: 4, z: 4 }, { x: 4, z: -6 }, [near], 1001), null);
  assert.equal(findEnergyWallOnSegment({ x: 0, z: 4 }, { x: 0, z: -6 }, [near], near.expiresAt), null);
});

test("Energy Wall position is immutable along with its outer record", () => {
  const wall = createEnergyWall({ wallId: "w-immutable", ownerId: "p1", x: 4, z: -2, facing: 0, now: 1000 });
  assert.equal(Object.isFrozen(wall), true);
  assert.equal(Object.isFrozen(wall.position), true);
  assert.throws(() => { wall.position.x = 99; }, TypeError);
  assert.equal(wall.position.x, 4);
  assert.equal(isEnergyWallActive(wall, 1001), true);
});
