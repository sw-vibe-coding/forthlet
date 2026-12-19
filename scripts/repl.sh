#!/usr/bin/env bash
# repl.sh -- an interactive Forthlet session: forthlet.fth loaded, then the
# REPL. FORTHLET_HOST=new (default) or cor24; see scripts/forth-host.sh.
set -euo pipefail
source "$(dirname "$0")/forth-host.sh"
case "$FORTHLET_HOST" in
  new)
    bin="$(forth_new_bin)"
    exec "$bin" "$FORTHLET_ROOT/host/new.fth" "$FORTHLET_ROOT/forthlet.fth" $(forth_modules) -e FS
    ;;
  cor24)
    dir="${FORTHLET_COR24_DIR:-$HOME/github/sw-embed/sw-cor24-forth}"
    input="$(cat "$FORTHLET_ROOT/host/cor24.fth" $(forth_core "$FORTHLET_ROOT/forthlet.fth") | sed 's/$/\\n/' | tr -d '\n')FS\\n"
    exec "$dir/scripts/run-kernel.sh" "$dir/forth.s" --terminal --echo --speed 0 -u "$input"
    ;;
  *) forth_fail "unknown host"; exit 1 ;;
esac
