#!/usr/bin/env bash
# Regenerate the README's 2D source images (JuliaMono outlines, light and
# dark). Needs .venv with fonttools: uv venv && uv pip install fonttools
set -euo pipefail
cd "$(dirname "$0")/.."
render() { .venv/bin/python scripts/render-flt-svg.py "$@"; }
for theme in light dark; do
  render examples/power.flt "images/power-${theme}.svg" --theme "${theme}"
  render images/src/power-inline-forth.txt "images/power-inline-forth-${theme}.svg" --theme "${theme}"
done
