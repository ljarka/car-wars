#!/usr/bin/env bash
# Collects hard-crash evidence from a connected phone (docs/debug-protocol.md, ADR 0007).
# Usage: ./scripts/pull-crash-report.sh [--package io.carwars.game|io.carwars.game.debug] [--serial <id>]
# Gathers into .bug-reports/crash-<ts>/:
#   1. newest crash_*.txt  — Java/Kotlin uncaught exceptions written by the plugin BEFORE death
#      (works on release builds; app-specific external storage, no run-as needed);
#   2. newest COPY FOR AI report pair (report_*.md/.png) when present;
#   3. `adb logcat -b crash -d` — the system crash buffer (Java + native stacks since boot);
#   4. /data/tombstones when the device allows `adb root` (emulator) — native engine crashes.
#      On a production phone use `adb bugreport <zip>` instead (it contains the tombstones).
set -euo pipefail
. "$(dirname "$0")/lib/common.sh"

PACKAGE=io.carwars.game
SERIAL=""
while [ $# -gt 0 ]; do
  case "$1" in
    --package) [ $# -ge 2 ] || cw_die "--package needs a value"; PACKAGE="$2"; shift 2 ;;
    --serial) [ $# -ge 2 ] || cw_die "--serial needs a value"; SERIAL="$2"; shift 2 ;;
    -h|--help) sed -n '2,10p' "$0"; exit 0 ;;
    *) cw_die "unknown argument: $1 (see --help)" ;;
  esac
done

[ -f "$CW_ANDROID_VARS" ] && . "$CW_ANDROID_VARS"
ADB="${ANDROID_HOME:+$ANDROID_HOME/platform-tools/adb}"
[ -n "$ADB" ] && [ -x "$ADB" ] || ADB="$(command -v adb || true)"
[ -n "$ADB" ] || cw_die "adb not found (run ./scripts/android-env.sh or install platform-tools)"
adb_cmd() { if [ -n "$SERIAL" ]; then "$ADB" -s "$SERIAL" "$@"; else "$ADB" "$@"; fi; }

STATE="$(adb_cmd get-state 2>/dev/null || true)"
[ "$STATE" = device ] || cw_die "no Android device connected; 'adb devices' shows none ready"

OUT="$CW_ROOT/.bug-reports/crash-$(date +%Y%m%d-%H%M%S)"
mkdir -p "$OUT"
REMOTE="/sdcard/Android/data/$PACKAGE/files/bug_reports"

# 1. crash files (newest 3) + 2. newest COPY FOR AI pair
for f in $(adb_cmd shell ls -1 "$REMOTE" 2>/dev/null | tr -d '\r' | grep -E '^crash_.*\.txt$' | sort | tail -n 3); do
  adb_cmd pull "$REMOTE/$f" "$OUT/" >/dev/null
done
NEWEST="$(adb_cmd shell ls -1 "$REMOTE" 2>/dev/null | tr -d '\r' | grep -E '^report_.*\.md$' | sort | tail -n 1 || true)"
if [ -n "$NEWEST" ]; then
  adb_cmd pull "$REMOTE/$NEWEST" "$OUT/" >/dev/null
  PNG="${NEWEST%.md}.png"
  adb_cmd shell ls "$REMOTE/$PNG" >/dev/null 2>&1 && adb_cmd pull "$REMOTE/$PNG" "$OUT/" >/dev/null
fi

# 3. system crash buffer
adb_cmd logcat -b crash -d > "$OUT/logcat-crash.txt" 2>/dev/null || true

# 4. tombstones (native crashes) when root is available; never leave the device rooted
if adb_cmd root >/dev/null 2>&1; then
  sleep 2
  adb_cmd pull /data/tombstones "$OUT/tombstones" >/dev/null 2>&1 || true
  adb_cmd unroot >/dev/null 2>&1 || true
else
  echo "note: no root — for native crashes run: adb bugreport $OUT/bugreport.zip" >&2
fi

echo "collected into $OUT:"
ls -1 "$OUT" | sed 's/^/  /'
[ -n "$(ls -A "$OUT" 2>/dev/null)" ] || cw_die "nothing collected — reproduce the crash first, then re-run"
