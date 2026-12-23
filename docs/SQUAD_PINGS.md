# Squad location ping system

Players can tap inside the Veyra minimap to send a location marker to their squad.

## Player experience

- Tap a point inside the minimap island area to place a ping at that world location.
- The server echoes the ping to the sender and delivers it only to connected, living players on the same server-assigned team.
- A pulsing amber marker and PING label appear on squad minimaps.
- Markers expire after 12 seconds and the client retains at most eight visible markers.
- The sender receives a short HUD confirmation when a teammate's ping arrives.

## Server validation

- The sender identity and team come from the authenticated WebSocket attachment and server player record.
- The client can only request a map coordinate; it cannot select recipients or spoof another player.
- Coordinates must be finite and inside the 220 × 220 greybox bounds (X/Z each between -110 and +110).
- A player may send one ping every 2.5 seconds.
- Eliminated, disconnected, stale-connection, and non-squad senders are rejected.
- Delivery checks the recipient's current server team membership; opponents do not receive the ping.

## Limitations

- Pings are temporary location markers only; no enemy spotting, voice, text chat, danger/loot categories, ping wheel, or compass bearing yet.
- There is no persistence or replay for players who reconnect after a ping was sent.
- The map is schematic and coordinates align with the current 220 × 220 greybox.
- Requires Godot headless validation, Android touch testing and live multiplayer verification.
