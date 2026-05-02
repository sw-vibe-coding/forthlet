#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

run_fixture() {
  local fixture="$1"
  "${ROOT_DIR}/scripts/run-fixture.sh" "${fixture}" 2>&1 \
    | grep "^UART output:" -A 200 \
    | tr '\n' ' ' \
    | sed-rs -e 's/.*UART output: //' \
             -e 's/Executed.*//' \
             -e 's/  */ /g' \
             -e 's/^ //;s/ $//' \
    | tr ' ' '\n' \
    | grep -v '^ok$' \
    | tr '\n' ' ' \
    | sed-rs -e 's/  */ /g' -e 's/^ //;s/ $//'
}

run_flt() {
  "${ROOT_DIR}/scripts/run-flt.sh" "$@"
}

line() {
  printf '%s\n' "$1"
}

list_demos() {
  line "power|runtime|Power from editable 2D .flt source"
  line "typed-var|trace|typed scalar variable minting"
  line "tuple-var|trace|tuple variable declaration, assignment, initialization"
  line "tuple-arity|trace|tuple output arity acceptance and mismatch diagnostics"
  line "tuple-operators|runtime|single-output and tuple-output operator demos"
  line "plot-splicing|trace|tuple argument bundle splicing at a call site"
  line "flow-notation|trace|copy arrows, pipes, and compound assignment notation"
  line "approx-predicate|trace|approximate equality predicate and branch selection"
  line "source-token-spans|trace|row and column token spans for editable .flt source"
  line "source-shapes|shape|editable 2D .flt source preservation checks"
}

run_demo() {
  case "$1" in
    power)
      line "power|runtime"
      line "parse:"
      "${ROOT_DIR}/scripts/parse-flt-demo.sh" "${ROOT_DIR}/examples/power.flt" power
      line "runtime:"
      line "Power(2, 8) => $(run_flt "${ROOT_DIR}/examples/power.flt" "Power(2, 8)")"
      line "Power(3, 4) => $(run_flt "${ROOT_DIR}/examples/power.flt" "Power(3, 4)")"
      line "Power(5, 0) => $(run_flt "${ROOT_DIR}/examples/power.flt" "Power(5, 0)")"
      ;;
    typed-var)
      line "typed-var|trace"
      "${ROOT_DIR}/scripts/parse-flt-demo.sh" "${ROOT_DIR}/examples/typed-var.flt" typed-var
      ;;
    tuple-var)
      line "tuple-var|trace"
      "${ROOT_DIR}/scripts/parse-flt-demo.sh" "${ROOT_DIR}/examples/tuple-var.flt" tuple-var
      ;;
    tuple-arity)
      line "tuple-arity|trace"
      line "ok => $(run_fixture "${ROOT_DIR}/fixtures/check-tuple-arity-ok.fth")"
      line "too-few => $(run_fixture "${ROOT_DIR}/fixtures/check-tuple-arity-too-few-targets.fth")"
      line "too-many => $(run_fixture "${ROOT_DIR}/fixtures/check-tuple-arity-too-many-targets.fth")"
      ;;
    tuple-operators)
      line "tuple-operators|runtime"
      line "parse:"
      "${ROOT_DIR}/scripts/parse-flt-demo.sh" "${ROOT_DIR}/examples/tuple-operators.flt" tuple-operators
      line "runtime:"
      line "max => $(run_fixture "${ROOT_DIR}/fixtures/run-op-max.fth")"
      line "max2 => $(run_fixture "${ROOT_DIR}/fixtures/run-op-max2.fth")"
      line "min2 => $(run_fixture "${ROOT_DIR}/fixtures/run-op-min2.fth")"
      line "div => $(run_fixture "${ROOT_DIR}/fixtures/run-op-div.fth")"
      line "div2 => $(run_fixture "${ROOT_DIR}/fixtures/run-op-div2.fth")"
      ;;
    plot-splicing)
      line "plot-splicing|trace"
      "${ROOT_DIR}/scripts/parse-flt-demo.sh" "${ROOT_DIR}/examples/plot-splicing.flt" plot-splicing
      ;;
    flow-notation)
      line "flow-notation|trace"
      line "parse:"
      "${ROOT_DIR}/scripts/parse-flt-demo.sh" "${ROOT_DIR}/examples/flow-notation.flt" flow-notation
      line "runtime:"
      line "copy-left => $(run_fixture "${ROOT_DIR}/fixtures/flow-copy-left.fth")"
      line "copy-right => $(run_fixture "${ROOT_DIR}/fixtures/flow-copy-right.fth")"
      line "pipe-left => $(run_fixture "${ROOT_DIR}/fixtures/flow-pipe-left.fth")"
      line "pipe-right => $(run_fixture "${ROOT_DIR}/fixtures/flow-pipe-right.fth")"
      line "combo-plus => $(run_fixture "${ROOT_DIR}/fixtures/flow-combo-plus.fth")"
      line "combo-op-left => $(run_fixture "${ROOT_DIR}/fixtures/flow-combo-op-left.fth")"
      line "combo-op-right => $(run_fixture "${ROOT_DIR}/fixtures/flow-combo-op-right.fth")"
      line "combo-unary => $(run_fixture "${ROOT_DIR}/fixtures/flow-combo-unary.fth")"
      ;;
    approx-predicate)
      line "approx-predicate|trace"
      line "parse:"
      "${ROOT_DIR}/scripts/parse-flt-demo.sh" "${ROOT_DIR}/examples/approx-predicate.flt" approx-predicate
      line "runtime:"
      line "parse => $(run_fixture "${ROOT_DIR}/fixtures/approx-predicate-parse.fth")"
      line "true => $(run_fixture "${ROOT_DIR}/fixtures/approx-if-true.fth")"
      line "false => $(run_fixture "${ROOT_DIR}/fixtures/approx-if-false.fth")"
      ;;
    source-token-spans)
      line "source-token-spans|trace"
      line "power:"
      "${ROOT_DIR}/scripts/token-spans.sh" "${ROOT_DIR}/examples/power.flt"
      line "tuple-var:"
      "${ROOT_DIR}/scripts/token-spans.sh" "${ROOT_DIR}/examples/tuple-var.flt"
      ;;
    source-shapes)
      line "source-shapes|shape"
      line "power => $("${ROOT_DIR}/scripts/check-flt-shape.sh" "${ROOT_DIR}/examples/power.flt" power)"
      line "typed-var => $("${ROOT_DIR}/scripts/check-flt-shape.sh" "${ROOT_DIR}/examples/typed-var.flt" typed-var)"
      line "tuple-var => $("${ROOT_DIR}/scripts/check-flt-shape.sh" "${ROOT_DIR}/examples/tuple-var.flt" tuple-var)"
      line "tuple-operators => $("${ROOT_DIR}/scripts/check-flt-shape.sh" "${ROOT_DIR}/examples/tuple-operators.flt" tuple-operators)"
      line "plot-splicing => $("${ROOT_DIR}/scripts/check-flt-shape.sh" "${ROOT_DIR}/examples/plot-splicing.flt" plot-splicing)"
      line "flow-notation => $("${ROOT_DIR}/scripts/check-flt-shape.sh" "${ROOT_DIR}/examples/flow-notation.flt" flow-notation)"
      line "approx-predicate => $("${ROOT_DIR}/scripts/check-flt-shape.sh" "${ROOT_DIR}/examples/approx-predicate.flt" approx-predicate)"
      ;;
    *)
      echo "error: unknown demo: $1" >&2
      echo "run: $0 list" >&2
      exit 1
      ;;
  esac
}

cmd="${1:-list}"
case "${cmd}" in
  list)
    list_demos
    ;;
  run)
    if [ "${2:-}" = "" ]; then
      echo "error: missing demo name" >&2
      echo "run: $0 list" >&2
      exit 1
    fi
    run_demo "$2"
    ;;
  *)
    echo "usage: $0 list | run <demo-name>" >&2
    exit 1
    ;;
esac
