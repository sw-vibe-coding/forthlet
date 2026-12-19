#!/usr/bin/env bash
# Run the APL\360 prototype's demo and compare it with the recorded output.
#   scripts/apl360-demo.sh           check (exit 1 on a difference)
#   scripts/apl360-demo.sh --record  rewrite examples/apl360-demo.out
set -euo pipefail
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BIN="${FORTHLET:-${ROOT_DIR}/forth/target/release/forthlet}"
[ -x "$BIN" ] || cargo build --release -q --manifest-path "${ROOT_DIR}/forth/Cargo.toml" -p forthlet-cli
out="$("$BIN" "${ROOT_DIR}/examples/apl360.fth" < "${ROOT_DIR}/examples/apl360-demo.txt")"
if [ "${1:-}" = --record ]; then
  printf '%s\n' "$out" > "${ROOT_DIR}/examples/apl360-demo.out"
  echo "recorded examples/apl360-demo.out"
elif diff <(printf '%s\n' "$out") "${ROOT_DIR}/examples/apl360-demo.out"; then
  echo "PASS: apl360 demo"
else
  echo "FAIL: apl360 demo (diff above)"; exit 1
fi
