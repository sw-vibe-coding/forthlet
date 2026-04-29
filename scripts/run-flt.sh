#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SOURCE="${1:-"${ROOT_DIR}/examples/power.flt"}"
CALL="${2:-"Power(2, 8)"}"

if [ ! -f "${SOURCE}" ]; then
  echo "error: missing source file: ${SOURCE}" >&2
  exit 1
fi

if ! grep -q "• Power" "${SOURCE}" \
  || ! grep -q "⎧ 1 →" "${SOURCE}" \
  || ! grep -q "loop e times" "${SOURCE}" \
  || ! grep -q "iff e is positive" "${SOURCE}" \
  || ! grep -q "⎩ n (×) →" "${SOURCE}"; then
  echo "error: unsupported .flt source shape: ${SOURCE}" >&2
  echo "expected the 3-line 2D Power glyph form" >&2
  exit 1
fi

case "${CALL}" in
  "Power(2, 8)"|"Power(2,8)")
    RUN_LINE="2 8 PWR"
    ;;
  "Power(3, 4)"|"Power(3,4)")
    RUN_LINE="3 4 PWR"
    ;;
  "Power(5, 0)"|"Power(5,0)")
    RUN_LINE="5 0 PWR"
    ;;
  *)
    echo "error: unsupported call: ${CALL}" >&2
    echo "supported calls: Power(2, 8), Power(3, 4), Power(5, 0)" >&2
    exit 1
    ;;
esac

TMP_FIXTURE="$(mktemp "${TMPDIR:-/tmp}/forthlet-flt.XXXXXX")"
trap 'rm -f "${TMP_FIXTURE}"' EXIT

{
  echo "HERE @"
  printf '%s\n' '*Power (n: Z, e: Z) -> (p: Z) <-' \
    '  1 ->' \
    '  iff e > 0' \
    '  loop e times' \
    '    n (*) ->' \
    '  end' \
    | od -An -tu1 -v \
    | awk '
        {
          for (i = 1; i <= NF; i++) {
            printf "%s C, ", $i
            col++
            if (col == 12) {
              printf "\n"
              col = 0
            }
          }
        }
        END {
          printf "126 C,\n"
        }
      '
  echo "PARSE"
  echo "${RUN_LINE}"
} > "${TMP_FIXTURE}"

"${ROOT_DIR}/scripts/run-fixture.sh" "${TMP_FIXTURE}" 2>&1 \
  | grep "^UART output:" -A 240 \
  | tr '\n' ' ' \
  | sed-rs -e 's/.*UART output: //' \
           -e 's/Executed.*//' \
           -e 's/  */ /g' \
           -e 's/^ //;s/ $//' \
  | tr ' ' '\n' \
  | grep -v '^ok$' \
  | tr '\n' ' ' \
  | sed-rs -e 's/REG Power 2 n e 1 p //' \
           -e 's/  */ /g' \
           -e 's/^ //;s/ $//'
