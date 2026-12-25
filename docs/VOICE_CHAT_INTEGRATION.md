# ZERO SURVIVORS — Squad Voice Chat Integration

## Status

**Not connected.** The current Godot team panel is a UI/permission foundation only. It does not capture, encode, transmit, or play audio. Do not display a connected state until a media transport has completed its connection handshake.

This document defines the next implementation boundary. It is not evidence that voice chat is deployed.

## Recommended architecture

**Provider selected: LiveKit Cloud.** Use LiveKit as the WebRTC Selective Forwarding Unit (SFU) for squad audio. LiveKit's Android SDK is available, but this Godot project still needs a native Android plugin/bridge before audio can work. Keep Cloudflare Worker and Durable Objects responsible for identity and authorization only. Do not relay encoded audio through the match WebSocket or a Worker request handler.

A four-player squad is small enough for peer-to-peer WebRTC as a prototype, but an SFU is the preferred production topology because it avoids every client uploading a separate stream to every other teammate and provides a central place to enforce participant limits.

## Authorization rules

1. The client must already have a valid ZERO SURVIVORS game session.
2. The server derives the player's user ID from the verified session. Never accept a user ID from the request body as proof of identity.
3. The server resolves the player's current match assignment and team from trusted match state. A client-supplied match ID or team ID is only a lookup hint and must never grant access.
4. Voice rooms are scoped to one match team. A participant cannot join another team by changing a room name.
5. The Worker now has a LiveKit JWT grant signer and an authenticated `POST /v1/voice/join` endpoint. It checks the matchmaking ticket and asks the match Durable Object to confirm that this exact player is currently connected, alive, and on the assigned team. The LiveKit grant lasts 60 seconds for initial join and is separate from the 15-minute game session.
6. The grant is signed with the LiveKit API secret and contains a random token ID, an opaque hashed participant identity, an opaque hashed room derived from match/team assignment, expiry, and only room-join/audio publish/subscribe permissions. Data publishing is disabled.
7. The provider must validate the grant. Never place a provider API secret in Godot, the Android package, repository files, or a client-visible response.
8. Re-check membership when reconnecting. Revoked/eliminated/disconnected players must not retain indefinite room access. Define whether eliminated players may listen; default is no voice room access after match departure.
9. Apply a strict four-participant cap for a squad room, rate-limit join/reconnect requests, and audit authorization failures without logging credentials or audio.
10. Use TLS for signaling and the provider's secure WebRTC transport. Configure TURN for restrictive mobile networks; STUN-only connectivity is not sufficient for reliable production use.

## Client behavior

- Voice starts muted. Microphone capture must not begin automatically on app launch, lobby entry, or match entry.
- Request Android microphone permission only after the player explicitly selects **Join Team Voice**.
- If permission is denied, keep voice disconnected and explain how to enable permission in Android settings. Do not repeatedly prompt.
- The mute control must stop microphone publication immediately; it must not merely change button text.
- Provide separate **Leave Voice** and **Mute** actions.
- Show explicit states: Not connected, Connecting, Connected (muted), Connected (unmuted), Reconnecting, and Disconnected.
- If the voice SDK is missing, provider configuration is absent, or authorization fails, show **Voice unavailable**. Never imply that local mute state is a live network mute.
- Do not record or store voice audio. No voice recording feature is part of this scope.
- Keep voice opt-in and independent of match text chat.

## Provider integration contract

LiveKit has been selected. Its official documentation describes signed JWT access tokens with room-scoped grants and an Android SDK. References: [Access tokens and grants](https://docs.livekit.io/frontends/reference/tokens-grants/), [Android SDK quickstart](https://docs.livekit.io/transport/sdk-platforms/android/).
- Server-side token creation with room and participant permissions.
- Android-compatible native SDK or a supported Godot integration.
- TURN support and documented mobile network behavior.
- Participant removal/revocation and room lifecycle controls.
- A server API callable from Cloudflare Workers.

The Worker endpoint accepts only match ID, mode, and region as lookup inputs; it derives the player identity from the verified session and verifies live team membership through the assigned MatchInstance. It returns the short-lived LiveKit token, secure server URL, opaque room name, and expiry. Provider credentials are never returned to the client.

## Required validation before release

- A player cannot join a voice room without a valid game session.
- A player cannot join another team's room by editing request fields.
- A player cannot exceed the four-person team limit.
- Expired and replayed join grants are rejected by the provider.
- A player removed from the match cannot reconnect using an old grant.
- Microphone permission denial leaves capture stopped.
- Mute stops outgoing audio; leaving the room closes capture and peer connections.
- Test Android background/foreground, network switching, reconnect, headset routing, and low-bandwidth behavior.
- Verify voice is not routed through the match simulation WebSocket.
- Test on physical Android devices before claiming the feature works.

## Current repository prerequisites

- Match authentication and team assignment already exist in the Worker/match runtime.
- The Godot team status panel currently requests Android permissions and displays a local mute preference only.
- LiveKit has been selected and the Worker token endpoint is in source. `LIVEKIT_URL`, `LIVEKIT_API_KEY`, and `LIVEKIT_API_SECRET` are not configured in the deployed Worker. The Android LiveKit SDK/Godot bridge, TURN verification, room teardown/revocation, and voice runtime tests are still missing.
- No production Worker deployment or Cloudflare configuration change is authorized by this specification.

## Worker configuration (not yet applied)\n\n- `LIVEKIT_URL`: the LiveKit project's secure `wss://` server URL (ordinary Worker variable).\n- `LIVEKIT_API_KEY`: LiveKit project API key (Worker secret).\n- `LIVEKIT_API_SECRET`: LiveKit project API secret (Worker secret; never commit it or send it in chat).\n\nNo provider credentials have been added to the repository or Cloudflare account. The endpoint returns `503 VOICE_NOT_CONFIGURED` until these values are configured.\n\n## Next implementation gate

Next: configure the three LiveKit Worker bindings through Cloudflare's secret/variable settings, then build and test a Godot Android plugin around the official LiveKit Android SDK. Add room teardown/revocation and match-end cleanup before production. Until the Android media adapter is installed and tested, keep voice visibly marked as **not connected** and keep microphone capture off.
