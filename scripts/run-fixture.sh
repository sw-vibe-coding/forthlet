#!/usr/bin/env bash
# run-fixture.sh FIXTURE -- run forthlet.fth (and, on the new Forth, the
# src/ modules that need it: the registry) and a fixture on the chosen
# host (FORTHLET_HOST=new|cor24; see scripts/forth-host.sh); print the
# Forth output.
set -euo pipefail
source "$(dirname "$0")/forth-host.sh"
fixture="${1:-"$FORTHLET_ROOT/fixtures/smoke.fth"}"
forth_run "$FORTHLET_ROOT/forthlet.fth" $(forth_modules) "$fixture"
