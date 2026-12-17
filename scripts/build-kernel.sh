#!/usr/bin/env bash
# build-kernel.sh -- rebuild forth/lib/kernel.img from forth/lib/kernel.fth.
#
# The cross-compiler (forth/lib/xcomp.fth) runs on the stage-A kernel
# (built by Rust), so the image never depends on a previous image. Then
# the new image rebuilds itself, and the two must be byte-identical.
#
#   scripts/build-kernel.sh          rebuild and check
#   scripts/build-kernel.sh --check  only check that kernel.img is current
set -euo pipefail
cd "$(dirname "$0")/../forth"

cargo build -q -p forthlet-cli
bin=target/debug/forthlet
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

xcomp() { # boot-args... out
  local out=${*: -1}
  "$bin" --allow fs "${@:1:$#-1}" lib/xcomp.fth \
    -e "XC-COMPILE INCLUDE lib/kernel.fth" -e "XC-SAVE $out" -e BYE </dev/null
}

xcomp --stage-a "$tmp/stage-a.img"
xcomp --image "$tmp/stage-a.img" "$tmp/self.img"
if ! cmp -s "$tmp/stage-a.img" "$tmp/self.img"; then
  echo "build-kernel: the image does not rebuild itself identically" >&2
  exit 1
fi

if [ "${1:-}" = --check ]; then
  if cmp -s "$tmp/stage-a.img" lib/kernel.img; then
    echo "build-kernel: lib/kernel.img is current"
  else
    echo "build-kernel: lib/kernel.img is stale; run scripts/build-kernel.sh" >&2
    exit 1
  fi
  exit 0
fi

cp "$tmp/stage-a.img" lib/kernel.img
cargo build -q -p forthlet-cli   # embed the new image
echo "build-kernel: wrote forth/lib/kernel.img ($(wc -c <lib/kernel.img | tr -d ' ') bytes)"
