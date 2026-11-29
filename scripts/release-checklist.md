# One-way-door release checklist

A production release cannot be pulled back from user devices; it can only be
fixed forward. CI produces artifacts only. A named human must complete this
checklist and approve each gate before anything is uploaded or promoted.

Release: `________`  Apps: driver / transporter  Version+build: `________`
Owner: `________`  Rollout window: `________`  Git SHA: `________`

## Pre-flight (release-blocking)

- [ ] `bash scripts/verify.sh` passed locally; all `[SKIP]` lines are understood and not treated as evidence.
- [ ] GitHub Actions results for the exact git SHA are green; no stale workflow run is used as evidence.
- [ ] `versionName`/`versionCode` (pubspec + Android) are bumped and strictly monotonic versus Play Console; never reused or rolled back.
- [ ] Signed APK and AAB were built from this commit with the owner-managed keystore; signing identity inspected, not assumed. No debug-signed or unsigned artifact is accepted.
- [ ] SHA-256 hashes, artifact sizes, git SHA and timestamp in `scripts/checksums.sh` output match the artifacts actually downloaded from CI.
- [ ] Release candidate (signed, optimized build — not a debug build) installed and smoke-tested on real driver and transporter devices: launch → login, deep links, core trip flow.
- [ ] Android mapping files are archived/uploaded to the crash reporter for every signed artifact; symbolication is confirmed on a test crash.
- [ ] Play App Signing state and upload certificate confirmed; `assetlinks.json` hosted and verified per `docs/RELEASE-ENGINEERING.md`. Driver `/trips/` filter checked by its owner.
- [ ] Privacy/Data safety declarations, permissions and SDK inventory match the shipped build; no undeclared data collection.
- [ ] Payment provider credentials and webhook signatures verified end-to-end in the release environment, including failure/retry paths. A manual/provider-reference payment is not proof of webhook verification.
- [ ] FCM delivery verified on the release build if push notifications are in scope; local notifications alone are not proof.
- [ ] Rollback/forward-fix plan written: known bad build → halt rollout → fix commit → new monotonic build → re-review. On-call owner named for the rollout window.

## Human approval and rollout

- [ ] Named approver signs off here: `________` (date/time: `________`).
- [ ] Upload the AAB to the **internal** track first; do not use any automated publish step.
- [ ] Internal testers confirm the signed artifact's device smoke checklist above.
- [ ] Halt criteria agreed before widening (confirm numbers with the owner): crash-free sessions target ≥ 99.5%; ANR target ≤ 0.47%; any P0 functional regression, payment failure or auth regression halts immediately. Missing telemetry is treated as unknown, not healthy.
- [ ] Phased production rollout only: 1% → 5% → 20% → 50% → 100%, with an explicit go/no-go decision at each step. No straight-to-100% launch.
- [ ] At each step, record observed crash-free rate, ANR, support tickets and store reviews; pause on any red signal and resume only with a fix in a new build.

## Post-release hygiene

- [ ] Tag the exact release commit; archive the exact signed artifacts, checksums, mapping files and this completed checklist.
- [ ] Note review friction, rollout anomalies and any webhook/notification issues; update this checklist with lessons learned.

These are gates, not claims. Checkboxes stay empty until a human has evidence.
