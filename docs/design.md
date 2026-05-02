# Forthlet Design

## Design Principle

Forthlet should be a thin Tuplet kernel expressed in Forth, then extended
from inside the running language. The MVP may take a direct route for
`Power`, but every decision should move toward a registry-driven system
where minted syntax and verbs are data, not parser edits.

## MVP Surface Syntax

Primary Tuplet source is the 2D glyph form in `examples/power.flt`.
That source uses BLACK SMALL SQUARE for minting, tuple brackets for the
input and output tuples, MODIFIER LETTER TRIANGULAR COLON for field
typing, the long mapping operator for the signature, the long left arrow
for body assignment, and a branch rail for the initializer and multiply
branch.

The older one-line ASCII `*Power ... -> ... <-` form is now only an
internal lowering fixture for the current Forth implementation. It must
not be presented as the editable Tuplet source surface.

Canonical call syntax:

```
Power(2, 8)
```

The MVP accepts optional type tags in signatures and records them for
diagnostics. `Z` does not yet enforce a static type.

## Token Model

The lexer should produce compact token records. A practical Forth encoding
is a token tag plus payload cells:

| Token | Payload |
|---|---|
| `TOK-MINT` | none |
| `TOK-LARROW` | none |
| `TOK-RARROW` | none |
| `TOK-LPAREN` | none |
| `TOK-RPAREN` | none |
| `TOK-COMMA` | none |
| `TOK-INT` | signed cell value |
| `TOK-IDENT` | address and length |
| `TOK-LITERAL` | address and length |
| `TOK-EOL` | none |
| `TOK-EOF` | none |
| `TOK-ERROR` | byte or reason code |

The first lexer milestone should dump this stream in a stable text form.

## Parser Shape

The parser consumes the token stream and creates entries in a Forth-managed
program table. A minimal table for the MVP can record:

```
verb-name
input-count
input-field names
output-count
output-field names
body-kind = power-mvp
precondition-kind = exponent-positive
```

This is deliberately narrower than the final Tuplet AST. It gives the next
step a concrete acceptance target while leaving room to replace
`body-kind = power-mvp` with a real statement list.

## Registry

The registry is the central runtime structure:

```
entry:
  name string
  kind scalar | verb | syntax | primitive
  input arity
  output arity
  code field or expansion pointer
  source span / line number
```

For the MVP, the registry must support:

- lookup by name
- insertion of `Power`
- dumping entries for tests
- dispatch from `Power(args...)` to the installed runtime behavior

The first concrete registry entry is the primitive multiply operator used by
the Power body:

```
name        = *
kind        = primitive
input arity = 2
output arity= 1
code        = host Forth word *
```

In the current Forth implementation this is represented by three words:

```
RMUL   ( -- glyph in out )       \ pushes registry data: 42 2 1
RMD    ( -- )                    \ dumps: PREG * 2 1 PRIM *
PMUL   ( a b -- c )              \ executes the registered primitive
```

`POW` calls `PMUL` rather than raw `*`, so the Power body no longer embeds
the primitive operator directly. This is intentionally the smallest
registry-backed execution path; the next generalization is to store multiple
entries in a table and perform lookup by glyph or template.

Future minted syntax entries should add:

- template token count
- hole count
- expansion token or AST pointer
- longest-match metadata

## Execution Strategy

The simplest acceptable MVP execution path is to install `Power` as a Forth
word with Tuplet-aware validation:

```
POWER-RUN ( n e -- p | error )
```

Algorithm:

1. Pop or bind `n` and `e` according to the parsed call.
2. If `e <= 0`, emit the precondition failure and abort the current
   evaluation cleanly.
3. Initialize `p` to 1.
4. Loop `e` times: `p = p * n`.
5. Print or return `p` according to REPL mode.

This is compatible with the `Power` source body:

- `1 ->` initializes result `p`.
- `iff e > 0` is the guard.
- `loop e times ... end` controls repeated multiplication.
- `n (*) ->` updates the current result by multiplying it by `n`.

## Diagnostics

Diagnostics should be short and deterministic:

```
error: expected identifier after mint
error: unknown word: Powr
error: arity mismatch: Power expects 2 inputs, got 1
error: precondition failed: e > 0
```

Line and column spans are desirable after the lexer records source offsets,
but exact spans are not required for the first executable slice.

## REPL States

The REPL can use a small state machine:

| State | Meaning |
|---|---|
| `READY` | waiting for a new statement or call |
| `IN-MINT` | collecting a multi-line mint definition |
| `RUNNING` | executing a checked call |
| `ERROR` | printing a diagnostic and restoring `READY` |

The first implementation can treat the internal lowered Power fixture as
a complete definition and all other non-empty input as a call. The
user-facing `.flt` source remains the 2D glyph form.

## Test Fixtures

Suggested fixture names:

- `forthlet_lex_power`
- `forthlet_parse_power_mint`
- `forthlet_registry_power`
- `forthlet_run_power_2_8`
- `forthlet_run_power_3_4`
- `forthlet_run_power_5_0_precondition`
- `forthlet_run_power_arity_error`
- `forthlet_run_unknown_word`

Each fixture should exercise the Forth application rather than reimplement
the expected behavior in a host script.

## Deferred Design Work

- General AST representation for arbitrary Tuplet expressions.
- General parser for template applications.
- User-authored minted syntax.
- Registry table storage and lookup beyond the current `RMUL` singleton.
- Unicode alias folding.
- Multi-output tuple storage.
- Pretty-printed registry inspection.
- Source spans with caret diagnostics.
