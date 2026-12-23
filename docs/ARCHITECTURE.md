# Architecture notes

## Client
Godot 4.x / GDScript. Keep gameplay systems separated into player, world, match, UI and networking modules. Use the Compatibility renderer and profile on low-memory Android devices.

## Backend direction
Cloudflare can provide HTTPS APIs, account/session coordination, matchmaking queues, telemetry ingestion and Durable Object coordination. Do not describe a Worker alone as a complete high-frequency 50-player authoritative simulation. Select and load-test the realtime simulation transport before claiming production multiplayer.

## Identity
The ZERO SURVIVORS Firebase project is separate from Kakarot Chat. The Godot client needs a supported native Google sign-in flow and should exchange a verified identity token with a trusted backend. Never embed service-account credentials in the game client. Protect username/profile writes with ownership rules.

## Trust boundaries
- Client input is untrusted.
- Server validates movement, inventory, match state and rewards.
- Secrets live only in backend secret storage.
- Rate-limit authentication, matchmaking and profile updates.
- Add audit logs and abuse reporting before public matchmaking.
