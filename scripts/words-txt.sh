#!/usr/bin/env bash
# words-txt.sh -- docs/Forthlet-WORDS.txt: the words a fresh forthlet session has
# (the embedded kernel image, before INCLUDE tuplet.fth or any library),
# one per line, oldest first.
#   scripts/words-txt.sh          rewrite docs/Forthlet-WORDS.txt
#   scripts/words-txt.sh --check  exit 1 if docs/Forthlet-WORDS.txt is out of date
set -euo pipefail
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BIN="${FORTHLET:-${ROOT_DIR}/forth/target/release/forthlet}"
[ -x "$BIN" ] || cargo build --release -q --manifest-path "${ROOT_DIR}/forth/Cargo.toml" -p forthlet-cli
words="$(echo WORDS | "$BIN" | tr -s ' \t\r\n' '\n' | grep . | grep -vx ok | tail -r 2>/dev/null || true)"
[ -n "$words" ] || words="$(echo WORDS | "$BIN" | tr -s ' \t\r\n' '\n' | grep . | grep -vx ok | tac)"
out="$(cat <<HDR
Forthlet: the words a fresh session has (forthlet with no files: the
embedded kernel image, before INCLUDE tuplet.fth or any library).
$(printf '%s\n' "$words" | wc -l | tr -d ' ') words, one per line, oldest first (WORDS lists them newest first).
Regenerate with scripts/words-txt.sh; scripts/test.sh checks it is current.

$words
HDR
)"
if [ "${1:-}" = --check ]; then
  diff <(printf '%s\n' "$out") "${ROOT_DIR}/docs/Forthlet-WORDS.txt" >/dev/null || {
    echo "docs/Forthlet-WORDS.txt is out of date: run scripts/words-txt.sh" >&2; exit 1; }
else
  printf '%s\n' "$out" > "${ROOT_DIR}/docs/Forthlet-WORDS.txt"
  echo "wrote docs/Forthlet-WORDS.txt"
fi
