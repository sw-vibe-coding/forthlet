#!/usr/bin/env bash
# macro-pages.sh -- the data the Macros page (pages/macros.html) steps
# through, made by running each example in examples/macros/:
#
#   scripts/macro-pages.sh [outdir]     (default: pages/macros)
#
# For each NAME.flt (Tuplet 2D) and NAME.fth (Forth) it writes
# outdir/NAME.2d.txt and outdir/NAME.fth.txt, plain text in sections:
#
#   === source     the file as written (its "== macro", "== support" and
#                  "== uses" markers split it into the definition, the
#                  helpers and the call sites)
#   === trace      the expander's steps, one per line (MTRACE for 2D,
#                  GEN-TRACE for Forth; the § that marks them is dropped)
#   === expanded   2D only: the source after expansion (EXPAND-FLT)
#   === output     what the program printed
#
# scripts/test.sh runs this into a scratch folder and compares, so the
# page can't drift from what forthlet really does. Needs a built
# forth/target/debug/forthlet.
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
cd "$root"
out="${1:-pages/macros}"
mkdir -p "$out"
bin=forth/target/debug/forthlet

# split: run output on stdin -> §-lines to $1 (without the §), the rest to $2.
split() {
  awk -v T="$1" -v O="$2" '
    { i = index($0, "§")
      if (i == 0) { print > O; next }
      if (i > 1) print substr($0, 1, i - 1) > O
      print substr($0, i + length("§")) > T }'
}

for src in examples/macros/*.flt examples/macros/*.fth; do
  name="$(basename "$src")"; id="${name%.*}"
  tmp="$(mktemp -d)"
  if [ "${name##*.}" = flt ]; then
    kind=2d
    "$bin" -e 'INCLUDE tuplet.fth' -e '1 MTRACE !' -e "FLT $src TUPLET" -e BYE </dev/null 2>&1 \
      | split "$tmp/trace" "$tmp/output" || true
    "$bin" -e 'INCLUDE tuplet.fth' -e "FLT $src EXPAND-FLT" -e BYE </dev/null >"$tmp/expanded" 2>&1 || true
  else
    kind=fth
    "$bin" -e '1 GEN-TRACE !' -e "INCLUDE $src" -e BYE </dev/null 2>&1 \
      | split "$tmp/trace" "$tmp/output" || true
  fi
  touch "$tmp/trace" "$tmp/output"
  {
    echo "=== source"; cat "$src"
    echo "=== trace"; cat "$tmp/trace"
    if [ "$kind" = 2d ]; then echo "=== expanded"; cat "$tmp/expanded"; fi
    echo "=== output"; cat "$tmp/output"
  } >"$out/$id.$kind.txt"
  rm -rf "$tmp"
done
echo "macro-pages: $(ls "$out"/*.txt | wc -l | tr -d ' ') files in $out"
