# Forthlet Architecture

## Summary

Forthlet is a Tuplet implementation written in Forth and hosted by
`../sw-cor24-forth`. It is not a compiler written in Rust, OCaml, C,
Pascal, Python, or another host language. The application must run as a
standalone Tuplet REPL on the COR24 Forth runtime, accepting Tuplet source,
parsing mint forms, registering new words and syntax templates, and
executing the resulting definitions through Forth words.

## Reference Context

The planning pass used these available local references:

- `../sw-cor24-forth`: required implementation substrate and runtime.
- `~/github/sw-vibe-coding/tuplet`: Tuplet lexer/parser prototype and
  Forth lowering notes.
- `~/github/sw-vibe-coding/DiscoveryOne`: spatial successor that confirms
  the mint operator and `Power` example remain the core demonstrator.
- `~/github/sw-vibe-coding/tuplet-rs`: current CLI-oriented language plan,
  useful as a specification reference only.

The paths named in `docs/research.txt` for `sw-cor24-tuplet` and
`~/github/vibe-coding/...` were not present exactly; the `sw-vibe-coding`
checkouts above appear to be the current equivalents.

## Runtime Boundary

Forthlet depends on the Forth system as its only implementation language:

```
Tuplet input
    |
    v
Forthlet lexer/parser words
    |
    v
Forthlet registry and checker words
    |
    v
Forth definitions and runtime words
    |
    v
sw-cor24-forth on COR24
```

No generated helper program outside Forth is part of the production path.
Shell scripts may be used to drive tests, but they do not implement
language semantics.

## Major Components

### REPL Driver

The REPL reads one logical Tuplet statement at a time. It preserves a live
registry across inputs so a user can mint `Power`, call it, then continue
minting related syntax or values.

The prompt should distinguish complete input from continuation input once
multi-line verb bodies are accepted.

### Source Reader

The source reader builds on Forth words such as `KEY`, `WORD`, `CREATE`,
`,` and counted buffers. The editable Tuplet source surface is the 2D
glyph form in `examples/*.flt`. ASCII forms remain useful as input
aliases and internal lowering fixtures, but they are not the canonical
source surface.

### Lexer

The lexer converts source bytes into a small token stream. The current
Forth lexer still handles the internal ASCII lowering form; the
source-token span path handles the rendered `.flt` glyph fixtures. The
canonical source token set includes:

- BLACK SMALL SQUARE mint
- long left assignment arrow
- long right data-flow arrow
- long signature mapping operator
- tuple bracket grouping
- MODIFIER LETTER TRIANGULAR COLON for type tags
- `,` field separator
- identifiers
- signed integer literals
- line comments beginning with `#`
- literal words such as `iff`, `loop`, and `times`

The lexer should be byte-oriented and deterministic. Token dumps should be
testable before parser work expands.

### Parser

The parser recognizes only kernel forms directly:

- minted names and tuple signatures from the 2D source fixtures
- internal lowered forms used by the Forth harness
- calls such as `Power(2, 8)`
- result initializer branches
- precondition lines such as `iff e > 0`
- the MVP loop form used by `Power`

The long-term parser is registry-driven so user-minted syntax can be added
without rewriting the parser. For the first milestone, it is acceptable to
special-case just enough of the `Power` body to prove the runtime path,
provided the plan records the registry work as the next step.

### Registry

The registry records minted names and their shapes:

- scalar cells
- verbs with input and output arity
- syntax templates and expansion words
- built-in primitive hooks backed by Forth words

The registry lives in Forth memory and must be inspectable from the REPL.

### Checker

The checker validates the MVP:

- names used in calls are known
- `Power` call arity matches the minted signature
- integer arguments are available to the runtime
- the precondition `e > 0` fails deterministically for the bad example

The checker can start narrow. It should report clear errors rather than
falling through to low-level Forth failures.

### Executor

The executor maps a checked minted verb to Forth behavior. For the MVP,
`Power(n, e)` can compile or install a Forth word with this effect:

```
( n e -- p )
```

The required good outputs are:

- `Power(2, 8)` -> `256`
- `Power(3, 4)` -> `81`

The required bad output is a deterministic precondition failure for a
non-positive exponent, such as `Power(5, 0)`.

## File Layout

Planned repository shape:

```
forthlet/
  forthlet.fth              # application entry point
  src/
    lexer.fth
    parser.fth
    registry.fth
    checker.fth
    exec.fth
    repl.fth
  examples/
    power.tup
  scripts/
    run-repl.sh
    run-fixture.sh
    test.sh
  docs/
    architecture.md
    prd.md
    design.md
    plan.md
    status.md
```

Initial implementation may collapse modules into fewer files if the Forth
loader is easier to stabilize that way. The module split is the design
target, not a reason to delay the first working slice.

## Testing

The durable acceptance path should use `reg-rs` fixtures around command
output. The first baselines should cover:

- token dump for the `Power` mint source
- parse dump for the `Power` mint source
- successful run for `Power(2, 8)`
- successful run for `Power(3, 4)`
- precondition failure for `Power(5, 0)`
- arity or unknown-name failure

Because the implementation language is Forth, tests should exercise the
Forth application through `sw-cor24-forth` rather than a shadow
implementation in another language.
