#!/usr/bin/env bash
# Run the APL demo (examples/apl.flt on forth/lib/apl.fth) and compare it
# with the recorded output.
#   scripts/apl-demo.sh           check (exit 1 on a difference)
#   scripts/apl-demo.sh --record  rewrite examples/apl-demo.out
set -euo pipefail
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BIN="${FORTHLET:-${ROOT_DIR}/forth/target/debug/forthlet}"
[ -x "$BIN" ] || cargo build -q --manifest-path "${ROOT_DIR}/forth/Cargo.toml" -p forthlet-cli
out="$(cd "${ROOT_DIR}" && { printf 'INCLUDE tuplet.fth\nINCLUDE apl.fth\nFLT examples/apl.flt TUPLET\n'; grep -v '^#' examples/apl-demo.txt; } | "$BIN" 2>&1)"
if [ "${1:-}" = --record ]; then
  printf '%s\n' "$out" > "${ROOT_DIR}/examples/apl-demo.out"
  echo "recorded examples/apl-demo.out"
elif diff <(printf '%s\n' "$out") "${ROOT_DIR}/examples/apl-demo.out"; then
  echo "PASS: apl demo"
else
  echo "FAIL: apl demo (diff above)"; exit 1
fi
