export const STORM_MATCH_DURATION_MS = 600_000;
export const STORM_TICK_MS = 5_000;
export const STORM_DAMAGE_PER_TICK = 5;
export const STORM_PHASES = [
  { name: "SIGNAL", durationMs: 100_000, radius: 95, from: { x: 0, z: 0 }, to: { x: 4, z: -3 } },
  { name: "CLOSING", durationMs: 100_000, radius: 82, from: { x: 4, z: -3 }, to: { x: -5, z: 5 } },
  { name: "PRESSURE", durationMs: 100_000, radius: 68, from: { x: -5, z: 5 }, to: { x: 8, z: 7 } },
  { name: "SURGE", durationMs: 100_000, radius: 52, from: { x: 8, z: 7 }, to: { x: 5, z: -8 } },
  { name: "COLLAPSE", durationMs: 100_000, radius: 35, from: { x: 5, z: -8 }, to: { x: -4, z: -4 } },
  { name: "FINAL ZONE", durationMs: 100_000, radius: 18, from: { x: -4, z: -4 }, to: { x: 0, z: 0 } }
];

export function getStormState(startedAt, now = Date.now()) {
  const safeStart = Number.isFinite(startedAt) ? startedAt : now;
  const elapsedMs = Math.max(0, now - safeStart);
  let accumulated = 0;
  let phaseStartedAt = safeStart;
  let phaseIndex = STORM_PHASES.length - 1;
  for (let index = 0; index < STORM_PHASES.length; index++) {
    accumulated += STORM_PHASES[index].durationMs;
    if (elapsedMs < accumulated) {
      phaseIndex = index;
      phaseStartedAt = safeStart + accumulated - STORM_PHASES[index].durationMs;
      break;
    }
  }
  const phase = STORM_PHASES[phaseIndex];
  const progress = Math.max(0, Math.min(1, (now - phaseStartedAt) / phase.durationMs));
  const center = {
    x: phase.from.x + (phase.to.x - phase.from.x) * progress,
    z: phase.from.z + (phase.to.z - phase.from.z) * progress
  };
  return {
    phaseIndex,
    phaseName: phase.name,
    radius: phase.radius,
    elapsedMs: Math.min(STORM_MATCH_DURATION_MS, elapsedMs),
    remainingMs: Math.max(0, STORM_MATCH_DURATION_MS - elapsedMs),
    matchComplete: elapsedMs >= STORM_MATCH_DURATION_MS,
    center
  };
}

export function isOutsideStorm(position, stormState) {
  if (!position || !Number.isFinite(position.x) || !Number.isFinite(position.z)) return false;
  const center = stormState?.center || { x: 0, z: 0 };
  const radius = Number.isFinite(stormState?.radius) ? stormState.radius : 0;
  return Math.hypot(position.x - center.x, position.z - center.z) > radius;
}
