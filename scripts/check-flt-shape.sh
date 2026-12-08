#!/usr/bin/env bash
set -euo pipefail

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

require() {
  local pattern="$1"
  if ! grep -Fq "${pattern}" "${SOURCE}"; then
    echo "error: unsupported .flt source shape: ${SOURCE}" >&2
    echo "missing expected ${DEMO} shape fragment: ${pattern}" >&2
    exit 1
  fi
}

case "${DEMO}" in
  power)
    require "╭"
    require "┊ 1 ⟶"
    require "▪ Power ⎛nːℤ  eːℤ⎠ ───‣ ⎛pːℤ⎠  ⟵"
    require "⟵   ┊ loop e times"
    require "iff e is positive"
    require "┊    n ❪×❫⟶"
    require "╰"
    ;;
  typed-var)
    require "▪ varːℤ"
    require "▪ varːInt"
    require "mint typed integer variables"
    ;;
  tuple-var)
    require "▪coord₂ ───‣ ⎛x y⎠"
    require "coord₂ ⟵ 3 , 9"
    require "a , b ⟵ coord₂"
    ;;
  tuple-operators)
    require "largest ⟵ a ⋏ b"
    require "q , r   ⟵ a ⋏₂ b"
    require "a , b   ⟵ a ⋎₂ b"
    require "integer , fractional  ⟵ a ÷₂ b"
    ;;
  plot-splicing)
    require "plot ⎛x y  color  transparency⎠ ───‣ ⎛successˀ⎠"
    require "▪coord₂ ───‣ ⎛x y⎠"
    require "plot⎛coord₂ Red 50%⎠"
    require "plot⎛point₄⎠"
    ;;
  flow-notation)
    require "a ⟵ b"
    require "b ⟶ a"
    require "verb ⊲ data"
    require "data ⊳ verb"
    require "var ⟵❪+❫ 5"
    require "a ⟵❪§❫ b"
    require "b ❪§❫⟶ a"
    require "a ⟵❪❢❫"
    ;;
  approx-predicate)
    require "if α ≈ β ± ρ % then"
    require "a ≈ b ± p %"
    require "if 100 ≈ 102 ± 5 % then"
    require "if 100 ≈ 120 ± 5 % then"
    ;;
  *)
    echo "error: unknown .flt demo shape: ${DEMO}" >&2
    exit 1
    ;;
esac

echo "SHAPE ${DEMO} OK"
