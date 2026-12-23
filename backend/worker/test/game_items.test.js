import test from "node:test";
import assert from "node:assert/strict";
import {
  GAME_ITEMS, createPlayerInventory, addInventoryItem,
  equipInventoryItem, publicInventory, getPublicEquipment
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
