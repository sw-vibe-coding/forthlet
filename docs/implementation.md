# Forthlet Implementation

## Purpose

This document describes how the current Forthlet implementation uses
Forth to accept Tuplet 2D source, lex it, parse it, lower it, and run the
result. It is intentionally separate from `docs/language-reference.md`:
the language reference describes Tuplet; this file describes the current
Forth implementation strategy and its present limitations.

## Runtime Host

Forthlet is loaded into the COR24 Forth kernel from `../sw-cor24-forth`.
The main entry script is `scripts/run-fixture.sh`:

1. It checks that `../sw-cor24-forth/forth.s` exists.
2. It appends escaped newlines to `forthlet.fth` and the requested
   fixture.
3. It sends that combined input to `cor24-run --run ../sw-cor24-forth/forth.s`.

The Forth kernel provides the execution environment. Forthlet itself is
the set of words in `forthlet.fth`.

The fixture runner defaults to `90000000` COR24 instructions. That value
is intentionally a little above the current dictionary load cost so every
fixture has enough budget to load `forthlet.fth`, load its source buffer,
and execute its checker word.

## Source Entry Paths

There are three current source entry paths.

### Demo Command

`scripts/demo.sh` is the current user-facing demo index:

```bash
./scripts/demo.sh list
./scripts/demo.sh run power
./scripts/demo.sh run tuple-operators
```

The list format is:

```text
name|label|description
```

Labels distinguish the implementation level:

- `runtime`: executes behavior in the current Forthlet implementation.
- `trace`: emits a deterministic parser/checker/runtime trace.
- `shape`: validates editable 2D `.flt` source preservation.

Every listed demo is covered by `scripts/test.sh`.

### Source Token Spans

`scripts/token-spans.sh` is the first source projection path for
editable `.flt` files. It reads source directly and emits one
non-whitespace token per line:

```text
row:column token
```

Rows and columns are one-based. Columns count Unicode characters, not
UTF-8 bytes. The command currently preserves token text as it appears in
the source instead of canonicalizing glyphs or splitting punctuation.
That keeps the trace close to the editable 2D source buffer while later
work decides the real token classes.

Examples:

```bash
./scripts/token-spans.sh examples/power.flt
./scripts/token-spans.sh examples/tuple-var.flt
```

The `source-token-spans` demo runs both traces.

### Source-Backed Demo Parser

`scripts/parse-flt-demo.sh` is the first parser path that consumes the
source-token span layer instead of byte-buffer Forth fixtures or
grep-only shape checks.

Current supported demos:

```bash
./scripts/parse-flt-demo.sh examples/power.flt power
./scripts/parse-flt-demo.sh examples/typed-var.flt typed-var
./scripts/parse-flt-demo.sh examples/tuple-var.flt tuple-var
./scripts/parse-flt-demo.sh examples/tuple-operators.flt tuple-operators
./scripts/parse-flt-demo.sh examples/plot-splicing.flt plot-splicing
./scripts/parse-flt-demo.sh examples/flow-notation.flt flow-notation
./scripts/parse-flt-demo.sh examples/approx-predicate.flt approx-predicate
```

The Power parser checks the editable three-line 2D source tokens for the
signature, initializer branch, loop phrase, guard, and multiply branch.
It emits:

```text
DEF Power VERB 2 1 INPUTS n e OUTPUTS p
BRANCH init 1
LOOP e times
GUARD e is positive
BRANCH multiply n *
```

The typed-variable parser checks the editable source tokens for both
integer spellings and emits the same registry trace shape as the existing
`PVAR` Forth fixture:

```text
REG var VAR 0 1 TYPE Z HOST CELL
REG var VAR 0 1 TYPE Z HOST CELL
```

The tuple-variable parser checks the editable source tokens for the
declaration and assignment and emits traces equivalent to the existing
`PTUP` and `PTAS` Forth fixture paths:

```text
REG coord2 TVAR 0 2 FIELDS x y HOST TUPLE
SET coord2 2 3 9
```

The tuple-operator parser checks the editable source tokens for the five
operator shapes and emits deterministic operator traces:

```text
OP max 2 1 largest a b
OP max2 2 2 q r a b
OP min2 2 2 a b a b
OP div 2 1 quotient a b
OP div2 2 2 integer fractional a b
```

The plot-splicing parser checks the editable source tokens for the
four-input `plot` signature, `coord2`, `point4`, and both plot call
forms. It emits stable source-shape traces:

```text
PLOT-SIG plot 4 1 x y color transparency success?
PLOT-CALL coord2 source 3 values 4
PLOT-CALL point4 source 1 values 4
```

The flow-notation parser checks canonical glyph tokens for deep-copy
arrows, pipes, binary compound assignment, and unary compound assignment.
It emits stable `FLOW` traces before the demo shows the existing runtime
fixture event codes.

The approximate-predicate parser checks glyph tokens for approximate
equality, plus/minus tolerance, percent tolerance, the standalone
predicate, and deterministic true/false branch examples. It emits stable
`APPROX` traces before the demo shows the existing Forth checker traces.

This parser is still intentionally narrow, but it proves the next input
path: editable `.flt` source to token spans to definition-shaped and
registry-shaped traces.

### Source-Backed Parser Coverage

`scripts/parse-flt-demo.sh` now uses source-token spans as row/column
records for every editable `.flt` demo listed above.

Current structure-aware coverage:

- `power`: exact row and column checks for the branch rail, initializer
  branch, signature/loop/guard anchor row, multiply branch, and closing
  rail.
- `typed-var`: separate row checks for the integer glyph mint row and
  the `Int` alias mint row.
- `tuple-var`: row-shaped checks for declaration, whole-tuple assignment,
  and destructuring.
- `tuple-operators`: row-shaped checks for single-output max, tuple-output
  max/min, quotient, and tuple-output division.
- `plot-splicing`: row-shaped checks for the `plot` signature, tuple
  declarations, tuple assignments, and both call forms.
- `flow-notation`: row-shaped checks for copy arrows, pipes, binary
  compound assignments, and unary compound assignment.
- `approx-predicate`: row-shaped checks for the standalone predicate and
  the true/false branch examples.

The failure tests in `scripts/test.sh` cover missing required source
tokens and moved-row or shifted-column cases. Those tests intentionally
keep another matching token in the file when possible, so they prove the
parser is checking source shape rather than only token presence.

This parser is still fixture-specific. It recognizes the known demo
shapes and emits deterministic traces, but it is not yet a general Tuplet
grammar parser. Important remaining limitations:

- Token records are still plain shell text rather than a structured AST
  or reusable parser data model.
- Row checks are anchored to exact fixture rows, and Power uses exact
  fixture columns.
- The parser does not yet infer signatures, arities, tuple fields, branch
  rails, operator forms, or call splicing from general grammar rules.
- The source-token layer preserves token text but does not yet classify
  glyphs, aliases, identifiers, operators, tuple delimiters, or literal
  forms.
- The source-backed parser emits traces; only the current Power path is
  lowered through `scripts/run-flt.sh` into executable Forth behavior.

The first reusable clause recognizer is the mint anchor row helper.
`require_mint_anchor_row <row> <error>` succeeds when the leftmost token
on the given row begins with the mint glyph, accepting both the split
form (mint glyph and name in separate tokens, as in Power and typed-var)
and the fused form (mint glyph attached to the name, as in tuple-var
and plot-splicing). The `typed-var`, `tuple-var`, `plot-splicing`, and
`power` parser cases call this helper instead of their previous
per-demo mint-token checks. The recognizer can also be exercised
directly through `parse-flt-demo.sh <source> mint-anchor-row <row>`,
which prints `MINT-ANCHOR row <row>` on success and `PERR MINT-ANCHOR`
on failure.

The remaining practical generalizations are the other clause
recognizers planned in `docs/plan.md`: typed names, tuple declarations,
assignment rows, branch rails, operator application rows, and call
rows. After those, the parser can build a shared intermediate
representation that the Forth registry, arity checker, and runtime
demos consume instead of each demo maintaining a hand-shaped trace.

### Forth Fixtures

Files under `fixtures/` are Forth scripts. They usually allocate a byte
buffer at `HERE @`, append source bytes with `C,`, terminate the buffer
with byte `126`, then invoke a Forthlet word such as `LEX`, `PARSE`, or
`PWR`.

Example shape:

```text
HERE @
42 C, 80 C, ...
126 C,
PARSE
```

This is not Tuplet source syntax. It is a test harness representation for
feeding bytes to the current Forth words.

### `.flt` Shape Checks

`scripts/check-flt-shape.sh` validates editable `.flt` demo files by
name. This is a source-preservation check, not semantic execution. It
exists so new demos can be added as real 2D source fixtures before the
Forth parser supports their full behavior.

Current checked demo shapes:

- `power`
- `typed-var`
- `tuple-var`
- `tuple-operators`
- `plot-splicing`
- `flow-notation`
- `approx-predicate`

The checker looks for expected source fragments and prints a stable
`SHAPE <demo> OK` line when the authored 2D buffer still has the expected
form.

### `.flt` Runner

`scripts/run-flt.sh` accepts an editable `.flt` file and a call string.
Today it supports only the canonical Power fixture in
`examples/power.flt`.

The script first validates that the file still has the expected canonical
2D Power source shape. It looks for the square mint, tuple brackets,
typed-colon fields, mapping operator, left assignment arrow, branch rail,
initializer branch, loop text, side condition, and multiplication branch.
This check exists to protect the user-facing 2D source from being
silently replaced by the temporary linear fixture form.

The Power demo also runs `parse-flt-demo.sh` over the editable source and
prints the deterministic definition trace. After shape validation,
`scripts/run-flt.sh` builds a temporary Forth fixture containing the
current ASCII lowering of the Power definition, invokes `PARSE`, then runs
one supported call:

```text
Power(2, 8) -> 2 8 PWR
Power(3, 4) -> 3 4 PWR
Power(5, 0) -> 5 0 PWR
```

That temporary fixture is an internal representation. The editable source
remains the 2D `.flt` file.

## Lexing

Lexing is implemented in Forth by words in `forthlet.fth`.

The lexer reads a byte buffer ending in byte `126`. It advances a pointer
through the buffer and emits a simple token trace to UART. The current
token vocabulary is deliberately small:

| Token trace | Meaning |
|---|---|
| `S` | internal mint/operator star byte `42`, `:mint`, or supported mint glyph |
| `I <name>` | identifier |
| `N <digits>` | integer literal |
| `RA` | right arrow `->` |
| `LA` | left arrow `<-` |
| single punctuation | `(`, `)`, `,`, `:`, `>`, `=` |
| `E <byte>` | malformed or unsupported byte |

Identifiers may include digits after letters for arity-bearing names such
as `coord2`, and may end with `?` for Boolean-style demure names such as
`success?`. The lexer also folds the supported integer glyph spelling to
`I Z`.

Key lexer words:

- `ALP`, `DIG`, `IDCH`: classify identifier and digit bytes.
- `LID`: emit an identifier token.
- `LNUM`: emit a number token.
- `LCOMMENT`: skip a line comment.
- `LTOK`: classify and emit one token.
- `LEX`: loop over the byte buffer until terminator `126`.

The lexer currently handles ASCII source bytes for the temporary internal
form plus the first glyph and alias spellings needed by demos. The
source-token span path handles the canonical `.flt` glyph fixtures. Full
Tuplet source support still needs coordinate-aware 2D lexing and broader
glyph coverage in the Forth lexer itself.

## Parsing

Parsing is currently a narrow recognizer for the Power definition, not a
general Tuplet parser.

The `PARSE` word checks for this ASCII internal lowering prefix:

```text
*Power (n: Z, e: Z) -> (p: Z) <-
```

It uses `EX` to consume expected bytes. On success, it emits the registry
summary:

```text
REG Power 2 n e 1 p
```

On failure, it emits:

```text
PERR SIG
```

The current Forth parser therefore proves the path from a lowered Power
signature to a callable registry entry, but it does not yet parse
arbitrary 2D Tuplet source, arbitrary minted names, syntax templates, or
tuple destructuring. The user-facing Power source is parsed through
`scripts/parse-flt-demo.sh` from token spans.

The `PVAR` word recognizes the first scalar typed-variable forms in the
internal lowering syntax:

```text
* var:Z
* var:Int
```

It also accepts the supported mint glyph plus integer glyph spelling.
All three successful spellings normalize to:

```text
REG var VAR 0 1 TYPE Z HOST CELL
```

Malformed typed-variable declarations currently emit:

```text
PERR VAR
```

This parser path is intentionally narrow: it proves typed scalar variable
registration before general minted-name parsing exists.

The `PTUP` and `PTAS` words recognize the first tuple-variable demo path
in the internal lowering syntax:

```text
*coord2 -> (x y)
coord2 <- 3, 9
*coord2 -> (x y) <- 3, 9
```

The declaration registers `coord2` as a zero-input, two-output tuple
variable verb with fields `x` and `y`:

```text
REG coord2 TVAR 0 2 FIELDS x y HOST TUPLE
```

The assignment emits:

```text
SET coord2 2 3 9
```

The one-stroke initializer emits both lines. This is still a
deterministic parser/checker trace; general tuple storage and execution
come later.

The tuple arity checks read `.flt` source and the registry
(`src/checker.fth`, `CHECK-FLT`; `scripts/check-flt.sh FILE`). A mint
row puts its name in the registry with its shape: `▪ varːℤ` is a
variable of one cell, and `▪coord₂ ───‣ ⎛x y⎠` is a tuple type of two
cells with fields `x` and `y`. A row that takes a value apart is
checked against the shape of the name on its right:

```text
a , b ⟵ coord₂
a ⟵ coord₂
a , b ⟵ var
```

The two-to-two destructuring emits:

```text
OK ARITY expected 2 actual 2
```

and the mismatches name both arities, the targets written and the
cells the registry says the name has:

```text
error: arity mismatch: expected 1 actual 2
error: arity mismatch: expected 2 actual 1
```

Nothing in the checker knows `coord2` or `var`: both numbers come from
the entries. A set row (`coord₂ ⟵ 3 , 9`) must give as many values as
the name has cells, and a name the registry does not have is
`error: unknown word: NAME`. The fixtures are
`fixtures/check-tuple-arity-*.flt`.

The operator demo words provide deterministic runtime behavior for verbs
that return either one value or a tuple of values:

```text
3 9 OMAX  -> 9
3 9 OMAX2 -> 9 3
9 3 OMIN2 -> 3 9
7 3 ODIV  -> 2
7 3 ODIV2 -> 2 1
```

`OMAX` returns the larger input. `OMAX2` returns both inputs ordered
largest first. `OMIN2` returns both inputs ordered smallest first. `ODIV`
prints the integer quotient, and `ODIV2` prints quotient and remainder.
These words are direct Forth demo entry points for the tuple-valued
operator idea. The `tuple-operators` demo now also parses the editable
`.flt` source into source-backed operator shape traces before showing the
runtime fixture results.

Call-site splicing is checked the same way. A declaration row such as
`plot ⎛x y  color  transparency⎠ ───‣ ⎛successˀ⎠` puts `plot` in the
registry with four inputs and one output, and a call counts the cells
its arguments put on the stack: a tuple or variable as many as its
shape says, any other name or number one.

```text
▪coord₂ ───‣ ⎛x y⎠
coord₂ ⟵ 3 , 9
plot⎛coord₂ Red 50%⎠

▪point₄ ───‣ ⎛x y color transparency⎠
point₄ ⟵ 3 , 9 , Red , 50%
plot⎛point₄⎠
```

The trace format is:

```text
CALL <verb> source <arguments> values <cells> inputs <verb's inputs>
```

So `plot⎛coord₂ Red 50%⎠` emits `CALL plot source 3 values 4 inputs 4`:
three arguments provide the four values the four-input `plot` verb
takes. `plot⎛point₄⎠` emits `CALL plot source 1 values 4 inputs 4`. A
call whose cells do not add up is
`error: arity mismatch: plot expects 4 inputs, got 5`. The fixtures are
`fixtures/check-plot-splice-*.flt` and `fixtures/check-splice-errors.flt`.

The `plot-splicing` demo uses the source-backed parser trace over
`examples/plot-splicing.flt` (`src/demos.fth`) as its user-facing
command output.

The `FCHK` word recognizes the first flow-notation demo fixtures. Its
trace is a compact numeric event code:

| Code | Meaning |
|---|---|
| `1` | deep-copy assignment |
| `2` | pipe-to-verb |
| `3` | compound assignment with `+` |
| `4` | compound assignment with binary `op` |
| `5` | compound assignment with unary `fact` |

The fixtures intentionally check equivalent source forms against the
same trace:

```text
a <- b      -> 1
b -> a      -> 1
verb <| data -> 2
data |> verb -> 2
var <-(+) 5 -> 3
a <-(op) b  -> 4
b (op)-> a  -> 4
a <-(fact)  -> 5
```

This proves the first parser/checker surface for arrows, pipes, and
compound assignment notation without attempting the full mutation
taxonomy or runtime mutation semantics.

The `APPCHK` and `APPIF` words recognize the first approximate-predicate
demo fixtures. `APPCHK` accepts the ASCII predicate shape:

```text
a approx b +/- p %
```

and emits:

```text
APPROX 1
```

`APPIF` recognizes two deterministic conditional fixtures:

```text
if 100 approx 102 +/- 5 % then X else Y end -> BRANCH X
if 100 approx 120 +/- 5 % then X else Y end -> BRANCH Y
```

This proves the intended predicate shape and branch selection surface for
one true and one false case. It is not yet a general numeric expression
parser, and glyph spellings for approximate equality remain deferred.

## Registry and Lowering

The current lowering step is hand-shaped around the Power MVP.

`PARSE` emits a registry summary for `Power`. The registry now has two
visible surfaces:

- `RMD` preserves the original singleton multiply primitive dump used by
  the Power MVP tests.
- `RTD` dumps the first table-shaped registry view with multiple entries.

The multiply primitive is represented by:

```text
: RMUL 42 2 1 ;
: RMD ... ;
: PMUL RMUL DROP DROP DROP * ;
```

`RMUL` records the primitive shape for multiplication: operator byte,
input arity `2`, output arity `1`. `RMD` prints the registry entry, and
`PMUL` uses that primitive entry before performing Forth multiplication.

The table-shaped dump currently includes four rows:

```text
PREG * PRIM 2 1 HOST *
PREG Power VERB 2 1 HOST PWR
PREG var VAR 0 1 HOST CELL
PREG coord2 TVAR 0 2 HOST TUPLE
```

This gives later parser work a concrete registry target for primitives,
verbs, scalar variables, and tuple variables. The current table rows are
still narrow Forth words, not a fully general allocation and lookup
system.

The Power body is lowered to direct Forth words:

```text
: POW 1 SWAP BEGIN DUP 0= IF DROP SWAP DROP -1 ELSE >R OVER PMUL R> 1 - 0 THEN UNTIL ;
: PWR DUP 1 < IF DROP DROP PE ELSE POW . THEN ;
```

`POW` implements repeated multiplication. `PWR` is the callable entry
point for `Power`; it checks the exponent precondition, calls `POW`, and
prints the result.

This direct lowering is a placeholder for a future registry-driven
lowering path. The intended path is:

1. Parse 2D Tuplet source into a coordinate-aware AST.
2. Register minted definitions and syntax forms.
3. Check tuple arity and source shape.
4. Lower the checked Tuplet form into Forth words or an internal Forthlet
   IR.
5. Execute the lowered word in the Forth runtime.

## Running

Power calls are currently run by invoking `PWR` with two stack values:

```text
2 8 PWR
3 4 PWR
5 0 PWR
```

Expected behavior:

- `2 8 PWR` prints `256`.
- `3 4 PWR` prints `81`.
- `5 0 PWR` prints `error: precondition failed: e > 0`.
- `parse-flt-demo.sh examples/power.flt power` prints a deterministic
  `DEF`, initializer branch, loop, guard, and multiply branch trace.
- `3 9 OMAX` prints `9`.
- `3 9 OMAX2` prints `9 3`.
- `9 3 OMIN2` prints `3 9`.
- `7 3 ODIV` prints `2`.
- `7 3 ODIV2` prints `2 1`.
- `parse-flt-demo.sh examples/tuple-operators.flt tuple-operators`
  prints deterministic `OP` shape traces for max, max2, min2, div, and
  div2.
- `parse-flt-demo.sh examples/plot-splicing.flt plot-splicing` prints
  deterministic `PLOT-SIG` and `PLOT-CALL` traces.
- `scripts/check-flt.sh` over the `coord2` fixture prints
  `CALL plot source 3 values 4 inputs 4`, and over `point4`
  `CALL plot source 1 values 4 inputs 4`.
- `FCHK` over flow fixtures prints event codes `1` through `5`.
- `APPCHK` over the ASCII approximate predicate prints `APPROX 1`.
- `APPIF` over true and false fixtures prints `BRANCH X` or `BRANCH Y`.

The test fixtures also check arity and unknown-word error messages. Those
errors are currently scripted fixture behavior around the Power path, not
general Tuplet diagnostics.

## REPL

`scripts/repl.sh` loads `forthlet.fth`, runs `FS`, and starts
`cor24-run` in terminal mode. `FS` prints:

```text
Forthlet REPL ready
tuplet>
```

The REPL fixture pastes the Power registration and several calls into the
Forth runtime. This proves that the current words survive a small
interactive session, including continuing after a precondition error.

## Test Coverage

`scripts/test.sh` exercises the current implementation through fixtures:

- smoke loading and prompt output
- Power lexing
- malformed-byte lexing
- Power signature parsing
- bad signature rejection
- multiply primitive registry output
- tuple arity checker traces
- tuple-valued operator demo words
- call-site tuple splicing checker traces
- flow-notation checker traces
- approximate-predicate checker traces
- successful Power calls
- precondition, arity, and unknown-word errors
- scripted REPL session
- `.flt` runner calls against the editable 2D Power source
- source-backed parser traces for Power, typed variables, tuple
  variables, tuple operators, plot splicing, flow notation, and
  approximate predicates

Run it with:

```bash
./scripts/test.sh
```

## Current Boundaries

The current implementation does not yet provide:

- coordinate-aware general 2D lexing
- full glyph or mnemonic token aliases in the Forth lexer
- a general parser for minted definitions
- a registry-driven syntax parser
- general tuple variable storage, destructuring, or call-site splicing
- general source parsing for tuple-valued operator expressions beyond
  the current demo-specific span recognizer
- structure-aware source parsing beyond token-presence checks
- general numeric expression parsing for approximate predicates
- general lowering from Tuplet AST to Forth words
- general diagnostics with source coordinates

Those are the next implementation concerns after the Power slice.
