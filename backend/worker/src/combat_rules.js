// Original fictional energy tools. Values are gameplay balance parameters only.
export const WEAPONS = Object.freeze({
  arc_tool: Object.freeze({ id: "arc_tool", name: "Arc Tool", ammo: null, magazine: 12, cooldownMs: 650, reloadMs: 1500, range: 20, damage: 25, aimDot: 0.94 }),
  pulse_carbine: Object.freeze({ id: "pulse_carbine", name: "Pulse Carbine", ammo: "pulse_cell", magazine: 24, cooldownMs: 300, reloadMs: 1900, range: 32, damage: 16, aimDot: 0.91 }),
  nova_repeater: Object.freeze({ id: "nova_repeater", name: "Nova Repeater", ammo: "nova_charge", magazine: 6, cooldownMs: 1050, reloadMs: 2200, range: 26, damage: 42, aimDot: 0.96 })
});

export const ARC_TOOL = WEAPONS.arc_tool;

export function normalizeCombatMessage(payload) {
  if (!payload || typeof payload !== "object") return null;
  if (payload.type === "combat_fire") {
    if (Object.keys(payload).some((key) => !["type", "seq"].includes(key))) return null;
    if (!Number.isSafeInteger(payload.seq) || payload.seq < 1) return null;
    return { type: "combat_fire", seq: payload.seq };
  }
  if (payload.type === "combat_reload" && Object.keys(payload).length === 1) return { type: "combat_reload" };
  return null;
}

export function findArcToolTarget(attacker, roster, weapon = ARC_TOOL) {
  if (!attacker || !attacker.position || !Number.isFinite(attacker.rotationY)) return null;
  const origin = attacker.position;
  const forwardX = -Math.sin(attacker.rotationY);
  const forwardZ = -Math.cos(attacker.rotationY);
  let best = null;
  let bestDistance = weapon.range;
  for (const candidate of roster) {
    if (!candidate || candidate.playerId === attacker.playerId
      || !candidate.connected || candidate.eliminated
      || candidate.teamId === attacker.teamId || !candidate.position) continue;
    const dx = candidate.position.x - origin.x;
    const dz = candidate.position.z - origin.z;
    const distance = Math.hypot(dx, dz);
    if (!Number.isFinite(distance) || distance < 0.5 || distance > weapon.range) continue;
    const alignment = (dx * forwardX + dz * forwardZ) / distance;
    if (alignment < weapon.aimDot || distance >= bestDistance) continue;
    best = candidate;
    bestDistance = distance;
  }
  return best;
}
