import test from "node:test";
import assert from "node:assert/strict";
import { MatchInstance } from "../src/match_instance.js";

function makeDb({ existing = [], owned = [], claimed = [] } = {}) {
  const calls = [];
  const db = {
    calls,
    prepare(sql) {
      return {
        bind(...values) {
          return { sql, values };
        }
      };
    },
    async batch(statements) {
      calls.push({ type: "batch", statements });
      return statements.map(() => ({ success: true }));
    }
  };
  db.prepare = (sql) => ({
    bind(...values) {
      return {
        sql,
        values,
        async all() {
          calls.push({ type: "all", sql, values });
          if (sql.includes("FROM player_match_item_grants")) {
            return { results: calls.filter((c) => c.type === "all" && c.sql.includes("FROM player_match_item_grants")).length === 1 ? existing : claimed };
          }
          if (sql.includes("FROM player_item_inventory")) return { results: owned };
          return { results: [] };
        }
      };
    }
  });
  return db;
}

test("match shop provisioning creates bounded one-time grants for server-known items", async () => {
  const db = makeDb({
    owned: [
      { itemId: "field_kit", quantity: 2 },
      { itemId: "energy_cell", quantity: 999 },
      { itemId: "not_a_game_item", quantity: 5 },
      { itemId: "arc_tool", quantity: 1 }
    ],
    claimed: [
      { itemId: "energy_cell", quantity: 60 },
      { itemId: "field_kit", quantity: 2 }
    ]
  });
  const match = new MatchInstance({ storage: {} }, { DB: db });
  const grants = await match.claimShopItemsForMatch("player-1", "zs_match_1234567890");

  assert.deepEqual(grants, [
    { itemId: "energy_cell", quantity: 60 },
    { itemId: "field_kit", quantity: 2 }
  ]);
  const batch = db.calls.find((call) => call.type === "batch");
  assert.ok(batch);
  assert.equal(batch.statements.length, 4);
  assert.ok(batch.statements.every((statement) => statement.sql.includes("player_match_item_grants")));
  assert.ok(batch.statements.some((statement) => statement.sql.includes("NOT EXISTS")));
  assert.ok(batch.statements.some((statement) => statement.sql.includes("changes() = 1")));
  assert.ok(batch.statements.every((statement) => !statement.values.includes("not_a_game_item")));
  assert.ok(batch.statements.every((statement) => !statement.values.includes("arc_tool")));
});

test("existing match grant is returned on reconnect without consuming ownership again", async () => {
  const db = makeDb({
    existing: [{ itemId: "field_kit", quantity: 1 }]
  });
  const match = new MatchInstance({ storage: {} }, { DB: db });
  const grants = await match.claimShopItemsForMatch("player-1", "zs_match_1234567890");

  assert.deepEqual(grants, [{ itemId: "field_kit", quantity: 1 }]);
  assert.equal(db.calls.some((call) => call.type === "batch"), false);
  assert.equal(db.calls.length, 1);
});
