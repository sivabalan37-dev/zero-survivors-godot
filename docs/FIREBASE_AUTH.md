# Phase 6 — Firebase account foundation

## Firebase project isolation
This client targets only `zero-survivors-19c4a`. It does not use Kakarot Chat's Firebase project.

## Included client flows
- Firebase Authentication REST email/password account creation and sign-in.
- Google ID-token exchange method using Firebase Identity Toolkit. A trusted Android native Google sign-in plugin must supply the ID token; this repository does not yet include that plugin.
- Firestore profile document write at `profiles/{uid}`, containing username, lowercase username, email and update timestamp.
- Account panel integrated into the prototype HUD.

## Android Firebase registration
- The Android Firebase app registration supplied for this project uses package name `com.ZEROSURVIVORS.app` and Android Firebase App ID `1:587647317687:android:cee3f67620f565971b3f32`.
- `export_presets.cfg` now sets the Godot Android package identifier to the exact same package name. Keep this identifier unchanged for future builds and Firebase configuration.
- The Android registration file `google-services.json` is not required by the current REST-only authentication code. Keep it available for the future native Android Google sign-in/plugin integration; do not add service-account credentials to the repository.

## Required setup
1. In Firebase Console for `zero-survivors-19c4a`, enable Email/Password under Authentication → Sign-in method.
2. Add the Android app package and SHA fingerprints when the native Android sign-in integration is ready.
3. Add the Firebase Web API key to Godot Project Settings as `zero_survivors/firebase_api_key`. It is a public client configuration value, not a service-account secret.
4. Configure Firestore rules so an authenticated user can read/write only their own `profiles/{uid}` document. Never allow public writes.
5. For Google sign-in, integrate a maintained Android Google Identity/Credential Manager plugin and pass its Google ID token to `sign_in_with_google_id_token()`.

## Important limitations
- Username uniqueness is NOT guaranteed by a direct client-side Firestore write. Before public launch, implement an authenticated Cloudflare Worker endpoint that atomically claims a normalized username (for example with a Durable Object or transaction) and validates Firebase ID tokens server-side.
- Profile writes will fail until Firestore rules permit the signed-in owner to write their own profile document.
- This is a REST prototype; refresh-token renewal, password reset, email verification, account deletion, sign-out UI, native Google SDK integration and backend rate limits remain future work.
- Never ship service-account JSON, Cloudflare API tokens or private signing keys in the game.
