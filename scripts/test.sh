#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "${ROOT_DIR}/scripts/forth-host.sh"
run_fixture() {
  local out
  out="$("${ROOT_DIR}/scripts/run-fixture.sh" "$1")" || {
    echo "FAIL: $1: the Forth run failed (see the message above)" >&2
    exit 1
  }
  printf '%s\n' "$out" | forth_words
}

# new_only NAME -- true on the new Forth; on another host, say the check
# is skipped (and why) instead of passing it silently.
new_only() {
  if [ "${FORTHLET_HOST:-new}" = new ]; then return 0; fi
  echo "SKIP ($FORTHLET_HOST): $1: needs src/registry.fth (CREATE/DOES>)"
  return 1
}

check_fixture() {
  local name="$1"
  local fixture="$2"
  local expected="$3"
  local output
  output="$(run_fixture "${fixture}")"
  if [ "${output}" != "${expected}" ]; then
    echo "FAIL: ${name}"
    echo "expected: ${expected}"
    echo "got:      ${output}"
    exit 1
  fi
  echo "PASS: ${name}"
}

check_fixture "forthlet smoke" \
  "${ROOT_DIR}/fixtures/smoke.fth" \
  "Forthlet REPL ready tuplet>"

check_fixture "forthlet lex power" \
  "${ROOT_DIR}/fixtures/lex-power.fth" \
  "S I Power ( I n : I Z , I e : I Z ) RA ( I p : I Z ) LA N 1 RA I iff I e > N 0 I loop I e I times I n ( S ) RA I end"

check_fixture "forthlet lex inline forth" \
  "${ROOT_DIR}/fixtures/lex-inline-forth.fth" \
  "I x LA I forth FTH ⟦ {i} DUP * ⟧ FTH [[ 2 ]] STR \"a \"\"b\"\"\" I end"

check_fixture "forthlet lex bad" \
  "${ROOT_DIR}/fixtures/lex-bad.fth" \
  "E 64"

check_fixture "forthlet lex typed var glyph" \
  "${ROOT_DIR}/fixtures/lex-typed-var-glyph.fth" \
  "S I var : I Z"

check_fixture "forthlet lex typed var Int alias" \
  "${ROOT_DIR}/fixtures/lex-typed-var-int-alias.fth" \
  "S I var : I Int"

check_fixture "forthlet lex mint alias" \
  "${ROOT_DIR}/fixtures/lex-mint-alias.fth" \
  "S I var : I Int"

check_fixture "forthlet lex question suffix" \
  "${ROOT_DIR}/fixtures/lex-question-suffix.fth" \
  "S I plot ( I x I y I color I transparency ) RA ( I success? )"

check_fixture "forthlet lex arity name" \
  "${ROOT_DIR}/fixtures/lex-arity-name.fth" \
  "S I coord2 RA ( I x , I y )"

check_fixture "forthlet lex unsupported glyph" \
  "${ROOT_DIR}/fixtures/lex-unsupported-glyph.fth" \
  "E 195 E 182"

check_fixture "forthlet lex row and column" \
  "${ROOT_DIR}/fixtures/lex-rowcol.fth" \
  "1:1 S 1:3 I var 1:6 : 1:8 I Z 2:3 I x 2:5 LA 2:8 N 3"

if ! cmp -s "${ROOT_DIR}/fixtures/spans-power.fth" \
  <("${ROOT_DIR}/scripts/flt-fixture.sh" "${ROOT_DIR}/examples/power.flt" 'DUP END~ OVER - SPANS'); then
  echo "FAIL: fixtures/spans-power.fth is stale; regenerate it with scripts/flt-fixture.sh"
  exit 1
fi
echo "PASS: forthlet spans fixture matches examples/power.flt"

# forthlet.fth is shared with sw-cor24-forth, whose \ comment ends at any
# byte whose low 7 bits are a newline (as in the rail glyph): keep it ASCII.
if perl -ne 'exit 1 if /[^\x00-\x7f]/' "${ROOT_DIR}/forthlet.fth" "${ROOT_DIR}/host/cor24.fth" $(cd "${ROOT_DIR}" && source scripts/forth-host.sh && FORTHLET_ROOT="${ROOT_DIR}" forth_core forthlet.fth); then
  echo "PASS: forthlet.fth and its src/ modules are ASCII (sw-cor24-forth reads them)"
else
  echo "FAIL: forthlet.fth has non-ASCII bytes; COR24 would misread them"; exit 1
fi

# Glyph aliases (input/glyphs.tsv): the Espanso file is generated from the
# table; the browser and Emacs expanders must type every example back.
# (The CLI's own checks are in cargo test.)
scripts/gen-espanso.sh --check >/dev/null || { echo "FAIL: input/espanso/forthlet.yml is stale; run scripts/gen-espanso.sh"; exit 1; }
echo "PASS: glyph aliases: Espanso match file is current"
if command -v node >/dev/null; then
  forth_new_bin >/dev/null
  node "${ROOT_DIR}/pages/glyphs.test.mjs" >/dev/null || { echo "FAIL: pages/glyphs.js"; exit 1; }
  echo "PASS: glyph aliases: browser expander types every example"
  node "${ROOT_DIR}/pages/transport.test.mjs" >/dev/null || { echo "FAIL: pages/tauri-transport.js"; exit 1; }
  echo "PASS: desktop transport: the Tauri transport speaks the worker's protocol"
else
  echo "SKIP: glyph aliases: browser expander (no node)"
fi
EMACS="${EMACS:-$(command -v emacs || echo /Applications/Emacs.app/Contents/MacOS/Emacs)}"
if [ -x "$EMACS" ]; then
  "$EMACS" --batch -l "${ROOT_DIR}/input/forthlet-glyphs-test.el" >/dev/null 2>&1 || { echo "FAIL: input/forthlet-glyphs.el"; exit 1; }
  echo "PASS: glyph aliases: Emacs mode types every example"
  "$EMACS" --batch -l "${ROOT_DIR}/input/forthlet-inferior-test.el" >/dev/null 2>&1 || { echo "FAIL: input/forthlet-inferior.el (run: $EMACS --batch -l input/forthlet-inferior-test.el)"; exit 1; }
  echo "PASS: Emacs inferior forthlet: C-c C-c compiles, PERR jumps to the cell"
else
  echo "SKIP: glyph aliases: Emacs mode (no emacs)"
  echo "SKIP: Emacs inferior forthlet (no emacs)"
fi

check_fixture "forthlet spans power (Forth, from bytes)" \
  "${ROOT_DIR}/fixtures/spans-power.fth" \
  "$("${ROOT_DIR}/scripts/token-spans.sh" "${ROOT_DIR}/examples/power.flt" | forth_words)"

new_only "forthlet parse power" && check_fixture "forthlet parse power" \
  "${ROOT_DIR}/fixtures/parse-power.fth" \
  "REG Power 2 n e 1 p"

new_only "forthlet parse bad signature" && check_fixture "forthlet parse bad signature" \
  "${ROOT_DIR}/fixtures/parse-bad-signature.fth" \
  "PERR SIG 1:24"

new_only "forthlet parse typed var Z" && check_fixture "forthlet parse typed var Z" \
  "${ROOT_DIR}/fixtures/parse-typed-var-z.fth" \
  "REG var VAR 0 1 TYPE Z HOST CELL"

new_only "forthlet parse typed var Int" && check_fixture "forthlet parse typed var Int" \
  "${ROOT_DIR}/fixtures/parse-typed-var-int.fth" \
  "REG var VAR 0 1 TYPE Z HOST CELL"

new_only "forthlet parse typed var glyph" && check_fixture "forthlet parse typed var glyph" \
  "${ROOT_DIR}/fixtures/parse-typed-var-glyph.fth" \
  "REG var VAR 0 1 TYPE Z HOST CELL"

new_only "forthlet parse typed var bad" && check_fixture "forthlet parse typed var bad" \
  "${ROOT_DIR}/fixtures/parse-typed-var-bad.fth" \
  "PERR VAR 1:7"

new_only "forthlet parse tuple var declaration" && check_fixture "forthlet parse tuple var declaration" \
  "${ROOT_DIR}/fixtures/parse-tuple-var-decl.fth" \
  "REG coord2 TVAR 0 2 FIELDS x y HOST TUPLE"

new_only "forthlet parse tuple var assignment" && check_fixture "forthlet parse tuple var assignment" \
  "${ROOT_DIR}/fixtures/parse-tuple-var-assign.fth" \
  "REG coord2 TVAR 0 2 FIELDS x y HOST TUPLE SET coord2 2 3 9"

new_only "forthlet parse tuple var initialized" && check_fixture "forthlet parse tuple var initialized" \
  "${ROOT_DIR}/fixtures/parse-tuple-var-init.fth" \
  "REG coord2 TVAR 0 2 FIELDS x y HOST TUPLE SET coord2 2 3 9"

new_only "forthlet parse tuple var bad" && check_fixture "forthlet parse tuple var bad" \
  "${ROOT_DIR}/fixtures/parse-tuple-var-bad.fth" \
  "PERR TVAR 1:end"

check_fixture "forthlet operator max" \
  "${ROOT_DIR}/fixtures/run-op-max.fth" \
  "9"

check_fixture "forthlet operator max2" \
  "${ROOT_DIR}/fixtures/run-op-max2.fth" \
  "9 3"

check_fixture "forthlet operator min2" \
  "${ROOT_DIR}/fixtures/run-op-min2.fth" \
  "3 9"

check_fixture "forthlet operator div" \
  "${ROOT_DIR}/fixtures/run-op-div.fth" \
  "2"

check_fixture "forthlet operator div2" \
  "${ROOT_DIR}/fixtures/run-op-div2.fth" \
  "2 1"

check_fixture "forthlet flow copy left" \
  "${ROOT_DIR}/fixtures/flow-copy-left.fth" \
  "1"

check_fixture "forthlet flow copy right" \
  "${ROOT_DIR}/fixtures/flow-copy-right.fth" \
  "1"

check_fixture "forthlet flow pipe left" \
  "${ROOT_DIR}/fixtures/flow-pipe-left.fth" \
  "2"

check_fixture "forthlet flow pipe right" \
  "${ROOT_DIR}/fixtures/flow-pipe-right.fth" \
  "2"

check_fixture "forthlet flow combo plus" \
  "${ROOT_DIR}/fixtures/flow-combo-plus.fth" \
  "3"

check_fixture "forthlet flow combo op left" \
  "${ROOT_DIR}/fixtures/flow-combo-op-left.fth" \
  "4"

check_fixture "forthlet flow combo op right" \
  "${ROOT_DIR}/fixtures/flow-combo-op-right.fth" \
  "4"

check_fixture "forthlet flow combo unary" \
  "${ROOT_DIR}/fixtures/flow-combo-unary.fth" \
  "5"

check_fixture "forthlet approx predicate parse" \
  "${ROOT_DIR}/fixtures/approx-predicate-parse.fth" \
  "APPROX 1"

check_fixture "forthlet approx if true" \
  "${ROOT_DIR}/fixtures/approx-if-true.fth" \
  "BRANCH X"

check_fixture "forthlet approx if false" \
  "${ROOT_DIR}/fixtures/approx-if-false.fth" \
  "BRANCH Y"

check_fixture "forthlet approx if near (computed)" \
  "${ROOT_DIR}/fixtures/approx-if-near.fth" \
  "BRANCH near"

check_fixture "forthlet approx if far (computed)" \
  "${ROOT_DIR}/fixtures/approx-if-far.fth" \
  "BRANCH far"

check_fixture "forthlet approx predicate of the wrong shape" \
  "${ROOT_DIR}/fixtures/approx-predicate-bad.fth" \
  "APPROX 0"

new_only "forthlet registry multiply primitive" && check_fixture "forthlet registry multiply primitive" \
  "${ROOT_DIR}/fixtures/registry-mul.fth" \
  "PREG * 2 1 PRIM *"

new_only "forthlet registry calls and variables" && check_fixture "forthlet registry calls and variables" \
  "${ROOT_DIR}/fixtures/registry-call.fth" \
  "1024 42 5 3 4 0 2 1 0"

new_only "forthlet registry table core" && check_fixture "forthlet registry table core" \
  "${ROOT_DIR}/fixtures/registry-table.fth" \
  "PREG * PRIM 2 1 HOST * PREG Power VERB 2 1 HOST PWR PREG var VAR 0 1 HOST CELL PREG coord2 TVAR 0 2 HOST TUPLE"

check_fixture "forthlet run power 2 8" \
  "${ROOT_DIR}/fixtures/run-power-2-8.fth" \
  "256 0"

check_fixture "forthlet run power 3 4" \
  "${ROOT_DIR}/fixtures/run-power-3-4.fth" \
  "81 0"

check_fixture "forthlet power precondition error" \
  "${ROOT_DIR}/fixtures/run-power-5-0-precondition.fth" \
  "error: precondition failed: e > 0 0"

check_fixture "forthlet power arity error" \
  "${ROOT_DIR}/fixtures/run-power-arity-error.fth" \
  "error: arity mismatch: Power expects 2 inputs, got 1 0"

check_fixture "forthlet power unknown word" \
  "${ROOT_DIR}/fixtures/run-power-unknown-word.fth" \
  "error: unknown word: Powr 0"

new_only "forthlet repl power session" && check_fixture "forthlet repl power session" \
  "${ROOT_DIR}/fixtures/repl-power-session.fth" \
  "Forthlet REPL ready tuplet> REG Power 2 n e 1 p 256 0 81 0 error: precondition failed: e > 0 0 256 0"

check_command() {
  local name="$1"
  local expected="$2"
  shift 2
  local output
  output="$("$@")"
  if [ "${output}" != "${expected}" ]; then
    echo "FAIL: ${name}"
    echo "expected: ${expected}"
    echo "got:      ${output}"
    exit 1
  fi
  echo "PASS: ${name}"
}

check_command_failure() {
  local name="$1"
  local expected="$2"
  shift 2
  local output
  local status
  set +e
  output="$("$@" 2>&1)"
  status=$?
  set -e
  if [ "${status}" -eq 0 ]; then
    echo "FAIL: ${name}"
    echo "expected failure: ${expected}"
    echo "got success:      ${output}"
    exit 1
  fi
  if [ "${output}" != "${expected}" ]; then
    echo "FAIL: ${name}"
    echo "expected: ${expected}"
    echo "got:      ${output}"
    exit 1
  fi
  echo "PASS: ${name}"
}

check_parse_missing_token() {
  local name="$1"
  local source="$2"
  local demo="$3"
  local token="$4"
  local expected="$5"
  local temp
  temp="$(mktemp)"
  awk -v token="${token}" 'index($0, token) == 0 { print }' "${source}" > "${temp}"
  if ! check_command_failure "${name}" \
    "${expected}" \
    "${ROOT_DIR}/scripts/parse-flt-demo.sh" "${temp}" "${demo}"; then
    rm -f "${temp}"
    exit 1
  fi
  rm -f "${temp}"
}

check_plot_moved_declaration_row() {
  local temp
  temp="$(mktemp)"
  sed -n '1,2p' "${ROOT_DIR}/examples/plot-splicing.flt" > "${temp}"
  sed -n '4p' "${ROOT_DIR}/examples/plot-splicing.flt" >> "${temp}"
  sed -n '3p' "${ROOT_DIR}/examples/plot-splicing.flt" >> "${temp}"
  sed -n '5,9p' "${ROOT_DIR}/examples/plot-splicing.flt" >> "${temp}"
  if ! check_command_failure "forthlet flt parse plot moved declaration row" \
    "PLOT-SIG plot 4 1 x y color transparency success?
PERR PLOT 3:10" \
    "${ROOT_DIR}/scripts/parse-flt-demo.sh" "${temp}" plot-splicing; then
    rm -f "${temp}"
    exit 1
  fi
  rm -f "${temp}"
}

check_plot_moved_call_row() {
  local temp
  temp="$(mktemp)"
  sed -n '1,7p' "${ROOT_DIR}/examples/plot-splicing.flt" > "${temp}"
  sed -n '9p' "${ROOT_DIR}/examples/plot-splicing.flt" >> "${temp}"
  sed -n '8p' "${ROOT_DIR}/examples/plot-splicing.flt" >> "${temp}"
  if ! check_command_failure "forthlet flt parse plot moved call row" \
    "PLOT-SIG plot 4 1 x y color transparency success?
PLOT-CALL coord2 source 3 values 4
PERR PLOT 8:10" \
    "${ROOT_DIR}/scripts/parse-flt-demo.sh" "${temp}" plot-splicing; then
    rm -f "${temp}"
    exit 1
  fi
  rm -f "${temp}"
}

check_tuple_operators_moved_tuple_output_row() {
  local temp
  temp="$(mktemp)"
  sed -n '1p' "${ROOT_DIR}/examples/tuple-operators.flt" > "${temp}"
  sed -n '3p' "${ROOT_DIR}/examples/tuple-operators.flt" >> "${temp}"
  sed -n '2p' "${ROOT_DIR}/examples/tuple-operators.flt" >> "${temp}"
  sed -n '4,6p' "${ROOT_DIR}/examples/tuple-operators.flt" >> "${temp}"
  if ! check_command_failure "forthlet flt parse tuple operators moved tuple-output row" \
    "OP max 2 1 largest a b
PERR OP 2:9" \
    "${ROOT_DIR}/scripts/parse-flt-demo.sh" "${temp}" tuple-operators; then
    rm -f "${temp}"
    exit 1
  fi
  rm -f "${temp}"
}

check_tuple_operators_moved_quotient_row() {
  local temp
  temp="$(mktemp)"
  sed -n '1,4p' "${ROOT_DIR}/examples/tuple-operators.flt" > "${temp}"
  sed -n '6p' "${ROOT_DIR}/examples/tuple-operators.flt" >> "${temp}"
  sed -n '5p' "${ROOT_DIR}/examples/tuple-operators.flt" >> "${temp}"
  if ! check_command_failure "forthlet flt parse tuple operators moved quotient row" \
    "OP max 2 1 largest a b
OP max2 2 2 q r a b
OP min2 2 2 a b a b
PERR OP 5:9" \
    "${ROOT_DIR}/scripts/parse-flt-demo.sh" "${temp}" tuple-operators; then
    rm -f "${temp}"
    exit 1
  fi
  rm -f "${temp}"
}

check_flow_moved_compound_assignment_row() {
  local temp
  temp="$(mktemp)"
  sed -n '1,7p' "${ROOT_DIR}/examples/flow-notation.flt" > "${temp}"
  sed -n '9p' "${ROOT_DIR}/examples/flow-notation.flt" >> "${temp}"
  sed -n '8p' "${ROOT_DIR}/examples/flow-notation.flt" >> "${temp}"
  sed -n '10p' "${ROOT_DIR}/examples/flow-notation.flt" >> "${temp}"
  if ! check_command_failure "forthlet flt parse flow moved compound assignment row" \
    "FLOW copy-left a b
FLOW copy-right b a
FLOW pipe-left verb data
FLOW pipe-right data verb
FLOW combo-plus var 5
FLOW combo-op-right b op a
PERR FLOW 8:9" \
    "${ROOT_DIR}/scripts/parse-flt-demo.sh" "${temp}" flow-notation; then
    rm -f "${temp}"
    exit 1
  fi
  rm -f "${temp}"
}

check_approx_else_before_branch() {
  local temp
  temp="$(mktemp)"
  # else where the then-branch belongs: rows 1, 3, 2, then 4 on
  sed -n '1p' "${ROOT_DIR}/examples/approx-predicate.flt" > "${temp}"
  sed -n '3p' "${ROOT_DIR}/examples/approx-predicate.flt" >> "${temp}"
  sed -n '2p' "${ROOT_DIR}/examples/approx-predicate.flt" >> "${temp}"
  sed -n '4p' "${ROOT_DIR}/examples/approx-predicate.flt" >> "${temp}"
  sed -n '5,16p' "${ROOT_DIR}/examples/approx-predicate.flt" >> "${temp}"
  if ! check_command_failure "forthlet flt parse approx else before its branch" \
    "PERR APPROX 2:9" \
    "${ROOT_DIR}/scripts/parse-flt-demo.sh" "${temp}" approx-predicate; then
    rm -f "${temp}"
    exit 1
  fi
  rm -f "${temp}"
}

# Arity and splicing checks from .flt input, driven by registry shapes
# (src/checker.fth CHECK-FLT; scripts/check-flt.sh).
if new_only "forthlet registry checker"; then
  check_command "forthlet tuple arity ok" "OK ARITY expected 2 actual 2" \
    "${ROOT_DIR}/scripts/check-flt.sh" "${ROOT_DIR}/fixtures/check-tuple-arity-ok.flt"
  check_command_failure "forthlet tuple arity too few targets" "error: arity mismatch: expected 1 actual 2" \
    "${ROOT_DIR}/scripts/check-flt.sh" "${ROOT_DIR}/fixtures/check-tuple-arity-too-few-targets.flt"
  check_command_failure "forthlet tuple arity too many targets" "error: arity mismatch: expected 2 actual 1" \
    "${ROOT_DIR}/scripts/check-flt.sh" "${ROOT_DIR}/fixtures/check-tuple-arity-too-many-targets.flt"
  check_command "forthlet plot splice coord2" "CALL plot source 3 values 4 inputs 4" \
    "${ROOT_DIR}/scripts/check-flt.sh" "${ROOT_DIR}/fixtures/check-plot-splice-coord2.flt"
  check_command "forthlet plot splice point4" "CALL plot source 1 values 4 inputs 4" \
    "${ROOT_DIR}/scripts/check-flt.sh" "${ROOT_DIR}/fixtures/check-plot-splice-point4.flt"
  check_command_failure "forthlet splice errors" "error: arity mismatch: expected 2 actual 3
error: arity mismatch: plot expects 4 inputs, got 5
error: unknown word: nope" \
    "${ROOT_DIR}/scripts/check-flt.sh" "${ROOT_DIR}/fixtures/check-splice-errors.flt"
fi

new_only "forthlet recognize mint-anchor power split row 3" && check_command "forthlet recognize mint-anchor power split row 3" \
  "MINT-ANCHOR row 3" \
  "${ROOT_DIR}/scripts/parse-flt.sh" "${ROOT_DIR}/examples/power.flt" "3 MINT-ANCHOR"

new_only "forthlet recognize mint-anchor typed-var split row 2" && check_command "forthlet recognize mint-anchor typed-var split row 2" \
  "MINT-ANCHOR row 2" \
  "${ROOT_DIR}/scripts/parse-flt.sh" "${ROOT_DIR}/examples/typed-var.flt" "2 MINT-ANCHOR"

new_only "forthlet recognize mint-anchor typed-var split row 3" && check_command "forthlet recognize mint-anchor typed-var split row 3" \
  "MINT-ANCHOR row 3" \
  "${ROOT_DIR}/scripts/parse-flt.sh" "${ROOT_DIR}/examples/typed-var.flt" "3 MINT-ANCHOR"

new_only "forthlet recognize mint-anchor tuple-var fused row 1" && check_command "forthlet recognize mint-anchor tuple-var fused row 1" \
  "MINT-ANCHOR row 1" \
  "${ROOT_DIR}/scripts/parse-flt.sh" "${ROOT_DIR}/examples/tuple-var.flt" "1 MINT-ANCHOR"

new_only "forthlet recognize mint-anchor plot-splicing fused row 3" && check_command "forthlet recognize mint-anchor plot-splicing fused row 3" \
  "MINT-ANCHOR row 3" \
  "${ROOT_DIR}/scripts/parse-flt.sh" "${ROOT_DIR}/examples/plot-splicing.flt" "3 MINT-ANCHOR"

new_only "forthlet recognize mint-anchor plot-splicing fused row 7" && check_command "forthlet recognize mint-anchor plot-splicing fused row 7" \
  "MINT-ANCHOR row 7" \
  "${ROOT_DIR}/scripts/parse-flt.sh" "${ROOT_DIR}/examples/plot-splicing.flt" "7 MINT-ANCHOR"

new_only "forthlet recognize mint-anchor power row 1 negative" && check_command_failure "forthlet recognize mint-anchor power row 1 negative" \
  "PERR MINT-ANCHOR" \
  "${ROOT_DIR}/scripts/parse-flt.sh" "${ROOT_DIR}/examples/power.flt" "1 MINT-ANCHOR"

new_only "forthlet recognize mint-anchor tuple-var row 2 negative" && check_command_failure "forthlet recognize mint-anchor tuple-var row 2 negative" \
  "PERR MINT-ANCHOR" \
  "${ROOT_DIR}/scripts/parse-flt.sh" "${ROOT_DIR}/examples/tuple-var.flt" "2 MINT-ANCHOR"

new_only "forthlet recognize mint-anchor plot-splicing row 1 negative" && check_command_failure "forthlet recognize mint-anchor plot-splicing row 1 negative" \
  "PERR MINT-ANCHOR" \
  "${ROOT_DIR}/scripts/parse-flt.sh" "${ROOT_DIR}/examples/plot-splicing.flt" "1 MINT-ANCHOR"

check_command "forthlet flt power 2 8" \
  "256" \
  "${ROOT_DIR}/scripts/run-flt.sh" "${ROOT_DIR}/examples/power.flt" "Power(2, 8)"

check_command "forthlet flt power 5 0" \
  "error: precondition failed: e > 0" \
  "${ROOT_DIR}/scripts/run-flt.sh" "${ROOT_DIR}/examples/power.flt" "Power(5, 0)"

new_only "forthlet compile power 2 10" && check_command "forthlet compile power 2 10" \
  "1024" \
  "${ROOT_DIR}/scripts/run-flt.sh" "${ROOT_DIR}/examples/power.flt" "Power(2, 10)"

new_only "forthlet compile power arity" && check_command "forthlet compile power arity" \
  "error: arity mismatch: Power expects 2 inputs, got 1" \
  "${ROOT_DIR}/scripts/run-flt.sh" "${ROOT_DIR}/examples/power.flt" "Power(3)"

new_only "forthlet compile unknown verb" && check_command "forthlet compile unknown verb" \
  "error: unknown word: Powr" \
  "${ROOT_DIR}/scripts/run-flt.sh" "${ROOT_DIR}/examples/power.flt" "Powr(2, 8)"

# tools.fth (INCLUDE on demand): return-stack pairs, WITHIN, U<, and the
# WORDS filters.
new_only "tools" && check_command "tools.fth: 2>R 2R@ 2R> WITHIN U< WORDS-LIKE" \
  "2 1 2 1 -1 0 0 -1 0 WITHIN" \
  bash -c "printf 'INCLUDE tools.fth\\n: T1 1 2 2>R 2R@ . . 2R> . . ; T1\\n5 1 10 WITHIN . 10 1 10 WITHIN . -1 1 10 WITHIN .\\n1 -1 U< . -1 1 U< .\\nWORDS-LIKE WITHIN\\n' | '${ROOT_DIR}'/forth/target/debug/forthlet 2>&1 | (source '${ROOT_DIR}'/scripts/forth-host.sh; forth_words)"

# Life (examples/life.flt): top-level gen storage, Pattern! and Stencil!
# (block rows), the board after 0 and 4 generations.
if new_only "life"; then
  if ! (cd "${ROOT_DIR}" && forth/target/debug/forthlet -e "INCLUDE tuplet.fth" -e "FLT examples/life.flt TUPLET" -e BYE </dev/null 2>&1) | cmp -s - "${ROOT_DIR}/fixtures/life.out"; then
    echo "FAIL: life (fixtures/life.out)"; exit 1
  fi
  echo "PASS: life: patterns drawn, 4 generations"
fi

# APL (examples/apl.flt on forth/lib/apl.fth): every verb, operator,
# axis form and error in examples/apl-demo.txt, against apl-demo.out.
new_only "apl" && { bash "${ROOT_DIR}/scripts/apl-demo.sh" >/dev/null || { echo "FAIL: apl demo (scripts/apl-demo.sh)"; exit 1; }; echo "PASS: apl: rank, axes, operators, trains, Life the APL way"; }
new_only "startup words" && { bash "${ROOT_DIR}/scripts/words-txt.sh" --check || { echo "FAIL: docs/Forthlet-WORDS.txt is out of date (run scripts/words-txt.sh)"; exit 1; }; echo "PASS: startup words: docs/Forthlet-WORDS.txt is current"; }

if new_only "forthlet stages power"; then
  if ! (cd "${ROOT_DIR}" && forth/target/debug/forthlet --stages examples/power.flt </dev/null 2>&1) | cmp -s - "${ROOT_DIR}/fixtures/stages-power.out"; then
    echo "FAIL: forthlet stages power (fixtures/stages-power.out)"; exit 1
  fi
  echo "PASS: forthlet stages power"
fi

for f in factorial triangle clamp abs gcd near; do
  if new_only "forthlet stages $f"; then
    if ! (cd "${ROOT_DIR}" && forth/target/debug/forthlet --stages examples/$f.flt </dev/null 2>&1) | cmp -s - "${ROOT_DIR}/fixtures/stages-$f.out"; then
      echo "FAIL: forthlet stages $f (fixtures/stages-$f.out)"; exit 1
    fi
    echo "PASS: forthlet stages $f"
  fi
done

check_gallery_call() {
  if new_only "forthlet compile $1 $2"; then
    check_command "forthlet compile $1 $2" "$3" \
      "${ROOT_DIR}/scripts/run-flt.sh" "${ROOT_DIR}/examples/$1.flt" "$2"
  fi
}
check_gallery_call factorial "Factorial(5)" "120"
check_gallery_call factorial "Factorial(-1)" "error: precondition failed: n >= 0"
check_gallery_call triangle "Triangle(10)" "55"
check_gallery_call clamp "Clamp(-3, 0, 10)" "0"
check_gallery_call clamp "Clamp(15, 0, 10)" "10"
check_gallery_call abs "Abs(-9)" "9"
check_gallery_call gcd "Gcd(48, 36)" "12"
check_gallery_call near "Near(100, 102, 5)" "-1"
check_gallery_call near "Near(100, 120, 5)" "0"

for f in inline-forth sum-squares collatz; do
  if new_only "forthlet stages $f"; then
    if [ "$f" = inline-forth ]; then
      if ! (cd "${ROOT_DIR}" && forth/target/debug/forthlet --stages examples/$f.flt </dev/null 2>&1) | cmp -s - "${ROOT_DIR}/fixtures/stages-inline-forth.out"; then
        echo "FAIL: forthlet stages inline-forth (fixtures/stages-inline-forth.out)"; exit 1
      fi
    elif (cd "${ROOT_DIR}" && forth/target/debug/forthlet --stages examples/$f.flt </dev/null 2>&1) | grep -q PERR; then
      echo "FAIL: forthlet stages $f reports PERR"; exit 1
    fi
    echo "PASS: forthlet stages $f"
  fi
done
new_only "forthlet inline forth calls" && check_fixture "forthlet inline forth calls" \
  "${ROOT_DIR}/fixtures/inline-forth-calls.fth" \
  "49 42 42 3 2 14 8 111 4 9 2 8 25 2 3"
new_only "forthlet inline forth wrong effect" && check_fixture "forthlet inline forth wrong effect" \
  "${ROOT_DIR}/fixtures/inline-forth-wrong.fth" \
  "error: stack effect: SumSquares 5:50 forth left 2, expected 1 42 6"
check_gallery_call sum-squares "SumSquares(10)" "385"

if new_only "forthlet stages vectors"; then
  if ! (cd "${ROOT_DIR}" && forth/target/debug/forthlet --stages examples/vectors.flt </dev/null 2>&1) | cmp -s - "${ROOT_DIR}/fixtures/stages-vectors.out"; then
    echo "FAIL: forthlet stages vectors (fixtures/stages-vectors.out)"; exit 1
  fi
  echo "PASS: forthlet stages vectors"
fi
new_only "forthlet vectors calls" && check_fixture "forthlet vectors calls" \
  "${ROOT_DIR}/fixtures/vectors-calls.fth" \
  "11 22 11 22 6 18 2 8 3 2 22 11 22 11 22 11 5 -2 5 -2 18 9 2 3 2 3 0"
new_only "forthlet vectors wrong" && check_fixture "forthlet vectors wrong" \
  "${ROOT_DIR}/fixtures/vectors-wrong.fth" \
  "error: arity mismatch: V+ expects 4 inputs, got 2 6 18 error: stack effect: V+bad 6:54 forth left 3, expected 2 42 0"
check_gallery_call collatz "Collatz(27)" "111"

new_only "forthlet editor compile path" && check_command "forthlet editor compile path" \
  "1024 PERR RAIL 4:41 PERR RAIL 1:41" \
  bash -c "'${ROOT_DIR}'/scripts/run-fixture.sh '${ROOT_DIR}'/fixtures/editor-compile.fth | grep -E '^(1024|PERR)' | tr -s ' \\n' '  ' | sed 's/ $//'"

new_only "forthlet recompile repoints the registry" && check_command "forthlet recompile repoints the registry" \
  "8 64 0" \
  bash -c "cd '${ROOT_DIR}' && scripts/run-fixture.sh fixtures/compile-recompile.fth | (source scripts/forth-host.sh; forth_words)"

check_command "forthlet flt shape power" \
  "SHAPE power OK" \
  "${ROOT_DIR}/scripts/check-flt-shape.sh" "${ROOT_DIR}/examples/power.flt" power

check_command "forthlet flt shape typed var" \
  "SHAPE typed-var OK" \
  "${ROOT_DIR}/scripts/check-flt-shape.sh" "${ROOT_DIR}/examples/typed-var.flt" typed-var

check_command "forthlet flt shape tuple var" \
  "SHAPE tuple-var OK" \
  "${ROOT_DIR}/scripts/check-flt-shape.sh" "${ROOT_DIR}/examples/tuple-var.flt" tuple-var

check_command "forthlet flt shape tuple operators" \
  "SHAPE tuple-operators OK" \
  "${ROOT_DIR}/scripts/check-flt-shape.sh" "${ROOT_DIR}/examples/tuple-operators.flt" tuple-operators

check_command "forthlet flt shape plot splicing" \
  "SHAPE plot-splicing OK" \
  "${ROOT_DIR}/scripts/check-flt-shape.sh" "${ROOT_DIR}/examples/plot-splicing.flt" plot-splicing

check_command "forthlet flt shape flow notation" \
  "SHAPE flow-notation OK" \
  "${ROOT_DIR}/scripts/check-flt-shape.sh" "${ROOT_DIR}/examples/flow-notation.flt" flow-notation

check_command "forthlet flt shape approx predicate" \
  "SHAPE approx-predicate OK" \
  "${ROOT_DIR}/scripts/check-flt-shape.sh" "${ROOT_DIR}/examples/approx-predicate.flt" approx-predicate

check_command "forthlet token spans power" \
  "1:41 ╭
2:41 ┊
2:43 1
2:45 ⟶
3:6 ▪
3:8 Power
3:14 ⎛nːℤ
3:20 eːℤ⎠
3:25 ───‣
3:30 ⎛pːℤ⎠
3:37 ⟵
3:41 ┊
3:43 loop
3:48 e
3:50 times
3:60 iff
3:64 e
3:66 is
3:69 positive
4:41 ┊
4:46 n
4:48 ❪×❫⟶
5:41 ╰" \
  "${ROOT_DIR}/scripts/token-spans.sh" "${ROOT_DIR}/examples/power.flt"

check_command "forthlet token spans tuple var" \
  "1:9 ▪coord₂
1:17 ───‣
1:22 ⎛x
1:25 y⎠
2:10 coord₂
2:17 ⟵
2:19 3
2:21 ,
2:23 9
3:9 a
3:11 ,
3:13 b
3:15 ⟵
3:17 coord₂" \
  "${ROOT_DIR}/scripts/token-spans.sh" "${ROOT_DIR}/examples/tuple-var.flt"

check_command "forthlet token spans flow notation" \
  "1:9 a
1:11 ⟵
1:13 b
2:9 b
2:11 ⟶
2:13 a
4:9 verb
4:14 ⊲
4:16 data
5:9 data
5:14 ⊳
5:16 verb
7:9 var
7:13 ⟵❪+❫
7:18 5
8:9 a
8:11 ⟵❪§❫
8:16 b
9:9 b
9:11 ❪§❫⟶
9:16 a
10:9 a
10:11 ⟵❪❢❫" \
  "${ROOT_DIR}/scripts/token-spans.sh" "${ROOT_DIR}/examples/flow-notation.flt"

check_command "forthlet token spans approx predicate" \
  "1:9 if
1:12 α
1:14 ≈
1:16 β
1:18 ±
1:20 ρ
1:22 %
1:24 then
2:11 X
3:9 else
4:11 Y
6:9 a
6:11 ≈
6:13 b
6:15 ±
6:17 p
6:19 %
8:9 if
8:12 100
8:16 ≈
8:18 102
8:22 ±
8:24 5
8:26 %
8:28 then
9:11 X
10:9 else
11:11 Y
13:9 if
13:12 100
13:16 ≈
13:18 120
13:22 ±
13:24 5
13:26 %
13:28 then
14:11 X
15:9 else
16:11 Y" \
  "${ROOT_DIR}/scripts/token-spans.sh" "${ROOT_DIR}/examples/approx-predicate.flt"

new_only "forthlet flt parse power" && check_command "forthlet flt parse power" \
  "REG Power 2 n e 1 p
RAIL 41 1 5" \
  "${ROOT_DIR}/scripts/parse-flt.sh" "${ROOT_DIR}/examples/power.flt"

new_only "forthlet flt parse typed var" && check_command "forthlet flt parse typed var" \
  "REG var VAR 0 1 TYPE Z HOST CELL
REG var VAR 0 1 TYPE Z HOST CELL" \
  "${ROOT_DIR}/scripts/parse-flt.sh" "${ROOT_DIR}/examples/typed-var.flt"

new_only "forthlet flt parse tuple var" && check_command "forthlet flt parse tuple var" \
  "REG coord2 TVAR 0 2 FIELDS x y HOST TUPLE
SET coord2 2 3 9
GET coord2 2 a b" \
  "${ROOT_DIR}/scripts/parse-flt.sh" "${ROOT_DIR}/examples/tuple-var.flt"

check_command "forthlet flt parse tuple operators" \
  "OP max 2 1 largest a b
OP max2 2 2 q r a b
OP min2 2 2 a b a b
OP div 2 1 quotient a b
OP div2 2 2 integer fractional a b" \
  "${ROOT_DIR}/scripts/parse-flt-demo.sh" "${ROOT_DIR}/examples/tuple-operators.flt" tuple-operators

check_command "forthlet flt parse plot splicing" \
  "PLOT-SIG plot 4 1 x y color transparency success?
PLOT-CALL coord2 source 3 values 4
PLOT-CALL point4 source 1 values 4" \
  "${ROOT_DIR}/scripts/parse-flt-demo.sh" "${ROOT_DIR}/examples/plot-splicing.flt" plot-splicing

check_command "forthlet flt parse flow notation" \
  "FLOW copy-left a b
FLOW copy-right b a
FLOW pipe-left verb data
FLOW pipe-right data verb
FLOW combo-plus var 5
FLOW combo-op-left a op b
FLOW combo-op-right b op a
FLOW combo-unary a fact" \
  "${ROOT_DIR}/scripts/parse-flt-demo.sh" "${ROOT_DIR}/examples/flow-notation.flt" flow-notation

check_command "forthlet flt parse approx predicate" \
  "APPROX if alpha beta rho X Y
APPROX pred a b p
APPROX branch true 100 102 5 X
APPROX branch false 100 120 5 Y" \
  "${ROOT_DIR}/scripts/parse-flt-demo.sh" "${ROOT_DIR}/examples/approx-predicate.flt" approx-predicate

# Parse errors from damaged examples: each mutation must give its PERR.
# (perl -Mutf8 -CSD: the edits match glyphs as characters.)
check_parse_mutation() {
  local name="$1" source="$2" edit="$3" expected="$4" temp
  temp="$(mktemp)"
  perl -Mutf8 -CSD -ne "$edit" "${source}" > "${temp}"
  if ! check_command_failure "${name}" "${expected}" \
    "${ROOT_DIR}/scripts/parse-flt.sh" "${temp}"; then
    rm -f "${temp}"; exit 1
  fi
  rm -f "${temp}"
}
if new_only "forthlet flt parse mutations"; then
  check_parse_mutation "forthlet flt parse power without its anchor row" \
    "${ROOT_DIR}/examples/power.flt" 'print unless /Power/' "PERR RAIL 1:41"
  check_parse_mutation "forthlet flt parse power shifted init branch column" \
    "${ROOT_DIR}/examples/power.flt" '$. == 2 and $_ = " $_"; print' \
    "REG Power 2 n e 1 p
PERR RAIL 2:41
PERR RAIL 1:41"
  check_parse_mutation "forthlet flt parse power rail without its end" \
    "${ROOT_DIR}/examples/power.flt" 'print unless /╰/' "REG Power 2 n e 1 p
PERR RAIL 5:41
PERR RAIL 1:41"
  check_parse_mutation "forthlet flt parse power unclosed output tuple" \
    "${ROOT_DIR}/examples/power.flt" 's/pːℤ⎠/pːℤ/; print' "PERR SIG 3:36
PERR RAIL 1:41"
  check_parse_mutation "forthlet flt parse typed var unknown type" \
    "${ROOT_DIR}/examples/typed-var.flt" 's/varːInt/varːStr/; print' \
    "REG var VAR 0 1 TYPE Z HOST CELL
PERR VAR 3:15"
  check_parse_mutation "forthlet flt parse tuple var of one field" \
    "${ROOT_DIR}/examples/tuple-var.flt" 's/⎛x y⎠/⎛x⎠/; print' "PERR TVAR 1:end
PERR TVAR 2:10
PERR TVAR 3:17"
  check_parse_mutation "forthlet flt parse tuple var never minted" \
    "${ROOT_DIR}/examples/tuple-var.flt" 'print unless /▪coord/' "PERR TVAR 1:10
PERR TVAR 2:17"
  check_parse_mutation "forthlet flt parse tuple var too many values" \
    "${ROOT_DIR}/examples/tuple-var.flt" 's/3 , 9/3 , 9 , 4/; print' \
    "REG coord2 TVAR 0 2 FIELDS x y HOST TUPLE
PERR TVAR 2:end
GET coord2 2 a b"
  check_parse_mutation "forthlet flt parse tuple var taken apart into three" \
    "${ROOT_DIR}/examples/tuple-var.flt" 's/a , b ⟵/a , b , c ⟵/; print' \
    "REG coord2 TVAR 0 2 FIELDS x y HOST TUPLE
SET coord2 2 3 9
PERR TVAR 3:21"
fi

check_parse_missing_token "forthlet flt parse tuple operators missing token" \
  "${ROOT_DIR}/examples/tuple-operators.flt" tuple-operators "quotient" "OP max 2 1 largest a b
OP max2 2 2 q r a b
OP min2 2 2 a b a b
PERR OP 5:9"

check_tuple_operators_moved_tuple_output_row

check_tuple_operators_moved_quotient_row

check_parse_missing_token "forthlet flt parse plot splicing missing token" \
  "${ROOT_DIR}/examples/plot-splicing.flt" plot-splicing "plot⎛point₄⎠" "PLOT-SIG plot 4 1 x y color transparency success?
PLOT-CALL coord2 source 3 values 4
PERR PLOT 7:9"

check_plot_moved_declaration_row

check_plot_moved_call_row

check_parse_missing_token "forthlet flt parse flow notation missing token" \
  "${ROOT_DIR}/examples/flow-notation.flt" flow-notation "⟵❪❢❫" "FLOW copy-left a b
FLOW copy-right b a
FLOW pipe-left verb data
FLOW pipe-right data verb
FLOW combo-plus var 5
FLOW combo-op-left a op b
FLOW combo-op-right b op a
PERR FLOW 9:end"

check_flow_moved_compound_assignment_row

check_parse_missing_token "forthlet flt parse approx predicate missing token" \
  "${ROOT_DIR}/examples/approx-predicate.flt" approx-predicate "120" "APPROX if alpha beta rho X Y
APPROX pred a b p
APPROX branch true 100 102 5 X
PERR APPROX 13:11"

check_approx_else_before_branch

check_command "forthlet demo list" \
  "power|runtime|Power from editable 2D .flt source
typed-var|trace|typed scalar variable minting
tuple-var|trace|tuple variable declaration, assignment, initialization
tuple-arity|trace|tuple output arity acceptance and mismatch diagnostics
tuple-operators|runtime|single-output and tuple-output operator demos
plot-splicing|trace|tuple argument bundle splicing at a call site
flow-notation|trace|copy arrows, pipes, and compound assignment notation
approx-predicate|trace|approximate equality predicate and branch selection
source-token-spans|trace|row and column token spans for editable .flt source
source-shapes|shape|editable 2D .flt source preservation checks" \
  "${ROOT_DIR}/scripts/demo.sh" list

check_command "forthlet demo power" \
  "power|runtime
parse:
REG Power 2 n e 1 p
RAIL 41 1 5
runtime:
Power(2, 8) => 256
Power(3, 4) => 81
Power(5, 0) => error: precondition failed: e > 0" \
  "${ROOT_DIR}/scripts/demo.sh" run power

check_command "forthlet demo typed var" \
  "typed-var|trace
REG var VAR 0 1 TYPE Z HOST CELL
REG var VAR 0 1 TYPE Z HOST CELL" \
  "${ROOT_DIR}/scripts/demo.sh" run typed-var

check_command "forthlet demo tuple var" \
  "tuple-var|trace
REG coord2 TVAR 0 2 FIELDS x y HOST TUPLE
SET coord2 2 3 9
GET coord2 2 a b" \
  "${ROOT_DIR}/scripts/demo.sh" run tuple-var

check_command "forthlet demo tuple arity" \
  "tuple-arity|trace
ok => OK ARITY expected 2 actual 2
too-few => error: arity mismatch: expected 1 actual 2
too-many => error: arity mismatch: expected 2 actual 1" \
  "${ROOT_DIR}/scripts/demo.sh" run tuple-arity

check_command "forthlet demo tuple operators" \
  "tuple-operators|runtime
parse:
OP max 2 1 largest a b
OP max2 2 2 q r a b
OP min2 2 2 a b a b
OP div 2 1 quotient a b
OP div2 2 2 integer fractional a b
runtime:
max => 9
max2 => 9 3
min2 => 3 9
div => 2
div2 => 2 1" \
  "${ROOT_DIR}/scripts/demo.sh" run tuple-operators

check_command "forthlet demo plot splicing" \
  "plot-splicing|trace
PLOT-SIG plot 4 1 x y color transparency success?
PLOT-CALL coord2 source 3 values 4
PLOT-CALL point4 source 1 values 4" \
  "${ROOT_DIR}/scripts/demo.sh" run plot-splicing

check_command "forthlet demo flow notation" \
  "flow-notation|trace
parse:
FLOW copy-left a b
FLOW copy-right b a
FLOW pipe-left verb data
FLOW pipe-right data verb
FLOW combo-plus var 5
FLOW combo-op-left a op b
FLOW combo-op-right b op a
FLOW combo-unary a fact
runtime:
copy-left => 1
copy-right => 1
pipe-left => 2
pipe-right => 2
combo-plus => 3
combo-op-left => 4
combo-op-right => 4
combo-unary => 5" \
  "${ROOT_DIR}/scripts/demo.sh" run flow-notation

check_command "forthlet demo approx predicate" \
  "approx-predicate|trace
parse:
APPROX if alpha beta rho X Y
APPROX pred a b p
APPROX branch true 100 102 5 X
APPROX branch false 100 120 5 Y
runtime:
parse => APPROX 1
true => BRANCH X
false => BRANCH Y" \
  "${ROOT_DIR}/scripts/demo.sh" run approx-predicate

check_command "forthlet demo source token spans" \
  "source-token-spans|trace
power:
1:41 ╭
2:41 ┊
2:43 1
2:45 ⟶
3:6 ▪
3:8 Power
3:14 ⎛nːℤ
3:20 eːℤ⎠
3:25 ───‣
3:30 ⎛pːℤ⎠
3:37 ⟵
3:41 ┊
3:43 loop
3:48 e
3:50 times
3:60 iff
3:64 e
3:66 is
3:69 positive
4:41 ┊
4:46 n
4:48 ❪×❫⟶
5:41 ╰
tuple-var:
1:9 ▪coord₂
1:17 ───‣
1:22 ⎛x
1:25 y⎠
2:10 coord₂
2:17 ⟵
2:19 3
2:21 ,
2:23 9
3:9 a
3:11 ,
3:13 b
3:15 ⟵
3:17 coord₂" \
  "${ROOT_DIR}/scripts/demo.sh" run source-token-spans

check_command "forthlet demo source shapes" \
  "source-shapes|shape
power => SHAPE power OK
typed-var => SHAPE typed-var OK
tuple-var => SHAPE tuple-var OK
tuple-operators => SHAPE tuple-operators OK
plot-splicing => SHAPE plot-splicing OK
flow-notation => SHAPE flow-notation OK
approx-predicate => SHAPE approx-predicate OK" \
  "${ROOT_DIR}/scripts/demo.sh" run source-shapes

# Host calls (docs/host-calls.md): the demos compile; with no --allow
# every call is refused; with --allow exec the shell runs.
for f in host-fetch host-dir host-run host-files; do
  if new_only "forthlet stages $f"; then
    if (cd "${ROOT_DIR}" && forth/target/debug/forthlet --stages examples/$f.flt </dev/null 2>&1) | grep -q PERR; then
      echo "FAIL: forthlet stages $f reports PERR"; exit 1
    fi
    echo "PASS: forthlet stages $f"
  fi
done
host_run() { # flags... : the call rows' output of examples/host-run.flt, on one line
  (cd "${ROOT_DIR}" && forth/target/debug/forthlet "$@" --stages examples/host-run.flt </dev/null 2>&1) |
    sed -n '/^== 4/,$p' | grep -v '^[:=]' | tr -s ' \n' '  ' | sed 's/ $//'
}
new_only "forthlet host run refused" && check_command "forthlet host run refused" \
  "host call proc.run not allowed: start forthlet with --allow exec -1 0 0" host_run
new_only "forthlet host run allowed" && check_command "forthlet host run allowed" \
  "hello from the shell 3 -1 0" host_run --allow exec

# Template macros (docs/macros.md, step 31): Fields! and Fold! expand,
# compile and run from source; errors name the call (and the quote).
new_only "forthlet macro calls" && check_fixture "forthlet macro calls" \
  "${ROOT_DIR}/fixtures/macro-calls.fth" \
  "1000 1004 1008 | ▪ Eighth ⎛xːℤ⎠ ───‣ ⎛yːℤ⎠ ⟵ forth ⟦ Fourth Square ⟧ 10 24 81 error: unknown word: Eighth 14 52 6 14 0 7 42 0"
new_only "forthlet macro errors" && check_fixture "forthlet macro errors" \
  "${ROOT_DIR}/fixtures/macro-wrong.fth" \
  "PERR MACRO 15:42 a quote ends with ⌟ (its bottom-right corner), not ⌝ PERR MACRO 17:11 a quote ends with ⌟ (its bottom-right corner), not ⌝ PERR MACRO 7:6 unknown macro Nope! PERR MACRO 8:13 Twice! wants a name for name PERR MACRO 9:end Twice! wants a verb for f PERR MACRO 10:25 Twice! has too many arguments PERR MACRO 21:11 Say! wants a string for msg PERR MACRO 24:29 unknown macro Nope! PERR MACRO 12:6 macro calls nested deeper than 64 (MACRO-DEPTH): Again! at 12:6 → Again! at 5:43 → Again! at 5:43 → … PERR BODY 4:69 in the expansion of Bad! at 11:6 42 0"
# Stage 2: the expander's output for stages-1-source.flt is
# stages-2-expanded.flt (rows other than comments).
stage2_rows() { grep -v '^#' | grep -v '^ *$'; }
if new_only "forthlet stage 2 expanded"; then
  got="$(cd "${ROOT_DIR}" && forth/target/debug/forthlet -e 'INCLUDE tuplet.fth' -e 'FLT examples/macro-fold.flt TUPLET' \
    -e 'FLT examples/stages-1-source.flt EXPAND-FLT' -e BYE </dev/null 2>&1 | sed -n '/^ *╭/,$p' | stage2_rows)"
  if [ "${got}" != "$(stage2_rows < "${ROOT_DIR}/examples/stages-2-expanded.flt")" ]; then
    echo "FAIL: forthlet stage 2 expanded"; echo "${got}"; exit 1
  fi
  echo "PASS: forthlet stage 2 expanded"
fi
for f in macro-fields macro-fold macro-enum macro-examples; do
  if new_only "forthlet stages $f"; then
    if ! (cd "${ROOT_DIR}" && forth/target/debug/forthlet --stages examples/$f.flt </dev/null 2>&1) | cmp -s - "${ROOT_DIR}/fixtures/stages-$f.out"; then
      echo "FAIL: forthlet stages $f (fixtures/stages-$f.out)"; exit 1
    fi
    echo "PASS: forthlet stages $f"
  fi
done
# Rust's macros done in Forthlet 2D and in Forth (docs/macro-examples.md):
# the same output, ending in a panic with exit status 3.
rust_common='done 6  a = 35  b = 14  a = 14  b = 7  done assert failed: a is not 6 7  3628800'
for kind in flt fth; do
  if new_only "forthlet macro-rust.$kind"; then
    if [ "$kind" = flt ]; then load='FLT examples/macro-rust.flt TUPLET'; else load='INCLUDE examples/macro-rust.fth'; fi
    got="$(cd "${ROOT_DIR}" && forth/target/debug/forthlet -e 'INCLUDE tuplet.fth' -e "$load" -e BYE </dev/null 2>&1 | tr '\n' ' ' || true)"
    want_status="$(cd "${ROOT_DIR}" && forth/target/debug/forthlet -e 'INCLUDE tuplet.fth' -e "$load" -e BYE </dev/null >/dev/null 2>&1; echo $?)"
    lower="$(printf '%s' "$got" | tr 'A-Z' 'a-z')"
    case "$lower" in
      *"$rust_common"*"caught error 42  cleanup runs either way"*"49  panic: out of cheese ") ;;
      *) echo "FAIL: forthlet macro-rust.$kind"; echo "got: $got"; exit 1 ;;
    esac
    if [ "$want_status" != 3 ]; then echo "FAIL: forthlet macro-rust.$kind exit status $want_status, not 3"; exit 1; fi
    echo "PASS: forthlet macro-rust.$kind"
  fi
done
# CATCH / THROW / HALT (lib/core/meta.fth, the HALT primitive).
if new_only "forthlet catch throw halt"; then
  got="$(cd "${ROOT_DIR}" && forth/target/debug/forthlet -e ': R DUP 0= IF 42 THROW THEN ;' -e "5 ' R CATCH . . 0 ' R CATCH . DROP" -e ': D 3 0 DO I 1 = IF 7 THROW THEN LOOP ;' -e "' D CATCH . DEPTH ." -e '9 THROW' -e '." not here"' </dev/null 2>&1 | tr '\n' ' ' || true)"
  st="$(cd "${ROOT_DIR}" && forth/target/debug/forthlet -e '9 THROW' </dev/null >/dev/null 2>&1; echo $?)"
  got="$(echo $got)"
  if [ "$got" != "0 5 42 7 0 uncaught error 9" ] || [ "$st" != 9 ]; then
    echo "FAIL: forthlet catch throw halt"; echo "got: $got (status $st)"; exit 1
  fi
  echo "PASS: forthlet catch throw halt"
fi
# Anaphoric macros (docs/macro-examples.md, section 10), 2D and Forth.
if new_only "forthlet macro anaphors"; then
  got2="$(cd "${ROOT_DIR}" && forth/target/debug/forthlet -e 'INCLUDE tuplet.fth' -e 'FLT examples/macro-anaphors.flt TUPLET' -e BYE </dev/null 2>&1)"
  gotf="$(cd "${ROOT_DIR}" && forth/target/debug/forthlet -e 'INCLUDE examples/macro-anaphors.fth' -e BYE </dev/null 2>&1 | head -3)"
  if [ "$(echo $got2)" != "50 25 12 6 3 1 6 leftover 2" ] || [ "$(echo $gotf)" != "50 25 12 6 3 1 6 leftover 2 none" ]; then
    echo "FAIL: forthlet macro anaphors"; echo "2D: $got2"; echo "Forth: $gotf"; exit 1
  fi
  echo "PASS: forthlet macro anaphors"
fi
# The Macros page (pages/macros.html): its data is forthlet's real trace
# of examples/macros/, so regenerate it and compare. Every contents entry
# has both variations, and every example has an entry.
if new_only "forthlet macros page data"; then
  mp_tmp="$(mktemp -d)"
  "${ROOT_DIR}/scripts/macro-pages.sh" "$mp_tmp" >/dev/null
  if ! diff -r "$mp_tmp" "${ROOT_DIR}/pages/macros" -x index.json >/dev/null; then
    echo "FAIL: forthlet macros page data (run scripts/macro-pages.sh)"
    diff -r "$mp_tmp" "${ROOT_DIR}/pages/macros" -x index.json | head -20; rm -rf "$mp_tmp"; exit 1
  fi
  rm -rf "$mp_tmp"
  ids="$(grep -o '"id": "[^"]*"' "${ROOT_DIR}/pages/macros/index.json" | cut -d'"' -f4 | sort)"
  files="$(ls "${ROOT_DIR}/examples/macros" | sed 's/\.[^.]*$//' | sort -u)"
  if [ "$ids" != "$files" ]; then echo "FAIL: forthlet macros page data (index.json and examples/macros differ)"; exit 1; fi
  for id in $ids; do
    for k in 2d fth; do
      [ -s "${ROOT_DIR}/pages/macros/$id.$k.txt" ] || { echo "FAIL: forthlet macros page data ($id.$k.txt missing)"; exit 1; }
      if grep -q "PERR\|error:" "${ROOT_DIR}/pages/macros/$id.$k.txt"; then echo "FAIL: forthlet macros page data ($id.$k has an error)"; exit 1; fi
    done
  done
  echo "PASS: forthlet macros page data"
fi
# MACROS lists the 2D macros known in the session, with their signatures.
if new_only "forthlet MACROS"; then
  got="$(cd "${ROOT_DIR}" && forth/target/debug/forthlet -e 'INCLUDE tuplet.fth' -e MACROS -e 'FLT examples/macro-examples.flt TUPLET' -e MACROS -e BYE </dev/null 2>&1)"
  case "$got" in
    *"no macros yet"*"Examples! ⎛verbːname  rowsːblock⎠ ───‣ ⎛code⎠"*) echo "PASS: forthlet MACROS" ;;
    *) echo "FAIL: forthlet MACROS"; echo "$got"; exit 1 ;;
  esac
fi
# Procedural macros (step 32): lists (⌜ … ⌟ ⟶ name, {name…}), {count of
# xs}, block arguments, and the apps built on them.
for pair in "macro-enum|1 3 0 green" \
            "macro-examples|ok: Square(3) = 9 ok: Square(4) = 16 ok: Square(−2) = 4 FAIL: Square(5) is not 24" \
            "enum-app|red green yellow red green -1 0" \
            "fold-app|370 95 58 4 1 14 2 4096"; do
  f="${pair%%|*}"; want="${pair#*|}"
  if new_only "forthlet $f"; then
    got="$(cd "${ROOT_DIR}" && forth/target/debug/forthlet -e 'INCLUDE tuplet.fth' -e "FLT examples/$f.flt TUPLET" -e BYE </dev/null 2>&1)"
    if [ "$(echo $got)" != "$want" ]; then echo "FAIL: forthlet $f"; echo "got: $got"; exit 1; fi
    echo "PASS: forthlet $f"
  fi
done
