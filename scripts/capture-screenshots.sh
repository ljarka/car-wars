#!/usr/bin/env bash
# Automated README screenshots (T-021, ADR 0007, ADR 0013).
# Runs Godot windowed (real GPU renderer, mobile, 1280x720, fixed 60 fps) and writes all 6 PNGs
# into docs/screenshots/. Fails if any PNG is missing, < 20 KB, single-color, or logs engine errors.
set -euo pipefail
. "$(dirname "$0")/lib/common.sh"

OUT_DIR="$CW_ROOT/docs/screenshots"
SHOT_ARG=""
if [ "${1:-}" = "--shot" ]; then
  SHOT_ARG="--shot=${2:?--shot needs a filename}"
fi

EXPECTED=(
  01-title-menu.png
  02-garage-crusher.png
  03-desert-sky-mortar.png
  04-rooftop-compactor-slowmo.png
  05-scrapyard-bass-quake.png
  06-tuning-and-debug.png
)

GODOT="$(cw_godot)"
LOG="$(mktemp)"
trap 'rm -f "$LOG"' EXIT

ARGS=(--path "$CW_GAME" --rendering-method mobile --fixed-fps 60
  --resolution 1280x720 --windowed res://tests/capture/capture_readme_screenshots.tscn --
  "--out-dir=$OUT_DIR")
[ -n "$SHOT_ARG" ] && ARGS+=("$SHOT_ARG")

rc=0
cw_timeout 180 "$GODOT" "${ARGS[@]}" > "$LOG" 2>&1 || rc=$?
if [ "$rc" -ne 0 ]; then
  cat "$LOG" >&2
  cw_die "capture-screenshots failed (exit $rc)"
fi
if grep -E 'SCRIPT ERROR|Parse Error|^ERROR:' "$LOG" >&2; then
  cw_die "engine errors while capturing README screenshots (see above)"
fi

if [ -z "$SHOT_ARG" ]; then
  for f in "${EXPECTED[@]}"; do
    p="$OUT_DIR/$f"
    [ -f "$p" ] || cw_die "missing screenshot: $p"
    sz="$(cw_file_size "$p")"
    [ "$sz" -ge 20480 ] || cw_die "screenshot too small ($sz B): $p"
    cw_log "verified $f ($sz bytes)"
  done
fi
cw_log "README screenshots ready in $OUT_DIR"
