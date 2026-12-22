#!/usr/bin/env bash
# Installs exactly the Godot version from .godot-version (official release zip, SHA-512 checked)
# into ~/.local/share/carwars-godot/<version>/. Never Homebrew (ADR 0001, ADR 0013). Used by CI too.
# Usage: ./scripts/install-godot.sh [--templates]   (--templates also installs export templates, T-002)
set -euo pipefail
. "$(dirname "$0")/lib/common.sh"

WITH_TEMPLATES=0
for a in "$@"; do
  case "$a" in
    --templates) WITH_TEMPLATES=1 ;;
    *) cw_die "unknown argument $a" ;;
  esac
done

BASE="https://github.com/godotengine/godot/releases/download/$CW_GODOT_VERSION"
# Since 4.8 the macOS editor ships per architecture instead of one universal zip.
if [ "$(cw_os)" = macos ]; then
  if [ "$(uname -m)" = arm64 ]; then MAC_ARCH=arm64; else MAC_ARCH=x86_64; fi
  ZIP="Godot_v${CW_GODOT_VERSION}_macos.${MAC_ARCH}.zip"
else ZIP="Godot_v${CW_GODOT_VERSION}_linux.x86_64.zip"; fi

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

fetch() { curl -fsSL --retry 3 -o "$TMP/$1" "$BASE/$1"; }

check_sha() {
  local name="$1" want got
  want="$(grep " $name\$" "$TMP/SHA512-SUMS.txt" | awk '{print $1}')"
  [ -n "$want" ] || cw_die "no SHA-512 for $name"
  if command -v sha512sum >/dev/null 2>&1; then got="$(sha512sum "$TMP/$name" | awk '{print $1}')"
  else got="$(shasum -a 512 "$TMP/$name" | awk '{print $1}')"; fi
  [ "$want" = "$got" ] || cw_die "SHA-512 mismatch for $name"
}

BIN="$(cw_godot_bin_path)"
if [ -x "$BIN" ]; then
  cw_log "Godot $CW_GODOT_VERSION already installed: $BIN"
else
  cw_log "Downloading Godot $CW_GODOT_VERSION ($ZIP)"
  fetch SHA512-SUMS.txt
  fetch "$ZIP"
  check_sha "$ZIP"
  mkdir -p "$CW_GODOT_HOME"
  unzip -q -o "$TMP/$ZIP" -d "$CW_GODOT_HOME"
  [ "$(cw_os)" = linux ] && chmod +x "$BIN"
  [ -x "$BIN" ] || cw_die "binary missing after unzip: $BIN"
  cw_log "Installed $BIN"
fi

if [ "$WITH_TEMPLATES" = 1 ]; then
  if [ "$(cw_os)" = macos ]; then TDIR="$HOME/Library/Application Support/Godot/export_templates"
  else TDIR="${XDG_DATA_HOME:-$HOME/.local/share}/godot/export_templates"; fi
  TVER="$(cw_expected_version_prefix)"
  if [ -f "$TDIR/$TVER/version.txt" ]; then
    cw_log "Export templates $TVER already installed"
  else
    TPZ="Godot_v${CW_GODOT_VERSION}_export_templates.tpz"
    [ -f "$TMP/SHA512-SUMS.txt" ] || fetch SHA512-SUMS.txt
    fetch "$TPZ"
    check_sha "$TPZ"
    mkdir -p "$TDIR/$TVER"
    unzip -q -o "$TMP/$TPZ" -d "$TMP/tpl"
    cp -R "$TMP/tpl/templates/." "$TDIR/$TVER/"
    cw_log "Installed export templates into $TDIR/$TVER"
  fi
fi

"$BIN" --headless --version
