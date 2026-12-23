export const STORM_MATCH_DURATION_MS = 600_000;
export const STORM_TICK_MS = 5_000;
export const STORM_DAMAGE_PER_TICK = 5;
export const STORM_PHASES = [
  { name: "SIGNAL", durationMs: 100_000, radius: 95 },
  { name: "CLOSING", durationMs: 100_000, radius: 82 },
  { name: "PRESSURE", durationMs: 100_000, radius: 68 },
  { name: "SURGE", durationMs: 100_000, radius: 52 },
  { name: "COLLAPSE", durationMs: 100_000, radius: 35 },
  { name: "FINAL ZONE", durationMs: 100_000, radius: 18 }
];

export function getStormState(startedAt, now = Date.now()) {
  const safeStart = Number.isFinite(startedAt) ? startedAt : now;
  const elapsedMs = Math.max(0, now - safeStart);
  let accumulated = 0;
  let phaseIndex = STORM_PHASES.length - 1;
  for (let index = 0; index < STORM_PHASES.length; index++) {
    accumulated += STORM_PHASES[index].durationMs;
    if (elapsedMs < accumulated) {
      phaseIndex = index;
      break;
    }
  }
  const phase = STORM_PHASES[phaseIndex];
  return {
    phaseIndex,
    phaseName: phase.name,
    radius: phase.radius,
    elapsedMs: Math.min(STORM_MATCH_DURATION_MS, elapsedMs),
    remainingMs: Math.max(0, STORM_MATCH_DURATION_MS - elapsedMs),
    matchComplete: elapsedMs >= STORM_MATCH_DURATION_MS,
    center: { x: 0, z: 0 }
  };
}

export function isOutsideStorm(position, stormState) {
  if (!position || !Number.isFinite(position.x) || !Number.isFinite(position.z)) return false;
  const center = stormState?.center || { x: 0, z: 0 };
  const radius = Number.isFinite(stormState?.radius) ? stormState.radius : 0;
  return Math.hypot(position.x - center.x, position.z - center.z) > radius;
}
