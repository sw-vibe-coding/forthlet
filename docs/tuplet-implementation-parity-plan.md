# Tuplet Implementation Parity Plan

## Purpose

This document compares the four Tuplet-related implementation tracks and
sets the parity target for Forthlet. The goal is demo parity: every
implemented idea should have a named command, an explicit label, and a
tested expected output.

Labels:

- `runtime`: the demo executes behavior in the current implementation.
- `trace`: the demo emits a deterministic parser/checker/runtime trace.
- `shape`: the demo validates editable 2D source shape preservation.
- `planned`: the idea is documented but not demoable in this repo yet.

## Implementation Snapshot

| Repo | Role | Current strength | Current gap |
|---|---|---|---|
| `forthlet` | Forth-hosted Tuplet subset on COR24 Forth | Broad tested demo traces for Tuplet ideas plus Power runtime and source-backed traces for editable `.flt` demos | Many demos are narrow source-span or Forth recognizers rather than general 2D parsing |
| `tuplet` | OCaml parser plus Forth-lowering design | Strong lexer/parser/syntax-registry design and Forth lowering notes | Demo files are mostly aspirational and not end-to-end runnable |
| `tuplet-rs` | Rust in-process compiler/evaluator track | Strong compiler architecture, fixture style, and demo catalog | Runtime commands are still incomplete; several language extensions are wave-4 |
| `DiscoveryOne` | Larger Rust superset | Strong visual/web demo polish, facets, pipeline, WASM/interp parity | Superset concepts are not Tuplet source parity requirements |

DiscoveryOne is useful for demo presentation ideas, but Tuplet parity
should not import DiscoveryOne's 3D source model into Forthlet.

## Forthlet Demo Surface

`scripts/demo.sh list` is the current demo catalog. Each line is:

```text
name|label|description
```

Current demos:

| Demo | Label | What it proves |
|---|---|---|
| `power` | `runtime` | Editable 2D `.flt` Power source parses to a definition trace and runs supported calls |
| `typed-var` | `trace` | `Z` and `Int` scalar typed variable minting normalize to one registry shape |
| `tuple-var` | `trace` | Tuple variable declaration and assignment |
| `tuple-arity` | `trace` | Tuple destructuring arity success and mismatch diagnostics |
| `tuple-operators` | `runtime` | Single-output and tuple-output operators: max, max2, min2, div, div2 |
| `plot-splicing` | `trace` | Tuple argument bundles satisfy a four-input `plot` call |
| `flow-notation` | `trace` | Editable glyph source for arrows, pipes, and compound assignment normalizes |
| `approx-predicate` | `trace` | Editable glyph source for approximate predicate and true/false branch selection |
| `source-token-spans` | `trace` | Row and column token spans from editable `.flt` source |
| `source-shapes` | `shape` | Editable 2D `.flt` files preserve their expected source shapes |

## Parity Target

Forthlet should remain the Forth-hosted executable Tuplet subset. It
should pursue parity in this order:

1. Keep one command per demo and one label per demo.
2. Keep every demo in `scripts/test.sh`.
3. Prefer editable `.flt` source for user-facing demos.
4. Treat flattened or byte-buffer fixtures as internal only.
5. Replace hardcoded recognizers with registry-backed parsing when the
   same behavior already has a stable trace demo.

## Shared Demo Corpus

These are the cross-repo demo names that should converge over time:

| Demo | Forthlet | `tuplet` | `tuplet-rs` | DiscoveryOne |
|---|---|---|---|---|
| `power` | `runtime` plus source trace | planned | planned PoC | runtime/web/WASM |
| `typed-var` | `trace` | parser direction | parser fixture direction | not primary |
| `tuple-var` | `trace` | aspirational demo | planned wave 3/4 | not primary |
| `tuple-arity` | `trace` | checker saga planned | checker fixtures present | checker exists for D1 shapes |
| `tuple-operators` | `runtime` plus source trace | aspirational demo | planned wave 3/4 | not primary |
| `plot-splicing` | source `trace` | aspirational demo | planned wave 4 | pipeline/visual analogy only |
| `flow-notation` | source `trace` | prelude/syntax direction | planned wave 4 | arrows in D1 source |
| `approx-predicate` | source `trace` | planned extension | planned wave 4 | not primary |
| `minted-syntax-do-while` | planned | PoC target | prelude target | runtime/web |
| `minted-syntax-unless` | planned | mechanism proof target | prelude target | runtime/web |
| `result-handle` | planned | aspirational demo | planned wave 4 | not primary |
| `factorial` | planned | aspirational demo | later evaluator demo | not primary |
| `pipeline` | planned | aspirational demo | planned syntax demo | runtime/web |

## Forthlet Roadmap

After the demo command, the next work should shift from adding new
hardcoded trace words to generalizing the implementation:

1. `source-token-spans`: tokenize editable `.flt` with row and column
   positions while preserving the 2D source buffer.
2. `registry-backed-parser`: parse typed variables, tuple variables,
   tuple operators, plot calls, verb signatures, calls, and assignments
   through registry data.
3. `tuple-runtime`: implement real tuple storage, destructuring, and
   call-site splicing instead of trace-only checks.
4. `syntax-registry`: implement user-minted syntax templates, starting
   with `do _ while _ end` and `unless _ do _ end`.
5. `forth-lowering-generalization`: lower checked Tuplet forms to Forth
   rather than routing through one-off demo words.

## Definition Of Up-To-Speed

Forthlet is up-to-speed when:

- `scripts/demo.sh list` names every implemented idea.
- `scripts/demo.sh run <name>` works for every listed demo.
- `scripts/test.sh` checks every listed demo.
- `docs/implementation.md` states whether each demo is runtime, trace,
  shape, or planned.
- The user-facing source is editable 2D `.flt` wherever the demo has a
  source file.
- Internal projections are documented as internal and are not called
  Tuplet source.
