#!/usr/bin/env bash
# parse-flt-demo.sh FILE [DEMO] -- parse a notation example with Forth
# (src/demos.fth) and print its trace: FLOW, APPROX, OP or PLOT lines, or
# PERR kind row:col (then the exit status is 1). DEMO is flow-notation,
# approx-predicate, tuple-operators or plot-splicing (default: the file's
# base name).
set -euo pipefail
source "$(dirname "$0")/forth-host.sh"
file="${1:?usage: parse-flt-demo.sh FILE [DEMO]}"
demo="${2:-$(basename "$file" .flt)}"
[ -f "$file" ] || { echo "error: missing source file: $file" >&2; exit 2; }
case "$demo" in
  flow-notation) word=FLOW-DEMO ;;
  approx-predicate) word=APPROX-DEMO ;;
  tuple-operators) word=OP-DEMO ;;
  plot-splicing) word=PLOT-DEMO ;;
  *) echo "error: unsupported .flt parse demo: $demo" >&2; exit 2 ;;
esac
abs="$(cd "$(dirname "$file")" && pwd)/$(basename "$file")"
case "$abs" in *[[:space:]]*) echo "error: FLT needs a path without blanks: $abs" >&2; exit 2 ;; esac
bin="$(forth_new_bin)"
out="$("$bin" "$FORTHLET_ROOT/host/new.fth" "$FORTHLET_ROOT/forthlet.fth" \
  "$FORTHLET_ROOT/src/demos.fth" -e "FLT $abs $word" </dev/null)"
printf '%s\n' "$out"
case "$out" in *PERR*) exit 1 ;; esac
