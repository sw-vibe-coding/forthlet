# forth-host.sh -- sourced by the Forthlet scripts: run Forth source on the
# chosen host and print its output.
#
#   FORTHLET_HOST=new    (default) Forthlet's own Forth: forth/, built here
#   FORTHLET_HOST=cor24  sw-cor24-forth on the COR24 emulator, through
#                        that repository's scripts/run-kernel.sh
#                        (FORTHLET_COR24_DIR, default ~/github/sw-embed/sw-cor24-forth)
#
# forth_run FILE...    print the host's output for the files, in order,
#                      preceded by host/<host>.fth. Fails with a message on
#                      stderr when the host is missing, faults or runs out
#                      of steps; never silently.
# forth_words          filter: output as one line of words, single spaces,
#                      without the `ok` prompts.

FORTHLET_ROOT="${FORTHLET_ROOT:-"$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"}"
FORTHLET_HOST="${FORTHLET_HOST:-new}"
FORTHLET_STEPS="${FORTHLET_STEPS:-200000000}"

forth_fail() {
  echo "forth-host ($FORTHLET_HOST): $*" >&2
  return 1
}

# The new Forth's binary, built on demand (quietly) the first time.
forth_new_bin() {
  local bin="$FORTHLET_ROOT/forth/target/debug/forthlet"
  if [ ! -x "$bin" ] || [ -n "$(find "$FORTHLET_ROOT/forth/crates" "$FORTHLET_ROOT/forth/lib" "$FORTHLET_ROOT/src" "$FORTHLET_ROOT/forthlet.fth" "$FORTHLET_ROOT/host" -newer "$bin" -print -quit)" ]; then
    (cd "$FORTHLET_ROOT/forth" && cargo build -q -p forthlet-cli) >&2 ||
      { forth_fail "cargo build failed"; return 1; }
  fi
  echo "$bin"
}

# forth_core FILE... -- the files, with forthlet.fth replaced by the src/
# modules its INCLUDE lines load (sw-cor24-forth has no INCLUDE).
forth_core() {
  local f
  for f in "$@"; do
    if [ "$(basename "$f")" = forthlet.fth ]; then
      sed -n "s#^INCLUDE tuplet/\(.*\)\$#$FORTHLET_ROOT/src/\1#p" "$f"
    else
      echo "$f"
    fi
  done
}

forth_run() {
  local f
  for f in "$@"; do
    [ -f "$f" ] || { forth_fail "missing file: $f"; return 1; }
  done
  case "$FORTHLET_HOST" in
    new)
      local bin out status err
      bin="$(forth_new_bin)" || return 1
      err="$(mktemp)"
      set +e
      out="$(cat "$FORTHLET_ROOT/host/new.fth" "$@" | "$bin" --max-steps "$FORTHLET_STEPS" 2>"$err")"
      status=$?
      set -e
      if [ $status -ne 0 ]; then
        forth_fail "forthlet exited $status: $(cat "$err")"
        rm -f "$err"
        return 1
      fi
      rm -f "$err"
      printf '%s\n' "$out"
      ;;
    cor24)
      local dir="${FORTHLET_COR24_DIR:-$HOME/github/sw-embed/sw-cor24-forth}"
      local runner="$dir/scripts/run-kernel.sh"
      [ -x "$runner" ] || { forth_fail "no $runner"; return 1; }
      [ -f "$dir/forth.s" ] || { forth_fail "no kernel at $dir/forth.s"; return 1; }
      local input raw
      # cor24-emu -u takes the input as one string with literal \n escapes.
      local files
      files="$(forth_core "$@")"
      # shellcheck disable=SC2086
      input="$(cat "$FORTHLET_ROOT/host/cor24.fth" $files | sed 's/$/\\n/' | tr -d '\n')"
      raw="$("$runner" "$dir/forth.s" --speed 0 -u "$input" -n "$FORTHLET_STEPS" 2>&1)" ||
        { forth_fail "run-kernel.sh failed: $(printf '%s' "$raw" | tail -3)"; return 1; }
      [[ "$raw" == *"UART output:"* ]] ||
        { forth_fail "no UART output: $(printf '%s' "$raw" | tail -3)"; return 1; }
      # cor24-emu shows each UART byte as a Latin-1 character; turn them
      # back into the bytes Forth sent (UTF-8 glyphs come out whole).
      printf '%s\n' "$raw" | sed -n '/^UART output:/,$p' | sed -e '1s/^UART output: *//' -e '/^Executed/,$d' |
        iconv -f UTF-8 -t ISO-8859-1
      ;;
    *)
      forth_fail "unknown host (use new or cor24)"
      ;;
  esac
}

# forth_modules -- the src/ modules the host loads after forthlet.fth.
# src/registry.fth needs CREATE/DOES>, which sw-cor24-forth lacks (the
# COR24 retrofit adds it), so it is new-Forth only for now.
forth_modules() {
  case "$FORTHLET_HOST" in
    new) echo "$FORTHLET_ROOT/src/registry.fth $FORTHLET_ROOT/src/parser.fth $FORTHLET_ROOT/src/compiler.fth" ;;
  esac
}

forth_words() {
  tr -s ' \t\r\n' '\n' | grep -vx 'ok' | tr '\n' ' ' | sed -e 's/  */ /g' -e 's/^ //' -e 's/ $//'; echo
}
