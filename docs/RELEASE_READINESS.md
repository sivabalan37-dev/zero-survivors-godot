# ZERO SURVIVORS — Release Readiness

Last reviewed: 2026-12-25

This document separates source-code progress from a verified, shippable game. A feature is **not production-ready** merely because its scripts or UI exist.

## Current project state

**Status: Prototype / active development. Not ready for public release.**

The repository contains a Godot 4.x landscape game prototype, original placeholder island and hero visuals, mobile HUD and lobby screens, account/session client foundations, Cloudflare Worker source, and multiple gameplay and social-system foundations.

The README's "Not implemented yet" section remains the source of truth for major gameplay gaps. In particular, this project still needs complete server-authoritative gameplay, live multiplayer validation, deployment and security review, Android device QA, production art/audio, and release packaging.

## Readiness gates

| Area | Source status | Evidence still required |
|---|---|---|
| Landscape UI and lobby | Implemented in source | Verify every screen on Android devices and multiple aspect ratios |
| Movement, camera and touch controls | Prototype source | Godot import, touch testing and low-end device performance |
| Island and hero visuals | Placeholder source | Art pass, collision/navigation review and device performance |
| Accounts and profiles | Integration foundation | Firebase configuration, rules review and real-device sign-in tests |
| Cloudflare identity and sessions | Worker/client source | D1 migrations, secrets configuration, separate deployment and integration tests |
| Inventory, shop and missions | Multiple source systems | Server/database migration checks, transaction tests and exploit review |
| Matchmaking and multiplayer | Partial source foundation | Real multi-device matches, disconnect/reconnect tests, load tests and authoritative simulation |
| Combat and match results | Prototype/server source | End-to-end match verification, abuse tests and result/reward integrity |
| Team voice | LiveKit integration source | Configure credentials, room cleanup/revocation, Android permission and physical-device audio tests |
| Android release | Project configuration exists | Export template/build, signing, install/upgrade tests and release QA |

## Release blockers

- Complete and verify authoritative multiplayer simulation and match lifecycle.
- Apply and test all required D1 schema migrations before enabling dependent rewards or services.
- Configure and deploy backend services only after review and explicit release approval.
- Implement LiveKit participant removal/room cleanup when players leave or matches end; token expiry alone does not disconnect an active participant.
- Verify Firebase authentication, profile ownership and security rules on Android.
- Run automated checks and real-device tests; do not treat a source commit as proof of runtime correctness.
- Complete low-end Android performance, stability, network-loss and reconnect testing.
- Replace placeholder visuals/audio and complete accessibility, privacy and security reviews.
- Produce and test a signed Android release package.

## Progress reporting

Do not report one precise completion percentage as a measured fact. Track these separately:

1. **Source implementation:** scripts, UI and configuration present in the repository.
2. **Automated validation:** checks that actually passed in CI.
3. **Integration validation:** backend, database and service tests against configured environments.
4. **Device validation:** successful testing on physical Android hardware.
5. **Release readiness:** all blockers closed and a signed build verified.

A commit only changes source implementation. It does not automatically advance the other validation levels.
