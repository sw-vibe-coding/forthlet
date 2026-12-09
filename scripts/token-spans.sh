#!/usr/bin/env bash
# token-spans.sh FILE.flt -- print each run of non-blank characters in a
# .flt file as `row:col text` (columns in characters). The work is done
# in Forth: forthlet.fth's SPANS on the file read by FLT (host/new.fth).
set -euo pipefail
source "$(dirname "$0")/forth-host.sh"
src="${1:-}"
[ -n "$src" ] || { echo "error: missing source file argument" >&2; exit 1; }
[ -f "$src" ] || { echo "error: missing source file: $src" >&2; exit 1; }
abs="$(cd "$(dirname "$src")" && pwd)/$(basename "$src")"
case "$abs" in
  *[[:space:]]*) echo "error: FLT needs a path without blanks: $abs" >&2; exit 1 ;;
esac
bin="$(forth_new_bin)"
out="$("$bin" "$FORTHLET_ROOT/host/new.fth" "$FORTHLET_ROOT/forthlet.fth" -e "FLT $abs SPANS" </dev/null)" || {
  echo "error: forthlet failed on $src" >&2
  exit 1
}
case "$out" in
  "FLT: cannot open"*) echo "error: $out" >&2; exit 1 ;;
esac
printf '%s\n' "$out"
