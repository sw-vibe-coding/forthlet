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

require_demo_token() {
  local expected="$1"
  local error="$2"
  has_span_token "${expected}" || {
    echo "${error}"
    exit 1
  }
}

require_demo_tokens() {
  local error="$1"
  shift
  local expected
  for expected in "$@"; do
    require_demo_token "${expected}" "${error}"
  done
}

has_row_token() {
  local row="$1"
  local expected="$2"
  printf '%s\n' "${spans}" | awk -v row="${row}" -v expected="${expected}" '
    {
      pos = $1
      sub(/:.*/, "", pos)
      $1 = ""
      sub(/^ /, "")
      if (pos == row && $0 == expected) {
        found = 1
      }
    }
    END { exit found ? 0 : 1 }
  '
}

require_row_token() {
  local row="$1"
  local expected="$2"
  local error="$3"
  has_row_token "${row}" "${expected}" || {
    echo "${error}"
    exit 1
  }
}

require_row_tokens() {
  local row="$1"
  local error="$2"
  shift 2
  local expected
  for expected in "$@"; do
    require_row_token "${row}" "${expected}" "${error}"
  done
}

emit_trace() {
  local line
  for line in "$@"; do
    printf '%s\n' "${line}"
  done
}

case "${DEMO}" in
  power)
    require_demo_tokens "PERR POWER" \
      "╭" "┊" "1" "⟶" "▪" "Power" "⎛nːℤ" "eːℤ⎠" \
      "───‣" "⎛pːℤ⎠" "⟵" "loop" "e" "times" "iff" "is" \
      "positive" "n" "❪×❫⟶" "╰"
    emit_trace \
      "DEF Power VERB 2 1 INPUTS n e OUTPUTS p" \
      "BRANCH init 1" \
      "LOOP e times" \
      "GUARD e is positive" \
      "BRANCH multiply n *"
    ;;
  typed-var)
    require_demo_tokens "PERR VAR" "▪" "varːℤ" "varːInt"
    emit_trace \
      "REG var VAR 0 1 TYPE Z HOST CELL" \
      "REG var VAR 0 1 TYPE Z HOST CELL"
    ;;
  tuple-var)
    require_row_tokens 1 "PERR TVAR" "▪coord₂" "───‣" "⎛x" "y⎠"
    require_row_tokens 2 "PERR TVAR" "coord₂" "⟵" "3" "," "9"
    require_row_tokens 3 "PERR TVAR" "a" "," "b" "⟵" "coord₂"
    emit_trace \
      "REG coord2 TVAR 0 2 FIELDS x y HOST TUPLE" \
      "SET coord2 2 3 9"
    ;;
  tuple-operators)
    require_demo_tokens "PERR OP" \
      "largest" "⋏" "⋏₂" "⋎₂" "quotient" "÷" "integer" \
      "fractional" "÷₂"
    emit_trace \
      "OP max 2 1 largest a b" \
      "OP max2 2 2 q r a b" \
      "OP min2 2 2 a b a b" \
      "OP div 2 1 quotient a b" \
      "OP div2 2 2 integer fractional a b"
    ;;
  plot-splicing)
    require_demo_tokens "PERR PLOT" \
      "plot" "⎛x" "transparency⎠" "⎛successˀ⎠" "▪coord₂" \
      "plot⎛coord₂" "▪point₄" "plot⎛point₄⎠"
    emit_trace \
      "PLOT-SIG plot 4 1 x y color transparency success?" \
      "PLOT-CALL coord2 source 3 values 4" \
      "PLOT-CALL point4 source 1 values 4"
    ;;
  flow-notation)
    require_demo_tokens "PERR FLOW" \
      "⟵" "⟶" "⊲" "⊳" "⟵❪+❫" "⟵❪§❫" "❪§❫⟶" \
      "⟵❪❢❫"
    emit_trace \
      "FLOW copy-left a b" \
      "FLOW copy-right b a" \
      "FLOW pipe-left verb data" \
      "FLOW pipe-right data verb" \
      "FLOW combo-plus var 5" \
      "FLOW combo-op-left a op b" \
      "FLOW combo-op-right b op a" \
      "FLOW combo-unary a fact"
    ;;
  approx-predicate)
    require_demo_tokens "PERR APPROX" \
      "α" "≈" "β" "±" "ρ" "%" "a" "b" "p" "100" "102" "120"
    emit_trace \
      "APPROX if alpha beta rho X Y" \
      "APPROX pred a b p" \
      "APPROX branch true 100 102 5 X" \
      "APPROX branch false 100 120 5 Y"
    ;;
  *)
    echo "error: unsupported .flt parse demo: ${DEMO}" >&2
    exit 1
    ;;
esac
