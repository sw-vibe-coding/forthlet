#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
FORTH_DIR="${FORTHLET_FORTH_DIR:-"${ROOT_DIR}/../sw-cor24-forth"}"

if [ ! -f "${FORTH_DIR}/forth.s" ]; then
  echo "error: missing sw-cor24-forth kernel at ${FORTH_DIR}/forth.s" >&2
  exit 1
fi

input="$(sed 's/$/\\n/' "${ROOT_DIR}/forthlet.fth" | tr -d '\n')FS\\n"

cor24-run --run "${FORTH_DIR}/forth.s" --terminal --echo --speed 0 -u "${input}"
