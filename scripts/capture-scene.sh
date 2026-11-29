#!/usr/bin/env bash
# Agent eyes (ADR 0007, T-001): renders a scene windowed and saves a PNG you then open and look at.
# Usage: ./scripts/capture-scene.sh <res://scene.tscn> <out.png> [--frames N]
# A relative/bare <out.png> lands in the gitignored .captures/. macOS (or any desktop with a GPU).
set -euo pipefail
. "$(dirname "$0")/lib/common.sh"

[ $# -ge 2 ] || cw_die "usage: capture-scene.sh <res://scene.tscn> <out.png> [--frames N]"
SCENE="$1"; OUT="$2"; shift 2
FRAMES=30
while [ $# -gt 0 ]; do
  case "$1" in
    --frames) FRAMES="${2:?--frames needs a value}"; shift 2 ;;
    *) cw_die "unknown argument $1" ;;
  esac
done
case "$OUT" in
  /*) ;;
  *) case "$OUT" in */*) OUT="$(pwd)/$OUT" ;; *) OUT="$CW_ROOT/.captures/$OUT" ;; esac ;;
esac
mkdir -p "$(dirname "$OUT")"
rm -f "$OUT"

GODOT="$(cw_godot)"
LOG="$(mktemp)"
trap 'rm -f "$LOG"' EXIT
rc=0
cw_timeout 120 "$GODOT" --path "$CW_GAME" --rendering-method mobile --fixed-fps 60 \
  --resolution 1280x720 --windowed res://tests/capture/capture_scene.tscn -- \
  --scene="$SCENE" --out="$OUT" --frames="$FRAMES" > "$LOG" 2>&1 || rc=$?
if [ "$rc" -ne 0 ]; then
  cat "$LOG" >&2
  cw_die "capture failed (exit $rc)"
fi
if grep -E 'SCRIPT ERROR|Parse Error|^ERROR:' "$LOG" >&2; then
  cw_die "engine errors while capturing $SCENE (see above)"
fi
[ -f "$OUT" ] || cw_die "no PNG written to $OUT"
SIZE="$(cw_file_size "$OUT")"
[ "$SIZE" -ge 20480 ] || cw_die "capture $OUT is only $SIZE bytes (< 20 KB): blank or broken scene?"
cw_log "captured $SCENE -> $OUT ($SIZE bytes)"
echo "$OUT"
