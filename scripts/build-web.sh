#!/usr/bin/env bash
# build-web.sh -- build the live demo: forthlet-web for wasm32 into
# pages/forthlet.wasm. Serve it locally with, for example,
#   python -m http.server -d pages 8000     (from a uv venv)
# or any static file server; open http://localhost:8000/.
set -euo pipefail
cd "$(dirname "$0")/../forth"
rustup target list --installed | grep -qx wasm32-unknown-unknown || {
  echo "build-web: needs the wasm32-unknown-unknown target:" >&2
  echo "  rustup target add wasm32-unknown-unknown" >&2
  exit 1
}
cargo build -q --release --target wasm32-unknown-unknown -p forthlet-web
cp target/wasm32-unknown-unknown/release/forthlet_web.wasm ../pages/forthlet.wasm
# The Tuplet sources the examples show (examples.json "flt").
mkdir -p ../pages/flt
cp ../examples/*.flt ../pages/flt/
# The glyph aliases (pages/glyphs.js; the CLI and Emacs read the same file).
cp ../input/glyphs.tsv ../pages/glyphs.tsv
echo "build-web: pages/forthlet.wasm ($(wc -c <../pages/forthlet.wasm | tr -d ' ') bytes)"
