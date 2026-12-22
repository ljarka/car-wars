#!/usr/bin/env bash
# Signed release APK for a tag (ADR 0010, docs/release-and-obtainium.md §2.2). Usage:
#   ./scripts/export-release-apk.sh <tag> [--no-remote-check]
# Needs: scripts/android-env.sh done, GODOT_ANDROID_KEYSTORE_RELEASE_PATH/USER/PASSWORD set, and
# (unless --no-remote-check, meant for local dry runs only) `gh` able to list the repo's releases.
# Output: build/car-wars-<tag>.apk. export_presets.cfg is restored on exit (no committed diff).
set -euo pipefail
. "$(dirname "$0")/lib/common.sh"
cd "$CW_ROOT"

[ $# -ge 1 ] || cw_die "usage: export-release-apk.sh <tag> [--no-remote-check]"
TAG="$1"; REMOTE_CHECK=1
[ "${2:-}" = --no-remote-check ] && REMOTE_CHECK=0
eval "$(./scripts/release-version.sh "$TAG" | sed 's/^/REL_/')"   # REL_name, REL_code
cw_log "release $TAG -> versionName $REL_name, versionCode $REL_code"

# Refuse a code <= the highest published release (Android/Obtainium would reject the upgrade).
if [ "$REMOTE_CHECK" = 1 ]; then
  command -v gh >/dev/null || cw_die "gh CLI required for the published-release check"
  TAGS="$(gh release list --limit 1000 --json tagName --jq '.[].tagName')" \
    || cw_die "gh release list failed (GH_TOKEN set?)"
  MAX=0
  for t in $TAGS; do
    [ "$t" = "$TAG" ] && continue
    c="$(./scripts/release-version.sh "$t" 2>/dev/null | sed -n 's/^code=//p')" || true
    [ -n "$c" ] && [ "$c" -gt "$MAX" ] && MAX="$c"
  done
  [ "$REL_code" -gt "$MAX" ] || cw_die "versionCode $REL_code is not above the highest published ($MAX)"
  cw_log "highest published versionCode: $MAX (0 = no releases yet)"
fi

for v in PATH USER PASSWORD; do
  eval "[ -n \"\${GODOT_ANDROID_KEYSTORE_RELEASE_$v:-}\" ]" \
    || cw_die "GODOT_ANDROID_KEYSTORE_RELEASE_$v is not set"
done
[ -f "$GODOT_ANDROID_KEYSTORE_RELEASE_PATH" ] || cw_die "release keystore not found"
[ -n "${ANDROID_HOME:-}" ] || . "$CW_ANDROID_VARS"

# Version into the release preset only, restored on any exit.
PRESETS=game/export_presets.cfg
BACKUP="$(mktemp)"
cp "$PRESETS" "$BACKUP"
trap 'cp "$BACKUP" "$PRESETS"; rm -f "$BACKUP"' EXIT
awk -v code="$REL_code" -v name="$REL_name" '
  /^\[/ { inrel = ($0 == "[preset.0.options]") }
  inrel && /^version\/code=/ { print "version/code=" code; next }
  inrel && /^version\/name=/ { print "version/name=\"" name "\""; next }
  { print }' "$BACKUP" > "$PRESETS"
grep -q '^name="Android"$' "$PRESETS" || cw_die "preset.0 is not the release preset \"Android\""

( cd android-plugin && ./gradlew --no-daemon -q assembleRelease ) || cw_die "plugin release AAR failed"
mkdir -p game/addons/carwars_nearby/bin
cp android-plugin/build/outputs/aar/carwars-nearby-release.aar game/addons/carwars_nearby/bin/

APK="build/car-wars-$TAG.apk"
rm -f "$APK"
LOG="$(mktemp)"
GODOT="$(cw_godot)"
cw_timeout 1200 "$GODOT" --headless --path game --export-release "Android" "../$APK" > "$LOG" 2>&1 \
  || { cat "$LOG"; cw_die "release export failed"; }
NOISE="$(mktemp)"
grep -vE '^[[:space:]]*(#|$)' scripts/known-engine-noise.txt > "$NOISE" || true
if grep -E 'SCRIPT ERROR|^ERROR:' "$LOG" | grep -vEf "$NOISE"; then
  rm -f "$NOISE"
  cw_die "engine errors during release export"
fi
rm -f "$NOISE"
grep -iE 'sign|keystore|apksigner' "$LOG" || true   # signing diagnostics (no secrets are logged)
rm -f "$LOG"
[ -f "$APK" ] || cw_die "no $APK produced"

BT="$(ls -d "$ANDROID_HOME"/build-tools/* | sort -V | tail -n 1)"
cw_log "verifying with $BT/apksigner"
SIG_RC=0
SIG_OUT="$("$BT/apksigner" verify --verbose --print-certs "$APK" 2>&1)" || SIG_RC=$?
# Cert lines are "Signer #1 certificate DN: ..." (build-tools <= 36) or "V2 Signer: certificate DN:
# ..." (37+); the runner may pick a newer build-tools than the pinned template.
CERT_RE='(Signer #1|V[0-9.]+ Signer:) certificate (DN|SHA-256)'
if [ "$SIG_RC" -ne 0 ] || ! printf '%s\n' "$SIG_OUT" | grep -qx 'Verifies' \
    || ! printf '%s\n' "$SIG_OUT" | grep -qE "$CERT_RE"; then
  printf '%s\n' "$SIG_OUT"
  cw_die "apksigner verify failed for $APK (exit $SIG_RC)"
fi
printf '%s\n' "$SIG_OUT" | grep -E "Verifies|Verified using v2|$CERT_RE"
GOT="$("$BT/aapt2" dump badging "$APK" | sed -nE "s/.*versionCode='([0-9]+)' versionName='([^']*)'.*/\1 \2/p")"
[ "$GOT" = "$REL_code $REL_name" ] || cw_die "APK has version '$GOT', expected '$REL_code $REL_name'"
./scripts/check-manifest.sh "$APK" release
cw_log "signed $APK ($(cw_file_size "$APK") bytes, versionCode $REL_code)"
echo "$APK"
