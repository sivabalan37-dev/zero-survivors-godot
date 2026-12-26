// Deterministic, non-purchasable Royale reward tracks.
// Rewards are guaranteed after verified match milestones; there are no spins or paid chances.
export const ROYALE_EMOTE_TRACKS = Object.freeze([
  Object.freeze({
    trackId: "lucky_royale",
    label: "LUCKY ROYALE",
    emoteId: "royale_lucky_wave",
    emoteName: "Lucky Wave",
    description: "A cheerful wave for your squad.",
    requiredMatches: 3,
    animationId: "lucky_wave"
  }),
  Object.freeze({
    trackId: "diamond_royale",
    label: "DIAMOND ROYALE",
    emoteId: "royale_diamond_salute",
    emoteName: "Diamond Salute",
    description: "A bright, confident salute.",
    requiredMatches: 8,
    animationId: "diamond_salute"
  })
]);

export function getRoyaleTrack(trackId) {
  return ROYALE_EMOTE_TRACKS.find((track) => track.trackId === trackId) || null;
}
