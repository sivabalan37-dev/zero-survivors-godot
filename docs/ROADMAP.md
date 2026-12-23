# Development roadmap

- [x] Godot project foundation
- [x] Third-person placeholder movement
- [x] Training blockout and Null Storm visual
- [x] Virtual joystick source implementation
- [x] Smoothed third-person camera follow and pitch clamp
- [x] Responsive anchored HUD and jump control
- [x] Veyra Island 12-location greybox source
- [x] Connected road, water-channel and bridge blockouts
- [x] Five visual Reboot Beacon placeholders
- [x] Local inventory component and stack limits
- [x] Proximity pickups for six original item types
- [x] Inventory panel and pickup notifications
- [x] Six-phase Null Storm schedule and 10-minute match state prototype
- [x] Match phase notifications and results transition
- [x] Four non-combat roaming bot movement prototypes
- [ ] Godot import/runtime validation for Phases 1–5
- [ ] Touch testing and profiling on target Android devices
- [ ] Enterable buildings, doors and interior navigation
- [ ] Health, armor absorption and item-use actions
- [ ] Loot tables, item dropping and backpack capacity
- [ ] Match state machine and bot navigation
- [x] Firebase email/password REST client and profile panel source
- [ ] Firebase Console setup, secure Firestore rules and Android verification
- [ ] Native Google sign-in plugin integration
- [x] Cloudflare Worker source for Firebase ID-token verification and 15-minute signed game sessions
- [x] D1 atomic username-claim endpoint source and schema
- [x] Authenticated WebSocket room gateway source using existing MatchRoom namespace
- [ ] Apply D1 schema and deploy separate zero-survivors-api-v2 Worker
- [ ] Configure Cloudflare session-signing secret and Godot API URL
- [ ] Backend integration tests against deployed Firebase and Cloudflare resources
- [ ] Matchmaking queue and match assignment
- [ ] Multiplayer transport proof-of-concept with reconnect and room lifecycle
- [ ] Server-authoritative inventory validation
- [ ] Android profiling on target devices
- [ ] QA and release packaging

Source implementation does not count as tested. Each phase must pass editor/import checks and device tests before it is marked complete.
