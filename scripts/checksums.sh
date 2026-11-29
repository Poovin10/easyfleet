#!/usr/bin/env bash
# Generate SHA-256 checksums for release artifacts and a verification report
# template. Only observed values (name, size, hash, git SHA, timestamp) are
# written; signing identity stays an explicit placeholder for a human to fill.
set -euo pipefail

if [ "$#" -lt 2 ]; then
  echo "Usage: $0 REPORT_PATH ARTIFACT [ARTIFACT ...]" >&2
  exit 2
fi

report_path="$1"
shift

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
repo_root="$(cd "$script_dir/.." && pwd)"

if command -v sha256sum >/dev/null 2>&1; then
  hash_cmd=(sha256sum)
elif command -v shasum >/dev/null 2>&1; then
  hash_cmd=(shasum -a 256)
else
  echo "ERROR: neither sha256sum nor shasum is available." >&2
  exit 1
fi

for artifact in "$@"; do
  if [ ! -f "$artifact" ]; then
    echo "ERROR: artifact is not a regular file: $artifact" >&2
    exit 1
  fi
  if [ ! -s "$artifact" ]; then
    echo "ERROR: artifact is empty: $artifact" >&2
    exit 1
  fi
done

mkdir -p "$(dirname "$report_path")"
sums_path="${report_path%.*}.sha256sums.txt"
: > "$sums_path"

rows=""
for artifact in "$@"; do
  name="$(basename "$artifact")"
  hash_line="$( ${hash_cmd[@]} "$artifact" )"
  hash="${hash_line%% *}"
  bytes="$(wc -c < "$artifact" | tr -d '[:space:]')"
  printf '%s  %s\n' "$hash" "$name" >> "$sums_path"
  rows+="| \`$name\` | $bytes | \`$hash\` |"$'\n'
done

git_sha="$(git -C "$repo_root" rev-parse HEAD 2>/dev/null || printf 'unavailable')"
timestamp="$(date -u '+%Y-%m-%dT%H:%M:%SZ')"

{
  echo "# Release verification template"
  echo
  echo "Generated (UTC): $timestamp"
  echo "Git SHA at generation: \`$git_sha\` (confirm the artifacts were built from this commit)"
  echo "Status: NOT VERIFIED — this template records observed values only. Placeholders must be replaced by a human."
  echo
  echo "## Artifacts"
  echo
  echo "| Artifact | Size (bytes) | SHA-256 |"
  echo "|---|---:|---|"
  printf '%s' "$rows"
  echo
  echo "Raw checksums: \`$(basename "$sums_path")\` (sha256sum-compatible)."
  echo
  echo "## Signing identity — PLACEHOLDER, NOT VERIFIED"
  echo
  echo "- Signing identity: \`PLACEHOLDER — inspect the signed APK/AAB with keytool -printcert -jarfile\`."
  echo "- Upload key SHA-256 certificate fingerprint: \`PLACEHOLDER — read from the release keystore / Play Console\`."
  echo "- Play App Signing: \`PLACEHOLDER — confirm the app signing key and upload certificate in Play Console\`."
  echo "- App Links assetlinks.json: \`PLACEHOLDER — see docs/RELEASE-ENGINEERING.md; not hosted by this script\`."
  echo
  echo "## Human verification still required"
  echo
  echo "- [ ] Compare each SHA-256 above with the artifact actually downloaded from CI."
  echo "- [ ] Confirm the signing identity and fingerprint match the expected release key."
  echo "- [ ] Confirm versionName/versionCode are monotonic and match the Play Console entry."
  echo "- [ ] Confirm mapping files are archived for each signed artifact."
  echo "- [ ] Complete scripts/release-checklist.md before any internal-track upload."
  echo "- [ ] A human approves any rollout; CI does not publish to Google Play."
} > "$report_path"

echo "Checksums: $sums_path"
echo "Report: $report_path"
