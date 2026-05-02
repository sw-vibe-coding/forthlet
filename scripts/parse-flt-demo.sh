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

has_token_at() {
  local row="$1"
  local column="$2"
  local expected="$3"
  printf '%s\n' "${spans}" | awk -v row="${row}" -v column="${column}" -v expected="${expected}" '
    {
      pos = $1
      token_row = pos
      token_column = pos
      sub(/:.*/, "", token_row)
      sub(/.*:/, "", token_column)
      $1 = ""
      sub(/^ /, "")
      if (token_row == row && token_column == column && $0 == expected) {
        found = 1
      }
    }
    END { exit found ? 0 : 1 }
  '
}

require_token_at() {
  local row="$1"
  local column="$2"
  local expected="$3"
  local error="$4"
  has_token_at "${row}" "${column}" "${expected}" || {
    echo "${error}"
    exit 1
  }
}

emit_trace() {
  local line
  for line in "$@"; do
    printf '%s\n' "${line}"
  done
}

case "${DEMO}" in
  power)
    require_token_at 1 41 "╭" "PERR POWER"
    require_token_at 2 41 "┊" "PERR POWER"
    require_token_at 2 43 "1" "PERR POWER"
    require_token_at 2 45 "⟶" "PERR POWER"
    require_token_at 3 6 "▪" "PERR POWER"
    require_token_at 3 8 "Power" "PERR POWER"
    require_token_at 3 14 "⎛nːℤ" "PERR POWER"
    require_token_at 3 20 "eːℤ⎠" "PERR POWER"
    require_token_at 3 25 "───‣" "PERR POWER"
    require_token_at 3 30 "⎛pːℤ⎠" "PERR POWER"
    require_token_at 3 37 "⟵" "PERR POWER"
    require_token_at 3 40 "loop" "PERR POWER"
    require_token_at 3 45 "e" "PERR POWER"
    require_token_at 3 47 "times" "PERR POWER"
    require_token_at 3 57 "iff" "PERR POWER"
    require_token_at 3 61 "e" "PERR POWER"
    require_token_at 3 63 "is" "PERR POWER"
    require_token_at 3 66 "positive" "PERR POWER"
    require_token_at 4 41 "┊" "PERR POWER"
    require_token_at 4 46 "n" "PERR POWER"
    require_token_at 4 48 "❪×❫⟶" "PERR POWER"
    require_token_at 5 41 "╰" "PERR POWER"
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
    require_row_tokens 1 "PERR OP" "largest" "⟵" "a" "⋏" "b"
    require_row_tokens 2 "PERR OP" "q" "," "r" "⟵" "a" "⋏₂" "b"
    require_row_tokens 3 "PERR OP" "a" "," "b" "⟵" "a" "⋎₂" "b"
    require_row_tokens 5 "PERR OP" "quotient" "⟵" "a" "÷" "b"
    require_row_tokens 6 "PERR OP" "integer" "," "fractional" "⟵" "a" "÷₂" "b"
    emit_trace \
      "OP max 2 1 largest a b" \
      "OP max2 2 2 q r a b" \
      "OP min2 2 2 a b a b" \
      "OP div 2 1 quotient a b" \
      "OP div2 2 2 integer fractional a b"
    ;;
  plot-splicing)
    require_row_tokens 1 "PERR PLOT" \
      "plot" "⎛x" "y" "color" "transparency⎠" "───‣" "⎛successˀ⎠"
    require_row_tokens 3 "PERR PLOT" "▪coord₂" "───‣" "⎛x" "y⎠"
    require_row_tokens 4 "PERR PLOT" "coord₂" "⟵" "3" "," "9"
    require_row_tokens 5 "PERR PLOT" "plot⎛coord₂" "Red" "50%⎠"
    require_row_tokens 7 "PERR PLOT" \
      "▪point₄" "───‣" "⎛x" "y" "color" "transparency⎠"
    require_row_tokens 8 "PERR PLOT" \
      "point₄" "⟵" "3" "," "9" "," "Red" "," "50%"
    require_row_tokens 9 "PERR PLOT" "plot⎛point₄⎠"
    emit_trace \
      "PLOT-SIG plot 4 1 x y color transparency success?" \
      "PLOT-CALL coord2 source 3 values 4" \
      "PLOT-CALL point4 source 1 values 4"
    ;;
  flow-notation)
    require_row_tokens 1 "PERR FLOW" "a" "⟵" "b"
    require_row_tokens 2 "PERR FLOW" "b" "⟶" "a"
    require_row_tokens 4 "PERR FLOW" "verb" "⊲" "data"
    require_row_tokens 5 "PERR FLOW" "data" "⊳" "verb"
    require_row_tokens 7 "PERR FLOW" "var" "⟵❪+❫" "5"
    require_row_tokens 8 "PERR FLOW" "a" "⟵❪§❫" "b"
    require_row_tokens 9 "PERR FLOW" "b" "❪§❫⟶" "a"
    require_row_tokens 10 "PERR FLOW" "a" "⟵❪❢❫"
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
    require_row_tokens 1 "PERR APPROX" "if" "α" "≈" "β" "±" "ρ" "%" "then"
    require_row_tokens 2 "PERR APPROX" "X"
    require_row_tokens 3 "PERR APPROX" "else"
    require_row_tokens 4 "PERR APPROX" "Y"
    require_row_tokens 6 "PERR APPROX" "a" "≈" "b" "±" "p" "%"
    require_row_tokens 8 "PERR APPROX" "if" "100" "≈" "102" "±" "5" "%" "then"
    require_row_tokens 9 "PERR APPROX" "X"
    require_row_tokens 10 "PERR APPROX" "else"
    require_row_tokens 11 "PERR APPROX" "Y"
    require_row_tokens 13 "PERR APPROX" "if" "100" "≈" "120" "±" "5" "%" "then"
    require_row_tokens 14 "PERR APPROX" "X"
    require_row_tokens 15 "PERR APPROX" "else"
    require_row_tokens 16 "PERR APPROX" "Y"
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
