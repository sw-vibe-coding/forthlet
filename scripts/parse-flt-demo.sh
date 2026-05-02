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

case "${DEMO}" in
  power)
    require_demo_token "╭" "PERR POWER"
    require_demo_token "┊" "PERR POWER"
    require_demo_token "1" "PERR POWER"
    require_demo_token "⟶" "PERR POWER"
    require_demo_token "▪" "PERR POWER"
    require_demo_token "Power" "PERR POWER"
    require_demo_token "⎛nːℤ" "PERR POWER"
    require_demo_token "eːℤ⎠" "PERR POWER"
    require_demo_token "───‣" "PERR POWER"
    require_demo_token "⎛pːℤ⎠" "PERR POWER"
    require_demo_token "⟵" "PERR POWER"
    require_demo_token "loop" "PERR POWER"
    require_demo_token "e" "PERR POWER"
    require_demo_token "times" "PERR POWER"
    require_demo_token "iff" "PERR POWER"
    require_demo_token "is" "PERR POWER"
    require_demo_token "positive" "PERR POWER"
    require_demo_token "n" "PERR POWER"
    require_demo_token "❪×❫⟶" "PERR POWER"
    require_demo_token "╰" "PERR POWER"
    printf '%s\n' "DEF Power VERB 2 1 INPUTS n e OUTPUTS p"
    printf '%s\n' "BRANCH init 1"
    printf '%s\n' "LOOP e times"
    printf '%s\n' "GUARD e is positive"
    printf '%s\n' "BRANCH multiply n *"
    ;;
  typed-var)
    require_demo_token "▪" "PERR VAR"
    require_demo_token "varːℤ" "PERR VAR"
    require_demo_token "varːInt" "PERR VAR"
    printf '%s\n' "REG var VAR 0 1 TYPE Z HOST CELL"
    printf '%s\n' "REG var VAR 0 1 TYPE Z HOST CELL"
    ;;
  tuple-var)
    require_demo_token "▪coord₂" "PERR TVAR"
    require_demo_token "───‣" "PERR TVAR"
    require_demo_token "⎛x" "PERR TVAR"
    require_demo_token "y⎠" "PERR TVAR"
    require_demo_token "coord₂" "PERR TVAR"
    require_demo_token "⟵" "PERR TVAR"
    printf '%s\n' "REG coord2 TVAR 0 2 FIELDS x y HOST TUPLE"
    printf '%s\n' "SET coord2 2 3 9"
    ;;
  tuple-operators)
    require_demo_token "largest" "PERR OP"
    require_demo_token "⋏" "PERR OP"
    require_demo_token "⋏₂" "PERR OP"
    require_demo_token "⋎₂" "PERR OP"
    require_demo_token "quotient" "PERR OP"
    require_demo_token "÷" "PERR OP"
    require_demo_token "integer" "PERR OP"
    require_demo_token "fractional" "PERR OP"
    require_demo_token "÷₂" "PERR OP"
    printf '%s\n' "OP max 2 1 largest a b"
    printf '%s\n' "OP max2 2 2 q r a b"
    printf '%s\n' "OP min2 2 2 a b a b"
    printf '%s\n' "OP div 2 1 quotient a b"
    printf '%s\n' "OP div2 2 2 integer fractional a b"
    ;;
  plot-splicing)
    require_demo_token "plot" "PERR PLOT"
    require_demo_token "⎛x" "PERR PLOT"
    require_demo_token "transparency⎠" "PERR PLOT"
    require_demo_token "⎛successˀ⎠" "PERR PLOT"
    require_demo_token "▪coord₂" "PERR PLOT"
    require_demo_token "plot⎛coord₂" "PERR PLOT"
    require_demo_token "▪point₄" "PERR PLOT"
    require_demo_token "plot⎛point₄⎠" "PERR PLOT"
    printf '%s\n' "PLOT-SIG plot 4 1 x y color transparency success?"
    printf '%s\n' "PLOT-CALL coord2 source 3 values 4"
    printf '%s\n' "PLOT-CALL point4 source 1 values 4"
    ;;
  flow-notation)
    require_demo_token "⟵" "PERR FLOW"
    require_demo_token "⟶" "PERR FLOW"
    require_demo_token "⊲" "PERR FLOW"
    require_demo_token "⊳" "PERR FLOW"
    require_demo_token "⟵❪+❫" "PERR FLOW"
    require_demo_token "⟵❪§❫" "PERR FLOW"
    require_demo_token "❪§❫⟶" "PERR FLOW"
    require_demo_token "⟵❪❢❫" "PERR FLOW"
    printf '%s\n' "FLOW copy-left a b"
    printf '%s\n' "FLOW copy-right b a"
    printf '%s\n' "FLOW pipe-left verb data"
    printf '%s\n' "FLOW pipe-right data verb"
    printf '%s\n' "FLOW combo-plus var 5"
    printf '%s\n' "FLOW combo-op-left a op b"
    printf '%s\n' "FLOW combo-op-right b op a"
    printf '%s\n' "FLOW combo-unary a fact"
    ;;
  approx-predicate)
    require_demo_token "α" "PERR APPROX"
    require_demo_token "≈" "PERR APPROX"
    require_demo_token "β" "PERR APPROX"
    require_demo_token "±" "PERR APPROX"
    require_demo_token "ρ" "PERR APPROX"
    require_demo_token "%" "PERR APPROX"
    require_demo_token "a" "PERR APPROX"
    require_demo_token "b" "PERR APPROX"
    require_demo_token "p" "PERR APPROX"
    require_demo_token "100" "PERR APPROX"
    require_demo_token "102" "PERR APPROX"
    require_demo_token "120" "PERR APPROX"
    printf '%s\n' "APPROX if alpha beta rho X Y"
    printf '%s\n' "APPROX pred a b p"
    printf '%s\n' "APPROX branch true 100 102 5 X"
    printf '%s\n' "APPROX branch false 100 120 5 Y"
    ;;
  *)
    echo "error: unsupported .flt parse demo: ${DEMO}" >&2
    exit 1
    ;;
esac
