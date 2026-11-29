#!/usr/bin/env bash
# Local pre-release gate. It runs only local static checks and unit/widget
# tests. It never contacts a remote database, builds a release artifact, or
# claims device/emulator verification.
set -uo pipefail

cd "$(dirname "$0")/.." || exit 1

failures=0
skips=0

pass() {
  printf '[PASS] %s\n' "$1"
}

fail() {
  printf '[FAIL] %s\n' "$1" >&2
  failures=$((failures + 1))
}

skip() {
  printf '[SKIP] %s\n' "$1"
  skips=$((skips + 1))
}

run_step() {
  local label="$1"
  shift
  printf '\n== %s ==\n' "$label"
  if "$@"; then
    pass "$label"
  else
    fail "$label"
  fi
}

run_in_dir() {
  local label="$1"
  local dir="$2"
  shift 2
  printf '\n== %s ==\n' "$label"
  if (cd "$dir" && "$@"); then
    pass "$label"
  else
    fail "$label"
  fi
}

printf 'EasyFleet local verification gate\n'
printf 'Git HEAD: %s\n' "$(git rev-parse HEAD 2>/dev/null || printf 'unavailable')"

run_step 'Dart formatting' dart format --output=none --set-exit-if-changed .
run_step 'Flutter analyze' flutter analyze

# All workspace members with checked-in tests, including packages/ui.
for dir in \
  apps/driver \
  apps/transporter \
  packages/core \
  packages/auth \
  packages/network \
  packages/domain \
  packages/ui \
  packages/sync \
  packages/maps; do
  label="$dir tests"
  if compgen -G "$dir/test/*_test.dart" >/dev/null; then
    run_in_dir "$label" "$dir" flutter test
  else
    skip "$label (no test files in $dir/test)"
  fi
done

# Integration tests need an attached device/emulator and a real dart-define, so
# this gate checks them at compile time only. Device execution stays manual.
run_in_dir 'Driver integration test compile-time check' \
  apps/driver flutter analyze integration_test/app_test.dart
run_in_dir 'Transporter integration test compile-time check' \
  apps/transporter flutter analyze integration_test/app_test.dart
skip 'Device/emulator integration execution (run manually with --dart-define=SUPABASE_ANON_KEY=...)'
skip 'CI workflow execution (GitHub Actions results must be read from GitHub)'

# Backend SQL tests are opt-in and must target a *local* Supabase database.
# No --remote flag is used, and SUPABASE_LOCAL_DB_URL must be a localhost URL.
sql_files=()
for file in \
  supabase/tests/phase2_backend_tests.sql \
  supabase/tests/production_hardening_backend_tests.sql \
  supabase/tests/reliability_backend_tests.sql; do
  if [ -f "$file" ]; then
    sql_files+=("$file")
  fi
done

if [ "${#sql_files[@]}" -eq 0 ]; then
  skip 'Backend SQL tests (no SQL test file found)'
elif ! command -v supabase >/dev/null 2>&1; then
  skip 'Backend SQL tests (Supabase CLI is not installed)'
elif [ "${EASYFLEET_RUN_LOCAL_SQL_TESTS:-0}" != '1' ]; then
  skip 'Backend SQL tests (set EASYFLEET_RUN_LOCAL_SQL_TESTS=1 and SUPABASE_LOCAL_DB_URL to opt in; no remote DB is ever targeted)'
elif [[ "${SUPABASE_LOCAL_DB_URL:-}" != *localhost* && "${SUPABASE_LOCAL_DB_URL:-}" != *127.0.0.1* ]]; then
  skip 'Backend SQL tests (SUPABASE_LOCAL_DB_URL must be a localhost URL)'
elif ! supabase status >/dev/null 2>&1; then
  skip 'Backend SQL tests (Supabase CLI local database is not running)'
else
  for file in "${sql_files[@]}"; do
    run_step "Backend SQL tests: $file (local database only)" \
      supabase db query --file "$file" --output-format json
  done
fi

printf '\n==== Local gate summary ====\n'
printf 'PASS steps: see [PASS] lines above\n'
printf 'SKIPPED steps: %s (not evidence of success)\n' "$skips"
if [ "$failures" -eq 0 ]; then
  printf 'PASS: local gate complete. Device, CI, release signing and backend verification remain external.\n'
else
  printf 'FAIL: %s step(s) failed.\n' "$failures" >&2
  exit 1
fi
