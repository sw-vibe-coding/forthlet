#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
RAW="$("${ROOT_DIR}/scripts/run-fixture.sh" "${ROOT_DIR}/fixtures/smoke.fth" 2>&1)"

OUTPUT="$(
  printf "%s\n" "${RAW}" \
    | grep "^UART output:" -A 20 \
    | tr '\n' ' ' \
    | sed-rs -e 's/.*UART output: //' \
             -e 's/Executed.*//' \
             -e 's/  */ /g' \
             -e 's/^ //;s/ $//'
)"

EXPECTED="ok Forthlet REPL ready tuplet> ok"

if [ "${OUTPUT}" != "${EXPECTED}" ]; then
  echo "FAIL: forthlet smoke"
  echo "expected: ${EXPECTED}"
  echo "got:      ${OUTPUT}"
  exit 1
fi

echo "PASS: forthlet smoke"
