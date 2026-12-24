# Android App Bundle (AAB) build

The Android export preset is configured for a signed Gradle-based AAB with package ID `com.zerosurvivor.game`.

## One-time signing setup

A release signing key must be created and kept permanently. Do not reuse a signing key from another app, commit the keystore, or paste passwords into source files or chat. Losing the key can prevent updates to an app distributed outside Play App Signing.

Add these three repository Actions secrets under **Settings → Secrets and variables → Actions**:

- `ANDROID_KEYSTORE_BASE64`: the complete Base64-encoded contents of the ZERO SURVIVORS release keystore.
- `ANDROID_KEYSTORE_ALIAS`: the alias inside that keystore.
- `ANDROID_KEYSTORE_PASSWORD`: the keystore/key password (Godot 4.3 expects the same password for both).

The workflow checks that all three exist and stops with a clear error if any are missing. The signing file is written only to the temporary GitHub Actions runner and is not committed or uploaded as an artifact.

## Build

Open **Actions → Android AAB → Run workflow**. On success, download the `zero-survivors-android-aab` artifact from that run. The artifact is retained for 14 days. This workflow only builds an artifact; it does not publish to Google Play or deploy to Cloudflare.

## Current limitations

A successful CI build still needs installation and runtime testing on Android devices. It is not a Play Store submission or approval.
