# PAL Language Reference

## Status

This file is the working language reference for PAL, the language also
known in earlier notes as Tuplet and currently implemented here as
Forthlet. It did not exist before this step.

The implementation in this repository is intentionally much smaller than
the language described here. Today Forthlet can validate and run the
three-line 2D Power source in `examples/power.flt`, route multiplication
through the primitive registry, and report the current Power error cases.
This reference defines the intended language so the Forth implementation
has a stable target.

## Definition

PAL is a tuple-oriented, mint-extensible, glyph-authored programming
language. A program is a collection of minted definitions. Each definition
describes a transform from an input tuple to an output tuple, plus any
syntax, control forms, assertions, or lower-level primitive links needed
to make that transform executable.

The language has three core ideas:

1. New language is minted. A binding, verb, tuple shape, constructor, or
   syntax template is introduced only by a mint operation.
2. Computation is tuple shaped. Calls consume tuples and produce tuples;
   multiple outputs, destructuring, tuple splicing, and named tuple fields
   are normal, not special cases.
3. Source is spatial. PAL source may be authored as a glyph buffer where
   layout carries meaning. The linear ASCII spellings are canonical
   fallbacks and test forms, not a license to flatten the authored buffer
   when the user supplied a 2D source.

PAL should feel closer to Forth or Lisp in extensibility than to a fixed
syntax language: a small kernel exists so users can define the rest.
Unlike Forth, the primary visible data shape is not an anonymous stack
effect but a named tuple effect.

## Kernel

The kernel is deliberately small:

- Mint operation: introduces a new name, tuple shape, verb, syntax form,
  constructor, or registry entry.
- Assignment: writes values into an existing binding or destructures a
  tuple into bindings.
- Signature arrow: separates an input tuple from an output tuple.
- Body arrow: marks the produced value path inside a definition.
- Tuple delimiters and separators: group input and output fields.
- Slots: placeholders used by syntax templates.
- Syntax minting: defines a user syntax template and its expansion.
- Primitive bridge: links a minted verb to a host primitive.

Everything else belongs in a prelude or user library when possible:
arithmetic operators, conditionals, loops, result handling, pipelines,
records, algebraic constructors, tests, and domain-specific notation.

## Glyph Surface

PAL has an ASCII surface for tools and a glyph surface for editing. The
lexer folds recognized glyphs to canonical token kinds before parsing.

The minimal glyph vocabulary is:

| Role | ASCII spelling | Glyph spelling |
|---|---|---|
| Mint | `*` | BULLET U+2022, BLACK SMALL SQUARE U+25AA, or MIDDLE DOT U+00B7 |
| Assignment/body input | `<-` | LEFTWARDS ARROW U+2190 or LONG LEFTWARDS ARROW U+27F5 |
| Signature/body output | `->` | RIGHTWARDS ARROW U+2192 or LONG RIGHTWARDS ARROW U+27F6 |
| Tuple grouping | `(` and `)` | same |
| Block grouping | `{` and `}` | same, with future box-drawing aliases possible |
| Separator | `,` | same |
| Slot | `_` | same |
| Comment | `#` | same |

Useful language glyphs are also expected to fold into canonical verbs or
type tags:

- Integer type: DOUBLE-STRUCK CAPITAL Z U+2124, folded to `Z`.
- Natural, real, complex types: folded to `N`, `R`, `C`.
- Multiplication: MULTIPLICATION SIGN U+00D7, folded to the registered
  multiply verb.
- Relations: not-equal, less-or-equal, greater-or-equal, approximately
  equal, membership, and similar math symbols.
- Logic: glyph spellings for and, or, and not.

The actual editable Power example is in `examples/power.flt`. It is a
three-line 2D glyph source buffer. The mint operation is on the middle
line, not the first line. The parser must preserve that source shape and
derive the definition from coordinates and glyph roles rather than first
flattening the source into a convenient one-line form.

## Minted Definitions

A minted name can introduce several related kinds of definition.

Tuple variable:

```text
*coord2 -> (x y)
coord2 <- 3, 9
a, b <- coord2
```

This declares a two-field tuple value, stores both fields at once, then
destructures the tuple into two scalar bindings.

Tuple variable with initializer:

```text
*point2 -> (px py) <- 7, 11
px, py <- point2
```

Verb signature with body:

```text
*add (a b) -> (sum) <-
  a + b ->
```

In the current long-term model, a verb is a tuple transform:

```text
(input tuple) -> (output tuple)
```

Named fields are part of the user-facing contract. The checker must know
input arity, output arity, field names, and any available type tags.

Syntax template:

```text
*syntax do _ while _ end expand
  _1 while _2
```

This declares syntax with two slots. The template and expansion are
registry data; they are not hard-coded parser branches.

Primitive bridge:

```text
*syntax _ * _ expand
  prim/forth "RMUL"
```

The exact bridge spelling is still implementation-specific, but the
language model is that primitive operations are minted registry entries.

## Tuple Semantics

PAL should deliver more than "multiple return values." Tuples are the
main semantic unit of the language.

### Arity

Every expression has a static output arity. Assignment requires the left
side arity to match the right side arity unless a minted syntax form
explicitly changes the rule.

```text
q, r <- 7 div2 3
```

Here `div2` produces quotient and remainder as a two-field output tuple.

This should be rejected:

```text
q <- 7 div2 3
```

The output arity is two, but the assignment target arity is one.

### Named Fields

Tuple fields may have names:

```text
*coord2 -> (x y)
```

The current design question is how type-significant those names are.
The intended direction is that names should matter for checking,
documentation, editor affordances, and safe splicing, while positional
use remains available for concise numeric code.

### Destructuring

Destructuring is ordinary assignment:

```text
a, b <- coord2
```

Future destructuring should support nested patterns, renamed fields,
partial matches, and open tuples that preserve extra fields.

### Call-Site Splicing

When a tuple value appears at a call site, it can contribute its fields
to the argument tuple:

```text
*plot (x y color transparency) -> (success?)
*coord2 -> (x y)
coord2 <- 3, 9
success? <- plot (coord2 Red 50%)
```

`coord2` contributes `x` and `y`; `Red` and `50%` each contribute one
value. The call supplies four arguments without requiring field accessors
such as `coord2.x` and `coord2.y`.

This is one of the key tuple-first promises: a tuple is not just a
container passed as one opaque object. It can also be a first-class
argument slice whose shape participates in arity checking.

### Open Tuples and Update

The intended language should support open tuple types:

```text
(x: Int, y: Int, ...)
```

A transform over an open tuple can consume or update known fields while
preserving unknown fields. This is important for pipelines, records,
faceted source metadata, and DSLs that add aspects without rewriting
older definitions.

Tuple update and merge should be first-class operations. Conflict policy
must be explicit: reject conflicts, left wins, right wins, or use a
minted resolver.

### Tuple Pattern Dispatch

Pattern matching and syntax matching should both work over tuple shape.
For example, Result handling can be expressed as ordinary minted data and
minted syntax:

```text
*Ok x  := (1, x)
*Err m := (0, m)

*safe_div (n d) -> (r) <-
  if d = 0 then
    Err "div by zero"
  else
    Ok (n div d)
  end

handle r ok n -> print_int n err m -> print m end
```

The language should not need a separate exception mechanism to express
basic recoverable errors.

## Spatial Source

PAL source can be linear, 2D, or eventually faceted/3D.

The Forthlet `.flt` target is the 2D source form. A source buffer is a
grid of characters. Glyph positions matter. A parser may project useful
linear token streams from that grid, but the editable source remains the
grid.

DiscoveryOne generalizes the same idea into facets:

- Front: readable algorithm story.
- Left: input tuple fields and types.
- Right: output tuple fields and types.
- Top: preconditions.
- Bottom: postconditions.
- Rear: generated or lowered representation.
- Internal layers: implementation detail, tracing, error handling, and
  instrumentation.

The Forthlet implementation does not need to implement all DiscoveryOne
facets immediately. It does need to avoid designing itself into a corner
where the only valid source form is a flattened text line.

## Examples Beyond Power

### `coord2`

Demonstrates tuple declaration, whole-tuple assignment, and destructuring.

```text
*coord2 -> (x y)
coord2 <- 3, 9
a, b <- coord2
```

### `div2`

Demonstrates multiple outputs as the normal result shape.

```text
q, r <- 7 div2 3
```

Expected values: `q = 2`, `r = 1`.

### `plot`

Demonstrates call-site tuple splicing.

```text
*plot (x y color transparency) -> (success?)
*coord2 -> (x y)
coord2 <- 3, 9
success? <- plot (coord2 Red 50%)
```

### `do while`

Demonstrates user-minted control syntax.

```text
*syntax do _ while _ end expand
  _1 while _2
```

DiscoveryOne carries a runnable fixture where this syntax prints `1 2 3`
and returns `3`.

### `unless`

Demonstrates that alternate control forms are also user syntax.

```text
*syntax unless _ do _ end expand
  if not _1 then _2 end
```

### `pipeline`

Demonstrates user-minted ergonomic operators.

```text
*syntax _ |> _ expand
  _1 _2

x <- 5 |> square |> double
```

### Records

Records should be sugar over named tuples plus generated accessors:

```text
*record Point (x y)
```

This can mint a constructor, field accessors, destructuring support, and
shape metadata.

### Algebraic Constructors

Algebraic data can be represented by minted constructors that produce
tagged tuples:

```text
*type Color = Red | Green | Blue
```

The likely expansion mints `Red`, `Green`, and `Blue` constructors plus
matchable shape metadata.

### Test Arrow

Tests should be mintable syntax rather than a separate test language:

```text
Power 2 10 ->> 1024
```

The test arrow expands to evaluation, comparison, and a deterministic
failure path.

## Current Forthlet Subset

Implemented now:

- `examples/power.flt` as the editable three-line 2D glyph source.
- `scripts/run-flt.sh` validation of that 2D source shape.
- Power calls with integer inputs.
- Precondition failure for non-positive exponent.
- Arity and unknown-word error fixtures.
- A primitive registry entry for multiplication.
- REPL fixture coverage for the current Power session.

Not implemented yet:

- General glyph lexer for arbitrary PAL source.
- General 2D coordinate parser.
- Arbitrary minted names, tuple variables, destructuring, and splicing.
- Registry-driven parsing for all operators and syntax templates.
- First-class tuple values and open tuple checking.
- User-minted records, ADTs, pipelines, tests, modules, and result
  handling.
- DiscoveryOne-style facets or 3D source layers.

## Open Questions

- What is the canonical user-facing name: PAL, Tuplet, or Forthlet for
  this implementation?
- What extension should denote editable PAL source: `.flt`, `.pal`, or
  something else?
- What is the exact 2D parse model for branch glyphs, line alignment,
  tails, and side conditions?
- Which glyphs are required in the first Forth lexer, and which aliases
  can wait?
- Should tuple field names be type-significant, documentation-only, or
  significant only when a definition opts in?
- What is the syntax for boxing a tuple so it is passed as one argument
  instead of being spliced at a call site?
- Are open tuples part of the first real tuple milestone, or deferred
  until records/pipelines?
- Should `:=` be distinct from `<-` as a definitional binding operator?
- Is zero exponent valid for Power in the language reference, even though
  the current Forthlet fixture intentionally rejects `e <= 0`?
- How should syntax expansion hygiene work in a Forth-hosted
  implementation?
- Should recoverable errors be standardized as Result tuples, effects,
  or both?

## Source References

This reference was distilled from local source material in:

- `/Users/mike/github/sw-vibe-coding/tuplet/docs/glyphs.md`
- `/Users/mike/github/sw-vibe-coding/tuplet/docs/grammar.md`
- `/Users/mike/github/sw-vibe-coding/tuplet/docs/tuple-first.txt`
- `/Users/mike/github/sw-vibe-coding/tuplet/docs/language-wishlist.md`
- `/Users/mike/github/sw-vibe-coding/tuplet/docs/dsl-examples.md`
- `/Users/mike/github/sw-vibe-coding/tuplet/demos/`
- `/Users/mike/github/sw-vibe-coding/tuplet-rs/docs/prd.md`
- `/Users/mike/github/sw-vibe-coding/DiscoveryOne/docs/prd.md`
- `/Users/mike/github/sw-vibe-coding/DiscoveryOne/examples/`
