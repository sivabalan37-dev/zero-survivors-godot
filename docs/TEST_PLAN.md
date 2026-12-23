# Phase 5 test plan — match flow and roaming bots

## Match flow
1. Import and run the project in Godot 4.x; check the debugger for errors.
2. Confirm the match timer starts at 10:00 and counts down.
3. Confirm the Null Storm announces six phases and the displayed radius decreases at each phase.
4. Confirm the final phase reaches an 18 m radius.
5. Confirm the simulation transitions to RESULTS at 00:00 and stops advancing.

## Roaming bot foundation
6. Confirm four placeholder bots spawn at the listed test locations.
7. Observe each bot move between randomly selected nearby points and pause briefly.
8. Confirm bots remain non-combatant placeholders and do not target or damage the player.

## Regression and mobile
9. Recheck joystick movement, camera drag, jump, pickup collection and inventory.
10. Test in landscape on Android and record device, Godot version, FPS and debugger output.

The phase schedule is a prototype timing model, not yet tuned from live-match playtests. The storm is currently a visual boundary only: it does not apply gameplay pressure or damage. Bots use simple local roaming, not navigation meshes, matchmaking, squad logic or server authority. No Godot runtime or Android test has yet been completed.


## Phase 6 — Firebase account checks
1. Configure the ZERO SURVIVORS Firebase API key in Godot Project Settings; never add a service-account key.
2. Enable Email/Password in Firebase Authentication for project zero-survivors-19c4a.
3. Set Firestore rules to allow an authenticated user to access only profiles/{their UID}.
4. On Android, create a test account and confirm Firebase Authentication lists it.
5. Sign out (after sign-out UI is added) and sign back in; confirm the same UID is returned.
6. Save a username and verify profiles/{UID} in Firestore.
7. Confirm a different UID cannot read or overwrite that profile.
8. Test invalid credentials, offline mode, duplicate email, short password and network timeout.
9. Google sign-in is not considered complete until a native Google Identity plugin supplies a verified ID token and the Firebase exchange succeeds.
10. Test username collision handling only after the trusted username-claim endpoint exists.


## Phase 7 — Cloudflare identity and session foundation
1. Run backend source checks in backend/worker: npm test and npm run check.
2. Apply backend/worker/schema.sql to the existing zero-survivors-db D1 database once.
3. Deploy only the separate zero-survivors-api-v2 Worker after configuring SESSION_SIGNING_SECRET; do not overwrite zero-survivors-api.
4. Confirm GET /health reports Firebase verification, D1 and MatchRoom bindings configured.
5. Sign in with a real ZERO SURVIVORS Firebase account and request POST /v1/sessions; confirm a 15-minute session is returned.
6. Confirm a missing/invalid Firebase ID token is rejected with HTTP 401.
7. Call GET /v1/me with a valid session and confirm the UID is derived from the signed token.
8. Claim a username and confirm a second Firebase UID cannot claim the same name, including casing variations.
9. Confirm invalid, reserved and malformed usernames are rejected.
10. Confirm the room WebSocket endpoint rejects missing/expired session tokens before forwarding to MatchRoom.
11. Set the HTTPS API URL in Godot Project Settings (zero_survivors/api_base_url) and test the account panel on Android.
12. Record Godot version, phone model, request results and logs. Do not mark production multiplayer complete until authoritative simulation and load/security tests pass.

The Worker and Godot source have not been runtime-tested in this phase. D1 schema application and Cloudflare deployment are intentionally still pending.


## Phase 8 — matchmaking queue source checks

1. Run `npm test` and `npm run check` in `backend/worker`.
2. Confirm a queue join requires a valid signed game session at the public Worker boundary.
3. Confirm the Worker derives player identity from the verified session, never from client JSON.
4. Test Solo, Duo and Squad queues independently in each supported region partition.
5. Confirm duplicate joins return the same ticket and do not duplicate a waiting entry.
6. Confirm leaving a queued ticket removes it from the waiting list.
7. With 50 distinct test identities in one mode/region, confirm exactly one 50-player group is assembled.
8. Confirm tickets in different mode/region partitions are never mixed.
9. After deploying the Matchmaker Durable Object migration and binding, repeat the tests with separate authenticated Firebase accounts.
10. Verify match assignment, player handoff, reconnect and gameplay simulation separately; the current "matched" status is only a stored grouping, not a running game.

No live Phase 8 matchmaking deployment or real-account integration test has been performed. Duo/Squad party grouping, game-server allocation and authoritative gameplay remain unimplemented.


## Phase 9 — Godot matchmaking screen validation

1. Import the project in Godot 4.x and confirm `scripts/matchmaking_panel.gd` parses without script errors.
2. Confirm the MATCH HUD button opens and closes the matchmaking overlay.
3. Confirm Solo, Duo and Squad options and Asia, Europe and North America region options can be selected.
4. Without a signed-in game session, confirm FIND MATCH is disabled and sign-in guidance is visible.
5. Sign in through ACCOUNT; confirm the account panel and matchmaking panel share the same backend client and session.
6. With Matchmaker Durable Object deployed, join a queue and confirm queue status and position appear.
7. Confirm queue status refreshes automatically every five seconds while queued.
8. Confirm CANCEL leaves the selected mode/region queue and stops polling.
9. Confirm an assembled 50-player group is labelled as grouped only; do not show it as a playable match until a match server is allocated.
10. Test portrait/landscape layout, touch targets and overlay input on target Android phones.

The screen and client methods are source-only at this point. Matchmaking live deployment is still pending because the Worker needs its MATCHMAKERS Durable Object binding and migration. Godot import/runtime and Android touch tests have not been performed.
