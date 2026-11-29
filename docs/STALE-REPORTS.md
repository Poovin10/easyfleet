# Historical reports and their current counterparts

These root-level reports describe earlier phases and remain useful as a
baseline, but they are **not** the current verification status. The current
implementation series on `main` is
`30d6327..181aca2` (2026-11-29), with a follow-up verification-report commit on
top. It supersedes the earlier snapshot at
`307aeaf4b364d4d35377e405bc7fb7359965feb4`
("Make both apps premium with shared depot theme and motion", 2026-11-27). A
report about a past snapshot cannot certify the present tree. Read
`docs/VERIFICATION-REPORT.md` first and use this file only for history.

| Historical / baseline report | Status | Current counterpart |
|---|---|---|
| `PROGRESS-REPORT.md` (2026-11-22, "no Git repository") | Phase 0/1 progress snapshot; predates the Git repository and all later app/backend work. | `docs/VERIFICATION-REPORT.md` for observed checks and `docs/RELEASE-ENGINEERING.md` for release state. |
| `FLUTTER-BUILD-READINESS-REPORT.md` (2026-11-22, "baseline assessment only") | Toolchain and native-contract baseline; no implementation claims. | `scripts/verify.sh` for the reproducible local gate; `docs/VERIFICATION-REPORT.md` §2 for results actually observed. |
| `ANDROID-BUILD-ENVIRONMENT-REPORT.md` (2026-11-22, "debug APK validation blocked by host RAM/disk limits") | Records an earlier environment blocker that was later worked around for debug builds. | `.github/workflows/android-debug.yml` (including its disk/heap steps) and `docs/VERIFICATION-REPORT.md` §3 for the debug APKs that were built. |
| `LOW-COST-BUILD-PLAN.md` (2026-11-22, "implementation remains closed") | Planning document for a build path, explicitly not an implementation record. | `.github/workflows/android-debug.yml`, `.github/workflows/android-release.yml`, and `scripts/verify.sh`. |
| `PHASE1-READ-ONLY-BASELINE-AUDIT.md` (2026-11-22, read-only baseline) | Baseline schema/app audit; predates Phase 2 and the premium theme work. | `docs/VERIFICATION-REPORT.md` for observed implementation/verification; the existing `BACKEND-SCHEMA-INVENTORY.md`, `RPC-AND-RLS-INVENTORY.md` and `MIGRATION-INVENTORY.md` for backend inventories. |

Do not treat a historical "green" check, a past APK hash, or a baseline claim as
evidence for a later commit. Device/emulator execution, GitHub Actions runs,
release signing, hosted App Link assets, FCM delivery and payment webhook
verification are recorded as unverified in `docs/VERIFICATION-REPORT.md` unless
new evidence is added there.
