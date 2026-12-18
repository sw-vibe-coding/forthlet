# Tuplet Language Reference

## Status

This is an early draft of what makes Tuplet itself Tuplet. It describes
the intended language, not project history.

## What Tuplet Is

Tuplet is a tuple-oriented, mint-extensible, 2D programming language.

A Tuplet program is built from minted definitions. A definition introduces
a name, tuple shape, verb, syntax form, constructor, or primitive bridge.
The central semantic shape is a tuple transform:

```text
(input tuple) -> (output tuple)
```

Tuplet has three defining commitments:

1. The source surface is 2D. Position and alignment are part of the
   syntax. A Tuplet file is not merely a one-line program with decorative
   whitespace, regardless of whether it is written with glyphs or ASCII
   aliases.
2. New language is minted. User code extends the language by minting
   names and syntax forms rather than waiting for compiler changes.
3. Tuples are first-class program structure. Multiple outputs,
   destructuring, tuple splicing, tuple-shaped signatures, and named tuple
   fields are ordinary features.

Tuplet is meant to have the extensibility feel of Forth or Lisp while
making tuple effects visible in the source instead of hiding them on an
anonymous stack or behind ad hoc multiple-return conventions.

## 2D Source Model

Tuplet source is a positioned character buffer. The parser reads
characters with coordinates and recognizes definitions from their spatial
relationships. The 2D buffer is the source form factor.

The canonical Power source in `examples/power.flt` is a three-line 2D
buffer. Its mint operation is on the middle line. The initializer,
signature, side condition, loop, and multiplication branch occupy
different positions in that buffer. That shape is the source syntax; it
must not be flattened into a single line and then called equivalent.

Linear ASCII examples in this document are explanatory notation. They are
useful for tests, logs, and describing semantics, but they are not the
preferred editing surface for the language.

Tools may project the 2D source into internal streams, trees, or byte
buffers for lexing and execution. Those projections are internal
representations. They may reorder lines or collapse spatial relationships
only after the source has been parsed as 2D, and they must not be treated
as the editable source syntax.

### Spatial Roles

A 2D Tuplet definition can place related clauses around the minted name:

- The minted name anchors the definition.
- Input and output tuple signatures attach to the anchor.
- Initial output values can appear on a branch.
- Guards and side conditions can sit beside the control phrase they
  constrain.
- Body expressions can occupy separate rows or branches.

The exact coordinate grammar is still open, but preserving the authored
2D buffer is not open: a conforming Tuplet parser must treat source
position as meaningful.

## Token Spellings

Tuplet tokens may be written with glyphs, plain ASCII spellings, or
editor-friendly mnemonic aliases. The lexer folds these spellings to
canonical token kinds before later phases inspect the program.

Glyphs are optional. They are useful for pretty source, editor display,
and compact 2D notation, but a Tuplet source buffer may be stored with or
without them. Input tools such as Espanso or Emacs may expand mnemonic
aliases into glyphs while editing; the lexer/parser should also be able
to accept the aliases directly.

The extended glyph set must be enterable from any device: desktop
keyboard, phone, keypad, remote terminal, or limited ASCII-only input
method. Every required glyph therefore needs a plain-text spelling or
mnemonic alias. Glyph input is an ergonomic layer, not a hardware
requirement.

The minimal token vocabulary has canonical glyphs plus portable input
aliases. This markdown file is ASCII-only, so glyphs are named by Unicode
name and code point here; the literal rendered examples live in
`examples/*.flt`.

| Role | Canonical glyph | ASCII/editor alias | Legacy/internal spelling |
|---|---|---|---|
| Mint | BLACK SMALL SQUARE U+25AA | `:mint` | `*` in old fixtures only |
| Signature mapping | BOX DRAWINGS LIGHT HORIZONTAL U+2500 repeated plus TRIANGULAR BULLET U+2023 | `:maps` (or `:hr`, `:tri`) | `->` in internal lowering |
| Assignment/body input | LONG LEFTWARDS ARROW U+27F5 | `:<-` | `<-` in internal lowering |
| Data flow right | LONG RIGHTWARDS ARROW U+27F6 | `:->` | `->` in internal lowering |
| Tuple grouping | TOP/BOTTOM PARENTHESIS glyph pair | `:(` `:)` | `(` and `)` in internal lowering |
| Typed colon | MODIFIER LETTER TRIANGULAR COLON U+02D0 | `::` | `:` in internal lowering |
| Operator grouping | MEDIUM LEFT/RIGHT PARENTHESIS ORNAMENT glyph pair | `:o(` `:o)` | `(` and `)` in internal lowering |
| Branch rail | BOX DRAWING glyphs U+256D, U+250A, U+2570 | `:top` `:rail` `:bot` | none |
| Separator | `,` | same | same |
| Slot | `_` | same | same |
| Comment | `#` | same | same |
| Quote (macros) | TOP LEFT CORNER U+231C, BOTTOM RIGHT CORNER U+231F | `:q(` `:q)` to type; `quote … end quote` in source | none |
| Macro name | a name ending in `!` (`Fold!`) | same | none |

Useful language glyphs are also expected to fold into canonical names:

- Integer type: DOUBLE-STRUCK CAPITAL Z U+2124, folded to `Z`.
- Real type: DOUBLE-STRUCK CAPITAL R U+211D, folded to `R`.
- Natural and complex types: folded to `N` and `C`.
- Multiplication: MULTIPLICATION SIGN U+00D7, folded to the registered
  multiply verb.
- Relations: not-equal, less-or-equal, greater-or-equal, approximately
  equal, membership, and similar math symbols.
- Logic: glyph spellings for and, or, and not.

The full alias table is `input/glyphs.tsv` (see the README, "Typing
glyphs"); no alias is the start of another, so each expands the moment
it is complete. The exact mnemonic set is a usability matter, not a semantic one. `:mint`
is the motivating example because it can serve both as a Latin/ASCII
source spelling and as an editor trigger for BLACK SMALL SQUARE.

Type glyphs also have aliases. Tuplet can accept `Z`, `Int`, or `int`
for integer, and `R`, `Real`, or `real` for real. The glyph spellings are
still useful: DOUBLE-STRUCK CAPITAL Z is the mathematical symbol for the
set of integers, and DOUBLE-STRUCK CAPITAL R is the mathematical symbol
for the set of reals.

## Mutation and Assignment

Tuplet needs an explicit model of mutation. The current language
rationale identifies nine kinds of mutation, including eight assignment
kinds that are needed for practical programming. This taxonomy is not yet
fully specified, but Tuplet should not collapse all mutation into the few
ambiguous assignment forms common in other languages.

The first settled assignment rule is directional deep copy:

```text
a <- b
```

This always means deep-copy the value of `b` into destination `a`. The
arrow shows data flow from source to destination while the destination is
being mutated.

Tuplet also allows the equivalent rightward spelling:

```text
b -> a
```

This means the same deep copy as `a <- b`: data flows from `b` into `a`.
The point is that assignment is not inherently left-only. The arrow
direction identifies source and destination.

The exact glyph spellings, ASCII fallbacks, and interaction with the
signature/body arrows still need precise grammar rules.

### Arrows and Pipes

Arrows and pipes have different targets:

- Arrows flow data to nouns: variables, tuple fields, and other
  destinations that are being defined or mutated.
- Pipes flow data to verbs: functions, operators, filters, and other
  executable transforms.

In this document, a verb is a function or an operator.

Both can be oriented left or right. For pipes, the two orientations mean
the same data-to-verb relationship with different visual layout:

```text
verb <| data
data |> verb
```

The exact glyph and ASCII spellings are still open, but the semantic
distinction is not: arrows target noun destinations; pipes target verbs.

Example: accumulate the highest value seen so far by deep-copying the
selected branch result into `maxy`. A plain pseudocode rendering is:

```text
if a >= b then
  maxy <- a
else
  maxy <- b
end
```

The idiomatic Tuplet shape is a 2D branch assignment: `maxy` is the
destination on the left, the conditional chooses a branch, and each branch
uses a result arrow to send its selected value into that destination. An
ASCII sketch is:

```text
maxy <- if a >= b then
          a ->
        else
          b ->
        end
```

Tuplet also needs compound assignment. In C, `var += 5` means:

```text
var = (var + 5)
```

Tuplet should express the same idea with arrow notation:

```text
var <-(+) 5
```

This means mutate `var` by deep-copying the result of `var + 5` back into
`var`. The glyph surface may render the operator in a compact decorated
group between the assignment arrow and the right-hand operand. The data
flow rule remains the same: the arrow identifies the mutated destination,
and the grouped operator identifies how the old destination value combines
with the source value.

The operator in a compound assignment is not limited to built-in
arithmetic. If a user mints a new binary operator, that operator can be
used in the compound assignment group:

```text
a <-(op) b
b (op)-> a
```

Both forms mean:

```text
a <- a op b
```

The leftward spelling puts the destination first. The rightward spelling
puts the source first and points into the destination. In both cases the
arrow still identifies data flow and mutation target.

Unary operators can also be used as compound assignments:

```text
a <-(fact)
```

This means deep-copy the result of applying unary `fact` to `a` back into
`a`; for example, store the factorial of `a` into `a`.

## Minting

The mint operation introduces new language. Tuplet intentionally expresses
the concept of creating, making, defining, or bringing a thing into the
language with one unified operator.

The operator must be diminutive: small enough to sit naturally inside a
2D definition without visually dominating the thing being minted. The
glyph and ASCII spellings are short for that reason. `:mint` is a usable
Latin/ASCII alias and editor trigger, but the core surface wants the
operator itself to be compact.

The same mint operator is used for every kind of definition:

- variables and tuple variables
- verbs and functions
- macros and syntax templates
- flow-control directives
- constructors and tagged data
- primitive bridges
- future definition kinds that still mean "create this language thing"

This is a design rule, not just a spelling convention. Tuplet should not
grow separate top-level creation operators for each category. The kind of
thing being minted can be determined by the surrounding 2D form, the name,
or a keyword such as `syntax`, but the act of definition remains the same.

A binding, verb, tuple shape, constructor, primitive, or syntax template
is invalid as a new definition unless it is minted.

Minting is not restricted to top-level definitions. Tuplet should allow a
new variable to be minted on the fly inside a nested expression or in the
middle of a loop. Scope, lifetime, and visibility for such local minted
names still need exact rules, but the language requirement is that
creation remains available where the computation needs it.

Typed scalar variable examples are in `examples/typed-var.flt`. They use
BLACK SMALL SQUARE for minting and MODIFIER LETTER TRIANGULAR COLON for
the type separator. Both the integer glyph spelling and the `Int` alias
mean create a variable named `var` with integer type.

Tuple variable examples are in `examples/tuple-var.flt`. The canonical
form uses BLACK SMALL SQUARE, an arity-bearing subscript in `coord2`,
the long mapping operator, tuple brackets, and the long left assignment
arrow:

This declares a two-field tuple variable, stores both fields at once,
then destructures the tuple into two scalar bindings. `coord2` is also a
zero-input verb: when invoked, it pushes or contributes its two local
fields, `x` and `y`, as an unboxed tuple.

The same tuple variable can also be minted and initialized in one
statement; that is a source-shape variant of the same definition.

Verb signatures use tuple brackets and the long mapping operator. The
`add` form discussed in `docs/ideas.md` is intended to render as a minted
verb with input tuple `a b`, output tuple `sum`, and a body assignment
from `a + b`.

The checker records input arity, output arity, field names, and any type
tags. The body must produce the output tuple promised by the signature.
This example mints `add` as a two-input verb returning one output named
`sum`. The glyph form may render the input and output tuples with tuple
brackets and the mapping arrow with the long visual arrow, but the tuple
contract is the same: `a` and `b` flow into `add`, and `sum` is produced
from `a + b`.

Syntax template:

```text
:mint syntax do _ while _ end expand
  _1 while _2
```

This declares a two-slot syntax form. The parser should use the minted
syntax registry instead of hard-coding each control form.

Primitive bridge:

```text
:mint syntax _ multiply _ expand
  prim/forth "RMUL"
```

The bridge is the one-word case of inline Forth: `prim/forth "RMUL"`
means `forth [[ RMUL ]]` (see "Inline Forth"). Primitives are named
through minted registry entries.

Every verb-like definition has a mapping operator in its signature. That
includes functions, operators, syntax templates, flow-control directives,
macros, primitive bridges, and tuple variables. The mapping operator
states the tuple effect of the definition: input tuple to output tuple.

## Verb Refinements

A verb is minted. Viewing a minted verb definition should reveal more
than its name and executable body. Tuplet should expose the refinements
that make the verb usable, checkable, and composable. These refinements
are part of the 2D representation of the definition, not separate
metadata hidden in a side file.

The initial refinement set is:

| Refinement | Meaning |
|---|---|
| Arity | Input and output tuple shape: counts, field names, and grouping. |
| Purity | Imports and exports: what the verb reads from outside its input tuple and what effects or external bindings it writes. |
| Types | Type information, with display modes ranging from demure to explicit to verbose. |
| Rank | Precedence: how tightly the verb binds when used as an operator or syntax form. |
| Order | Associativity: how repeated uses group when rank alone is not enough. |
| Partiality | Preconditions and postconditions describing the verb's valid domain and promised result domain. |
| Quad | Error matrix certifications: documented behavior for the relevant success/failure quadrants. |

### Arity

Arity is the tuple contract of the verb. It includes the number and names
of input fields, the number and names of output fields, and any grouping
that affects splicing or destructuring. The `plot` fixture in
`examples/plot-splicing.flt` declares a four-input, one-output verb using
canonical tuple brackets and the long mapping operator. Tuplet should make
that shape visible in the source, the checker, and editor displays.

### Purity

Purity records whether a verb is a pure tuple transform or whether it
imports values/effects from outside the input tuple or exports effects
beyond the output tuple.

The core pure shape is the mapping from an input tuple to an output tuple:

```text
(inputs) -> (outputs)
```

That ASCII arrow notation is explanatory only. Canonical source uses the
long mapping operator shown in `.flt` fixtures.

When a verb reads external state, writes external state, performs I/O, or
depends on an ambient capability, that should be visible in the minted
definition. The exact notation is still open, but the refinement is part
of the language model: hidden imports and exports weaken tuple checking.

### Types

Types are refinable display information. Tuplet should allow at least
three views:

- Demure: infer common types from naming rules when explicit annotation
  is omitted.
- Explicit: show the main field types at the signature.
- Verbose: show full type, constraint, and certification detail.

When a type is not specified, Tuplet falls back to demure typing. Demure
typing uses small naming signals instead of full annotations:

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

`Count` is demure integer, `radius` is demure real, `done?` is Boolean,
`myChar'` is a character, and `myText\"` is a string. The glyph surface
may render the character suffix with an acute-like diminutive suffix and
the string suffix with a double-acute-like diminutive suffix.

The Power example's integer notation belongs to the explicit view. Its
canonical fixture uses typed fields in tuple brackets: `n` and `e` are
integer inputs, and `p` is an integer output.

The source may store enough information for verbose checking while an
editor renders a quieter view.

### Rank and Order

Rank is precedence. Order is associativity.

Together they let minted verbs participate in readable expressions
without hard-coding every operator into the parser. A minted infix verb
such as multiplication needs a rank so it binds more tightly than lower
rank operators, and an order so repeated uses group predictably.

These refinements apply to ordinary operators and to user-minted syntax.
They are part of how Tuplet keeps syntax extensible without making every
expression ambiguous.

### Partiality

Partiality records where a verb is defined and what it promises. It has
two sides:

- Preconditions describe the input domain.
- Postconditions describe the output/result domain.

Power's `e is positive` guard is a precondition. If the input tuple does
not satisfy that condition, the verb is outside its certified domain and
must take the specified error path.

### Quad

Quad is the error matrix certification for a verb. It describes the
expected behavior across the relevant success/failure quadrants, such as:

- valid input and successful result
- valid input and failed result
- invalid input rejected by precondition
- runtime or environmental failure

The exact matrix notation is still open. The key point is that error
behavior should be certified in the minted definition rather than left as
an informal comment or an implementation accident.

## Tuple Semantics

Tuplet should deliver more than multiple return values. Tuples are the
main semantic unit of the language.

The research notes point at a gap in existing languages: many languages
force a choice between anonymous positional tuples and named records or
structs. Tuplet should explore a middle ground where a value can be
compact and tuple-like, but still carry field names, arity, and callable
behavior.

These are design targets, not all settled requirements:

- A tuple value may have named fields and positional order at the same
  time.
- A tuple value may be invoked as an argument bundle, contributing its
  fields to a larger call.
- Tuple arity should be visible to both reader and checker, possibly
  through naming conventions such as `coord2` or glyph/subscript forms.
- Tuple variables should support both whole-value assignment and
  destructuring.
- The caller should be able to choose the amount of bundled refinement:
  `coord2` can provide `x y`, a larger point tuple can provide `x y color
  transparency`, and the same `plot` verb can accept either shape when
  the final argument tuple matches.
- Tuple shape should participate in syntax, checking, editor display, and
  generated code.

### Arity

Every expression has a static output arity. Assignment requires the left
side arity to match the right side arity unless a minted syntax form
explicitly changes the rule.

Verbs may return a single value or a tuple of values. Operators are verbs
too, so a binary operator can have a one-value form and a tuple-returning
form when the spelling makes the output arity clear.

The `div2` spelling is an ASCII explanation of the tuple-valued division
operator. Canonical source uses the division glyph with a subscript-two
arity marker. It produces quotient and remainder as a two-field output
tuple.

Assigning that two-output operator to one target should be rejected: the
output arity is two, but the assignment target arity is one.

### Named Fields

Tuple fields may have names. The `coord2` fixture names its two fields
`x` and `y` in the tuple signature. Field names should matter for
checking, documentation, editor affordances, and safe splicing.
Positional use should remain available for concise numeric code.

### Named Tuple Variables

For tuples to be true first-class citizens, Tuplet needs named tuples:
tuple variables that can be passed around directly while remaining
unboxed. A tuple variable is not merely a boxed record object. When used
in a call site, it can contribute its fields as the tuple it names.

A tuple variable is also a verb with no inputs and with tuple outputs.
The `coord2` fixture demonstrates this: `coord2` is
callable/invokable as a zero-input verb that outputs `x y`.

Tuple variables must also be visually recognizable at a glance in source.
The canonical spelling uses a subscript arity marker, as in the rendered
`coord2` fixture. The suffix tells both reader and checker that the name
contributes two values. Other glyph or typography conventions may exist,
but the source must make tuple variables obvious without requiring hover
text or external metadata.

### Destructuring

Destructuring is ordinary assignment with the long left assignment arrow.
The `tuple-var` fixture destructures `coord2` into `a, b`. Future
destructuring should support nested patterns, renamed fields, partial
matches, and open tuples that preserve extra fields.

### Call-Site Splicing

When a tuple value appears at a call site, it can contribute its fields
to the argument tuple. The `plot-splicing` fixture demonstrates this with
the `plot`, `coord2`, and `point4` definitions.

`coord2` contributes `x` and `y`; `Red` and `50%` each contribute one
value. The call supplies four arguments without requiring field accessors
such as `coord2.x` and `coord2.y`.

This is a key tuple-first promise: a tuple is not just a container passed
as one opaque object. It can also be a first-class argument slice whose
shape participates in arity checking.

Only three names appear at the `coord2` call site, but four values flow
into `plot`.

The caller can choose a larger tuple bundle without overloading `plot`.
With `point4`, only one name appears in the call, but `point4`
contributes the four values `plot` requires. The verb is the same; the
tuple argument shape is what matters.

### Candidate: Open Tuples and Update

Tuplet may support open tuple types:

```text
(x: Int, y: Int, ...)
```

A transform over an open tuple can consume or update known fields while
preserving unknown fields. Tuple update and merge should be first-class
operations with explicit conflict policy: reject conflicts, left wins,
right wins, or use a minted resolver.

### Candidate: Tuple Pattern Dispatch

Pattern matching and syntax matching should work over tuple shape.
Recoverable error handling can be expressed as minted tagged tuples and
minted syntax:

```text
:mint Ok x  := (1, x)
:mint Err m := (0, m)

:mint safe_div (n d) -> (r) <-
  if d = 0 then
    Err "div by zero"
  else
    Ok (n div d)
  end

handle r ok n -> print_int n err m -> print m end
```

Tuplet should not need a separate exception mechanism to express basic
recoverable errors.

### Sequences and verb values

Status: implemented (step 31).

- **A sequence slot** `xsːℤ…` is two cells, like text (`⎛addr len⎠`):
  the address of the elements and their count, the slots `xs` and
  `xs.n` (`: Sum ( xs xs.n -- r )`). A call row passes any number of
  arguments in its place: `Sum(1, 2, 3, 4)`, or `Sum()`. On a rail,
  `loop x over xs` runs the rows below once per element.
- **A verb value** `opːverb` is one cell, an execution token, and
  `x ❪op❫⟶` runs it on the output and x.
- **Inline Forth as an operator:** `x ❪⟦ DUP * + ⟧❫⟶` copies the Forth
  in, as `❪+❫` copies `+`.

## Extensible Syntax

Tuplet keeps the kernel small by making syntax a minted resource.

Control flow, ergonomic operators, tests, records, and tagged data should
be definable in a prelude or user file. A useful rule of thumb: if a form
can be described as a template over slots plus an expansion, it should be
minted rather than built into the compiler.

Examples:

```text
:mint syntax do _ while _ end expand
  _1 while _2
```

```text
:mint syntax unless _ do _ end expand
  if not _1 then _2 end
```

```text
:mint syntax _ |> _ expand
  _1 _2
```

The extensibility target is that a Tuplet user can grow a readable DSL
without leaving Tuplet.

The templates above are the motivating sketch; the mechanism is macros
(next section), whose templates are quotes with holes.

## Inline Forth

Status: implemented (step 16; designed in step 15). The worked
examples are in `examples/inline-forth.flt`, `examples/sum-squares.flt`
and `examples/collatz.flt`.

Tuplet can drop into the host Forth, as PL/SW drops into assembly with
`GEN DO; "..."; END;`. The Forth text is spliced into the colon
definition the verb is lowered to, so it is compiled once, with the
verb, and costs nothing extra at run time. Forth words are case
sensitive and upper case (`DUP`, not `dup`).

### Spellings

| Form | Glyph spelling | ASCII spelling |
|---|---|---|
| Inline | `forth` MATHEMATICAL LEFT WHITE SQUARE BRACKET U+27E6 ... MATHEMATICAL RIGHT WHITE SQUARE BRACKET U+27E7 | `forth [[ ... ]]` (editor aliases `:[` and `:]` type the glyphs) |
| Block | `gen do`, one quoted line of Forth per row, `end` | same |
| Host block | `gen new do ... end`, `gen cor24 do ... end` | same |
| Primitive bridge | `prim/forth "WORD"` | same; it means `forth [[ WORD ]]` |

The text between the brackets, and inside each quoted line, is raw: the
Tuplet lexer does not read it, except for `{...}` (below). In a quoted
line, `""` is one `"`, so Forth's `S" ..."` can be written. A block's
rows must be to the right of the row that opens it, like a loop body,
and its lines are joined with newlines.
Forth numbers accept Tuplet's minus sign `−` (U+2212) as well as `-`, so
a number pasted from Tuplet code (`−2`) means the same in Forth.

### Where it goes, and its stack effect

The position fixes the stack contract. Nothing is declared twice: the
contract comes from the verb's signature or from the row.

| Position | Example | Effect |
|---|---|---|
| The whole body, on the anchor row after the assignment arrow | `Square (x:Z) maps (y:Z) <- forth [[ DUP * ]]` | `( ins -- outs )`, in signature order: the first input deepest, the last output on top |
| A term in an expression | `forth [[ {i} DUP * ]] (+) ->` | `( -- x )`: one value; the accumulator below it is out of reach |
| The right of an assignment | `n <- gen do ... end` | `( -- x1 .. xk )`: one cell per target |
| Alone on a rail row | `gen do "{a} {b} MIN {lo!}" end` | `( -- )`: a statement, which works through slots |

Inputs reach rail code through slots, not the stack: a rail's rows run
on an empty stack, because the lowering moves the inputs into the frame.
In the whole-body form the inputs are on the stack, as in a colon
definition, so `forth [[ * ]]` is a complete verb and `prim/forth` is
its one-word case.

### Slots: `{x}` and `{x!}`

- `{x}` pushes slot `x`: an input, or a local the rail assigns (a loop
  counter, the target of `-> name`, the left of `<-`). It lowers to
  `k SLOT`.
- `{x!}` pops into slot `x` (`k SLOT!`). Writing an input is allowed;
  it changes the frame cell, not the caller's value.
- An unknown name is a compile error, `PERR SLOT`, at that token.
- `{{` is a literal `{`.
- In the whole-body form, slots are available too: when the text names
  one, the lowering frames the inputs and pushes them again, so the
  contract stays `( ins -- outs )`.

The return stack belongs to the lowering (loops, frames). Inline Forth
may use it only in balanced pairs within one fragment. `I` and `J` are
not part of the contract: use the Tuplet loop slot, `{i}`.

### Checking the contract

- **Run time, always.** The lowering records `DEPTH` before the fragment
  (on a small software stack, not the return stack, so `{i}` and the
  frame are unaffected) and compares after. A mismatch prints
  `error: stack effect: SumSquares 4:47 forth [[ ]] left 2, expected 1`,
  sets `FAILED` (the call prints no outputs, as for a failed
  precondition), and drops or zero-fills to the expected depth so the
  verb unwinds cleanly.
- **Compile time.** Each fragment is first compiled alone, in a scratch
  `:NONAME`, so a Forth error (an unknown word, an unbalanced `IF`) is
  reported as `PERR GEN` at the fragment's row and column, with the
  Forth message. Control structures must be balanced within one
  fragment.
- **Statically, later.** The checker (step 41) can compute the effect
  of fragments made of words with known effects and report a mismatch
  before running.

### Hosts

`gen do` must use the core word set every host has (the words the
shared modules use). Words one host lacks go in a host block. Adjacent
host blocks in the same position, with nothing between them, are one
choice: the compiler keeps the block named for its host (`new` for
this Forth, `cor24` for sw-cor24-forth), else a plain `gen do` block in
the group. A group with neither is `PERR HOST`: "Order has no gen
block for host cor24". Every block in a group has the same contract.
A group holds at most one plain `gen do`: a second one is the next
statement, so two plain blocks in a row (as macros often make) both run
(2026-12-17).

### Trust

Inline Forth is trusted code: it can do anything Forth can. A verb that
contains any is marked `host` in the registry (a refinement, shown in
the registry listing like `pure`), and is not assumed pure unless it
says so.

### Lowering

```text
SumSquares, row 4: forth [[ {i} DUP * ]] (+) ->
  becomes:  DEPTH GEN( 1 SLOT DUP * 1 )GEN +   ( 4:47 forth [[ {i} DUP * ]] (+) -> )

Square (x:Z) maps (y:Z) <- forth [[ DUP * ]]
  becomes:  : Square ( x -- y )  DEPTH 1- GEN( DUP * 1 )GEN ;
```

`GEN(` records the depth it is given; `k )GEN` checks that the depth is
the recorded one plus `k`.

### At the top level: storage and helpers

A `gen do "…" … end` block that starts a row at the left margin, outside
any verb, is plain Forth that runs as the file compiles, a line at a
time and in order with the definitions around it. It is where a `.flt`
file declares storage (`CREATE`, `VARIABLE`, `CONSTANT`) and small
helper words that later verbs and macros use. Lowering (stage 3) prints
its lines. `""` in a line is one `"`. From `examples/life.flt`:

```text
gen do "16 CONSTANT H  30 CONSTANT W"
       "CREATE BOARD H CELLS ALLOT  CREATE NEW H CELLS ALLOT"
       ": ROWADDR ( r -- a ) H + H MOD CELLS BOARD + ;"
     end
```

It leaves nothing on the stack, and no other verb can call it: it is not
a verb. Inside a verb, `gen` is a statement, as above.

## Macros

Status: template macros (step 31) and procedural macros (step 32) are
implemented (`src/macros.fth`). The full design, with the phases, the
stages view and the Forth lowering, is docs/macros.md; the specification
with worked examples is docs/macros-user-guide.md. The examples are
`examples/macro-*.flt`, `enum-app.flt` and `fold-app.flt`.

A macro is a verb that runs at compile time: it takes syntax and gives
code, which replaces the call before the checker and compiler see it.

```text
     ▪ Fields! ⎛shapeːname  fieldsːname…⎠ ───‣ ⎛code⎠  ⟵ …
Fields! point x y color
```

### Names end in `!`

A macro's name ends in `!` where it is minted and at every call
(`Fields!`, `Fold!`, `Expand!`), as in Rust, so compile-time code is
always visible. A name ending in `?` is an ordinary verb, by convention
a predicate whose output is `𝔹` (`Even?`).

### Slots take syntax

| Slot kind | Matches at the call | Example |
|---|---|---|
| `name` | one identifier | `point` |
| `verb` | a verb or operator, as a value | `+`, `×`, `Square` |
| `ℤ`, `ℝ`, … | a compile-time constant | `0`, `−2` |
| `text` | a string; the hole gets the text inside the quotes | `"done"` |
| `block` | the rows under the call that begin with a rail `┊` right of its column | a table of examples |
| `code` | a quote (not yet) | `⌜ … ⌟` |
| `kind…` | zero or more of that kind, to the end of the row | `fieldsːname…` |

### Quotes are rectangles

`⌜` is a quote's top-left corner and `⌟` its bottom-right, on one row
or several (`⌝`, the top-right corner, is an error). So a quote holds 2D code with its rails intact; its leftmost
code lands at the call's column. The ASCII spelling is `quote … end
quote`: `quote` stands at `⌜`, and the last letter of the closing
`quote` at `⌟`.

Inside a quote, `{x}` is a hole filled with slot or local `x` at
expansion, and `{xs…}` splices a sequence. A brace that names none of
the macro's slots or locals, and every `{x!}`, passes through to the
generated code as an inline Forth slot. In a macro body, `⌜ … ⌟ ⟶` adds
the quote to the output, and `⌜ … ⌟ ⟶ cases` adds its rows to a list
that a later quote splices with `{cases…}`, one row each. Two hole
functions compute while expanding: `{count of xs}` (elements of a
sequence or block slot, or rows of a list) and `{length of x}`
(characters). `for each in , out in rows` over a block slot binds each
row's two sides of `⟶`.

A macro call is a row of its own: at the left margin, where it makes
definitions, or first after a rail `┊`, where it makes statements inside
a verb (`Dbg! a b`). Slot kinds are `name`, `verb`, `ℤ`, `text` (a
string; the hole gets the text inside the quotes), `block` and `code`
(not yet);
`kind…` takes the rest of the row. Rust's macros done this way, and in
Forth: docs/macro-examples.md.

### Bodies

A body is 2D Tuplet with inline Forth, or pure Forth (a `gen` block),
which has Forth's whole compile-time power (`EVALUATE`, `POSTPONE`,
`lib/core/meta.fth`). A macro can be called from the line after its
mint, as a Forth word exists once its `;` has run.

### Hygiene

Holes filled from arguments are the caller's names: `{shape}.{f}`
makes `point.x` on purpose. A name the quote itself introduces (a loop
variable, a temporary) is renamed per expansion (`x` becomes `x·12`), so
it cannot capture or shadow the caller's names (Rust's mixed-site
hygiene). `{!x}` opts out, for a macro that means to define or capture
a name the caller did not pass.

### Expansion

Parse keeps a macro call's argument rows (and its block) as syntax;
expansion runs the body, the output replaces the call and is parsed in
turn, until no macro calls are left. Two limits stop a runaway macro:
depth 64 and 64 KiB of generated text per top-level call, the Forth
values `MACRO-DEPTH` and `MACRO-BYTES`, which a file can raise. The
error names the chain (`Fold! at 9:6 → Compose! at 3:1`). Loops in a
body are bounded by `--max-steps`, like all Forth.

A body may make host calls (docs/host-calls.md), to embed a file or
mint a verb per directory entry. They pass the same `--allow` gate as at
run time, so expanding untrusted source reaches nothing by default.

### Seeing an expansion

`Expand! Fold! Sum + 0` (and `EXPAND` at the Forth prompt) prints the
expansion of a call and defines nothing (later, with the host calls it
made);
`forthlet --stages` shows source, expanded, lowered and compiled side
by side. Errors in generated code name both places: `error: arity
mismatch … at 6:14 in the expansion of Fields! at 9:6`.

## Examples Beyond Power

### `coord2`

Demonstrates tuple declaration, whole-tuple assignment, one-stroke
mint-and-initialize, and destructuring.

The canonical rendered source is `examples/tuple-var.flt`.

### `div2`

Demonstrates multiple outputs as the normal result shape.

Expected values: `q = 2`, `r = 1`.

### Single and Tuple-Valued Operators

Demonstrates verbs that return either one value or a tuple of values.
Tuplet treats infix operators as verbs, not as a separate category.

The canonical rendered source is `examples/tuple-operators.flt`.

In the glyph surface, `max` may render as CURLY LOGICAL AND U+22CF, and
`min` may render as CURLY LOGICAL OR U+22CE. The arity-bearing forms
use a subscript-two marker and return two values. The max-two form
guarantees its first output is greater than or equal to its second; the
min-two form sorts the two values so the first output is less than or
equal to the second.

### `plot`

Demonstrates call-site tuple splicing.

The canonical rendered source is `examples/plot-splicing.flt`.

### `do while`

Demonstrates user-minted control syntax.

```text
:mint syntax do _ while _ end expand
  _1 while _2
```

### `unless`

Demonstrates an alternate control form as user syntax.

```text
:mint syntax unless _ do _ end expand
  if not _1 then _2 end
```

### Approximate Conditional

Demonstrates a mathematical conditional using approximate equality,
plus/minus tolerance, and percent tolerance. ASCII sketch:

```text
if alpha approx beta +/- rho % then
  X
else
  Y
end
```

The glyph surface may render `alpha`, `beta`, `approx`, and `rho` with
Greek letters, approximate-equal, plus/minus, and percent glyphs. The
semantic requirement is that the condition tests whether `alpha` is close
enough to `beta` under a `rho` percent tolerance, then selects `X` or `Y`.

The underlying predicate can also stand alone:

```text
a approx b +/- p %
```

### `pipeline`

Demonstrates a user-minted ergonomic operator.

```text
:mint syntax _ |> _ expand
  _1 _2

x <- 5 |> square |> double
```

### Records

Records should be sugar over named tuples plus generated accessors:

```text
:mint record Point (x y)
```

This can mint a constructor, field accessors, destructuring support, and
shape metadata.

### Algebraic Constructors

Algebraic data can be represented by minted constructors that produce
tagged tuples:

```text
:mint type Color = Red | Green | Blue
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

## Open Questions

- What extension should denote editable Tuplet source: `.flt`, `.tup`, or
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
- Is zero exponent valid for Power, or is `e > 0` part of the canonical
  example's precondition?
- Should recoverable errors be standardized as Result tuples, effects,
  or both?

## Source References

This reference was distilled from local Tuplet source material in:

- `/Users/mike/github/sw-vibe-coding/tuplet/docs/glyphs.md`
- `/Users/mike/github/sw-vibe-coding/tuplet/docs/grammar.md`
- `/Users/mike/github/sw-vibe-coding/tuplet/docs/research.txt`
- `/Users/mike/github/sw-vibe-coding/tuplet/docs/tuple-first.txt`
- `/Users/mike/github/sw-vibe-coding/tuplet/docs/language-wishlist.md`
- `/Users/mike/github/sw-vibe-coding/tuplet/docs/dsl-examples.md`
- `/Users/mike/github/sw-vibe-coding/tuplet/demos/`
- `/Users/mike/github/sw-vibe-coding/tuplet-rs/docs/research.txt`
- `/Users/mike/github/sw-vibe-coding/tuplet-rs/docs/prd.md`
