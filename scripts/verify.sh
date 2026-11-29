#!/usr/bin/env bash
# Single quality gate (ADR 0006): ./scripts/verify.sh [--quick | --windowed-smoke]
#   --quick           version + project settings + import + boundaries + load-all + tests/unit (< 30 s)
#   (full, default)   --quick + tests/sim + tests/net_real   (Gradle/APK/manifest steps: T-002)
#   --windowed-smoke  local, non-CI: windowed renderer smoke tier + lit-cube capture
# Every Godot run is time-limited, its output scanned for errors (minus known-engine-noise.txt and
# lines between TestLog markers), and must end with the runner's CARWARS_RUNNER_DONE line.
set -euo pipefail
. "$(dirname "$0")/lib/common.sh"
cd "$CW_ROOT"

MODE=full
for a in "$@"; do
  case "$a" in
    --quick) MODE=quick ;;
    --windowed-smoke) MODE=smoke ;;
    *) cw_die "unknown argument $a (use --quick or --windowed-smoke)" ;;
  esac
done

LOGDIR="$(mktemp -d)"
trap 'rm -rf "$LOGDIR"' EXIT
START="$(date +%s)"
step() { printf '\n== %s\n' "$*"; }

# Prints offending lines and returns 1 when the log has unexpected error lines.
scan_log() {
  local log="$1" noise="$LOGDIR/noise.txt" bad="$LOGDIR/bad.txt"
  grep -vE '^[[:space:]]*(#|$)' scripts/known-engine-noise.txt > "$noise" || true
  awk '/@@CARWARS_EXPECT_ERRORS_BEGIN@@/ { skip = 1; next }
       /@@CARWARS_EXPECT_ERRORS_END@@/ { skip = 0; next }
       !skip && /SCRIPT ERROR|Parse Error|ERROR:/' "$log" | grep -vEf "$noise" > "$bad" || true
  if [ -s "$bad" ]; then
    echo "Unexpected engine errors in output:"; cat "$bad"; return 1
  fi
}

# run_godot <name> <timeout-s> <godot args...>: runs, prints the log, fails on exit code or errors.
run_godot() {
  local name="$1" secs="$2" log="$LOGDIR/$1.log" rc=0
  shift 2
  cw_timeout "$secs" "$GODOT" "$@" > "$log" 2>&1 || rc=$?
  sed "s/$(printf '\033')\[[0-9;]*m//g" "$log" \
    | grep -vE '^Godot Engine v|^\[ *[0-9]+% \]|^\[ DONE \]|^[[:space:]]*$' \
    | awk '/@@CARWARS_EXPECT_ERRORS_BEGIN@@/ { skip = 1; n = 0; next }
           /@@CARWARS_EXPECT_ERRORS_END@@/ { skip = 0; print "  (" n " expected-error lines hidden)"; next }
           skip { n++; next } { print }' || true
  [ "$rc" -eq 0 ] || cw_die "$name: Godot exited with $rc"
  scan_log "$log" || cw_die "$name: engine errors (see above)"
}

run_tests() { # <name> <timeout> <extra godot args...> -- <runner args...>
  local name="$1" secs="$2"
  shift 2
  run_godot "$name" "$secs" "$@"
  grep -q '^CARWARS_RUNNER_DONE failures=0$' "$LOGDIR/$name.log" \
    || cw_die "$name: runner did not report CARWARS_RUNNER_DONE failures=0"
}

step "Godot version (pinned $CW_GODOT_VERSION)"
GODOT="$(cw_godot)"
GOT="$("$GODOT" --headless --version 2>/dev/null | tail -n 1)"
case "$GOT" in
  "$(cw_expected_version_prefix)".*) echo "$GOT" ;;
  *) cw_die "godot --version is '$GOT', expected $(cw_expected_version_prefix).* from .godot-version" ;;
esac

step "Project settings (ADR 0013)"
grep -q '^3d/physics_engine="Jolt Physics"$' game/project.godot || cw_die "Jolt not selected"
grep -q '^common/physics_interpolation=true$' game/project.godot \
  || cw_die "physics interpolation is off"
echo "Jolt + physics interpolation: OK"

if [ "$MODE" = smoke ]; then
  step "Windowed smoke tier"
  run_tests smoke 180 --path game --rendering-method mobile --fixed-fps 60 \
    --resolution 1280x720 --windowed res://tests/runner/test_runner.tscn -- --smoke --skip-load
  step "Capture lit cube"
  ./scripts/capture-scene.sh res://tests/capture/smoke_lit_cube.tscn windowed-smoke-lit-cube.png
  echo; echo "verify --windowed-smoke: OK in $(( $(date +%s) - START )) s"
  exit 0
fi

step "Import"
run_godot import 300 --headless --path game --import

step "Boundaries"
./scripts/check-boundaries.sh

step "Load all + tests/unit"
run_tests unit 120 --headless --path game --fixed-fps 60 res://tests/runner/test_runner.tscn -- --unit

if [ "$MODE" = full ]; then
  step "tests/sim"
  run_tests sim 600 --headless --path game --fixed-fps 60 \
    res://tests/runner/test_runner.tscn -- --sim --skip-load
  step "tests/net_real (wall clock, no --fixed-fps)"
  run_tests net_real 300 --headless --path game \
    res://tests/runner/test_runner.tscn -- --net-real --skip-load
  # T-002 appends: ./gradlew -p android-plugin test assembleDebug assembleRelease, APK export,
  # merged-manifest checks (ADR 0014).
fi

echo; echo "verify ($MODE): OK in $(( $(date +%s) - START )) s"
