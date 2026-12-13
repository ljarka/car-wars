#!/usr/bin/env bash
# Executable boundary & hygiene checks (ADR 0006 item 5, ADR 0008). Prints every violation, exits 1
# if any. macOS bash 3.2 compatible. Run from anywhere: ./scripts/check-boundaries.sh
set -uo pipefail
. "$(dirname "$0")/lib/common.sh"
cd "$CW_ROOT" || exit 1

# Root composition scenes allowed up to 400 lines (ADR 0008 item 1). Space-separated repo paths.
SCENE_ALLOWLIST=""
FAILS=0
fail() { printf 'BOUNDARY: %s\n' "$*"; FAILS=$((FAILS + 1)); }

# Our files: skip engine caches, build outputs and third-party addons (own addon is checked).
our_files() { # <name-glob>...
  local args="" g
  for g in "$@"; do args="$args -o -name $g"; done
  # shellcheck disable=SC2086
  find game android-plugin tools \( -path '*/.godot' -o -path '*/build' -o -path '*/.gradle' \
    -o \( -path 'game/addons/*' -prune -a ! -path 'game/addons/carwars_nearby*' \) \) -prune \
    -o -type f \( -false $args \) -print 2>/dev/null | sort
}
lines() { wc -l < "$1" | tr -d ' '; }

# 1. File-size caps.
# Files from 270 lines are listed once (warning only): plan the split before the cap forces it.
NEAR=""
for f in $(our_files '*.gd' '*.kt'); do
  n="$(lines "$f")"; [ "$n" -le 300 ] || fail "$f has $n lines (> 300)"
  [ "$n" -lt 270 ] || [ "$n" -gt 300 ] || NEAR="$NEAR $(basename "$f")($n)"
done
[ -z "$NEAR" ] || printf 'warning: near the 300-line cap, split before adding code:%s\n' "$NEAR"
# One statement per line: never squeeze a file under the cap with ';' (strings/comments ignored).
for v in $(our_files '*.gd' | xargs awk -f scripts/lib/joined_statements.awk); do
  fail "$v joins statements with ';' (one per line; split the file instead)"
done
for f in $(our_files '*.tscn' '*.tres'); do
  n="$(lines "$f")"; cap=250
  case " $SCENE_ALLOWLIST " in *" $f "*) cap=400 ;; esac
  [ "$n" -le "$cap" ] || fail "$f has $n lines (> $cap)"
done

# 2. Blob rule.
SCENES="$(our_files '*.tscn' '*.tres')"
if [ -n "$SCENES" ]; then
  # shellcheck disable=SC2086
  awk -f scripts/lib/blob_rule.awk $SCENES | while IFS= read -r v; do echo "BOUNDARY: blob: $v"; done
  # shellcheck disable=SC2086
  BLOBS="$(awk -f scripts/lib/blob_rule.awk $SCENES | wc -l | tr -d ' ')"
  FAILS=$((FAILS + BLOBS))
fi

# 3. AGENTS.md caps and headings (root < 140; every nested one < 60 with the 4 headings).
n="$(lines AGENTS.md)"; [ "$n" -lt 140 ] || fail "AGENTS.md has $n lines (>= 140)"
for f in $(find game android-plugin -name AGENTS.md -not -path '*/.godot/*' 2>/dev/null | sort); do
  n="$(lines "$f")"; [ "$n" -lt 60 ] || fail "$f has $n lines (>= 60)"
  for h in Scope Files 'Public API' Tests; do
    grep -q "^## $h\$" "$f" || fail "$f is missing heading '## $h'"
  done
done

for d in game/*/; do
  case "$d" in game/addons/) continue ;; esac
  git check-ignore -q "$d" && continue  # generated (e.g. game/android/ build template)
  [ -f "${d}AGENTS.md" ] || fail "${d} has no AGENTS.md (ADR 0008 item 6)"
done

# 4. Every .gd starts with a '##' doc comment (ADR 0008 item 6).
for f in $(our_files '*.gd'); do
  head -n 1 "$f" | grep -q '^##' || fail "$f must start with a '##' doc comment"
done

# 5. game/core purity.
if [ -d game/core ]; then
  grep -rnE '\b(Node|Node2D|Node3D|Control)\b|Engine\.get_singleton|get_tree\(' game/core \
    --include='*.gd' | while IFS= read -r v; do echo "BOUNDARY: core purity: $v"; done
  n="$(grep -rnE '\b(Node|Node2D|Node3D|Control)\b|Engine\.get_singleton|get_tree\(' game/core \
    --include='*.gd' | wc -l | tr -d ' ')"
  FAILS=$((FAILS + n))
fi

# 6. Single CarWarsNearby access point.
for f in $(grep -rlE '(get|has)_singleton\([[:space:]]*"CarWarsNearby"' game --include='*.gd' \
    2>/dev/null); do
  [ "$f" = game/platform/android_bridge.gd ] || fail "$f accesses CarWarsNearby (use AndroidBridge)"
done

# 7. Translations: CSV well-formed; every tr("KEY") in game/ui and UPPER_SNAKE text in ui scenes exists.
CSV=game/translations/strings.csv
if [ -f "$CSV" ]; then
  KEYS="$(awk -f scripts/lib/csv_check.awk "$CSV")"
  echo "$KEYS" | grep '^ERR' | while IFS="$(printf '\t')" read -r _ msg; do
    echo "BOUNDARY: $CSV: $msg"; done
  FAILS=$((FAILS + $(echo "$KEYS" | grep -c '^ERR')))
  USED="$( (grep -rhoE 'tr\("[A-Za-z0-9_]+"' game/ui --include='*.gd' 2>/dev/null \
      | sed -E 's/^tr\("//; s/"$//'
    grep -rhoE '^text = "[A-Z][A-Z0-9_]+"$' game/ui --include='*.tscn' 2>/dev/null \
      | sed -E 's/^text = "//; s/"$//') | sort -u)"
  for k in $USED; do
    echo "$KEYS" | grep -qx "KEY	$k" || fail "translation key '$k' used in game/ui is missing in $CSV"
  done
else
  fail "$CSV missing"
fi

# 8. No untracked generated sidecars (ADR 0001): .uid/.import/.translation must be committed
# (or staged). .translation files are committed because project.godot loads them before a fresh
# clone's first import could create them.
for f in $(git ls-files --others --exclude-standard -- game | grep -E '\.(uid|import|translation)$'); do
  fail "untracked generated file $f (git add it)"
done

# 9. Arenas are data (ADR 0008 item 2): an arena folder with a scene needs layout.json.
for d in game/arenas/*/; do
  [ -d "$d" ] || continue
  case "$d" in game/arenas/prefabs/|game/arenas/pack/) continue ;; esac  # shared building blocks / pack loader, not an arena
  ls "$d"*.tscn >/dev/null 2>&1 && { [ -f "${d}layout.json" ] || fail "${d} has no layout.json"; }
done

# 10. Every asset directory is listed in LICENSE-ASSETS.md (ADR 0003).
for d in game/assets/*/; do
  [ -d "$d" ] || continue
  name="$(basename "$d")"
  grep -q "\`$name/\`" game/assets/LICENSE-ASSETS.md 2>/dev/null \
    || fail "game/assets/$name/ is not listed in game/assets/LICENSE-ASSETS.md"
done

# 11. Authority (ADR 0015): UI and input never call gameplay mutation APIs.
MUTATION_RE='(\.|^|[^A-Za-z0-9_])(apply_damage|set_hp|consume_pickup|destroy_prop|add_charges)[[:space:]]*\(|SlowMoDirector\.request'
for d in game/ui game/input; do
  [ -d "$d" ] || continue
  for v in $(grep -rnE "$MUTATION_RE" "$d" --include='*.gd' 2>/dev/null | cut -d: -f1,2); do
    fail "$v calls a gameplay mutation API from $d (only the authoritative sim may, ADR 0015)"
  done
done

# 12. ADR 0016: every arena scene (game/arenas/<id>/<id>.tscn) uses the shared environment + a palette.
for f in game/arenas/*/*.tscn; do
  [ -f "$f" ] || continue
  id="$(basename "$(dirname "$f")")"
  [ "$(basename "$f" .tscn)" = "$id" ] || continue
  grep -q 'res://assets/look/world_environment_base.tres' "$f" \
    || fail "$f does not use assets/look/world_environment_base.tres (ADR 0016)"
  grep -qE 'res://assets/look/[a-z0-9_]+_palette[a-z0-9_]*\.tres' "$f" \
    || fail "$f has no assets/look/*_palette.tres (ADR 0016)"
done

# 13. ADR 0016: every UI scene uses the shared theme.
for f in $(find game/ui -name '*.tscn' 2>/dev/null); do
  grep -q 'res://ui/theme/carwars_theme.tres' "$f" || fail "$f does not use ui/theme/carwars_theme.tres (ADR 0016)"
done

# 14. ADR 0016: particles are textured (a scene with GPUParticles3D carries an albedo texture).
for f in $(our_files '*.tscn'); do
  grep -q 'type="GPUParticles3D"' "$f" || continue
  grep -q '^albedo_texture = ' "$f" || fail "$f has GPUParticles3D without a textured material (ADR 0016)"
done

# 15. ADR 0016: generated assets come from a committed generator and are licensed.
for d in game/assets/generated/*/; do
  [ -d "$d" ] || continue
  name="$(basename "$d")"
  [ -d "tools/assets/$name" ] || fail "game/assets/generated/$name/ has no generator tools/assets/$name/"
  grep -q "\`generated/$name/\`" game/assets/LICENSE-ASSETS.md \
    || fail "game/assets/generated/$name/ is not listed in game/assets/LICENSE-ASSETS.md"
done

if [ "$FAILS" -gt 0 ]; then
  echo "check-boundaries: $FAILS violation(s)"
  exit 1
fi
echo "check-boundaries: OK"
