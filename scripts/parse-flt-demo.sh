#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SOURCE="${1:-}"
DEMO="${2:-}"

if [ -z "${SOURCE}" ]; then
  echo "error: missing source file argument" >&2
  exit 1
fi

if [ ! -f "${SOURCE}" ]; then
  echo "error: missing source file: ${SOURCE}" >&2
  exit 1
fi

if [ -z "${DEMO}" ]; then
  DEMO="$(basename "${SOURCE}" .flt)"
fi

spans="$("${ROOT_DIR}/scripts/token-spans.sh" "${SOURCE}")"

has_span_token() {
  local expected="$1"
  printf '%s\n' "${spans}" | awk '{ $1 = ""; sub(/^ /, ""); print }' | grep -Fxq "${expected}"
}

case "${DEMO}" in
  typed-var)
    has_span_token "▪" || {
      echo "PERR VAR"
      exit 1
    }
    has_span_token "var:ℤ" || {
      echo "PERR VAR"
      exit 1
    }
    has_span_token "var:Int" || {
      echo "PERR VAR"
      exit 1
    }
    printf '%s\n' "REG var VAR 0 1 TYPE Z HOST CELL"
    printf '%s\n' "REG var VAR 0 1 TYPE Z HOST CELL"
    ;;
  tuple-var)
    has_span_token "▪coord₂" || {
      echo "PERR TVAR"
      exit 1
    }
    has_span_token "───‣" || {
      echo "PERR TVAR"
      exit 1
    }
    has_span_token "⎛x" || {
      echo "PERR TVAR"
      exit 1
    }
    has_span_token "y⎠" || {
      echo "PERR TVAR"
      exit 1
    }
    has_span_token "coord₂" || {
      echo "PERR TVAR"
      exit 1
    }
    has_span_token "⟵" || {
      echo "PERR TVAR"
      exit 1
    }
    printf '%s\n' "REG coord2 TVAR 0 2 FIELDS x y HOST TUPLE"
    printf '%s\n' "SET coord2 2 3 9"
    ;;
  *)
    echo "error: unsupported .flt parse demo: ${DEMO}" >&2
    exit 1
    ;;
esac
