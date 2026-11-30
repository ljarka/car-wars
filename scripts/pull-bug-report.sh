#!/usr/bin/env bash
# Pulls the newest `COPY FOR AI` report pair from a connected phone (docs/debug-protocol.md §5,
# ADR 0007). Usage:
#   ./scripts/pull-bug-report.sh [--package io.carwars.game|io.carwars.game.debug] [--serial <id>]
# Copies report_<ts>.md (+ .png when present) from
# /sdcard/Android/data/<package>/files/bug_reports/ into .bug-reports/latest/ (gitignored).
# Works for release builds too (app-specific external storage, no run-as needed).
set -euo pipefail
. "$(dirname "$0")/lib/common.sh"

PACKAGE=io.carwars.game
SERIAL=""
while [ $# -gt 0 ]; do
  case "$1" in
    --package) [ $# -ge 2 ] || cw_die "--package needs a value"; PACKAGE="$2"; shift 2 ;;
    --serial) [ $# -ge 2 ] || cw_die "--serial needs a value"; SERIAL="$2"; shift 2 ;;
    -h|--help) sed -n '2,7p' "$0"; exit 0 ;;
    *) cw_die "unknown argument: $1 (see --help)" ;;
  esac
done

[ -f "$CW_ANDROID_VARS" ] && . "$CW_ANDROID_VARS"
ADB="${ANDROID_HOME:+$ANDROID_HOME/platform-tools/adb}"
[ -n "$ADB" ] && [ -x "$ADB" ] || ADB="$(command -v adb || true)"
[ -n "$ADB" ] || cw_die "adb not found (run ./scripts/android-env.sh or install platform-tools)"
adb_cmd() { if [ -n "$SERIAL" ]; then "$ADB" -s "$SERIAL" "$@"; else "$ADB" "$@"; fi; }

STATE="$(adb_cmd get-state 2>/dev/null || true)"
[ "$STATE" = device ] || cw_die "no Android device connected (USB or wireless adb); 'adb devices' shows none ready"

REMOTE="/sdcard/Android/data/$PACKAGE/files/bug_reports"
NEWEST="$(adb_cmd shell ls -1 "$REMOTE" 2>/dev/null | tr -d '\r' | grep -E '^report_.*\.md$' \
  | sort | tail -n 1 || true)"
[ -n "$NEWEST" ] || cw_die "no bug report found in $REMOTE (tap COPY FOR AI in the DBG overlay first; wrong --package?)"

OUT="$CW_ROOT/.bug-reports/latest"
rm -rf "$OUT"
mkdir -p "$OUT"
adb_cmd pull "$REMOTE/$NEWEST" "$OUT/" >/dev/null
PNG="${NEWEST%.md}.png"
if adb_cmd shell ls "$REMOTE/$PNG" >/dev/null 2>&1; then
  adb_cmd pull "$REMOTE/$PNG" "$OUT/" >/dev/null
fi
echo "pulled into $OUT:"
ls -1 "$OUT" | sed 's/^/  /'
