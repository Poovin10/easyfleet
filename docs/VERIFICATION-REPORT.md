# EasyFleet Flutter — implementation & verification report

Historic report date: 2026-11-27. Current status update: 2026-11-29.
Repository: `git@github.com:Poovin10/easyfleet.git` (branch `main`)
Supabase project: `iktekjnisqmbjtoictnc` (production)

## 0. Current context (read first)

Repository: `git@github.com:Poovin10/easyfleet.git` (branch `main`)
Supabase project referenced by historical reports: `iktekjnisqmbjtoictnc`.

The 2026-11-29 production-hardening series was implemented on top of
`307aeaf4b364d4d35377e405bc7fb7359965feb4` and pushed to `origin/main` as
seven reviewable commits:

| Commit | Scope |
|---|---|
| `30d6327` | Additive reliability SQL: terminal breadcrumb guard, idempotent manual-driver replay, bounded indexes, static backend tests. |
| `7a7629f` | Additive admin pricing/payment SQL, immutable price history and transaction snapshots, verified webhook function, pricing/payment docs and static backend tests. |
| `bba6414` | Fail-closed build configuration, both deep-link path shapes, sanitized marketplace filters, force-update store fallback, generated localization catalogs and config tests. |
| `b12d601` | Platform-admin pricing screen, authoritative price display, PENDING payment requests, admin service/models and focused tests. |
| `a15ccc2` | Android foreground GPS hardening, permission/status guards, stable ids, stop hooks, FGS state sync, iOS limitation docs and GPS/deep-link tests. |
| `0f74990` | Depot UI contrast/semantics/live regions, reduced motion, scaling-safe layout and accessibility tests. |
| `181aca2` | Debug/release GitHub Actions, fail-fast release signing, checksum tooling, integration tests and release documentation. |

This report is maintained in a follow-up documentation commit on `main`. No
version was published, no release was dispatched, no signed artifact was
produced, and no remote database was contacted by this implementation series.
Sections 1–6 below are the retained 2026-11-27 historical snapshot; their
"green" results, catalog counts and APK hashes must not be reused as evidence
for the commits above. See `docs/STALE-REPORTS.md`.

### Evidence observed for the pushed implementation series

| Check | Observed result |
|---|---|
| `dart format --output=none --set-exit-if-changed .` | PASS — 120 files unchanged. |
| `flutter analyze` | PASS — No issues found. |
| `bash scripts/verify.sh` (full local gate after all workstreams settled) | PASS — 10 `[PASS]` steps, 5 `[SKIP]` steps, no `[FAIL]` steps. |
| Unit/widget tests from the local gate | PASS — 94 tests total: driver 14, transporter 9, core 13, network 19, domain 7, UI 21, sync 11. `packages/auth` and `packages/maps` have no checked-in test files and were recorded as skips. |
| Integration test compile-time checks | PASS for both `apps/driver/integration_test/app_test.dart` and `apps/transporter/integration_test/app_test.dart`. |
| Debug APK build — driver | PASS — `apps/driver/build/app/outputs/flutter-apk/app-debug.apk`, 234,955,971 bytes, SHA-256 `094eb5def59d268c76c26a83a2e4b0687e08627aa29b547a2a4ad5e0d35bfcdf`. |
| Debug APK build — transporter | PASS — `apps/transporter/build/app/outputs/flutter-apk/app-debug.apk`, 232,379,975 bytes, SHA-256 `cc029d4e9bc354090e10d3a6e21a67e878fcd8843322686dad95db89e3ba958f`. |
| Debug build configuration | Local, non-production dart-defines only: `APP_FLAVOR=dev`, `SUPABASE_URL=https://example.supabase.co`, and a dummy local anon-key string. These APKs are compile/link evidence, not release candidates and not configured for any live backend. |
| SQL/webhook review | Static review only: additive migrations, additive rollback scripts, RLS-grant review, service-role-only capture path, signature/idempotency checks and RPC-name alignment with Flutter. No database execution. |
| Release/CI file validation | Earlier in this series: `bash -n` on both scripts, YAML parse of both workflows and XML parse of the transporter manifest passed; these are structural checks, not CI-run evidence. |

The five local-gate skips are deliberate: device/emulator execution, GitHub
Actions execution, and backend SQL tests (the localhost-only opt-in was not
available); plus `packages/auth` and `packages/maps` having no test files. A
skip is not a pass.

### Still unverified / not performed

- No device or emulator was attached. Real login, background GPS behaviour,
  notification permission flows, 2x text scaling, TalkBack/VoiceOver ordering,
  reduced-motion toggling and deep-link clicks remain unverified on hardware.
- No GitHub Actions run for these commit SHAs has been observed. Workflow YAML
  parsing is not CI evidence.
- No keystore, passwords, alias, fingerprint or GitHub Secret was supplied. No
  signed APK/AAB was built, and no Play upload or rollout was performed.
- No real payment provider credentials or webhook secret were supplied. The
  HMAC/signature, amount/currency/company identity, replay and exactly-once
  capture logic is statically reviewed but not end-to-end verified.
- No `assetlinks.json` is hosted; App Link verification is outstanding.
- No FCM/push delivery check was performed.
- No local Supabase/Postgres database was available (`supabase status` failed;
  Docker/Podman unavailable). The new SQL tests were not executed and no remote
  database was targeted.

---

## 1. Scope completed in this pass (historical 2026-11-27 snapshot)

- **Driver app**
  - Trip-start dialog cancellation no longer starts a trip with a null odometer.
  - Continuous GPS capture via an Android foreground service (`location` type),
    sharing the idempotent SQLite outbox with the UI sync loop. Active trip id
    survives process restart; stop cancels the timer and service.
  - Password change now requires the current password (verified by Supabase).
  - Connectivity and minimum-version gates are wired into the app root.
- **Transporter app**
  - ₹100 driver contact unlock: confirmation dialog, stable idempotency key,
    phone reveal, server-side billing via `easyfleet_lookup_driver_contact`.
  - Vehicle compliance documents: private Storage upload + RPC registration,
    list per vehicle, type/path validation on the backend.
  - Password change now requires the current password.
  - Same connectivity/version gates as the driver app.
- **Shared packages / backend**
  - `DriverContact` domain model, network service methods and table/RPC names.
  - Sync auth failures release the outbox claim without consuming a retry.
  - `connectivityStreamProvider` emits the current state before live changes.
  - Migrations 8–11 applied to the remote database with history repaired only
    after confirming the objects existed; no migration was replayed blindly.
  - Rollback script, migration inventory and GPS integration docs updated.

### Follow-up fixes (same-day)

- **Email confirmation link landed on `localhost:3000`.** Supabase Auth had
  `site_url=http://localhost:3000` and an empty redirect allowlist.
  `site_url` is now `https://app.easyfleet.in/auth/callback` and the allowlist
  (`uri_allow_list`) contains that URL plus
  `com.easyfleet.driver://auth/callback` and
  `com.easyfleet.transporter://auth/callback`. Both apps now pass the matching
  `emailRedirectTo` to `signUp`/`signInWithOtp`, declare the custom-scheme
  intent filter (Android) and URL scheme (iOS), and `supabase_flutter` exchanges
  the PKCE code for a session when the link is opened on the device. Old links
  already in inboxes still point at `localhost`; use a fresh confirmation
  email. Email verification remains enabled — it was not disabled to mask the
  redirect bug.
- **PostgREST "could not find a relationship between `fleet_trips` and
  `driver_accounts` in the schema cache".** The apps embed
  `driver_accounts(display_name)` in trip and ledger queries, but those tables
  only had a composite FK via `company_drivers`. Migration 11 adds direct FKs
  for `fleet_trips.driver_account_id` and `driver_ledger_entries.driver_account_id`
  and reloads the PostgREST schema. Backend coverage grew to 88 assertions.

### Follow-up fixes (2026-11-27): installed-app UI gaps

- **Empty-looking Settings.** Both Settings tabs now contain explicit
  sections: account identity, profile/document shortcuts, security (password),
  offline-sync diagnostics, app version and sign-out. Transporter Settings also
  links to company profile/GST, trucks & compliance, drivers, subscription, GPS
  devices, accounting and notifications.
- **Transporter could not add a manual driver.** A "Drivers" tab now has an
  **Add driver** action backed by the new `easyfleet_add_manual_company_driver`
  RPC. It creates an account with no auth user, links it to the company and
  grants an approved membership. Migration 13 adds a scoped
  `driver_accounts_company_read` policy so company reviewers can actually see
  those manually added drivers (the owner/staff-only SELECT policies hid them).
- **Truck/compliance entry point was not discoverable.** Transporter navigation
  now includes a **Fleet** tab. The Vehicles screen has **Add truck**, a
  **Compliance** tab listing every truck's uploaded documents (type, number,
  expiry) and an **Upload compliance document** action; Settings deep-links to
  the same screen.
- Migrations 12 and 13 were applied individually to production and their
  history rows repaired only after verifying the objects existed. Backend
  coverage grew from 88 to 92 assertions.

### Premium theme & motion (2026-11-27)

- Both apps now share a deliberate **"Depot Instrument Panel"** identity:
  petrol-ink and paper-white surfaces, signal-amber wayfinding, verified-teal
  status and tabular figures for odometer/ledger values. It intentionally
  avoids the default Material seed palette and generic card gradients.
- IBM Plex Sans (Regular/Medium/SemiBold/Bold) and IBM Plex Mono
  (Regular/Medium) are bundled from `packages/ui/assets/fonts`, with the SIL
  Open Font License included. Plex Sans carries the interface; tabular figures
  keep fast-changing numbers from jittering.
- Motion is restrained and purposeful: one custom route transition (fade +
  small directional lift) in `AppTheme.pageTransitionsTheme`, a choreographed
  launch mark in `SplashScreen`, a 180 ms amber wayfinding indicator and icon
  response on the bottom rail, and press feedback through Material ripples.
  `MediaQuery.disableAnimations` skips the launch sequence and route motion.
- Status chips now use surface-aware colors so amber stays dark enough on
  paper and slate/teal/red lift on the petrol dark theme.
- Added `packages/ui/test/design_system_test.dart` to lock the palette,
  typography, transition builder and selected-destination semantics.

## 2. Verification results actually observed

| Check | Result |
|---|---|
| `dart format --output=none --set-exit-if-changed .` | PASS — 111 files, 0 changed |
| `flutter analyze` | PASS — No issues found |
| Driver tests (`flutter test`) | PASS — 6/6 (new Settings screen test) |
| Transporter tests (`flutter test`) | PASS — 9/9 (new Settings, manual driver, compliance tests) |
| UI package tests (`flutter test`) | PASS — 3/3 (palette, typography, transition, a11y rail) |
| Domain package tests | PASS — 7/7 |
| Network package tests | PASS — 7/7 |
| Sync package tests | PASS — 9/9 (includes auth-release contract tests) |
| Backend `phase2_backend_tests.sql` (rolled-back transaction) | PASS — 92/92 assertions |
| Live catalog recheck | 37 tables / 60 functions / 46 policies / 13 Phase-2 history rows |
| Android debug builds | See §3 |
| GitHub Actions CI | Not triggered — no GitHub API token available in this environment; every CI step was reproduced locally (see above) |
| APK install/launch on device | Not possible — no Android device or emulator is attached; APK integrity checked with Android build tools instead |

## 3. APK artifacts

Both were built from the final staged source with:

```bash
flutter build apk --debug \
  --dart-define=SUPABASE_URL=https://iktekjnisqmbjtoictnc.supabase.co \
  --dart-define=SUPABASE_ANON_KEY="$SUPABASE_PUBLISHABLE_KEY" \
  --dart-define=APP_VERSION=1.0.0
```

| App | Exact path | Bytes | SHA-256 |
|---|---|---:|---|
| Driver | `/home/ubuntu/easyfleet-flutter/apps/driver/build/app/outputs/flutter-apk/app-debug.apk` | 234,840,351 | `07581fa555471fe47d2d6f047c422203f44f8cd5481c93e53a2a50d60bb49173` |
| Transporter | `/home/ubuntu/easyfleet-flutter/apps/transporter/build/app/outputs/flutter-apk/app-debug.apk` | 232,282,859 | `313214ef975e2a03f92e035c97e0897a9221d61a0ce5c75f9732fdf7ecd1872c` |

Build outcomes: driver `✓ Built` in 66.8 s; transporter `✓ Built` in 64.7 s.
Both APKs were inspected as ZIP archives: they contain all six bundled
`assets/flutter_assets/packages/easyfleet_ui/assets/fonts/IBMPlex*.ttf` files.
The rebuilt kernel snapshots also contain the new strings (`DL profile &
documents` in Driver; `Add driver manually`, `Upload compliance document` and
`Trucks & compliance` in Transporter), confirming the shipped APKs include the
UI fixes and the premium theme rather than only the source tree.
`aapt2 dump badging` confirms `com.easyfleet.driver` and
`com.easyfleet.transporter`, both `versionName=1.0.0`, `minSdk=29`,
`targetSdk=36`. `aapt dump xmltree` on both APKs confirms the new
`com.easyfleet.<app>://auth/callback` and `https://app.easyfleet.in/auth/callback`
intent filters are present in the shipped manifests. Flutter also emitted
matching `.apk.sha1` sidecar files.

No device or emulator is attached (`adb devices` empty), so an actual
install/launch could not be observed; this is the only unverified mandatory
check. GitHub Actions CI was likewise not triggered because no GitHub API
token is available. The workflow YAML parses successfully and all of its
validate/build steps were executed locally with the results above.

## 4. Known remaining limitations (not blockers for delivery)

- Offline reads are not cached; queued writes sync on reconnect, but screens
  require a live Supabase connection for data.
- Push notification delivery (FCM/OneSignal) and payment gateway webhook
  verification are server-side extension points; local Realtime notifications
  and manual/provider-reference payments are implemented.
- Vendor GPS feeds require each transporter's own API credentials and adapter
  config; continuous server-side ingestion needs an external scheduler.
- Office-only DL/GST approval UI is intentionally out of scope for these two
  driver/transporter apps.

## 5. Migration / deployment notes

- `supabase migration list --remote=...` now shows all thirteen Phase-2 versions
  (`20261123*` and `20261124*`) present locally **and** remotely, plus ten older
  remote-only Phase-1 migrations that must not be reverted or replayed. Because
  those older files are absent locally, `supabase db push` intentionally refuses
  to run; apply new versions individually with `supabase db query --file ...`
  (as done for migrations 8–13) or sync them into a scratch checkout with
  `supabase db pull`.
- `supabase/rollback/20261123_phase2_rollback.sql` covers the original ten
  versions and aborts if new tables contain data. It should only be run after
  rolling the apps back to the Phase-1B commit; migrations 11–13 add constraints,
  an RPC and a policy rather than new data tables.
- GitHub Actions requires the repository variable `SUPABASE_PUBLISHABLE_KEY`;
  no secret of any kind is committed to this repository.
- The shipped APKs are **debug** builds with only the publishable anon key
  injected. Production signing, `assetlinks.json`, FCM and payment webhooks
  remain deployment tasks.

## 6. Reproduce the checks

```bash
cd easyfleet-flutter
dart format --output=none --set-exit-if-changed .
flutter analyze
for d in apps/driver apps/transporter packages/ui packages/domain packages/network packages/sync; do
  (cd "$d" && flutter test)
done
supabase db query --remote=iktekjnisqmbjtoictnc \
  --file supabase/tests/phase2_backend_tests.sql --output-format json
```
