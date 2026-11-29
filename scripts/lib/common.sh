#!/usr/bin/env bash
# Shared helpers for scripts/*.sh (macOS bash 3.2 + Ubuntu bash 5 portable; ADR 0006 item 4).
# Source it:  . "$(dirname "$0")/lib/common.sh"

CW_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
CW_GAME="$CW_ROOT/game"
CW_GODOT_VERSION="$(tr -d ' \t\r\n' < "$CW_ROOT/.godot-version")"
CW_GODOT_HOME="${CARWARS_GODOT_HOME:-$HOME/.local/share/carwars-godot}/$CW_GODOT_VERSION"

cw_log() { printf '[carwars] %s\n' "$*" >&2; }
cw_die() { printf '[carwars] ERROR: %s\n' "$*" >&2; exit 1; }

cw_os() {
  case "$(uname -s)" in
    Darwin) echo macos ;;
    Linux) echo linux ;;
    *) cw_die "unsupported OS $(uname -s)" ;;
  esac
}

# Path of the pinned Godot editor binary (may not exist yet).
cw_godot_bin_path() {
  if [ -n "${CARWARS_GODOT_BIN:-}" ]; then echo "$CARWARS_GODOT_BIN"; return; fi
  if [ "$(cw_os)" = macos ]; then
    echo "$CW_GODOT_HOME/Godot.app/Contents/MacOS/Godot"
  else
    echo "$CW_GODOT_HOME/Godot_v${CW_GODOT_VERSION}_linux.x86_64"
  fi
}

# Resolves the pinned binary or dies with the install hint. Never falls back to PATH/Homebrew.
cw_godot() {
  local bin
  bin="$(cw_godot_bin_path)"
  [ -x "$bin" ] || cw_die "Godot $CW_GODOT_VERSION not installed at $bin — run ./scripts/install-godot.sh"
  echo "$bin"
}

# Expected `godot --version` prefix, e.g. 4.6.3-stable -> 4.6.3.stable
cw_expected_version_prefix() { echo "$CW_GODOT_VERSION" | sed 's/-/./'; }

# cw_timeout <seconds> <cmd...>: portable timeout (no GNU `timeout` on macOS; perl is on both).
# SIGALRM survives exec and kills the command; returns 124 on timeout like GNU timeout.
cw_timeout() {
  local secs="$1" rc=0
  shift
  perl -e 'alarm shift @ARGV; exec @ARGV or die "exec failed: $!\n"' "$secs" "$@" || rc=$?
  if [ "$rc" -eq 142 ]; then
    cw_log "TIMEOUT after ${secs}s: $*"
    return 124
  fi
  return "$rc"
}

# Portable file size in bytes.
cw_file_size() { wc -c < "$1" | tr -d ' '; }
