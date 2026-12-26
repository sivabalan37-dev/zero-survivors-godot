import test from "node:test";
import assert from "node:assert/strict";
import { readFile } from "node:fs/promises";

const config = JSON.parse(await readFile(new URL("../wrangler.jsonc", import.meta.url), "utf8"));

test("Wrangler targets the separate API v2 Worker", () => {
  assert.equal(config.name, "zero-survivors-api-v2");
  assert.equal(config.main, "src/index.js");
  assert.equal(config.workers_dev, true);
});

test("Matchmaker is declared as a SQLite Durable Object and bound locally", () => {
  assert.equal(config.exports?.Matchmaker?.type, "durable-object");
  assert.equal(config.exports?.Matchmaker?.storage, "sqlite");
  assert.ok(config.durable_objects.bindings.some((binding) =>
    binding.name === "MATCHMAKERS" && binding.class_name === "Matchmaker" && !binding.script_name
  ));
});

test("MatchInstance is declared as a SQLite Durable Object and bound locally", () => {
  assert.equal(config.exports?.MatchInstance?.type, "durable-object");
  assert.equal(config.exports?.MatchInstance?.storage, "sqlite");
  assert.ok(config.durable_objects.bindings.some((binding) =>
    binding.name === "MATCH_INSTANCES" && binding.class_name === "MatchInstance" && !binding.script_name
  ));
});

test("SquadRoom is declared as a SQLite Durable Object with a local binding and migration", () => {
  assert.equal(config.exports?.SquadRoom?.type, "durable-object");
  assert.equal(config.exports?.SquadRoom?.storage, "sqlite");
  assert.ok(config.durable_objects.bindings.some((binding) =>
    binding.name === "SQUAD_ROOMS" && binding.class_name === "SquadRoom" && !binding.script_name
  ));
  assert.ok(config.migrations.some((migration) =>
    migration.tag === "squad-room-v1" && migration.new_sqlite_classes?.includes("SquadRoom")
  ));
});

test("SquadInbox is declared as a SQLite Durable Object with a local binding and migration", () => {
  assert.equal(config.exports?.SquadInbox?.type, "durable-object");
  assert.equal(config.exports?.SquadInbox?.storage, "sqlite");
  assert.ok(config.durable_objects.bindings.some((binding) =>
    binding.name === "SQUAD_INBOXES" && binding.class_name === "SquadInbox" && !binding.script_name
  ));
  assert.ok(config.migrations.some((migration) =>
    migration.tag === "squad-inbox-v1" && migration.new_sqlite_classes?.includes("SquadInbox")
  ));
});

test("existing room namespace and D1 database remain explicitly referenced", () => {
  assert.ok(config.durable_objects.bindings.some((binding) =>
    binding.name === "MATCH_ROOMS" &&
    binding.class_name === "MatchRoom" &&
    binding.script_name === "zero-survivors-api"
  ));
  assert.equal(config.d1_databases?.[0]?.binding, "DB");
  assert.equal(config.d1_databases?.[0]?.database_name, "zero-survivors-db");
  assert.match(config.d1_databases?.[0]?.database_id || "", /^[0-9a-f-]{36}$/i);
});

test("private session signing secret is not embedded in deployment config", () => {
  assert.equal(Object.hasOwn(config.vars || {}, "SESSION_SIGNING_SECRET"), false);
});
