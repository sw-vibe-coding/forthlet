#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
FORTH_DIR="${FORTHLET_FORTH_DIR:-"${ROOT_DIR}/../sw-cor24-forth"}"
FIXTURE="${1:-"${ROOT_DIR}/fixtures/smoke.fth"}"
STEPS="${FORTHLET_STEPS:-90000000}"

if [ ! -f "${FORTH_DIR}/forth.s" ]; then
  echo "error: missing sw-cor24-forth kernel at ${FORTH_DIR}/forth.s" >&2
  exit 1
fi

if [ ! -f "${FIXTURE}" ]; then
  echo "error: missing fixture: ${FIXTURE}" >&2
  exit 1
fi

input="$(
  {
    sed 's/$/\\n/' "${ROOT_DIR}/forthlet.fth"
    sed 's/$/\\n/' "${FIXTURE}"
  } | tr -d '\n'
)"

cor24-run --run "${FORTH_DIR}/forth.s" --speed 0 -u "${input}" -n "${STEPS}"
