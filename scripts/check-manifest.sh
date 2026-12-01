#!/usr/bin/env bash
# Merged-manifest + APK content checks (ADR 0014 item 6, 7). Usage:
#   ./scripts/check-manifest.sh <apk> <debug|release>
# Asserts: package per preset, android:appCategory="game", landscape sensor orientation, the exact
# permission set owned by android-plugin/src/main/AndroidManifest.xml (+ library extras listed
# below) with maxSdkVersion / neverForLocation, the v2 plugin meta-data, and no tests/ in the APK.
set -euo pipefail
. "$(dirname "$0")/lib/common.sh"
[ $# -eq 2 ] || cw_die "usage: check-manifest.sh <apk> <debug|release>"
APK="$1"; KIND="$2"
[ -f "$APK" ] || cw_die "no APK at $APK"
[ -n "${ANDROID_HOME:-}" ] || cw_die "ANDROID_HOME not set (source build/android-env.vars)"
AAPT2="$(ls -d "$ANDROID_HOME"/build-tools/*/aapt2 | sort -V | tail -n 1)"
[ -x "$AAPT2" ] || cw_die "aapt2 not found under $ANDROID_HOME/build-tools"

case "$KIND" in
  debug) PACKAGE=io.carwars.game.debug ;;
  release) PACKAGE=io.carwars.game ;;
  *) cw_die "kind must be debug or release" ;;
esac
# Expected permissions "NAME[:maxSdk][:neverForLocation]". Source of truth: the plugin manifest
# (specs/networking.md §6). ACCESS_NETWORK_STATE comes from play-services-nearby's own manifest.
# INTERNET is in the plugin set, so debug (where Godot adds it too) and release are identical.
EXPECTED="BLUETOOTH:30 BLUETOOTH_ADMIN:30 BLUETOOTH_SCAN::nfl BLUETOOTH_ADVERTISE BLUETOOTH_CONNECT
ACCESS_COARSE_LOCATION:32 ACCESS_FINE_LOCATION:32 NEARBY_WIFI_DEVICES::nfl ACCESS_WIFI_STATE
CHANGE_WIFI_STATE INTERNET CHANGE_WIFI_MULTICAST_STATE VIBRATE ACCESS_NETWORK_STATE CAMERA"

DUMP="$(mktemp)"
trap 'rm -f "$DUMP"' EXIT
"$AAPT2" dump xmltree --file AndroidManifest.xml "$APK" > "$DUMP"
FAILS=0
fail() { echo "MANIFEST: $*"; FAILS=$((FAILS + 1)); }

grep -q "package=\"$PACKAGE\"" "$DUMP" || fail "package is not $PACKAGE"
# appCategory enum: game = 0.
grep -qE 'android:appCategory\(0x01010545\)=0$' "$DUMP" || fail 'android:appCategory is not "game"'
# Godot 4.6 maps sensor_landscape to userLandscape (11); sensorLandscape (6) also accepted.
grep -qE 'android:screenOrientation\(0x0101001e\)=(6|11)$' "$DUMP" \
  || fail "main activity is not sensorLandscape/userLandscape"
grep -q '"org.godotengine.plugin.v2.CarWarsNearby"' "$DUMP" || fail "CarWarsNearby v2 meta-data missing"

# Flatten each <uses-permission> into "NAME:maxSdk:flag".
ACTUAL="$(awk '
  function flush() { if (name != "") print name ":" max ":" flag; name = ""; max = ""; flag = "" }
  /E: uses-permission/ { flush(); inperm = 1; next }
  /E: / { flush(); inperm = 0; next }
  inperm && /android:name\(0x01010003\)/ { n = $0; sub(/.*="android\.permission\./, "", n); sub(/".*/, "", n); name = n }
  inperm && /maxSdkVersion/ { m = $0; sub(/.*=/, "", m); max = m }
  inperm && /usesPermissionFlags\(0x01010644\)=0x00010000/ { flag = "nfl" }
  END { flush() }' "$DUMP" | sort)"
# "NAME[:max[:flag]]" -> "NAME:max:flag" (a function: bash 3.2 cannot parse case inside $()).
expected_lines() {
  local e n m f
  for e in $EXPECTED; do
    IFS=: read -r n m f <<< "$e"
    echo "$n:${m:-}:${f:-}"
  done | sort
}
WANT="$(expected_lines)"
if [ "$ACTUAL" != "$WANT" ]; then
  fail "permission set differs (< expected, > actual):"
  diff <(echo "$WANT") <(echo "$ACTUAL") | grep '^[<>]' || true
fi

if unzip -l "$APK" | grep -qE ' assets/tests/'; then fail "tests/ files shipped in the APK"; fi

[ "$FAILS" -eq 0 ] || cw_die "check-manifest: $FAILS problem(s) in $APK"
echo "check-manifest ($KIND): OK ($PACKAGE, $(echo "$WANT" | wc -l | tr -d ' ') permissions)"
