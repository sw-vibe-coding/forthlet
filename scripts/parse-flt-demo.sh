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
# Compare tokens as bytes: in a UTF-8 locale macOS awk compares strings
# with strcoll, which treats different symbols (⟵❪§❫ and ❪§❫⟶) as equal.
# token-spans.sh above still counts columns in characters.
export LC_ALL=C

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

require_row_specs() {
  local error="$1"
  shift
  local spec
  for spec in "$@"; do
    local row
    local tokens
    IFS='|' read -r -a tokens <<< "${spec}"
    row="${tokens[0]}"
    unset 'tokens[0]'
    require_row_tokens "${row}" "${error}" "${tokens[@]}"
  done
}

has_mint_anchor_row() {
  local row="$1"
  printf '%s\n' "${spans}" | awk -v row="${row}" '
    BEGIN { glyph = "▪" }
    {
      pos = $1
      sub(/:.*/, "", pos)
      $1 = ""
      sub(/^ /, "")
      if (pos == row && !seen) {
        first = $0
        seen = 1
      }
    }
    END {
      if (seen && index(first, glyph) == 1) exit 0
      exit 1
    }
  '
}

require_mint_anchor_row() {
  local row="$1"
  local error="$2"
  has_mint_anchor_row "${row}" || {
    echo "${error}"
    exit 1
  }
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
    require_mint_anchor_row 3 "PERR POWER"
    require_token_at 3 8 "Power" "PERR POWER"
    require_token_at 3 14 "⎛nːℤ" "PERR POWER"
    require_token_at 3 20 "eːℤ⎠" "PERR POWER"
    require_token_at 3 25 "───‣" "PERR POWER"
    require_token_at 3 30 "⎛pːℤ⎠" "PERR POWER"
    require_token_at 3 37 "⟵" "PERR POWER"
    require_token_at 3 41 "┊" "PERR POWER"
    require_token_at 3 43 "loop" "PERR POWER"
    require_token_at 3 48 "e" "PERR POWER"
    require_token_at 3 50 "times" "PERR POWER"
    require_token_at 3 60 "iff" "PERR POWER"
    require_token_at 3 64 "e" "PERR POWER"
    require_token_at 3 66 "is" "PERR POWER"
    require_token_at 3 69 "positive" "PERR POWER"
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
    require_mint_anchor_row 2 "PERR VAR"
    require_mint_anchor_row 3 "PERR VAR"
    require_row_specs "PERR VAR" \
      "2|varːℤ" \
      "3|varːInt"
    emit_trace \
      "REG var VAR 0 1 TYPE Z HOST CELL" \
      "REG var VAR 0 1 TYPE Z HOST CELL"
    ;;
  tuple-var)
    require_mint_anchor_row 1 "PERR TVAR"
    require_row_specs "PERR TVAR" \
      "1|───‣|⎛x|y⎠" \
      "2|coord₂|⟵|3|,|9" \
      "3|a|,|b|⟵|coord₂"
    emit_trace \
      "REG coord2 TVAR 0 2 FIELDS x y HOST TUPLE" \
      "SET coord2 2 3 9"
    ;;
  tuple-operators)
    require_row_specs "PERR OP" \
      "1|largest|⟵|a|⋏|b" \
      "2|q|,|r|⟵|a|⋏₂|b" \
      "3|a|,|b|⟵|a|⋎₂|b" \
      "5|quotient|⟵|a|÷|b" \
      "6|integer|,|fractional|⟵|a|÷₂|b"
    emit_trace \
      "OP max 2 1 largest a b" \
      "OP max2 2 2 q r a b" \
      "OP min2 2 2 a b a b" \
      "OP div 2 1 quotient a b" \
      "OP div2 2 2 integer fractional a b"
    ;;
  plot-splicing)
    require_mint_anchor_row 3 "PERR PLOT"
    require_mint_anchor_row 7 "PERR PLOT"
    require_row_specs "PERR PLOT" \
      "1|plot|⎛x|y|color|transparency⎠|───‣|⎛successˀ⎠" \
      "3|───‣|⎛x|y⎠" \
      "4|coord₂|⟵|3|,|9" \
      "5|plot⎛coord₂|Red|50%⎠" \
      "7|───‣|⎛x|y|color|transparency⎠" \
      "8|point₄|⟵|3|,|9|,|Red|,|50%" \
      "9|plot⎛point₄⎠"
    emit_trace \
      "PLOT-SIG plot 4 1 x y color transparency success?" \
      "PLOT-CALL coord2 source 3 values 4" \
      "PLOT-CALL point4 source 1 values 4"
    ;;
  flow-notation)
    require_row_specs "PERR FLOW" \
      "1|a|⟵|b" \
      "2|b|⟶|a" \
      "4|verb|⊲|data" \
      "5|data|⊳|verb" \
      "7|var|⟵❪+❫|5" \
      "8|a|⟵❪§❫|b" \
      "9|b|❪§❫⟶|a" \
      "10|a|⟵❪❢❫"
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
    require_row_specs "PERR APPROX" \
      "1|if|α|≈|β|±|ρ|%|then" \
      "2|X" \
      "3|else" \
      "4|Y" \
      "6|a|≈|b|±|p|%" \
      "8|if|100|≈|102|±|5|%|then" \
      "9|X" \
      "10|else" \
      "11|Y" \
      "13|if|100|≈|120|±|5|%|then" \
      "14|X" \
      "15|else" \
      "16|Y"
    emit_trace \
      "APPROX if alpha beta rho X Y" \
      "APPROX pred a b p" \
      "APPROX branch true 100 102 5 X" \
      "APPROX branch false 100 120 5 Y"
    ;;
  mint-anchor-row)
    ROW="${3:-}"
    if [ -z "${ROW}" ]; then
      echo "error: missing row argument for mint-anchor-row" >&2
      exit 1
    fi
    require_mint_anchor_row "${ROW}" "PERR MINT-ANCHOR"
    emit_trace "MINT-ANCHOR row ${ROW}"
    ;;
  *)
    echo "error: unsupported .flt parse demo: ${DEMO}" >&2
    exit 1
    ;;
esac
