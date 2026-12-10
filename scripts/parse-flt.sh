#!/usr/bin/env bash
# parse-flt.sh FILE [WORDS] -- parse a .flt file with Forthlet's Forth
# parser (src/parser.fth) and print what it found: REG, SET, GET and RAIL
# lines, or PERR kind row:col (then the exit status is 1). WORDS replaces
# the default PARSE-TOKENS, e.g. "3 MINT-ANCHOR".
set -euo pipefail
source "$(dirname "$0")/forth-host.sh"
file="${1:?usage: parse-flt.sh FILE [WORDS]}"
words="${2:-PARSE-TOKENS}"
[ -f "$file" ] || { echo "error: missing source file: $file" >&2; exit 2; }
abs="$(cd "$(dirname "$file")" && pwd)/$(basename "$file")"
bin="$(forth_new_bin)"
out="$("$bin" "$FORTHLET_ROOT/host/new.fth" "$FORTHLET_ROOT/forthlet.fth" \
  "$FORTHLET_ROOT/src/registry.fth" "$FORTHLET_ROOT/src/parser.fth" \
  -e "FLT $abs OVER + TOKENIZE $words" </dev/null)"
printf '%s\n' "$out"
case "$out" in *PERR*) exit 1 ;; esac
