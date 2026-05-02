# Tuplet Ideas

## Purpose

This file is a parking lot for recent Tuplet language ideas. It is not
the formal language reference and it is not an implementation plan. Use
it to preserve rationale, examples, candidate requirements, and future
test ideas before they are promoted into `docs/language-reference.md`,
`docs/implementation.md`, or executable Forthlet tests.

Many examples below were captured before the canonical Tuplet glyph
surface was corrected. Treat ASCII arrows, `*` minting, ASCII tuple
parens, and digit suffixes such as `coord2` as sketches or internal
lowering notation only. The authoritative rendered source examples are
the `.flt` fixtures, especially `examples/power.flt`,
`examples/tuple-var.flt`, `examples/tuple-operators.flt`, and
`examples/plot-splicing.flt`.

## Tuple-First Direction

Tuplet should treat tuples as a primary semantic unit, not as an
afterthought layered over scalar variables.

Key ideas:

- Tuple values may have names, field names, and positional order.
- Tuple variables should be passed around unboxed.
- A tuple variable can also be a zero-input verb that outputs its fields.
- Tuple variables should be visually recognizable at a glance.
- Tuple arity should be visible to both the reader and the checker.
- A call site may contain fewer names than the number of values supplied,
  because tuple variables can splice their fields into the argument tuple.

Example: see the canonical rendered source in `examples/plot-splicing.flt`.

The call visually contains three argument expressions, but supplies four
values: `coord2` contributes `x` and `y`, then `Red` and `50%` contribute
one value each.

A richer tuple bundle should work without overloading `plot`:

```text
*point4 -> (x y color transparency)
point4 <- 3, 9, Red, 50%

plot(point4)
```

The same `plot` verb accepts the final argument tuple shape. The caller
chooses how much context to bundle.

Open research question: verify the motivator claim that mainstream
languages have no direct support for named tuple variables with this
combination of properties: named, arity-visible, unboxed, callable as an
argument slice, and directly splicable at call sites.

## Tuple Variables

Tuple variables should support declaration, assignment, initialization,
and destructuring.

Separate declaration, assignment, and destructuring are shown in
`examples/tuple-var.flt`. One-stroke mint-and-initialize remains a
planned source-shape variant.

Arity-bearing names such as `coord2` or `point4` are a candidate source
convention. The glyph surface may use subscript numerals, but the ASCII
source and lexer still need a portable spelling.

## Verbs And Tuple-Valued Operators

Tuplet uses "verb" for executable transforms, including functions and
operators. A verb may return a single value or a tuple of values.

Binary operators can therefore have scalar and tuple-valued forms:

```text
largest <- a max b
q, r <- a max2 b

a, b <- a min2 b

quotient <- a div b
integer, fractional <- a div2 b
```

Intended meanings:

- `a max b` returns the larger of two values.
- `a max2 b` returns two values ordered largest first.
- `a min2 b` returns two values ordered smallest first.
- `a div b` returns one quotient-like value.
- `a div2 b` returns integer and fractional parts as a tuple.

Glyph notes:

- `max` may render as CURLY LOGICAL AND U+22CF.
- `min` may render as CURLY LOGICAL OR U+22CE.
- Division may render with the usual division glyph.
- Arity-bearing suffixes such as `2` may render with subscript digits.

Future tests should cover assignment arity, e.g. rejecting assignment of
two outputs to one destination unless a minted syntax form explicitly
changes that rule.

## Minting

Tuplet needs one unified concept of creating, making, defining, or
introducing a language thing. That concept is minting.

Design requirements:

- The same operator mints variables, tuple variables, verbs, operators,
  macros, syntax templates, flow-control directives, primitive bridges,
  constructors, and future definition kinds.
- The mint operator should be diminutive so it fits naturally into 2D
  source.
- `:mint` should be accepted as an ASCII spelling and may also be used as
  an editor trigger for the mint glyph.
- Minting should not be restricted to top-level forms.
- It should be possible to mint a variable on the fly inside a loop or a
  nested expression.

Typed variable examples are now authoritative in `examples/typed-var.flt`.
Both the integer glyph spelling and the `Int` alias mean create a
variable named `var` with integer type. In glyph source, the mint spelling
renders as BLACK SMALL SQUARE U+25AA and the type separator renders as
MODIFIER LETTER TRIANGULAR COLON U+02D0.

## Verb Refinements

A minted verb should be inspectable. Viewing the definition should reveal
the refinements needed for checking, display, and composition.

Current refinement set:

| Refinement | Meaning |
|---|---|
| Arity | Input and output tuple shape, including names and grouping. |
| Purity | Imports and exports, including external reads, writes, and effects. |
| Types | Demure, explicit, and verbose type views. |
| Rank | Precedence for operator or syntax use. |
| Order | Associativity or grouping order. |
| Partiality | Preconditions and postconditions for the verb domain and result. |
| Quad | Error matrix certification across success and failure cases. |

All verb-like definitions should carry a mapping operator in their
signature. This includes functions, operators, syntax templates,
flow-control directives, macros, primitive bridges, and tuple variables.

## Demure Typing

Demure typing is a lightweight fallback when explicit types are omitted.
It uses source spelling conventions as small type signals.

Candidate rules:

| Name form | Demure type |
|---|---|
| starts with uppercase letter | Integer |
| starts with lowercase letter | Real |
| ends with `?` | Boolean |
| ends with `'` | Character |
| ends with `\"` | String |

Examples:

```text
Count
radius
done?
myChar'
myText\"
```

The glyph surface may use diminutive suffix glyphs for character and
string names. The stored source also needs ASCII fallbacks.

## Assignment, Mutation, Arrows, And Pipes

Tuplet should have an explicit mutation model. The current idea is that
there are nine mutation kinds, including eight assignment kinds needed
for practical programming. The full taxonomy still needs to be written.

Settled rule:

```text
a <- b
b -> a
```

Both mean deep-copy from source `b` into destination `a`. The arrow shows
data flow into the mutated noun.

Arrows and pipes differ:

- Arrows flow data to nouns, such as variables and tuple fields.
- Pipes flow data to verbs, such as functions, operators, and filters.

Candidate pipe spellings:

```text
verb <| data
data |> verb
```

Compound assignment should support built-in and user-minted operators:

```text
var <-(+) 5
a <-(op) b
b (op)-> a
a <-(fact)
```

Intended meanings:

- `var <-(+) 5` means `var <- var + 5`.
- `a <-(op) b` and `b (op)-> a` mean `a <- a op b`.
- `a <-(fact)` means `a <- fact(a)` for a unary operator such as
  factorial.

## Selection And Branch Results

Tuplet should let branch expressions feed a destination directly. A
linear ASCII sketch for choosing the maximum value is:

```text
maxy <- if a >= b then
          a ->
        else
          b ->
        end
```

The 2D source surface should make the result arrows visually line up with
the destination and branches.

## Approximate Predicates

Approximate equality with tolerance is a useful demo candidate:

```text
if alpha approx beta +/- rho % then
  X
else
  Y
end
```

The predicate can also stand alone:

```text
a approx b +/- p %
```

Glyph rendering may use Greek letters, approximately-equal, plus/minus,
and percent symbols, but the language should have ASCII spellings that
can be typed on any device.

## Glyph And ASCII Ergonomics

Glyphs are part of the visual identity, but source input must not depend
on a special keyboard.

Requirements:

- Every required glyph needs an ASCII spelling or mnemonic alias.
- The lexer/parser should accept both glyph and non-glyph source input.
- Editors may expand aliases such as `:mint` into glyphs.
- Source may be stored with or without glyphs.
- Pretty-printing may choose glyph output, but it must not rewrite the
  source into a different semantic form.
- The only source form factor is 2D. Any reordered or flattened internal
  representation is internal only.

## Power Completeness Motivation

Turing completeness is necessary but not a satisfying design target by
itself. A language needs sequencing, selecting, and cycling to express
general computation, but those capabilities say little about eloquence.

Tuplet is motivated by a stronger target: power-completeness. A
power-complete language should not prevent a concept, idea, or
abstraction from being expressed with maximum eloquence.

Extensibility is necessary but not sufficient:

- A language that allows extension is not automatically power-complete.
- A language that prevents augmentation cannot be power-complete.

Tuplet's minting model is the practical mechanism for pursuing this
goal: when a concept is missing, the user should be able to mint it into
the language.

## Implementation And TDD Notes

Potential Forthlet implementation slices:

- Lexer support for glyph and ASCII mint spellings.
- Lexer support for integer type aliases such as `Z`, `Int`, and glyph
  DOUBLE-STRUCK CAPITAL Z U+2124.
- Parser support for typed variable minting.
- Parser support for tuple variable minting and whole-tuple assignment.
- Checker support for tuple output arity.
- Runtime support for tuple variables as zero-input verbs.
- Call-site splicing for `plot(coord2 Red 50%)`.
- Tuple-valued operators such as `max2`, `min2`, and `div2`.
- Compound assignment with grouped operators.
- Approximate predicate parsing and execution.

Candidate TDD examples:

```text
typed-var source fixture
tuple-var source fixture
plot-splicing source fixture
q, r <- a max2 b
a, b <- a min2 b
integer, fractional <- a div2 b
```

Acceptance should stay narrow: add one fixture or parser slice at a time,
then promote working behavior from this ideas file into the reference or
implementation docs.

## Open Questions

- What is the exact list of nine mutation kinds and eight assignment
  kinds?
- What ASCII spellings should correspond to each core glyph?
- Should arity-bearing tuple names be required, recommended, or only a
  display convention?
- How should subscript arity be represented in ASCII source?
- What is the exact 2D grammar for tuple variables, tuple-valued
  operators, branch result arrows, and call-site splicing?
- How should Tuplet distinguish a tuple variable invocation from a scalar
  variable reference when both are zero-input reads?
- What is the conflict policy for open tuple update and merge?
- How much of demure typing belongs in the core language versus editor or
  checker presentation?
- How should quad certifications be represented in compact 2D source?
- Which ideas here should become executable tests first?
