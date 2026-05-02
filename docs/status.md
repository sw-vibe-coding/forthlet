# Forthlet Status

## Current State

The source-backed Power parser step is implemented. Forthlet now has
`scripts/parse-flt-demo.sh`, which consumes source-token spans from
editable `.flt` files and emits deterministic traces for
`examples/power.flt`, `examples/typed-var.flt`,
`examples/tuple-var.flt`, `examples/tuple-operators.flt`, and
`examples/plot-splicing.flt`.

## Research Summary

Important findings:

- `../sw-cor24-forth` is present and is the required implementation
  substrate.
- The older Tuplet prototype exists at
  `~/github/sw-vibe-coding/tuplet` and includes useful parser and Forth
  lowering notes.
- DiscoveryOne exists at `~/github/sw-vibe-coding/DiscoveryOne` and
  confirms the mint operator and `Power` example as central language
  concepts.
- `tuplet-rs` exists at `~/github/sw-vibe-coding/tuplet-rs` and provides a
  current CLI-oriented spec, but its Rust implementation is not suitable
  for this repo's Forth-only requirement.
- The exact reference paths in `docs/research.txt` for
  `sw-cor24-tuplet` and `~/github/vibe-coding/...` were stale or absent.

## MVP Target

The first milestone is `Power`:

- parse a mint operation for `Power`
- register it as a two-input, one-output verb
- run `Power(2, 8)` -> `256`
- run `Power(3, 4)` -> `81`
- reject `Power(5, 0)` with
  `error: precondition failed: e > 0`

## Next Step

Continue by moving another demo surface from direct Forth fixtures toward
editable `.flt` source. The flow-notation and approximate-predicate demos
are good next candidates because they currently have stable traces but no
editable source fixtures.

## Open Questions

- Which `sw-cor24-forth` variant should be the primary host for Forthlet:
  root `forth.s`, `forth-on-forthish`, `forth-in-forth`, or
  `forth-from-forth`?
- Should the first harness load source by UART input, by concatenating Forth
  files, or through an existing demo script?
- What is the best Forth memory layout for token records on COR24 cells?
- Should `Power(5, 0)` fail for zero as the current Tuplet spec says, or
  should zero exponent be allowed later as mathematically conventional?

## Done

- Read current repository docs.
- Inspected available Tuplet, DiscoveryOne, tuplet-rs, and sw-cor24-forth
  references.
- Created initial planning docs.
- Added a repeatable Forthlet smoke harness on `../sw-cor24-forth`.
- Added initial Power lexer fixtures for good input and malformed input.
- Added initial Power parser fixtures for registry output and malformed
  signature rejection.
- Added successful Power execution fixtures for `2 8` and `3 4`.
- Added Power bad-output fixtures for precondition, arity, and unknown-word
  failures.
- Added an interactive REPL wrapper and scripted Power session fixture.
- Added `examples/power.flt` and `scripts/run-flt.sh` so the Power demo can
  be edited as source and run directly.
- Corrected `examples/power.flt` from canonical line form to the requested
  three-line 2D glyph source.
- Added the first primitive registry entry for multiply and routed Power
  execution through it.
- Added editable `.flt` demo placeholders for typed variable minting, tuple
  variable minting, tuple-valued operators, and plot tuple splicing.
- Added `scripts/check-flt-shape.sh` and test coverage for named `.flt`
  source shape validation.
- Added lexer coverage for `:mint`, question-suffix identifiers,
  arity-bearing names, and deterministic unsupported-glyph byte traces.
- Added `RTD`, a table-shaped registry dump with primitive, verb, scalar
  variable, and tuple variable rows.
- Added `PVAR` typed scalar variable parsing for `Z`, `Int`, and the
  supported integer glyph spelling.
- Added `PTUP` and `PTAS` tuple variable traces for `coord2` declaration,
  whole-tuple assignment, and one-stroke initialization.
- Added `TCHK` tuple arity traces for accepted two-output destructuring
  and one-vs-two mismatch diagnostics.
- Added tuple-valued operator demo words for max, sorted max/min pairs,
  integer quotient, and quotient-plus-remainder output.
- Added `PLOTCHK` call-site splicing traces for `coord2` and `point4`
  argument bundles supplying the four values required by `plot`.
- Added `FCHK` flow-notation traces for copy arrows, pipes, binary
  compound assignment, and unary compound assignment.
- Added `APPCHK` and `APPIF` approximate-predicate traces for the ASCII
  `approx +/- %` form and true/false conditional branch selection.
- Added `scripts/demo.sh` as a named demo command surface with runtime,
  trace, and shape labels.
- Added `docs/tuplet-implementation-parity-plan.md` to track parity
  across Forthlet, `tuplet`, `tuplet-rs`, and DiscoveryOne.
- Added `scripts/token-spans.sh` and a `source-token-spans` demo that
  reports row and column positions for editable `.flt` source tokens.
- Added `scripts/parse-flt-demo.sh` as the first source-token-span parser
  path for typed-variable and tuple-variable demo source.
- Extended `scripts/parse-flt-demo.sh` to parse editable tuple-operator
  and plot-splicing demo source into deterministic source-backed traces.
- Extended `scripts/parse-flt-demo.sh` to parse editable Power source into
  a deterministic definition, branch, loop, guard, and multiply trace.
