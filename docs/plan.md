# Forthlet Plan

## Current Position

Milestone 1, the Power MVP, is complete. Forthlet can load the Forth
harness, lex and parse the narrow Power mint form, register the Power
shape, route multiplication through a primitive registry entry, run good
Power calls, reject bad calls, and preserve the editable three-line 2D
`examples/power.flt` source.

The next goal is to make Forthlet more general without jumping straight
to a full language implementation. The roadmap below turns the ideas in
`docs/ideas.md` into a sequence of narrow, test-driven slices suitable
for demoing Tuplet's 2D syntax and tuple-first concepts.

## Guiding Rules

- Keep semantic implementation in Forth.
- Preserve editable 2D Tuplet source as the user-facing source form.
- Treat flattened or reordered forms as internal projections only.
- Keep each step demoable and covered by fixtures or script tests.
- Prefer lexer/parser/checker traces before runtime behavior.
- Keep glyph input optional by supporting ASCII spellings and mnemonic
  aliases.
- Promote ideas into `docs/language-reference.md` only after the wording
  is stable enough to be treated as language reference material.

## Completed Milestone: Power MVP

Required outputs are already covered:

- `Power(2, 8)` -> `256`
- `Power(3, 4)` -> `81`
- `Power(5, 0)` -> `error: precondition failed: e > 0`

Completed slices:

1. `scaffold-forthlet-docs`
2. `forthlet-forth-harness`
3. `forthlet-lexer-power`
4. `forthlet-parse-power-mint`
5. `forthlet-run-power`
6. `forthlet-power-errors`
7. `forthlet-repl-session`
8. `forthlet-editable-flt-demo`
9. `forthlet-2d-power-source`
10. `forthlet-registry-syntax-plan`

## Next Saga Proposal: Tuplet Demo Generalization

Suggested saga name: `tuplet-demo-generalization`

Goal: support enough general source handling, registry data, tuple shape
checking, and demo fixtures to show Tuplet concepts beyond Power while
staying inside a small Forth implementation.

### Step 1. `demo-source-fixtures`

Create a repeatable source-fixture path for multiple editable `.flt`
demos, not only `examples/power.flt`.

Acceptance:

- add placeholder demo files for typed variable minting, tuple variable
  minting, tuple-valued operators, and plot tuple splicing
- each fixture preserves authored 2D source text
- test harness can name a demo file and verify its expected 2D shape
- no semantic execution is required yet

### Step 2. `token-alias-coverage`

Extend lexer coverage for source spellings needed by demos.

Acceptance:

- ASCII mint spellings include `*` and `:mint`
- existing glyph mint support remains covered
- integer aliases include `Z`, `Int`, and the integer glyph spelling
- source tokens for assignment arrows, mapping arrows, tuple grouping,
  commas, question suffixes, and arity-bearing names are traced
- unsupported glyphs report deterministic lexer errors

### Step 3. `registry-table-core`

Replace singleton registry behavior with a small table that can store
multiple minted entries.

Acceptance:

- registry can insert and dump at least four entries
- entries record name, kind, input arity, output arity, and host action
  or placeholder action
- primitive multiply remains represented as registry data
- Power still runs through the existing tests

### Step 4. `typed-variable-mint`

Parse and register scalar variable minting.

Acceptance:

- the canonical square-mint typed variable source registers `var` as an
  integer variable
- the `Int` alias registers the same integer type
- glyph integer input still folds to the same canonical type
- malformed typed variable declarations produce deterministic diagnostics

### Step 5. `tuple-variable-mint`

Parse tuple variable declarations and whole-tuple assignment.

Acceptance:

- the canonical `coord2` source fixture registers a zero-input,
  two-output tuple variable verb
- the long left assignment form stores both fields together
- a canonical mint-and-initialize source form mints and initializes in one
  statement
- registry dump shows arity, field names, and tuple-variable kind

### Step 6. `tuple-arity-checker`

Add the first general tuple arity checks.

Acceptance:

- `a, b <- coord2` is accepted after `coord2` is minted
- assigning a two-output expression to one destination is rejected
- assigning a one-output expression to two destinations is rejected
- diagnostics name both expected and actual arity

### Step 7. `tuple-valued-operators`

Support demo operators that return one value or tuple values.

Acceptance:

- `largest <- a max b` produces the larger value
- `q, r <- a max2 b` produces values ordered largest first
- `a, b <- a min2 b` produces values ordered smallest first
- `quotient <- a div b` and `integer, fractional <- a div2 b` have
  deterministic demo behavior
- tuple-valued operator arity is checked by the Step 6 checker

### Step 8. `call-site-splicing`

Implement the first call-site tuple splicing demo.

Acceptance:

- `plot(coord2 Red 50%)` checks as four inputs after `coord2` is minted
- `plot(point4)` checks as four inputs after `point4` is minted
- `plot` does not need overloads for these forms
- test output makes visible how many source expressions and runtime
  values were supplied

### Step 9. `flow-notation-demo`

Parse and trace arrows, pipes, and compound assignment notation without
attempting the full mutation taxonomy.

Acceptance:

- `a <- b` and `b -> a` trace as equivalent deep-copy assignment
- `verb <| data` and `data |> verb` trace as pipe-to-verb forms
- `var <-(+) 5` traces as compound assignment
- `a <-(op) b` and `b (op)-> a` trace as equivalent compound assignment
- `a <-(fact)` traces as unary compound assignment

### Step 10. `approximate-predicate-demo`

Add a small predicate demo for approximate equality with tolerance.

Acceptance:

- ASCII form `a approx b +/- p %` parses as one predicate expression
- conditional form with `if ... then ... else ... end` selects the
  correct branch for at least one true and one false fixture
- glyph spellings remain deferred unless Step 2 already supports them

### Step 11. `demo-command`

Package the demos behind a predictable command.

Acceptance:

- one script lists available demos
- one script runs a named demo
- each implemented idea or feature has its own named CLI demo, even when
  the current demo is still a trace rather than full semantic execution
- demos include Power, typed variable minting, tuple variable minting,
  tuple-valued operators, plot splicing, flow notation, and approximate
  predicate examples
- `./scripts/test.sh` runs every demo acceptance fixture

## Next Saga Proposal: Parser Clause Recognizers

The source-backed parser at `scripts/parse-flt-demo.sh` is now
structure-aware, but every demo case still enumerates its own rows and
tokens. This saga replaces those per-demo row specs with a small set of
reusable clause recognizers so multiple demos share the same matchers
and future demos do not need new bespoke recognizers.

### Target Recognizers

Six clause shapes appear across the existing demos and are the first
candidates for reusable recognizers:

- mint anchor: a mint glyph followed by a name, in either the split
  form (mint glyph and name in separate tokens) or the fused form
  (mint glyph attached to the name). Used by typed-var, tuple-var,
  plot-splicing, and Power.
- typed name: a name and a type joined by a typed-colon, supporting
  both the integer glyph form and the `Int` alias form. Used by
  typed-var and the Power signature.
- tuple declaration: a mint anchor followed by a mapping arrow and a
  parenthesized tuple field list. Used by tuple-var and plot-splicing.
- assignment row: a name followed by a left assignment arrow and a
  comma-separated value list. Used by tuple-var and plot-splicing
  initial values.
- branch rail: vertical rail glyphs aligned in a column to indicate
  the start, body, and end of a branched definition. Used by Power.
- operator row: a one-or-two output target followed by a left
  assignment arrow, two operands, and an operator glyph. Used by
  tuple-operators.
- call row: a verb name immediately followed by a parenthesized
  argument list. Used by plot-splicing.

### First Recognizer

Implement the mint anchor recognizer first. It is the smallest clause
reused across the most demos and gives every definition row a shared
entry point that the later recognizers can build on.

Acceptance for the first recognizer:

- one helper takes a row argument and succeeds when that row starts a
  mint, whether the mint glyph is a separate token from the following
  name or fused into the same token as the name.
- existing typed-var, tuple-var, plot-splicing, and Power parser cases
  call this helper in place of their current per-demo mint-token
  checks.
- `./scripts/test.sh` continues to produce the same demo traces and
  the same failure traces (`PERR VAR`, `PERR TVAR`, `PERR PLOT`,
  `PERR POWER`) without modification to expected outputs.
- new tests assert the recognizer matches both split and fused forms
  on real fixtures and rejects rows that do not start with a mint
  glyph.

### Saga Sequencing

Each subsequent recognizer follows the same pattern:

1. Add the recognizer helper alongside the current per-demo specs.
2. Replace the per-demo specs that match the recognizer shape, leaving
   demo output and failure traces unchanged.
3. Add tests that name the recognizer directly so future demos can
   reuse it without re-reading every parser case.
4. Keep at least one demo's per-demo spec until the saga completes as
   a regression check against over-generalization.

### Out Of Scope

- No new demos.
- No changes to runtime behavior or to `examples/*.flt` source.
- No move from row-of-tokens to a tree intermediate representation.
- No glyph or alias additions in the Forth lexer.

## Later Sagas

Self-hosting (fewer primitives, then Tuplet written in Tuplet) is planned
in [self-hosting.md](self-hosting.md); its language prerequisites belong
here as they are scheduled.

### 2D Parser Generalization

Move from shape checks and narrow projections toward a coordinate-aware
parser.

Candidate steps:

- source buffer with row and column coordinates
- token spans that preserve 2D positions
- mint anchor detection
- branch/arm attachment for Power-like definitions
- tuple signature attachment by spatial relationship
- diagnostics with row and column

### Extensible Syntax And Minted Forms

Make minted syntax entries real registry data.

Candidate steps:

- syntax-template registry entries
- hole counting and longest-match lookup
- expansion traces before execution
- minted control forms such as `unless`
- pipe syntax as minted syntax rather than hard-coded parser logic

### Verb Refinement Inspection

Expose minted verb metadata through REPL inspection.

Candidate steps:

- `see Power` or equivalent registry inspection
- arity display
- type display modes: demure, explicit, verbose
- rank and order fields
- partiality/precondition fields
- quad certification placeholders

### Tuple Model Expansion

Generalize beyond `coord2` and `point4`.

Candidate steps:

- named field lookup
- nested destructuring
- open tuple update
- tuple merge conflict policy
- tuple pattern dispatch
- recoverable error tagged tuples such as `Ok` and `Err`

## Deferred: `ENUMS`, list the enum types (after the demo, weekend of 2026-12-19)

Decided on 2026-12-18: build it the proper way (each enum records itself),
not by guessing from names; implement only after the demo.

**Goal.** `ENUMS` lists every enum type made in this session with its
members, for both kinds of enum:

```
ENUMS
color: red green blue
pet: cat dog
LIGHT: RED GREEN YELLOW
```

Today the only ways are to read `.REGISTRY` or `WORDS` and spot the
`TYPE.count` verbs. A scan for names ending in `.count` was rejected: it
is a guess (any verb named `….count` would match), and it misses the Forth
`ENUM:`, which makes `#LIGHT`.

**Design.**

- **A table of enums.** `+ENUM ( addr u count-xt print-xt -- )` records a
  type: its name, and the words that give its count and print a member.
  `ENUMS` walks the table. For each type it prints the name, then calls
  print for 0 … count−1, so the members come from the enum's own words and
  are never stored twice. Recording a name again replaces its entry, which
  is what re-running `Enum! pet …` should do. Reset clears it, as it does
  the dictionary.
- **Where it lives:** `forth/lib/core/meta.fth`, next to `GEN{` and
  `GEN-EVAL`, the Forth macro support. Both enum kinds can then use it,
  and the Forth `ENUM:` works without the 2D front end. The table is a
  few words and one small buffer. If even that is too much in the boot
  dictionary, the alternative is `tools.fth`, with `Enum!` and `ENUM:`
  loading it.
- **The 2D `Enum!`** (`examples/macro-enum.flt`, and its copies in
  `examples/macros/enum*.flt` and `enum-app.flt`) gets one more quote.
  It emits a top-level `gen` block (from step 34, a `gen do … end` at the
  left margin), which runs as the expansion compiles:
  `gen do "S"" {t}"" ' {t}.count ' {t}.print +ENUM" end`
- **The Forth `ENUM:`** (`pages/examples/10-macro-enum.fth`) gets the
  same, in Forth: `S" {0}" ' #{0} ' .{0} +ENUM`, through one more
  `GEN-EVAL`.

**Risks to check.**

- **A top-level `gen` emitted by a quote:** so far top-level `gen` has
  only been written by hand. Check that a quote at the left margin expands
  and runs in order (after the `.count` and `.print` verbs it names).
- **`'` of a minted verb** gives the registry entry; executing that runs
  the verb, so the count and print xts work. `'` does not fail on a
  missing word, so `+ENUM` should check that its xts are not 0.

**Tests and docs.**

- **A new test:** compile `macro-enum.flt`, then `Enum! pet cat dog`, then
  `ENUMS`, and expect `color: red green blue` and `pet: cat dog`. Also run
  the Forth `ENUM:` example and expect `LIGHT: …` and `DAY: …`.
- **Re-bless the outputs this changes:** `fixtures/stages-macro-enum.out`,
  `pages/examples/10-macro-enum.out` (`.MACRO Enum!` gains a quote), and
  the Macros page data (`scripts/macro-pages.sh`, for the Enum entries).
- **Update the docs:** `docs/macros-user-guide.md` (the `Enum!` section,
  and the 3.10 views table: `MACROS`, `.MACRO`, `ENUMS`),
  `docs/flt-vs-fth.md` (the views row) and the demo examples' trailing
  hints.

**Cost:** about 30–45 minutes, plus a republish of the live demo.

## Planning Backlog From Ideas

Keep these items visible until promoted into a saga:

- formalize the nine mutation kinds and eight assignment kinds
- decide ASCII spellings for each required glyph
- decide whether arity-bearing tuple names are required or conventional
- define the exact 2D grammar for tuple variables and branch results
- define how tuple-variable invocation differs from scalar variable read
- document the exact semantics of `max`, `max2`, `min2`, `div`, and
  `div2`
- research the named-tuple motivator claim against existing languages
- decide how much demure typing belongs in the core checker
- design compact notation for quad certifications

## Quality Gates

Every implementation saga should end each step with:

```text
markdown-checker -f "**/*.md"
./scripts/test.sh
```

Code-changing steps should add or update tests before changing behavior.
Documentation-only steps should still run the full script to catch
unexpected regressions.
