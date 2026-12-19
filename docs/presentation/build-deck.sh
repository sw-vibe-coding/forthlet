#!/usr/bin/env bash
# Rebuild the Forthlet talk deck: forthlet-talk.odp (LibreOffice Impress)
# and forthlet-talk.pdf (preview).  Needs python-pptx and LibreOffice;
# REFRESH_IMAGES=1 also re-renders the 2D-source PNGs from images/*.svg
# with Playwright (svg2png.js).
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
cd "$here"
if [[ "${REFRESH_IMAGES:-0}" == 1 ]]; then node svg2png.js; fi
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
python3 build-deck.py "$tmp/forthlet-talk.pptx"
soffice --headless --convert-to odp --outdir "$here" "$tmp/forthlet-talk.pptx" >/dev/null
soffice --headless --convert-to pdf --outdir "$here" "$here/forthlet-talk.odp" >/dev/null
echo "wrote $here/forthlet-talk.odp and forthlet-talk.pdf"
