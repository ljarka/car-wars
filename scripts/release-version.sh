#!/usr/bin/env bash
# Tag -> Android version (ADR 0010 item 2). Usage:
#   ./scripts/release-version.sh <tag>      prints "name=<name>" and "code=<code>" (GITHUB_OUTPUT style)
#   ./scripts/release-version.sh --self-test
# Tag: vMAJOR.MINOR.PATCH[-(alpha|beta|rc).N], MINOR/PATCH 0..99, N 1..29.
# code = MAJOR*1000000 + MINOR*10000 + PATCH*100 + offset; offset alpha=N, beta=30+N, rc=60+N,
# final=99, so alpha.N < beta.N < rc.N < final < next patch.
set -euo pipefail

version_of() { # <tag> -> "name code" or return 1
  local tag="$1" re='^v([0-9]+)\.([0-9]+)\.([0-9]+)(-(alpha|beta|rc)\.([0-9]+))?$'
  [[ "$tag" =~ $re ]] || return 1
  local major="${BASH_REMATCH[1]}" minor="${BASH_REMATCH[2]}" patch="${BASH_REMATCH[3]}"
  local chan="${BASH_REMATCH[5]}" n="${BASH_REMATCH[6]}" offset=99
  # No leading zeros (v01.2.3 would map to the same code as v1.2.3).
  for part in "$major" "$minor" "$patch" ${n:+"$n"}; do
    case "$part" in 0) ;; 0*) return 1 ;; esac
  done
  [ "$minor" -le 99 ] && [ "$patch" -le 99 ] && [ "$major" -le 2000 ] || return 1
  if [ -n "$chan" ]; then
    [ "$n" -ge 1 ] && [ "$n" -le 29 ] || return 1
    case "$chan" in alpha) offset="$n" ;; beta) offset=$((30 + n)) ;; rc) offset=$((60 + n)) ;; esac
  fi
  echo "${tag#v} $((major * 1000000 + minor * 10000 + patch * 100 + offset))"
}

self_test() {
  local fails=0 tag want got
  check() { # tag expected-code
    got="$(version_of "$1" | cut -d' ' -f2 || true)"
    [ "$got" = "$2" ] || { echo "FAIL: $1 -> '$got', expected $2"; fails=$((fails + 1)); }
  }
  check v0.1.0-alpha.1 10001
  check v0.1.0-beta.1 10031
  check v0.1.0-rc.1 10061
  check v0.1.0 10099
  check v0.2.0 20099
  check v1.2.3 1020399
  check v0.1.0-alpha.29 10029
  check v0.1.0-rc.29 10089
  [ "$(version_of v0.1.0-alpha.1 | cut -d' ' -f1)" = "0.1.0-alpha.1" ] || { echo "FAIL: name has no v"; fails=$((fails + 1)); }
  # Strict ordering alpha < beta < rc < final < next patch's first alpha.
  local prev=0
  for tag in v0.1.0-alpha.1 v0.1.0-alpha.29 v0.1.0-beta.1 v0.1.0-beta.29 v0.1.0-rc.1 v0.1.0-rc.29 \
      v0.1.0 v0.1.1-alpha.1 v0.1.1 v0.2.0-alpha.1 v0.2.0 v1.0.0; do
    got="$(version_of "$tag" | cut -d' ' -f2)"
    [ "$got" -gt "$prev" ] || { echo "FAIL: $tag ($got) not > previous ($prev)"; fails=$((fails + 1)); }
    prev="$got"
  done
  for tag in 0.1.0 v0.1 v0.1.0.1 v0.1.0-alpha v0.1.0-alpha.0 v0.1.0-alpha.30 v0.1.0-dev.1 \
      v0.100.0 v0.1.100 v01.1.0 v0.1.0-beta.01 "v0.1.0 " vx.y.z ""; do
    if version_of "$tag" >/dev/null; then echo "FAIL: accepted invalid tag '$tag'"; fails=$((fails + 1)); fi
  done
  [ "$fails" -eq 0 ] || { echo "release-version self-test: $fails failure(s)"; return 1; }
  echo "release-version self-test: OK"
}

[ $# -eq 1 ] || { echo "usage: release-version.sh <tag> | --self-test" >&2; exit 2; }
if [ "$1" = --self-test ]; then self_test; exit $?; fi
if ! out="$(version_of "$1")"; then
  echo "release-version: invalid tag '$1' (expected vMAJOR.MINOR.PATCH[-(alpha|beta|rc).N])" >&2
  exit 1
fi
echo "name=${out% *}"
echo "code=${out#* }"
