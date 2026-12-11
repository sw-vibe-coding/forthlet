#!/usr/bin/env bash
# run-flt.sh -- compile a .flt source and run one call.
#
#   scripts/run-flt.sh [FILE] [CALL]     default: examples/power.flt "Power(2, 8)"
#
# New Forth: the Forth front end (src/compiler.fth) compiles the file's
# 2D verbs and runs CALL through the registry (arity checked). COR24 has
# no compiler yet: it runs the hand-lowered Power (PWR in forthlet.fth)
# for the three Power calls it knows.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SOURCE="${1:-"${ROOT_DIR}/examples/power.flt"}"
CALL="${2:-"Power(2, 8)"}"

if [ ! -f "${SOURCE}" ]; then
  echo "error: missing source file: ${SOURCE}" >&2
  exit 1
fi
case "${CALL}" in *'"'*) echo "error: a call cannot contain a double quote" >&2; exit 1 ;; esac

source "${ROOT_DIR}/scripts/forth-host.sh"
TMP_FIXTURE="$(mktemp "${TMPDIR:-/tmp}/forthlet-flt.XXXXXX")"
trap 'rm -f "${TMP_FIXTURE}"' EXIT

if [ "${FORTHLET_HOST}" = new ]; then
  abs="$(cd "$(dirname "${SOURCE}")" && pwd)/$(basename "${SOURCE}")"
  case "${abs}" in *' '*) echo "error: the path cannot contain a blank: ${abs}" >&2; exit 1 ;; esac
  printf 'FLT %s TUPLET\nS" %s" TUPLET\n' "${abs}" "${CALL}" > "${TMP_FIXTURE}"
else
  "${ROOT_DIR}/scripts/check-flt-shape.sh" "${SOURCE}" power >/dev/null
  case "${CALL}" in
    "Power(2, 8)"|"Power(2,8)") echo "2 8 PWR" ;;
    "Power(3, 4)"|"Power(3,4)") echo "3 4 PWR" ;;
    "Power(5, 0)"|"Power(5,0)") echo "5 0 PWR" ;;
    *) echo "error: COR24 runs only Power(2, 8), Power(3, 4), Power(5, 0)" >&2; exit 1 ;;
  esac > "${TMP_FIXTURE}"
fi

out="$("${ROOT_DIR}/scripts/run-fixture.sh" "${TMP_FIXTURE}")" || {
  echo "error: the Forth run failed (see the message above)" >&2
  exit 1
}
printf '%s\n' "$out" | forth_words
