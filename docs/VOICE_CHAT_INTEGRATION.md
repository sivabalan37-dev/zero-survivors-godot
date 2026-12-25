# ZERO SURVIVORS — Squad Voice Chat Integration

## Status

**Not connected.** The current Godot team panel is a UI/permission foundation only. It does not capture, encode, transmit, or play audio. Do not display a connected state until a media transport has completed its connection handshake.

This document defines the next implementation boundary. It is not evidence that voice chat is deployed.

## Recommended architecture

Use a dedicated WebRTC Selective Forwarding Unit (SFU) for squad audio. Keep Cloudflare Worker and Durable Objects responsible for identity, authorization, room membership, and signaling coordination only. Do not relay encoded audio through the match WebSocket or a Worker request handler.

A four-player squad is small enough for peer-to-peer WebRTC as a prototype, but an SFU is the preferred production topology because it avoids every client uploading a separate stream to every other teammate and provides a central place to enforce participant limits.

## Authorization rules

1. The client must already have a valid ZERO SURVIVORS game session.
2. The server derives the player's user ID from the verified session. Never accept a user ID from the request body as proof of identity.
3. The server resolves the player's current match assignment and team from trusted match state. A client-supplied match ID or team ID is only a lookup hint and must never grant access.
4. Voice rooms are scoped to one match team. A participant cannot join another team by changing a room name.
5. The server issues a short-lived, single-purpose voice join grant only after verifying active match membership. Target lifetime: 60 seconds to complete the join handshake. Do not use the 15-minute general game session as a media credential.
6. The grant must be audience-bound to the configured voice provider, include a random unique ID, participant identity, match/team scope, expiry, and only publish/subscribe permissions required for team audio.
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

Before implementing the provider adapter, select and configure a supported WebRTC SFU that offers:
- Server-side token creation with room and participant permissions.
- Android-compatible native SDK or a supported Godot integration.
- TURN support and documented mobile network behavior.
- Participant removal/revocation and room lifecycle controls.
- A server API callable from Cloudflare Workers.

The Worker should expose an authenticated endpoint such as `POST /v1/voice/join`. It must accept no provider credentials and must derive the authenticated player identity from the verified game session. Its response should contain only the short-lived provider join credential, provider endpoint, room identifier, and expiry. Do not implement this endpoint until the provider's actual token format and API are known; inventing a token format would create a false security boundary.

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
- No SFU provider, provider API secret binding, Android WebRTC SDK, TURN configuration, voice room binding, or voice runtime test is present in the repository.
- No production Worker deployment or Cloudflare configuration change is authorized by this specification.

## Next implementation gate

Choose and configure the SFU provider first. Then implement its Worker-side grant issuer and Android/Godot media adapter together. Until both exist and pass the validation list above, keep voice visibly marked as **not connected** and keep microphone capture off.
