#!/usr/bin/env bash
# Single quality gate (ADR 0006): ./scripts/verify.sh [--quick | --windowed-smoke]
#   --quick           version + project settings + import + boundaries + load-all + tests/unit (< 30 s)
#   (full, default)   --quick + tests/sim + tests/net_real + Android: toolchain (android-env.sh),
#                     version alignment, android-plugin JUnit + AARs, debug APK export, manifest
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

# Fails when android-plugin/ or the export plugin drift from the pinned build template.
check_android_versions() {
  local props=android-plugin/gradle.properties exp=game/addons/carwars_nearby/carwars_nearby_export_plugin.gd
  local bad=0 key want got
  prop() { sed -n "s/^carwars\.$1=//p" "$props"; }
  for pair in agpVersion:androidGradlePlugin kotlinVersion:kotlinVersion compileSdk:compileSdk; do
    key="${pair%%:*}"; want="$(cw_template_value "${pair#*:}")"; got="$(prop "$key")"
    [ "$want" = "$got" ] || { echo "drift: $key=$got, template has $want"; bad=1; }
  done
  want="$(cw_template_value javaVersion | sed -E 's/.*VERSION_([0-9]+).*/\1/')"
  [ "$(prop javaVersion)" = "$want" ] || { echo "drift: javaVersion, template has $want"; bad=1; }
  [ "$(prop godotVersion)" = "$(cw_godot_maven_version)" ] \
    || { echo "drift: godotVersion != $(cw_godot_maven_version)"; bad=1; }
  grep -q "play-services-nearby:$(prop nearbyVersion)\"" "$exp" \
    || { echo "drift: NEARBY_DEP in $exp != $(prop nearbyVersion)"; bad=1; }
  grep -q "com\.google\.zxing:core:$(prop zxingVersion)\"" "$exp" \
    || { echo "drift: ZXING_DEP in $exp != $(prop zxingVersion)"; bad=1; }
  grep -q "kotlin-stdlib:$(prop kotlinVersion)\"" "$exp" \
    || { echo "drift: KOTLIN_DEP in $exp != $(prop kotlinVersion)"; bad=1; }
  want="$(sed -n 's/^distributionUrl=//p' "$CW_ANDROID_BUILD/gradle/wrapper/gradle-wrapper.properties")"
  [ "$(sed -n 's/^distributionUrl=//p' android-plugin/gradle/wrapper/gradle-wrapper.properties)" = "$want" ] \
    || { echo "drift: android-plugin Gradle wrapper != template ($want)"; bad=1; }
  [ "$bad" -eq 0 ] || cw_die "Android versions drifted from the build template"
  echo "AGP $(prop agpVersion), Kotlin $(prop kotlinVersion), compileSdk $(prop compileSdk), JDK $(prop javaVersion), godot $(prop godotVersion), nearby $(prop nearbyVersion): aligned"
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

step "Release version self-test (ADR 0010)"
./scripts/release-version.sh --self-test

step "Load all + tests/unit"
run_tests unit 120 --headless --path game --fixed-fps 60 res://tests/runner/test_runner.tscn -- --unit

if [ "$MODE" = full ]; then
  step "tests/sim"
  run_tests sim 600 --headless --path game --fixed-fps 60 \
    res://tests/runner/test_runner.tscn -- --sim --skip-load
  step "tests/net_real (wall clock, no --fixed-fps)"
  run_tests net_real 300 --headless --path game \
    res://tests/runner/test_runner.tscn -- --net-real --skip-load
  step "Android toolchain (android-env.sh)"
  ./scripts/android-env.sh
  # shellcheck disable=SC1090
  . "$CW_ANDROID_VARS"
  step "Android version alignment (ADR 0014 item 2)"
  check_android_versions
  step "android-plugin: JUnit + debug/release AARs"
  ( cd android-plugin && cw_timeout 1200 ./gradlew --no-daemon -q test assembleDebug assembleRelease ) \
    || cw_die "android-plugin Gradle build failed"
  mkdir -p game/addons/carwars_nearby/bin
  cp android-plugin/build/outputs/aar/carwars-nearby-debug.aar \
    android-plugin/build/outputs/aar/carwars-nearby-release.aar game/addons/carwars_nearby/bin/
  echo "AARs copied to game/addons/carwars_nearby/bin/"
  step "Debug APK export (Gradle build)"
  rm -f build/car-wars-debug.apk
  run_godot export_debug 1200 --headless --path game --export-debug "Android Debug" \
    ../build/car-wars-debug.apk
  [ -f build/car-wars-debug.apk ] || cw_die "no build/car-wars-debug.apk after export"
  ./scripts/check-manifest.sh build/car-wars-debug.apk debug
fi

echo; echo "verify ($MODE): OK in $(( $(date +%s) - START )) s"
