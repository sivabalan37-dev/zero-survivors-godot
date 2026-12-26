# Squad Live Events

## Server foundation

The authenticated lobby socket is exposed at `GET /v1/squad/live` with a WebSocket upgrade. The client must provide its normal game session as a Bearer token. The Worker verifies the session and resolves the squad from D1; clients cannot choose a squad ID.

Each squad is routed to its own `SquadRoom` Durable Object. The Durable Object verifies the session again and confirms the player still has a squad membership before accepting the socket. A socket is attached to the squad that authorized it; if the player's membership changes, later refresh broadcasts close the stale socket.

## Event protocol

On connection the server sends:

```json
{"type":"squad.connected","squadId":"...","serverTime":0}
```

After successful squad actions, connected members receive a lightweight refresh hint:

```json
{"type":"squad.refresh","reason":"ready","serverTime":0}
```

Reasons currently emitted: `created`, `invite`, `joined`, `ready`, `removed`, `left`, and `loadout`. Character and Royale emote equipment changes publish `loadout`. Clients should refresh the authoritative roster with `GET /v1/squad`; the event itself is not a replacement for server state.

Clients may send the literal text `ping` and receive `pong`. Other client messages are rejected. All state mutations continue through authenticated HTTP endpoints.

## Current scope and limitations

- This is the Worker-side connection and refresh-event foundation.
- Godot client connection, reconnect/backoff, and UI refresh handling are not yet connected.
- Incoming invitation recipients are not yet pushed because they are not members of the inviter's squad room; the existing squad overview endpoint remains the source for incoming invites.
- This change does not deploy the Worker or apply any D1 migration.

## Godot client integration

The Godot `BackendClient` opens the socket only after an authoritative squad overview confirms membership. It sends the game session as a Bearer header, polls the socket independently from the gameplay match socket, sends periodic pings, and retries dropped connections with a capped backoff. The Squad Hub refreshes its authoritative roster after each live refresh hint and retains a slower HTTP refresh as a recovery fallback. Closing the Squad Hub closes the lobby socket; reopening it fetches the latest roster and reconnects.

The incoming-invitation recipient still relies on the Squad Hub's HTTP refresh because invitees do not yet have a squad room to subscribe to.

## Incoming invitation push

Invitations are routed to a per-player `SquadInbox` Durable Object, keyed by the recipient's authenticated user ID. The Worker only sends the notification after the invitation has been stored in D1. The target user ID is stripped from the public HTTP response. The inbox socket sends a lightweight `squad.invite` hint; the Godot client then reloads `GET /v1/squad` to display the durable invitation with accept/decline controls. The inbox connection works even when the recipient is not currently in a squad, and reconnects with capped backoff.

Invitation notifications are best-effort push hints. The D1 invitation remains authoritative and the Squad Hub's periodic HTTP refresh remains the recovery path if the recipient is offline.