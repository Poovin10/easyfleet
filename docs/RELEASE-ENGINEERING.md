# Release engineering — EasyFleet Flutter

Status: **pipeline prepared, nothing published**. No keystore, signing secret,
certificate fingerprint or `assetlinks.json` is committed to this repository.
No release build was produced in this workspace and no Play Console action has
been taken. A human owns every go/no-go decision.

## 1. Signing model

Both Android apps read release signing material from the environment only:

| Environment variable | Purpose |
|---|---|
| `ANDROID_KEYSTORE_PATH` | Path to the owner-supplied release keystore (absolute path recommended) |
| `ANDROID_KEYSTORE_PASSWORD` | Keystore password |
| `ANDROID_KEY_ALIAS` | Release key alias |
| `ANDROID_KEY_PASSWORD` | Release key password |

`apps/driver/android/app/build.gradle.kts` and
`apps/transporter/android/app/build.gradle.kts` create a `release` signing
config from these values. If any is empty, a release Gradle task fails with a
named list of missing variables **before** signing runs; there is no debug-key
fallback. Debug builds still use the normal Android debug keystore, so local
development and `android-debug.yml` need no signing secrets.

The keystore must stay in an access-controlled secret store. In GitHub Actions,
the release workflow reads `ANDROID_KEYSTORE_BASE64` (a base64 encoding of the
owner-managed keystore), decodes it into `$RUNNER_TEMP` with restrictive
permissions, exports `ANDROID_KEYSTORE_PATH`, and removes the temporary file in
an `if: always()` cleanup step. Never commit a `.jks`, `.keystore`,
`key.properties`, decoded secret or real fingerprint.

## 2. CI gates

- `.github/workflows/android-debug.yml` — `pull_request` and manual dispatch.
  Runs `dart format --output=none --set-exit-if-changed .`, `flutter analyze`,
  driver, transporter, domain, network, sync and **ui** package tests, then
  builds debug APKs with `--dart-define=APP_FLAVOR=dev`, plus
  `--dart-define=SUPABASE_URL` and `--dart-define=SUPABASE_ANON_KEY` from GitHub
  Secrets. It fails clearly when those secrets are absent.
- `.github/workflows/android-release.yml` — **`workflow_dispatch` only**. Repeats
  the static/test gates, requires all six signing and dart-define secrets,
  builds signed APK **and** AAB for both apps with
  `--dart-define=APP_FLAVOR=prod`, writes SHA-256 checksums and a
  verification template with `scripts/checksums.sh`, and uploads the artifacts.
  It does **not** call any Play publishing/track API. The workflow warns that a
  human must approve any rollout.

Required GitHub Secrets (names only; values are owned by the repository owner):
`SUPABASE_URL`, `SUPABASE_ANON_KEY`, `ANDROID_KEYSTORE_BASE64`,
`ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD`.

Locally, run `bash scripts/verify.sh` for the full static/test gate. It skips
backend SQL unless an explicitly opted-in, localhost-only Supabase CLI database
is running, and it never targets `--remote`. It does not run device tests, CI or
release builds.

## 3. Android App Links — `.well-known/assetlinks.json` template

`apps/transporter/android/app/src/main/AndroidManifest.xml` keeps explicit
host/path filters: the custom-scheme and HTTPS auth callbacks, plus HTTPS
`https://app.easyfleet.in/trip/*` and `https://app.easyfleet.in/trips/*` trip
filters with `android:autoVerify="true"`. No asset file is added to this repo.

Populate this template **outside** the repository and host it at
`https://app.easyfleet.in/.well-known/assetlinks.json`:

```json
[
  {
    "relation": ["delegate_permission/common.handle_all_urls"],
    "target": {
      "namespace": "android_app",
      "package_name": "${APP_PACKAGE}",
      "sha256_cert_fingerprints": ["${SHA256_CERT_FINGERPRINT}"]
    }
  }
]
```

Use one statement per package (`com.easyfleet.driver` and
`com.easyfleet.transporter`) and the certificate fingerprint that Play actually
verifies for that package. `${APP_PACKAGE}` and `${SHA256_CERT_FINGERPRINT}`
above are placeholders, not observed values.

Owner steps:

1. Confirm Play App Signing is enrolled for both packages and record the app
   signing key certificate SHA-256 fingerprint in Play Console
   (*App integrity → App signing*). If the app uses Play App Signing, verification
   uses the app signing key fingerprint, not the local upload key fingerprint.
2. Replace `${APP_PACKAGE}` and `${SHA256_CERT_FINGERPRINT}` with the real,
   owner-confirmed values for each app; keep the file out of Git.
3. Serve the file over HTTPS at `/.well-known/assetlinks.json` with
   `Content-Type: application/json`, no redirect and no auth gate.
4. Re-verify on a device after installing the signed build:
   `adb shell pm verify-app-links --re-verify com.easyfleet.transporter` and
   `adb shell cmd package get-app-links com.easyfleet.transporter` (and the
   driver package once its manifest workstream is complete).
5. Re-run verification after any signing-key rotation or package change.

The driver Android manifest is owned by another workstream. Its `/trips/`
intent filter must be checked by that owner before any driver App Link rollout;
this repository does not claim it is verified here.

## 4. Release sequence (human-gated)

1. Run `bash scripts/verify.sh` locally and read the GitHub Actions results;
   SKIP lines are not evidence of success.
2. Bump version/build monotonically in both apps' pubspecs, then build the
   release artifacts through `android-release.yml` with the required secrets.
3. Run `bash scripts/checksums.sh REPORT.md <APK> <AAB>` and keep the real
   hashes, sizes, git SHA and timestamp. Fill the signing-identity placeholders
   only after inspecting the signed artifacts and Play Console.
4. Work through `scripts/release-checklist.md`; upload to the Play **internal**
   track only after a human approves, and test the signed artifact on devices.
5. Widen via phased production rollout with predefined crash/ANR halt
   thresholds. CI never publishes or promotes a release.
