import test from "node:test";
import assert from "node:assert/strict";
import {
  GAME_ITEMS, createPlayerInventory, addInventoryItem,
  equipInventoryItem, publicInventory, getPublicEquipment,
  splitInventoryForLoot, transferInventoryContents
} from "../src/game_items.js";

test("new players start with the original Arc Tool equipped", () => {
  const inventory = createPlayerInventory();
  assert.equal(inventory.items.arc_tool, 1);
  assert.deepEqual(inventory.equipped, { tool: "arc_tool", gadget: null });
});

test("inventory rejects unknown items, invalid amounts and stack overflow", () => {
  const empty = createPlayerInventory();
  assert.deepEqual(addInventoryItem(empty, "unknown", 1), { ok: false, code: "INVALID_ITEM" });
  assert.deepEqual(addInventoryItem(empty, "field_kit", 0), { ok: false, code: "INVALID_ITEM" });
  assert.deepEqual(addInventoryItem(empty, "field_kit", 6), { ok: false, code: "INVALID_ITEM" });
  const one = addInventoryItem(empty, "field_kit", 5);
  assert.equal(one.ok, true);
  assert.deepEqual(addInventoryItem(one.inventory, "field_kit", 1), { ok: false, code: "ITEM_STACK_FULL" });
});

test("armor plates are capped and update the server-owned armor level", () => {
  const first = addInventoryItem(createPlayerInventory(), "armor_plate", 2);
  assert.equal(first.ok, true);
  assert.equal(first.inventory.armorLevel, 2);
  const third = addInventoryItem(first.inventory, "armor_plate", 1);
  assert.equal(third.inventory.armorLevel, 3);
  assert.deepEqual(addInventoryItem(third.inventory, "armor_plate", 1), {
    ok: false, code: "ITEM_STACK_FULL"
  });
});

test("equipment can only be equipped when owned and in a valid slot", () => {
  const inventory = createPlayerInventory();
  assert.deepEqual(equipInventoryItem(inventory, "barrier_pod"), {
    ok: false, code: "ITEM_NOT_OWNED"
  });
  const pickup = addInventoryItem(inventory, "barrier_pod", 1);
  const equipped = equipInventoryItem(pickup.inventory, "barrier_pod");
  assert.equal(equipped.ok, true);
  assert.equal(equipped.inventory.equipped.gadget, "barrier_pod");
  assert.deepEqual(equipInventoryItem(equipped.inventory, "field_kit"), {
    ok: false, code: "ITEM_NOT_EQUIPPABLE"
  });
});

test("public inventory is private-safe copy and public equipment excludes item stacks", () => {
  const inventory = addInventoryItem(createPlayerInventory(), "energy_cell", 12).inventory;
  assert.equal(publicInventory(inventory).items.energy_cell, 12);
  assert.deepEqual(getPublicEquipment(inventory), {
    tool: "arc_tool", gadget: null, armorLevel: 0
  });
  assert.equal(GAME_ITEMS.energy_cell.maxStack, 60);
});


test("elimination extraction drops owned items but keeps the original Arc Tool", () => {
  const inventory = {
    items: { arc_tool: 1, barrier_pod: 1, field_kit: 2, armor_plate: 2, energy_cell: 14 },
    equipped: { tool: "arc_tool", gadget: "barrier_pod" },
    armorLevel: 2
  };
  const split = splitInventoryForLoot(inventory);
  assert.deepEqual(split.contents, {
    barrier_pod: 1, field_kit: 2, armor_plate: 2, energy_cell: 14
  });
  assert.deepEqual(split.remainingInventory.items, { arc_tool: 1 });
  assert.equal(split.remainingInventory.armorLevel, 0);
  assert.deepEqual(split.remainingInventory.equipped, { tool: "arc_tool", gadget: null });
});

test("crate transfer partially fills stacks and preserves overflow for later survivors", () => {
  const receiver = {
    items: { arc_tool: 1, energy_cell: 58, field_kit: 4 },
    equipped: { tool: "arc_tool", gadget: null },
    armorLevel: 0
  };
  const result = transferInventoryContents(receiver, {
    energy_cell: 10, field_kit: 2, barrier_pod: 1, armor_plate: 1
  });
  assert.equal(result.acceptedCount, 5);
  assert.deepEqual(result.transferred, {
    energy_cell: 2, field_kit: 1, barrier_pod: 1, armor_plate: 1
  });
  assert.deepEqual(result.remaining, { energy_cell: 8, field_kit: 1 });
  assert.equal(result.inventory.items.energy_cell, 60);
  assert.equal(result.inventory.items.field_kit, 5);
  assert.equal(result.inventory.armorLevel, 1);
});

test("crate transfer keeps its entire contents when the receiver has no capacity", () => {
  const receiver = createPlayerInventory({
    items: {
      arc_tool: 1, field_kit: 5, armor_plate: 3, energy_cell: 60,
      barrier_pod: 1, extra_a: 1, extra_b: 1, extra_c: 1, extra_d: 1,
      extra_e: 1, extra_f: 1, extra_g: 1, extra_h: 1
    }
  });
  const result = transferInventoryContents(receiver, { field_kit: 1 });
  assert.equal(result.acceptedCount, 0);
  assert.deepEqual(result.remaining, { field_kit: 1 });
});
