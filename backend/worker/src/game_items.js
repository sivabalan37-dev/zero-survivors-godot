export const MAX_INVENTORY_STACKS = 12;

export const GAME_ITEMS = Object.freeze({
  arc_tool: Object.freeze({
    id: "arc_tool", name: "Arc Tool", category: "equipment", slot: "tool", maxStack: 1
  }),
  pulse_carbine: Object.freeze({
    id: "pulse_carbine", name: "Pulse Carbine", category: "equipment", slot: "tool", maxStack: 1
  }),
  nova_repeater: Object.freeze({
    id: "nova_repeater", name: "Nova Repeater", category: "equipment", slot: "tool", maxStack: 1
  }),
  pulse_cell: Object.freeze({
    id: "pulse_cell", name: "Pulse Cell", category: "ammo", slot: null, maxStack: 120
  }),
  nova_charge: Object.freeze({
    id: "nova_charge", name: "Nova Charge", category: "ammo", slot: null, maxStack: 90
  }),
  barrier_pod: Object.freeze({
    id: "barrier_pod", name: "Energy Wall", category: "equipment", slot: "gadget", maxStack: 1
  }),
  field_kit: Object.freeze({
    id: "field_kit", name: "Field Kit", category: "consumable", slot: null, maxStack: 5
  }),
  armor_plate: Object.freeze({
    id: "armor_plate", name: "Armor Plate", category: "armor", slot: null, maxStack: 3
  }),
  energy_cell: Object.freeze({
    id: "energy_cell", name: "Energy Cell", category: "resource", slot: null, maxStack: 60
  }),
  vehicle_repair_kit: Object.freeze({
    id: "vehicle_repair_kit", name: "Vehicle Repair Kit", category: "consumable", slot: null, maxStack: 3
  })
});

export function createPlayerInventory(existing = null) {
  const source = existing && typeof existing === "object" ? existing : {};
  const rawItems = source.items && typeof source.items === "object" ? source.items : {};
  const items = {};
  for (const [itemId, rawCount] of Object.entries(rawItems)) {
    const definition = GAME_ITEMS[itemId];
    if (!definition || !Number.isSafeInteger(rawCount) || rawCount < 1) continue;
    items[itemId] = Math.min(definition.maxStack, rawCount);
  }
  if (!Number.isSafeInteger(items.arc_tool) || items.arc_tool < 1) items.arc_tool = 1;
  const equippedSource = source.equipped && typeof source.equipped === "object" ? source.equipped : {};
  const equipped = {
    tool: typeof equippedSource.tool === "string" && GAME_ITEMS[equippedSource.tool]?.slot === "tool" && items[equippedSource.tool] > 0 ? equippedSource.tool : "arc_tool",
    gadget: typeof equippedSource.gadget === "string"
      && GAME_ITEMS[equippedSource.gadget]?.slot === "gadget"
      && Number.isSafeInteger(items[equippedSource.gadget])
      && items[equippedSource.gadget] > 0
      ? equippedSource.gadget : null
  };
  const armorLevel = Math.max(0, Math.min(3, Number.isSafeInteger(items.armor_plate) ? items.armor_plate : 0));
  return { items, equipped, armorLevel, maxStacks: MAX_INVENTORY_STACKS };
}

export function addInventoryItem(current, itemId, amount) {
  const definition = GAME_ITEMS[itemId];
  if (!definition || !Number.isSafeInteger(amount) || amount < 1 || amount > definition.maxStack) {
    return { ok: false, code: "INVALID_ITEM" };
  }
  const inventory = createPlayerInventory(current);
  const currentCount = Number.isSafeInteger(inventory.items[itemId]) ? inventory.items[itemId] : 0;
  const capacity = definition.maxStack - currentCount;
  if (capacity < amount) return { ok: false, code: "ITEM_STACK_FULL" };
  if (currentCount === 0 && Object.keys(inventory.items).length >= MAX_INVENTORY_STACKS) {
    return { ok: false, code: "INVENTORY_FULL" };
  }
  inventory.items[itemId] = currentCount + amount;
  if (itemId === "armor_plate") {
    inventory.armorLevel = Math.max(inventory.armorLevel, Math.min(3, inventory.items[itemId]));
  }
  return { ok: true, inventory, accepted: amount };
}

export function equipInventoryItem(current, itemId) {
  const definition = GAME_ITEMS[itemId];
  if (!definition || !definition.slot) return { ok: false, code: "ITEM_NOT_EQUIPPABLE" };
  const inventory = createPlayerInventory(current);
  if (!Number.isSafeInteger(inventory.items[itemId]) || inventory.items[itemId] < 1) {
    return { ok: false, code: "ITEM_NOT_OWNED" };
  }
  if (definition.slot === "armor") {
    return { ok: false, code: "ITEM_NOT_EQUIPPABLE" };
  }
  inventory.equipped[definition.slot] = itemId;
  return { ok: true, inventory };
}

export function publicInventory(current) {
  const inventory = createPlayerInventory(current);
  return {
    items: { ...inventory.items },
    equipped: { ...inventory.equipped },
    armorLevel: inventory.armorLevel,
    maxStacks: inventory.maxStacks
  };
}

export function getPublicEquipment(current) {
  const inventory = createPlayerInventory(current);
  return {
    tool: inventory.equipped.tool,
    gadget: inventory.equipped.gadget,
    armorLevel: inventory.armorLevel
  };
}

export function consumeInventoryItem(current, itemId) {
  if (!["field_kit", "energy_cell", "vehicle_repair_kit", "barrier_pod"].includes(itemId)) {
    return { ok: false, code: "ITEM_NOT_USABLE" };
  }
  const inventory = createPlayerInventory(current);
  const count = inventory.items[itemId];
  if (!Number.isSafeInteger(count) || count < 1) {
    return { ok: false, code: "ITEM_NOT_OWNED" };
  }
  inventory.items[itemId] = count - 1;
  if (inventory.items[itemId] <= 0) delete inventory.items[itemId];
  return { ok: true, inventory };
}

export function splitInventoryForLoot(current) {
  const inventory = createPlayerInventory(current);
  const contents = {};
  for (const [itemId, count] of Object.entries(inventory.items)) {
    if (itemId === "arc_tool") continue;
    const definition = GAME_ITEMS[itemId];
    if (!definition || !Number.isSafeInteger(count) || count < 1) continue;
    contents[itemId] = Math.min(definition.maxStack, count);
  }
  const remainingInventory = createPlayerInventory();
  return { contents, remainingInventory };
}

export function transferInventoryContents(current, rawContents) {
  const inventory = createPlayerInventory(current);
  const remaining = {};
  const transferred = {};
  if (!rawContents || typeof rawContents !== "object" || Array.isArray(rawContents)) {
    return { inventory, remaining, transferred, acceptedCount: 0 };
  }
  for (const [itemId, rawAmount] of Object.entries(rawContents)) {
    const definition = GAME_ITEMS[itemId];
    if (!definition || !Number.isSafeInteger(rawAmount) || rawAmount < 1) continue;
    const currentCount = Number.isSafeInteger(inventory.items[itemId]) ? inventory.items[itemId] : 0;
    const slotAvailable = currentCount > 0 || Object.keys(inventory.items).length < MAX_INVENTORY_STACKS;
    const capacity = slotAvailable ? Math.max(0, definition.maxStack - currentCount) : 0;
    const accepted = Math.min(rawAmount, capacity);
    if (accepted > 0) {
      const result = addInventoryItem(inventory, itemId, accepted);
      if (result.ok) {
        Object.assign(inventory.items, result.inventory.items);
        inventory.equipped = result.inventory.equipped;
        inventory.armorLevel = result.inventory.armorLevel;
        transferred[itemId] = accepted;
      }
    }
    const left = rawAmount - accepted;
    if (left > 0) remaining[itemId] = left;
  }
  const acceptedCount = Object.values(transferred).reduce((sum, amount) => sum + amount, 0);
  return { inventory, remaining, transferred, acceptedCount };
}
