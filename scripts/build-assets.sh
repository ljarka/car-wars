#!/usr/bin/env bash
# Regenerates committed assets from their generators (ADR 0016 item 6). Local macOS step, never
# needed by CI or verify.sh (they consume the committed outputs). Usage:
#   ./scripts/build-assets.sh            # every generator under tools/assets/
#   ./scripts/build-assets.sh wall ramp  # only these
# tools/assets/<name>/generate.py -> pinned Blender (--background --factory-startup)
# tools/assets/<name>/generate.gd -> pinned Godot (--headless -s)
# Outputs land in game/assets/generated/<name>/; then Godot re-imports (commit the .import files).
set -euo pipefail
. "$(dirname "$0")/lib/common.sh"

BLENDER="${CARWARS_BLENDER:-/Applications/Blender.app/Contents/MacOS/Blender}"
BLENDER_PIN="$(sed -n 's/^- Blender: `\([0-9.]*\)`.*/\1/p' "$CW_ROOT/tools/assets/README.md")"
GODOT="$(cw_godot)"

names=("$@")
if [ ${#names[@]} -eq 0 ]; then
  for d in "$CW_ROOT"/tools/assets/*/; do
    case "$(basename "$d")" in _*|__pycache__) continue ;; esac
    names+=("$(basename "$d")")
  done
fi

for name in "${names[@]}"; do
  src="$CW_ROOT/tools/assets/$name"
  out="$CW_ROOT/game/assets/generated/$name"
  [ -d "$src" ] || cw_die "no generator tools/assets/$name"
  mkdir -p "$out"
  if [ -f "$src/generate.py" ]; then
    export PYTHONDONTWRITEBYTECODE=1
    [ -x "$BLENDER" ] || cw_die "Blender not found at $BLENDER (set CARWARS_BLENDER)"
    have="$("$BLENDER" --version 2>/dev/null | head -n 1 | awk '{print $2}')"
    [ "$have" = "$BLENDER_PIN" ] || cw_die "Blender $have != pinned $BLENDER_PIN (tools/assets/README.md)"
    "$BLENDER" --background --factory-startup --python "$src/generate.py" -- "$out" 2>&1 \
      | grep -E '^generated |Error' || cw_die "$name: generator failed"
  elif [ -f "$src/generate.gd" ]; then
    "$GODOT" --headless --path "$CW_GAME" -s "$src/generate.gd" -- "$out" 2>&1 \
      | grep -E '^generated |ERROR' || cw_die "$name: generator failed"
  else
    cw_die "tools/assets/$name has no generate.py / generate.gd"
  fi
done

echo "== re-import"
cw_timeout 600 "$GODOT" --headless --path "$CW_GAME" --import >/dev/null 2>&1 || true
echo "build-assets: OK (${names[*]}) — inspect with capture-scene.sh, commit outputs + .import"
