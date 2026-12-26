import test from "node:test";
import assert from "node:assert/strict";
import worker, { signSessionToken } from "../src/index.js";

const secret = "currency-test-secret-that-is-at-least-32-bytes";
const uid = "authenticated-player-001";

function fakeDb() {
  const calls = [];
  return {
    calls,
    prepare(sql) {
      return {
        async all() {
          const values = [];
          calls.push({ sql, values, kind: "all" });
          if (sql.includes("FROM currency_shop_packs")) return { results: [] };
          if (sql.includes("FROM currency_spend_items")) {
            return { results: [{ itemId: "field_kit", currency: "gold_coins", cost: 75 }] };
          }
          return { results: [] };
        },
        bind(...values) {
          return {
            async run() { calls.push({ sql, values, kind: "run" }); return { success: true }; },
            async first() {
              calls.push({ sql, values, kind: "first" });
              if (sql.includes("SELECT diamonds, gold_coins")) return { diamonds: 120, gold_coins: 900, updated_at: 123 };
              if (sql.includes("FROM currency_shop_packs")) return null;
              return null;
            },
            async all() {
              calls.push({ sql, values, kind: "all" });
              if (sql.includes("FROM currency_spend_items")) {
                return { results: [{ itemId: "field_kit", currency: "gold_coins", cost: 75 }] };
              }
              if (sql.includes("FROM player_item_inventory")) return { results: [] };
              return { results: [] };
            }
          };
        }
      };
    },
    async batch() { throw new Error("Unexpected batch in read-only test"); }
  };
}

test("wallet endpoint requires a valid game session", async () => {
  const response = await worker.fetch(new Request("https://api.test/v1/wallet"), { DB: fakeDb() });
  assert.equal(response.status, 401);
});

test("wallet returns only the UID from the verified session, not a supplied UID", async () => {
  const db = fakeDb();
  const token = await signSessionToken(uid, secret);
  const response = await worker.fetch(
    new Request("https://api.test/v1/wallet?userId=somebody-else", {
      headers: { authorization: "Bearer " + token }
    }),
    { DB: db, SESSION_SIGNING_SECRET: secret }
  );
  assert.equal(response.status, 200);
  const body = await response.json();
  assert.deepEqual(body.wallet, {
    diamonds: 120,
    goldCoins: 900,
    updatedAt: 123,
    shopPacks: [],
    shopItems: [{ itemId: "field_kit", currency: "gold_coins", cost: 75 }],
    ownedItems: []
  });
  assert.equal(response.headers.get("cache-control"), "no-store");
  assert.ok(db.calls.some(call => call.values.includes(uid)));
  assert.ok(!db.calls.some(call => call.values.includes("somebody-else")));
});

test("player cannot call spend without a valid game session", async () => {
  const response = await worker.fetch(
    new Request("https://api.test/v1/wallet/spend", {
      method: "POST",
      headers: { "content-type": "application/json" },
      body: JSON.stringify({ itemId: "skin_blue", idempotencyKey: "1234567890abcdef" })
    }),
    { DB: fakeDb() }
  );
  assert.equal(response.status, 401);
});

test("spend rejects client-supplied currency amounts and malformed idempotency keys", async () => {
  const token = await signSessionToken(uid, secret);
  const response = await worker.fetch(
    new Request("https://api.test/v1/wallet/spend", {
      method: "POST",
      headers: { authorization: "Bearer " + token, "content-type": "application/json" },
      body: JSON.stringify({
        itemId: "skin_blue",
        idempotencyKey: "bad",
        amount: 999999999,
        currency: "diamonds",
        userId: "another-player"
      })
    }),
    { DB: fakeDb(), SESSION_SIGNING_SECRET: secret }
  );
  assert.equal(response.status, 400);
  const body = await response.json();
  assert.equal(body.code, "INVALID_IDEMPOTENCY_KEY");
});

test("spend requires a server-priced item ID and cannot accept a reward amount", async () => {
  const token = await signSessionToken(uid, secret);
  const db = fakeDb();
  const response = await worker.fetch(
    new Request("https://api.test/v1/wallet/spend", {
      method: "POST",
      headers: { authorization: "Bearer " + token, "content-type": "application/json" },
      body: JSON.stringify({ itemId: "../free", idempotencyKey: "1234567890abcdef" })
    }),
    { DB: db, SESSION_SIGNING_SECRET: secret }
  );
  assert.equal(response.status, 400);
  assert.equal(db.calls.some(call => call.sql.includes("UPDATE player_wallets")), false);
});
