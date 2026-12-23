#!/usr/bin/env bash
# check-flt.sh FILE.flt -- the registry-driven arity and splicing checks
# (src/checker.fth CHECK-FLT) on a .flt source: OK ARITY, CALL and error
# lines. The exit status is 1 when any line is an error.
set -euo pipefail
source "$(dirname "$0")/forth-host.sh"
file="${1:?usage: check-flt.sh FILE.flt}"
[ -f "$file" ] || { echo "error: missing source file: $file" >&2; exit 2; }
abs="$(cd "$(dirname "$file")" && pwd)/$(basename "$file")"
case "$abs" in *[[:space:]]*) echo "error: FLT needs a path without blanks: $abs" >&2; exit 2 ;; esac
bin="$(forth_new_bin)"
out="$("$bin" "$FORTHLET_ROOT/host/new.fth" "$FORTHLET_ROOT/forthlet.fth" \
  "$FORTHLET_ROOT/src/registry.fth" "$FORTHLET_ROOT/src/parser.fth" \
  "$FORTHLET_ROOT/src/compiler.fth" "$FORTHLET_ROOT/src/checker.fth" \
  -e "FLT $abs CHECK-FLT" </dev/null)"
printf '%s\n' "$out"
case "$out" in *error:*) exit 1 ;; esac
