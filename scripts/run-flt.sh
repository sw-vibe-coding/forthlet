#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SOURCE="${1:-"${ROOT_DIR}/examples/power.flt"}"
CALL="${2:-"Power(2, 8)"}"

if [ ! -f "${SOURCE}" ]; then
  echo "error: missing source file: ${SOURCE}" >&2
  exit 1
fi

"${ROOT_DIR}/scripts/check-flt-shape.sh" "${SOURCE}" power >/dev/null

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
  # Parse it with the Forth parser (new Forth; on COR24, which has no
  # parser yet, only the runtime runs).
  if [ "${FORTHLET_HOST:-new}" = new ]; then echo "DUP END~ PARSE-SRC"; else echo "DROP"; fi
  echo "${RUN_LINE}"
} > "${TMP_FIXTURE}"

source "${ROOT_DIR}/scripts/forth-host.sh"
out="$("${ROOT_DIR}/scripts/run-fixture.sh" "${TMP_FIXTURE}")" || {
  echo "error: the Forth run failed (see the message above)" >&2
  exit 1
}
printf '%s\n' "$out" | forth_words | sed -e 's/REG Power 2 n e 1 p //'
