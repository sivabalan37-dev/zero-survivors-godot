# Squad Live Events

## Server foundation

The authenticated squad socket is exposed at `GET /v1/squad/live` with a WebSocket upgrade. The client provides its normal game session as a Bearer token. The Worker verifies the session and resolves the squad from D1; clients cannot choose a squad ID.

Each squad is routed to its own `SquadRoom` Durable Object. The Durable Object verifies the session again and confirms the player still has a squad membership before accepting the socket. A socket is attached to the squad that authorized it; if the player's membership changes, later refresh broadcasts close the stale socket.

## Squad event protocol

On connection the server sends:

```json
{"type":"squad.connected","squadId":"...","serverTime":0}
```

After successful squad actions, connected members receive a lightweight refresh hint:

```json
{"type":"squad.refresh","reason":"ready","serverTime":0}
```

Reasons currently emitted: `created`, `invite`, `joined`, `ready`, `removed`, `left`, and `loadout`. Character and Royale emote equipment changes publish `loadout`. Clients refresh the authoritative roster with `GET /v1/squad`; the event itself is not a replacement for server state.

Clients may send the literal text `ping` and receive `pong`. Other client messages are rejected. All state mutations continue through authenticated HTTP endpoints.

## Per-player invitation inbox

Incoming invitees are not members of the inviter's squad room, so invitations use a separate `SquadInbox` Durable Object per recipient. The authenticated endpoint is:

```
GET /v1/squad/invitations/live
Upgrade: websocket
Authorization: Bearer <game session>
```

The Worker chooses the inbox Durable Object using the authenticated session subject; the client cannot supply another player's inbox key. The Durable Object independently validates the signed session. It accepts only HS256 JWTs with the expected issuer and audience, a non-empty subject, a valid issue/expiry window no longer than 15 minutes, a recent issue time, a sufficiently long token ID, and a valid HMAC signature.

The Worker sends an internal notification only after the invitation has been committed to D1. Internal inbox pushes require the Worker's session-signing secret and accept only the `squad.invite` event. The recipient's user ID is stripped from the public invite response. Repeated attempts for an already-pending invitation do not send another live alert.

The inbox event is a hint, not the invitation record itself:

```json
{"type":"squad.invite","fromUsername":"PLAYER","serverTime":0}
```

Godot reloads `GET /v1/squad` to display the authoritative pending invitation and its accept/decline controls. The client does not automatically accept invitations.

## Godot client behavior

After sign-in, `BackendClient` connects the per-player inbox even when the player has no squad. It sends the game session as a Bearer token, pings periodically, and reconnects with capped backoff. When the inbox connection is established or re-established, the client refreshes `GET /v1/squad` so invitations received while offline are recovered.

A live invite displays a lobby toast with **VIEW** and **CLOSE** actions and marks the Inbox and Squad navigation entries as **NEW**. **VIEW** opens Squad Hub; the invitation still requires the player to choose accept or decline. Opening the notification centre clears the transient **NEW** marker, while the pending invitation remains in the server-backed list.

The squad-room socket is separate. It is connected when the authoritative squad overview confirms membership and closed when the Squad Hub closes. Its refresh hints update member readiness and loadouts; a slower HTTP refresh remains as a recovery fallback while the panel is open. Closing Squad Hub does not close the per-player invitation inbox.

## Delivery guarantees and limitations

- D1 is the source of truth for invitations. Live pushes are best-effort and are not required for an invite to remain valid.
- If the recipient is offline, disconnected, or a push fails, the invitation remains pending in D1 and is recovered on the next inbox connection or Squad Hub refresh.
- A push delivery failure does not turn a successfully stored invitation into an API failure.
- Automated tests cover recipient-only routing, internal-secret enforcement, malformed event rejection, transient delivery failure, and signed-session validation.
- Real two-account Android delivery and acceptance testing is still outstanding.
- The `SquadInbox` Durable Object migration and D1 migrations are declared in source but have not been applied to the live Worker. This work has not been deployed.


## Matchmaking party integrity

The Worker builds a party roster from authenticated D1 squad membership and requires every member to be READY before a leader can queue Duo or Squad matchmaking. The client cannot submit arbitrary member IDs.

When squad membership or readiness changes, the Worker invalidates queued tickets for the affected roster across Solo, Duo, and Squad queues in all configured regions. A queued party is cancelled as a group through the Matchmaker's normal leave path; already-matched assignments are not cancelled by this queue cleanup.

Queue synchronization does not treat a failed Durable Object response as success: a failure returns a retryable MATCH_QUEUE_SYNC_FAILED response. No additional D1 or Durable Object migration is required for this behavior.
