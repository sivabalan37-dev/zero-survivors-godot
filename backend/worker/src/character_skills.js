// Server-owned ZERO SURVIVORS character skill definitions.
// Values are gameplay tuning, never accepted from the client.
export const CHARACTER_SKILLS = Object.freeze({
  kael_vanguard: { type: "speed", durationMs: 6000, cooldownMs: 32000, value: 1.35 },
  mira_tide: { type: "heal", durationMs: 0, cooldownMs: 48000, value: 30 },
  ren_sol: { type: "jump", durationMs: 7000, cooldownMs: 36000, value: 1.45 },
  aya_kestrel: { type: "dash", durationMs: 900, cooldownMs: 28000, value: 2.4 },
  taro_ember: { type: "shield", durationMs: 8000, cooldownMs: 42000, value: 35 },
  sena_void: { type: "stealth", durationMs: 5000, cooldownMs: 44000, value: 0.35 },
  dax_storm: { type: "speed", durationMs: 4000, cooldownMs: 38000, value: 1.55 },
  niko_arc: { type: "mp", durationMs: 0, cooldownMs: 50000, value: 25 },
  elara_wisp: { type: "scan", durationMs: 4000, cooldownMs: 40000, value: 28 },
  orion_crest: { type: "team_speed", durationMs: 6000, cooldownMs: 46000, value: 1.2 },
  lyra_frost: { type: "shield", durationMs: 7000, cooldownMs: 48000, value: 50 },
  kairo_nova: { type: "jump", durationMs: 5000, cooldownMs: 34000, value: 1.7 },
  vesper_quill: { type: "scan", durationMs: 6000, cooldownMs: 42000, value: 36 },
  bram_iron: { type: "shield", durationMs: 9000, cooldownMs: 52000, value: 65 },
  zuri_flash: { type: "dash", durationMs: 900, cooldownMs: 30000, value: 2.4 },
  noa_harmony: { type: "heal", durationMs: 0, cooldownMs: 54000, value: 45 },
  silas_echo: { type: "scan", durationMs: 5000, cooldownMs: 50000, value: 44 },
  rhea_comet: { type: "balanced", durationMs: 6000, cooldownMs: 45000, value: 1.18 }
});

const MASTERY_VISUAL_TIERS = Object.freeze([
  Object.freeze({ minLevel: 15, tier: "ELITE", accent: "prismatic" }),
  Object.freeze({ minLevel: 10, tier: "EXPERT", accent: "radiant" }),
  Object.freeze({ minLevel: 5, tier: "SKILLED", accent: "bright" }),
  Object.freeze({ minLevel: 1, tier: "NOVICE", accent: "standard" })
]);

// Cosmetic metadata only. Combat duration, cooldown and skill values never change.
export function getMasterySkillVisual(skillType, masteryLevel = 1) {
  const supportedTypes = new Set(["speed", "heal", "jump", "dash", "shield", "stealth", "mp", "scan", "team_speed", "balanced"]);
  if (!supportedTypes.has(skillType)) return null;
  const level = Number.isSafeInteger(masteryLevel) ? Math.max(1, Math.min(100, masteryLevel)) : 1;
  const tier = MASTERY_VISUAL_TIERS.find((entry) => level >= entry.minLevel) || MASTERY_VISUAL_TIERS[3];
  return {
    masteryTier: tier.tier,
    visualEffect: skillType + "_" + tier.accent
  };
}

export function activateCharacterSkill(player, now = Date.now()) {
  const characterId = player?.characterId;
  const skill = CHARACTER_SKILLS[characterId];
  if (!skill) return { ok: false, code: "CHARACTER_NOT_SELECTED" };
  if (player.eliminated === true) return { ok: false, code: "PLAYER_ELIMINATED" };
  if (Number.isFinite(player.skillCooldownUntil) && player.skillCooldownUntil > now) {
    return { ok: false, code: "SKILL_ON_COOLDOWN", retryAt: player.skillCooldownUntil };
  }
  const updated = { ...player, skillCooldownUntil: now + skill.cooldownMs, skillActiveUntil: now + skill.durationMs };
  switch (skill.type) {
    case "heal":
      updated.health = Math.min(200, (Number.isFinite(player.health) ? player.health : 200) + skill.value);
      break;
    case "mp":
      updated.mp = Math.min(200, (Number.isFinite(player.mp) ? player.mp : 0) + skill.value);
      break;
    case "shield":
      updated.shield = Math.min(100, (Number.isFinite(player.shield) ? player.shield : 0) + skill.value);
      break;
    case "speed":
    case "jump":
    case "dash":
    case "stealth":
    case "scan":
    case "team_speed":
    case "balanced":
      updated.activeSkill = { type: skill.type, value: skill.value, expiresAt: now + skill.durationMs };
      break;
    default:
      return { ok: false, code: "SKILL_UNAVAILABLE" };
  }
  const masteryVisual = getMasterySkillVisual(skill.type, player.masteryLevel);
  return {
    ok: true,
    player: updated,
    skill: {
      type: skill.type,
      cooldownUntil: updated.skillCooldownUntil,
      activeUntil: updated.skillActiveUntil,
      ...(masteryVisual || {})
    }
  };
}

export function absorbShieldDamage(player, amount) {
  const shield = Number.isFinite(player?.shield) ? Math.max(0, Math.min(100, player.shield)) : 0;
  const absorbed = Math.min(shield, amount);
  return { shield: shield - absorbed, remainingDamage: amount - absorbed, absorbed };
}
