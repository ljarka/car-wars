#!/usr/bin/env bash
# Reproducible Android build environment (ADR 0014 item 4, docs/release-and-obtainium.md §1).
# Idempotent; used locally, by verify.sh and by CI. Every version comes from the pinned Godot's
# Android build template (game/android/build/config.gradle), never hard-coded here.
#  1. pinned Godot + export templates (install-godot.sh --templates)
#  2. build template -> game/android/build (gitignored), .build_version = pinned version
#  3. JDK = template javaVersion (JAVA_HOME if it matches, else Temurin into ~/.local/share)
#  4. Android SDK: cmdline-tools + exact platform / build-tools / NDK / platform-tools
#  5. Godot editor settings: android_sdk_path + java_sdk_path upserted (other keys untouched)
#  6. debug keystore (stable, outside the repo; CI restores CARWARS_DEBUG_KEYSTORE_BASE64)
# Writes build/android-env.vars (JAVA_HOME, ANDROID_HOME, GODOT_ANDROID_KEYSTORE_DEBUG_*).
set -euo pipefail
. "$(dirname "$0")/lib/common.sh"
cd "$CW_ROOT"

TOOLCHAIN="${CARWARS_TOOLCHAIN_HOME:-$HOME/.local/share/carwars-toolchain}"

# 1. Engine + export templates.
./scripts/install-godot.sh --templates >/dev/null
GODOT="$(cw_godot)"
TVER="$(cw_expected_version_prefix)"
TPL_DIR="$(cw_godot_data_dir)/export_templates/$TVER"
[ -f "$TPL_DIR/android_source.zip" ] || cw_die "missing $TPL_DIR/android_source.zip"

# 2. Build template (what --install-android-build-template does; that flag only works with --export-*).
if [ "$(cat "$CW_GAME/android/.build_version" 2>/dev/null)" != "$TVER" ]; then
  cw_log "installing Android build template $TVER"
  rm -rf "$CW_GAME/android/build"
  mkdir -p "$CW_ANDROID_BUILD"
  unzip -q "$TPL_DIR/android_source.zip" -d "$CW_ANDROID_BUILD"
  printf '%s' "$TVER" > "$CW_GAME/android/.build_version"
  touch "$CW_ANDROID_BUILD/.gdignore"
fi
COMPILE_SDK="$(cw_template_value compileSdk)"
BUILD_TOOLS="$(cw_template_value buildTools)"
NDK="$(cw_template_value ndkVersion)"
JAVA_MAJOR="$(cw_template_value javaVersion | sed -E 's/.*VERSION_([0-9]+).*/\1/')"
for v in COMPILE_SDK BUILD_TOOLS NDK JAVA_MAJOR; do
  eval "[ -n \"\$$v\" ]" || cw_die "cannot read $v from $CW_ANDROID_BUILD/config.gradle"
done
cw_log "template: compileSdk=$COMPILE_SDK buildTools=$BUILD_TOOLS ndk=$NDK java=$JAVA_MAJOR"

# 3. JDK.
java_major() { "$1/bin/java" -version 2>&1 | sed -nE 's/.*version "([0-9]+).*/\1/p' | head -n 1; }
JDK=""
if [ -n "${JAVA_HOME:-}" ] && [ "$(java_major "$JAVA_HOME")" = "$JAVA_MAJOR" ]; then JDK="$JAVA_HOME"
elif [ "$(cw_os)" = macos ] && J="$(/usr/libexec/java_home -v "$JAVA_MAJOR" 2>/dev/null)" \
    && [ "$(java_major "$J")" = "$JAVA_MAJOR" ]; then JDK="$J"
else
  JDK="$TOOLCHAIN/jdk-$JAVA_MAJOR"
  [ "$(cw_os)" = macos ] && JDK_BIN_HOME="$JDK/Contents/Home" || JDK_BIN_HOME="$JDK"
  if [ ! -x "$JDK_BIN_HOME/bin/java" ]; then
    arch="$(uname -m)"; case "$arch" in arm64|aarch64) arch=aarch64 ;; *) arch=x64 ;; esac
    os="$(cw_os)"; [ "$os" = macos ] && os=mac
    cw_log "downloading Temurin JDK $JAVA_MAJOR ($os/$arch) into $JDK"
    tmp="$(mktemp -d)"
    curl -fsSL --retry 3 -o "$tmp/jdk.tgz" \
      "https://api.adoptium.net/v3/binary/latest/$JAVA_MAJOR/ga/$os/$arch/jdk/hotspot/normal/eclipse"
    mkdir -p "$JDK"
    tar -xzf "$tmp/jdk.tgz" -C "$JDK" --strip-components 1
    rm -rf "$tmp"
  fi
  JDK="$JDK_BIN_HOME"
fi
[ "$(java_major "$JDK")" = "$JAVA_MAJOR" ] || cw_die "JDK at $JDK is not Java $JAVA_MAJOR"
export JAVA_HOME="$JDK"
cw_log "JAVA_HOME=$JAVA_HOME"

# 4. Android SDK.
SDK="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-}}"
if [ -z "$SDK" ]; then
  [ "$(cw_os)" = macos ] && SDK="$HOME/Library/Android/sdk" || SDK="$HOME/Android/Sdk"
fi
mkdir -p "$SDK"
SDKMANAGER="$SDK/cmdline-tools/latest/bin/sdkmanager"
if [ ! -x "$SDKMANAGER" ]; then
  os="$(cw_os)"; [ "$os" = macos ] && os=mac
  zip="$(curl -fsSL https://dl.google.com/android/repository/repository2-3.xml \
    | grep -oE "commandlinetools-$os-[0-9]+_latest\.zip" | sort -t- -k3 -n | tail -n 1)"
  [ -n "$zip" ] || cw_die "cannot find Android cmdline-tools download"
  cw_log "installing Android cmdline-tools ($zip)"
  tmp="$(mktemp -d)"
  curl -fsSL --retry 3 -o "$tmp/clt.zip" "https://dl.google.com/android/repository/$zip"
  unzip -q "$tmp/clt.zip" -d "$tmp"
  mkdir -p "$SDK/cmdline-tools"
  rm -rf "$SDK/cmdline-tools/latest"
  mv "$tmp/cmdline-tools" "$SDK/cmdline-tools/latest"
  rm -rf "$tmp"
fi
PKGS="platform-tools platforms;android-$COMPILE_SDK build-tools;$BUILD_TOOLS ndk;$NDK"
MISSING=""
for p in $PKGS; do
  [ -d "$SDK/$(echo "$p" | tr ';' '/')" ] || MISSING="$MISSING $p"
done
if [ -n "$MISSING" ]; then
  cw_log "sdkmanager install:$MISSING"
  yes 2>/dev/null | "$SDKMANAGER" --sdk_root="$SDK" --licenses >/dev/null || true
  # shellcheck disable=SC2086
  "$SDKMANAGER" --sdk_root="$SDK" $MISSING > "$CW_ROOT/build/sdkmanager.log" 2>&1 \
    || { tail -20 "$CW_ROOT/build/sdkmanager.log"; cw_die "sdkmanager failed"; }
fi
export ANDROID_HOME="$SDK"
cw_log "ANDROID_HOME=$ANDROID_HOME"

# 5. Godot editor settings (upsert only our two keys; create the file if missing).
SETTINGS="$(cw_godot_config_dir)/editor_settings-$(echo "$CW_GODOT_VERSION" | cut -d. -f1-2 \
  | sed 's/-.*//').tres"
mkdir -p "$(dirname "$SETTINGS")"
[ -f "$SETTINGS" ] || printf '[gd_resource type="EditorSettings" format=3]\n\n[resource]\n' > "$SETTINGS"
upsert() { # key value
  local tmp="$SETTINGS.tmp"
  grep -v "^$1 = " "$SETTINGS" > "$tmp" || true
  printf '%s = "%s"\n' "$1" "$2" >> "$tmp"
  mv "$tmp" "$SETTINGS"
}
upsert export/android/android_sdk_path "$ANDROID_HOME"
upsert export/android/java_sdk_path "$JAVA_HOME"

# 6. Debug keystore (one stable signature so debug APKs update each other).
KS="${CARWARS_DEBUG_KEYSTORE:-$TOOLCHAIN/carwars-debug.keystore}"
if [ ! -f "$KS" ]; then
  mkdir -p "$(dirname "$KS")"
  if [ -n "${CARWARS_DEBUG_KEYSTORE_BASE64:-}" ]; then
    printf '%s' "$CARWARS_DEBUG_KEYSTORE_BASE64" | base64 --decode > "$KS"
  else
    "$JAVA_HOME/bin/keytool" -genkeypair -keystore "$KS" -storepass android -keypass android \
      -alias androiddebugkey -dname "CN=Android Debug,O=Android,C=US" -keyalg RSA -keysize 2048 \
      -validity 10000 >/dev/null 2>&1 || cw_die "keytool failed"
  fi
  cw_log "debug keystore: $KS"
fi

mkdir -p "$(dirname "$CW_ANDROID_VARS")"
cat > "$CW_ANDROID_VARS" <<VARS
export JAVA_HOME="$JAVA_HOME"
export ANDROID_HOME="$ANDROID_HOME"
export GODOT_ANDROID_KEYSTORE_DEBUG_PATH="$KS"
export GODOT_ANDROID_KEYSTORE_DEBUG_USER="androiddebugkey"
export GODOT_ANDROID_KEYSTORE_DEBUG_PASSWORD="android"
VARS
cw_log "android env ready -> $CW_ANDROID_VARS"
