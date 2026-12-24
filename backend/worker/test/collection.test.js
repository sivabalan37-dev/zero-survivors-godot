import test from "node:test";
import assert from "node:assert/strict";
import { COLLECTION_CATALOG } from "../src/collection.js";

test("collection catalogue uses unique original asset IDs and server-owned prices", () => {
  const ids = COLLECTION_CATALOG.map((asset) => asset.id);
  assert.equal(new Set(ids).size, ids.length);
  assert.ok(COLLECTION_CATALOG.every((asset) => /^[a-z0-9_]{2,48}$/.test(asset.id)));
  assert.ok(COLLECTION_CATALOG.every((asset) => Number.isSafeInteger(asset.price) && asset.price >= 0));
  assert.ok(COLLECTION_CATALOG.every((asset) => asset.currency === "gold_coins"));
});

test("one default character is free and all pets are cosmetic-only", () => {
  const defaults = COLLECTION_CATALOG.filter((asset) => asset.default === true);
  assert.equal(defaults.length, 1);
  assert.equal(defaults[0].type, "character");
  assert.equal(defaults[0].price, 0);
  assert.ok(COLLECTION_CATALOG.filter((asset) => asset.type === "pet").every((asset) => asset.price > 0));
});
