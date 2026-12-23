#!/usr/bin/env bash
# iPhone build (macOS + Xcode). Usage:
#   ./scripts/export-ios.sh [--release] [--install]
# Exports the "iOS" preset as an Xcode project, builds a signed .app and, with --install, puts it on
# the paired iPhone and starts it. Signing team: CARWARS_IOS_TEAM_ID, else the only team in Xcode.
# Device: CARWARS_IOS_DEVICE (name or UDID), else the only paired iPhone.
# Output: build/ios/. export_presets.cfg is restored on exit (the team id is never committed).
set -euo pipefail
. "$(dirname "$0")/lib/common.sh"
cd "$CW_ROOT"

CONFIG=Debug; EXPORT=--export-debug; INSTALL=0
for a in "$@"; do
  case "$a" in
    --release) CONFIG=Release; EXPORT=--export-release ;;
    --install) INSTALL=1 ;;
    *) cw_die "usage: export-ios.sh [--release] [--install]" ;;
  esac
done
[ "$(cw_os)" = macos ] || cw_die "iOS builds need macOS"
command -v xcodebuild >/dev/null || cw_die "Xcode is not installed"

TEAM="${CARWARS_IOS_TEAM_ID:-}"
if [ -z "$TEAM" ]; then
  TEAM="$(defaults read com.apple.dt.Xcode IDEProvisioningTeamByIdentifier 2>/dev/null \
    | sed -nE 's/^[[:space:]]*teamID = "?([A-Z0-9]+)"?;$/\1/p' | sort -u)"
  [ "$(printf '%s\n' "$TEAM" | grep -c .)" = 1 ] \
    || cw_die "set CARWARS_IOS_TEAM_ID (found no single team in Xcode > Settings > Accounts)"
fi

PRESETS=game/export_presets.cfg
BACKUP="$(mktemp)"; LOG="$(mktemp)"; NOISE="$(mktemp)"
cp "$PRESETS" "$BACKUP"
trap 'cp "$BACKUP" "$PRESETS"; rm -f "$BACKUP" "$LOG" "$NOISE"' EXIT
sed "s/^application\/app_store_team_id=.*/application\/app_store_team_id=\"$TEAM\"/" "$BACKUP" > "$PRESETS"

rm -rf build/ios
mkdir -p build/ios
cw_log "exporting the Xcode project ($CONFIG)"
cw_timeout 1200 "$(cw_godot)" --headless --path game "$EXPORT" "iOS" ../build/ios/CarWars.ipa \
  > "$LOG" 2>&1 || { cat "$LOG"; cw_die "iOS export failed"; }
grep -vE '^[[:space:]]*(#|$)' scripts/known-engine-noise.txt > "$NOISE" || true
if grep -E 'SCRIPT ERROR|^ERROR:' "$LOG" | grep -vEf "$NOISE"; then
  cw_die "engine errors during iOS export"
fi
[ -d build/ios/CarWars.xcodeproj ] || { cat "$LOG"; cw_die "no Xcode project produced"; }

if [ -f ios-plugin/QrScannerBridge.swift ]; then
  cp ios-plugin/QrScannerBridge.swift build/ios/CarWars/dummy.swift
  cat > build/ios/CarWars/dummy.cpp <<'EOF'
extern "C" void carwars_ios_qr_init();
extern "C" void carwars_ios_qr_deinit();
void godot_apple_embedded_plugins_initialize() { carwars_ios_qr_init(); }
void godot_apple_embedded_plugins_deinitialize() { carwars_ios_qr_deinit(); }
EOF
fi

DEVICE="${CARWARS_IOS_DEVICE:-}"
if [ "$INSTALL" = 1 ] && [ -z "$DEVICE" ]; then
  DEVICE="$(xcrun devicectl list devices 2>/dev/null | grep -i 'physical' | grep 'iPhone' \
    | grep -oE '[0-9A-F]{8}-[0-9A-F]{16}|[0-9A-F]{8}(-[0-9A-F]{4}){3}-[0-9A-F]{12}' | sort -u)" || true
  [ "$(printf '%s\n' "$DEVICE" | grep -c .)" = 1 ] || cw_die "set CARWARS_IOS_DEVICE (no single paired iPhone)"
fi
DEST='generic/platform=iOS'
if [ -n "$DEVICE" ]; then
  if printf '%s' "$DEVICE" | grep -qE '^[0-9A-Fa-f]{8}-([0-9A-Fa-f]{16}|([0-9A-Fa-f]{4}-){3}[0-9A-Fa-f]{12})$'; then
    DEST="id=$DEVICE"
  else
    DEST="platform=iOS,name=$DEVICE"
  fi
fi

cw_log "building the app ($DEST)"
xcodebuild -project build/ios/CarWars.xcodeproj -scheme CarWars -configuration "$CONFIG" \
  -destination "$DEST" -derivedDataPath build/ios/derived \
  -allowProvisioningUpdates CODE_SIGN_STYLE=Automatic DEVELOPMENT_TEAM="$TEAM" \
  CODE_SIGN_IDENTITY="Apple Development" PROVISIONING_PROFILE_SPECIFIER= build \
  > build/ios/xcodebuild.log 2>&1 \
  || { grep -E 'error:' build/ios/xcodebuild.log | sort -u; cw_die "xcodebuild failed (build/ios/xcodebuild.log)"; }
APP="build/ios/derived/Build/Products/$CONFIG-iphoneos/CarWars.app"
[ -d "$APP" ] || cw_die "no $APP"
codesign --verify --deep --strict "$APP" || cw_die "code signature is not valid"
cw_log "built $APP ($(du -sh "$APP" | cut -f1 | tr -d ' '))"

if [ "$INSTALL" = 1 ]; then
  if ! xcrun devicectl device install app --device "$DEVICE" "$APP" > "$LOG" 2>&1; then
    cat "$LOG"
    grep -q 'MIFreeProfileValidatedAppTracker' "$LOG" \
      && cw_die "free Apple account: at most 3 development apps per phone; delete one on the phone and retry"
    cw_die "install failed"
  fi
  BUNDLE="$(/usr/libexec/PlistBuddy -c 'Print CFBundleIdentifier' "$APP/Info.plist")"
  xcrun devicectl device process launch --device "$DEVICE" "$BUNDLE" \
    || cw_die "installed, but not started: unlock the device; first time also trust the developer in Settings > General > VPN & Device Management"
fi
echo "$APP"
