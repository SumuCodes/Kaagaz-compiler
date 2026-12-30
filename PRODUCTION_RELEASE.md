# Android release setup

The Android project now requires compile SDK 36, matching the document picker and secure storage plugins.

Before creating a distributable release:

1. The Android application ID is `com.kaagaz.compiler`. Preserve it for every production update.
2. Create and safely back up a release upload keystore. Keep its password and file private.
3. Copy `android/key.properties.example` to `android/key.properties` and enter the keystore path, alias, and passwords. The local properties file and keystore are ignored by Git.
4. Build with `flutter build appbundle --release` or `flutter build apk --release`.
5. Keep the same application ID and signing key for future updates. Losing either can prevent users from installing updates over the existing app.

Release builds intentionally fail when signing credentials are missing or incomplete. The app must not create a release artifact signed with Android's debug key.

## Current verification limits

- Automated Dart tests and static analysis run in the workspace.
- The Android release package has not been verified with a production keystore because no release credentials are present.
- Install, file picker, OCR quality, lifecycle, backup restore, and offline behavior still need checks on representative Android devices.
- The encrypted backup currently uses the device's secure-storage key. It can be restored on that same installation, but a fresh install or another device has a different key; portable restore needs a user-held recovery secret or a managed key-transfer design.
