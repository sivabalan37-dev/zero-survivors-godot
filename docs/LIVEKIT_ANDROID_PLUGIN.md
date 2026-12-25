# ZERO SURVIVORS — LiveKit Android bridge

## Current status

The repository now contains the source for a Godot 4.3 Android plugin v2 using the official LiveKit Android SDK. It is **not yet a built or device-tested plugin**. The Godot export add-on expects debug and release AAR files under:

- `addons/zero_survivors_livekit/bin/debug/ZeroSurvivorsLiveKit-debug.aar`
- `addons/zero_survivors_livekit/bin/release/ZeroSurvivorsLiveKit-release.aar`

Those generated binaries are intentionally not committed.

## Safety and microphone behavior

- `connectToRoom(serverUrl, accessToken)` connects but explicitly leaves the microphone disabled.
- `setMicrophoneEnabled(true)` must only be called after the player chooses to join voice and Android grants `RECORD_AUDIO`.
- `disconnectFromRoom()` disables the microphone before leaving.
- No audio is recorded or stored by this bridge.
- Never put LiveKit API keys or API secrets in the app. The app receives only the short-lived join token from the authenticated Worker endpoint.
- Do not display a connected state until `getState()` reports `connected_muted` or `connected_unmuted`.

## Build

This module uses JDK 17, Android Gradle Plugin 8.7.3, Godot Android 4.3.0.stable, and LiveKit Android 2.32.0.

From the repository root:

```sh
cd android-livekit-plugin
gradle :plugin:assembleDebug :plugin:assembleRelease
```

Copy the resulting AARs from `plugin/build/outputs/aar` into the two paths listed above, matching the variant names. Then open Godot, enable **ZERO SURVIVORS LiveKit** under Project Settings → Plugins, install the Android build template, and export with Gradle Build enabled.

## GDScript API

The Android singleton name is `ZeroSurvivorsLiveKit`.

- `getState() -> String`
- `isMicrophoneEnabled() -> bool`
- `connectToRoom(serverUrl, accessToken) -> bool`
- `setMicrophoneEnabled(enabled) -> bool`
- `disconnectFromRoom() -> bool`

Calls that begin network or audio operations return immediately; poll `getState()` for completion. A `true` return means the operation was accepted, not that the connection or microphone change succeeded.

## Required next validation

1. Build both AAR variants in CI.
2. Verify the plugin loads in a Godot 4.3 Android export.
3. Verify Android microphone permission is requested only after an explicit user action.
4. Verify join, muted-by-default, unmute, mute, leave, app background/foreground, reconnect, and shutdown on a real Android device.
5. Implement server-side LiveKit participant removal and match-end room cleanup before production use.
