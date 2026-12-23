# MP Energy Reserve

MP is ZERO SURVIVORS' own energy reserve; the in-game resource is labelled simply “MP”. The HUD shows it separately from health.

## Current prototype rules

- Maximum HP: 200.
- Maximum MP: 200.
- New players start at 200 HP and 0 MP.
- MP converts into missing HP at 0.5 HP per second. One MP restores one HP over two seconds.
- Conversion stops when HP reaches 200 or MP reaches zero.
- Trusted server-side rewards can add MP up to the 200 MP cap.
- Event IDs make MP rewards idempotent; duplicate reward events are ignored.
- A client cannot set its own MP or health through WebSocket movement messages.

## Not connected yet

No actual MP pickup, mission, objective, or other in-game reward source is active yet. Future pickup/objective code must validate the event on the server and then call the internal MP award method. MP regeneration currently advances during accepted movement updates; a dedicated server tick is required for consistent restoration while fully idle or disconnected.

This is source and backend-test implementation only. Godot editor validation, Android testing, Cloudflare deployment, and live multiplayer integration remain pending.
