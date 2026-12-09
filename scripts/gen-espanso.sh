#!/usr/bin/env bash
# gen-espanso.sh [--check] -- write input/espanso/forthlet.yml, an Espanso
# match file, from input/glyphs.tsv (the one alias table). With --check,
# only report whether the checked-in file is current.
#   Install: cp input/espanso/forthlet.yml "$(espanso path config)/match/"
set -euo pipefail
export LC_ALL=C
root="$(cd "$(dirname "$0")/.." && pwd)"
out="$root/input/espanso/forthlet.yml"
gen() {
  echo "# forthlet.yml -- Forthlet glyph aliases for Espanso (espanso.org)."
  echo "# Generated from input/glyphs.tsv by scripts/gen-espanso.sh: edit that."
  echo "matches:"
  awk -F '\t' '!/^#/ && NF >= 2 {
    gsub(/\\/, "\\\\", $1); gsub(/"/, "\\\"", $1)
    printf "  - trigger: \"%s\"\n    replace: \"%s\"\n", $1, $2
  }' "$root/input/glyphs.tsv"
}
if [ "${1:-}" = --check ]; then
  if gen | cmp -s - "$out"; then echo "gen-espanso: $out is current"; exit 0; fi
  echo "gen-espanso: $out is stale; run scripts/gen-espanso.sh" >&2; exit 1
fi
mkdir -p "$(dirname "$out")"
gen > "$out"
echo "gen-espanso: wrote $out ($(grep -c trigger "$out") matches)"
