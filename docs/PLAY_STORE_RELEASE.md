# Google Play release readiness

ZERO SURVIVORS is intended for Google Play distribution. This checklist is a release gate; checking source items does not mean the game is already approved or publishable.

## Android package and signing
- [ ] Set the final unique Android application ID and display name.
- [ ] Configure a reproducible Godot Android export using the supported Godot version and Android build templates.
- [ ] Produce a signed Android App Bundle (AAB) for Play Console.
- [ ] Protect the upload keystore and passwords; never commit them to Git.
- [ ] Verify version code/version name and test an install from a Play internal-testing track.

## Current Play requirements
- [ ] Target Android 16 / API level 36 for new mobile apps and updates submitted from 31 August 2026, subject to the current Play Console policy and any applicable exception.
- [ ] Complete the Play Console Data safety form accurately from the actual shipped data flows.
- [ ] Publish a privacy policy that describes Firebase authentication/profile data, multiplayer identifiers, diagnostics (if any), retention, deletion and contact details.
- [ ] Complete content rating, target audience, app access instructions and store listing assets.
- [ ] Test the release build on supported Android versions and low-, mid- and high-tier devices.

## Permissions: request only in context
- Microphone: do not add or request until push-to-talk / voice chat is implemented. Before the Android runtime prompt, show an in-game disclosure explaining that voice is captured only while the player intentionally uses voice chat and how it is transmitted.
- Notifications: request only when match/friend notifications are implemented and the player enables them; explain the benefit first.
- Camera, location, contacts, broad storage and unrelated permissions: do not request unless a shipped feature genuinely needs them. Prefer Android system pickers and scoped APIs over broad access.
- If a player declines an optional permission, keep the rest of the game usable and provide a clear way to enable it later.

## High refresh rate and performance
- The settings menu offers 30, 45, 60, 90, 120, 144, 165, 180, 240 FPS and Uncapped.
- An FPS cap is only a requested engine limit. Actual presentation is limited by display refresh rate, device performance, thermal state, Android scheduling and the renderer.
- [x] Read the current display refresh rate through Godot DisplayServer and cap a selected FPS target to the reported refresh rate when available (source-level; device validation pending).
- [ ] Verify Android display mode selection / high-refresh opt-in behavior on real devices; this game currently reads the active refresh rate but does not force the phone into a higher system refresh mode.
- [ ] Profile frame pacing, thermals, memory and battery on real devices at each supported tier.
- [ ] Keep a stable adaptive fallback for devices that cannot sustain a selected target.

## Release status
The repository currently contains game source and settings controls. It is not yet a signed, tested Play Store release. Do not describe it as Play Store ready until the checklist and device QA are complete.
