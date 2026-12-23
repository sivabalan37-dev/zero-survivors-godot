// Fictional, stylized Arc Tool combat rules. These values are game balance only.
export const ARC_TOOL = Object.freeze({
  magazineSize: 12,
  reloadMs: 1500,
  fireCooldownMs: 650,
  range: 20,
  aimDotMinimum: 0.94,
  damage: 25
});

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

export function findArcToolTarget(attacker, roster) {
  if (!attacker || !attacker.position || !Number.isFinite(attacker.rotationY)) return null;
  const origin = attacker.position;
  const forwardX = -Math.sin(attacker.rotationY);
  const forwardZ = -Math.cos(attacker.rotationY);
  let best = null;
  let bestDistance = ARC_TOOL.range;
  for (const candidate of roster) {
    if (!candidate || candidate.playerId === attacker.playerId
      || !candidate.connected || candidate.eliminated
      || candidate.teamId === attacker.teamId
      || !candidate.position) continue;
    const dx = candidate.position.x - origin.x;
    const dz = candidate.position.z - origin.z;
    const distance = Math.hypot(dx, dz);
    if (!Number.isFinite(distance) || distance < 0.5 || distance > ARC_TOOL.range) continue;
    const alignment = (dx * forwardX + dz * forwardZ) / distance;
    if (alignment < ARC_TOOL.aimDotMinimum || distance >= bestDistance) continue;
    best = candidate;
    bestDistance = distance;
  }
  return best;
}
