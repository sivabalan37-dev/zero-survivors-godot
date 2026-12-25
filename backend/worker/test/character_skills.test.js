import test from "node:test";
import assert from "node:assert/strict";
import { CHARACTER_SKILLS, activateCharacterSkill } from "../src/character_skills.js";

test("every configured character skill has server-owned bounded tuning", () => {
  const entries = Object.entries(CHARACTER_SKILLS);
  assert.ok(entries.length >= 1);
  for (const [characterId, skill] of entries) {
    assert.match(characterId, /^[a-z0-9_]{2,48}$/);
    assert.ok(["speed", "heal", "jump", "dash", "shield", "stealth", "mp", "scan", "team_speed", "balanced"].includes(skill.type));
    assert.ok(Number.isFinite(skill.durationMs) && skill.durationMs >= 0 && skill.durationMs <= 15000);
    assert.ok(Number.isFinite(skill.cooldownMs) && skill.cooldownMs >= 10000 && skill.cooldownMs <= 120000);
    assert.ok(Number.isFinite(skill.value) && skill.value > 0 && skill.value <= 200);
  }
});

test("skill activation uses server character selection and server cooldowns", () => {
  const now = 100000;
  const first = activateCharacterSkill({ characterId: "kael_vanguard", health: 100, eliminated: false }, now);
  assert.equal(first.ok, true);
  assert.equal(first.player.skillCooldownUntil, now + CHARACTER_SKILLS.kael_vanguard.cooldownMs);

  const second = activateCharacterSkill(first.player, now + 1);
  assert.equal(second.ok, false);
  assert.equal(second.code, "SKILL_ON_COOLDOWN");
});

test("unknown or eliminated players cannot activate skills", () => {
  assert.equal(activateCharacterSkill({ characterId: "not_a_character" }).code, "CHARACTER_NOT_SELECTED");
  assert.equal(activateCharacterSkill({ characterId: "kael_vanguard", eliminated: true }).code, "PLAYER_ELIMINATED");
});
