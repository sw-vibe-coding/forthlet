#!/usr/bin/env bash
# check-flt-shape.sh FILE [DEMO] -- is an example still the shape its demo
# expects? Forth answers: the file is parsed by src/parser.fth (power,
# typed-var, tuple-var: scripts/parse-flt.sh) or src/demos.fth (the
# notation demos: scripts/parse-flt-demo.sh), and any PERR is a failure.
# Prints SHAPE DEMO OK, or the parse output on stderr and exits 1.
set -euo pipefail
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SOURCE="${1:-}"
[ -n "${SOURCE}" ] || { echo "error: missing source file argument" >&2; exit 1; }
[ -f "${SOURCE}" ] || { echo "error: missing source file: ${SOURCE}" >&2; exit 1; }
DEMO="${2:-$(basename "${SOURCE}" .flt)}"
case "${DEMO}" in
  power|typed-var|tuple-var) parse=(bash "${ROOT_DIR}/scripts/parse-flt.sh" "${SOURCE}") ;;
  tuple-operators|plot-splicing|flow-notation|approx-predicate)
    parse=(bash "${ROOT_DIR}/scripts/parse-flt-demo.sh" "${SOURCE}" "${DEMO}") ;;
  *) echo "error: unknown .flt demo shape: ${DEMO}" >&2; exit 1 ;;
esac
if out="$("${parse[@]}" 2>&1)"; then
  echo "SHAPE ${DEMO} OK"
else
  echo "error: ${SOURCE} is not the ${DEMO} shape:" >&2
  printf '%s\n' "${out}" >&2
  exit 1
fi
