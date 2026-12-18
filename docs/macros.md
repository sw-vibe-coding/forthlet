# Macros: Tuplet code that writes Tuplet code

Status: template macros (step 31) and procedural macros (step 32) are
implemented in `src/macros.fth`: `for each` loops, lists (`⌜ … ⌟ ⟶ L`,
spliced with `{L…}`), hole functions (`{count of xs}`, `{length of x}`),
and `text` and `block` arguments. Still to come: `code` arguments,
pure-Forth `gen` bodies, and host calls while expanding. The design is
final (step 30, 2026-12-16; first recorded 2026-12-09). The language
reference has the summary (Macros); docs/macros-user-guide.md has the
full specification, with worked examples. Every `examples/macro-*.flt`
runs from source (`macro-wrong.flt` shows the errors).

## Goal

A macro runs at **compile time** and produces code. It removes
boilerplate the way Rust's `macro_rules!` and procedural macros, and
Lisp's `defmacro`, do:

- **Templating:** one template, many definitions (`Fields!` makes an
  accessor per field).
- **Code generation:** definitions computed from data (`Enum!` makes
  constants, a count, and a printer with one case per name).
- **Higher-order code:** verbs that take verbs, specialised at compile
  time (`Fold! Sum + 0` makes a summing verb with `+` inlined).
- **Tables to code:** a 2D block of rows becomes checks or dispatch
  (`Examples!` turns a table into tests).

The macro language is Tuplet itself, 2D layout and inline Forth
included. There is no second, smaller language for macros.

## The model

### Minting and calling

A macro is minted like any verb, and its name ends in `!`, both where it
is minted and where it is used, so compile-time code is always visible.
This is Rust's convention (`println!`, `vec!`). `?` stays free for
predicates (`Even?`, whose output is `𝔹`):

```
▪ Fields! ⎛shapeːname  fieldsːname…⎠ ───‣ ⎛code⎠ ⟵ …
Fields! point x y color
```

Its signature is a mapping, as for every verb. The difference is the
kinds of its slots: a macro takes **syntax** and gives **code**.

| Slot kind | Matches at the call | Example |
|---|---|---|
| `name` | one identifier | `point` |
| `verb` | a verb or operator, as a value | `+`, `×`, `Square` |
| `ℤ`, `ℝ`, … | a compile-time constant | `0`, `−2` |
| `text` | a string; the hole gets the text inside the quotes | `"done"` |
| `block` | the 2D block hanging off the call (rows on a rail) | the table in `Examples!` |
| `code` | a quote (not yet) | `⌜ … ⌟` |
| `kind…` | zero or more of that kind, to the end of the row | `fieldsːname…` |

The output is `⎛code⎠`: a sequence of definitions and rows that replaces
the call.

### Quotes are rectangles

`⌜` and `⌟` quote code. Because Tuplet source is 2D, a quote is a
**rectangle**: `⌜` is its top-left corner and `⌟` its bottom-right,
whether it has one row or several (2026-12-17: it was `⌝`, the top-right
corner, which is now an error naming `⌟`). A one-row quote reads like Lisp's quasi-quote; a multi-row quote holds a
whole 2D definition, rails included, with its layout intact
(`macro-fold.flt`). The quote's leftmost code lands at the call's
column, so a quote can be placed anywhere and its rails still line up.
A filled hole can be wider or narrower than `{name}`; the next run of
two or more blanks in that row takes up the difference, so the columns
to its right (a rail) stay where the quote has them.

The ASCII spelling is `quote … end quote`. `quote` stands where `⌜`
would, and the last letter of the closing `quote` where `⌟`
would, so the two words mark the same rectangle. The input method types
the glyphs with `:q(` and `:q)`.

Inside a quote, `{x}` is a **hole**, filled with the value of slot or
local `x` at expansion time. `{xs…}` splices a sequence. This is the same
`{slot}` that inline Forth's `gen` blocks use (step 13), so there is one
substitution rule. Inside a quote, a brace that names one of the
macro's slots or locals is a hole, filled at expansion; any other brace,
and every `{x!}`, is left in the output for the lowering, where it is
an inline Forth slot of the generated verb. A computed hole such as `{count of names}` is any
compile-time expression.

### Emitting

In a macro body, `quote ⟶` adds the quote to the macro's output, the way
`n ❪×❫⟶` accumulates into Power's output. `⟶ cases` adds the filled rows to
a list instead, which a later quote splices with `{cases…}`: the first
row where the hole is, the rest on rows of their own under it
(`macro-enum.flt`). `{count of names}` is the number of elements of a
sequence or block slot, or of rows in a list.

### Phases

```
read 2D source ─▶ lex ─▶ parse ─▶ EXPAND ─▶ check ─▶ compile ─▶ run
                                     ▲  │
                                     └──┘  until no macro calls are left
```

1. **Parse** finds `Name!` calls; their argument rows (and any block on
   their rail) are kept as syntax, not evaluated.
2. **Expand** runs the macro's body at compile time: ordinary Tuplet and
   inline Forth, with the macro's arguments as values. The output
   replaces the call and is parsed in turn. Expansion repeats until no
   calls are left. Two limits stop a runaway macro, and the error names
   the macro chain (`Fold! at 9:6 → Compose! at 3:1 → …`): depth 64,
   and 64 KiB of generated text per top-level call. They are Forth
   `VALUE`s, `MACRO-DEPTH` and `MACRO-BYTES`, so a file can raise them
   (`1000 TO MACRO-DEPTH`). Loops inside a body are bounded by
   `--max-steps`, as all Forth is.
3. **Check and compile** see only expanded code, so the arity checker,
   registry and compiler need nothing new.

A macro is usable from the line after the one that mints it, as in
Forth, where a word exists once its `;` has run.

### Hygiene

The holes a macro fills from its arguments are the caller's names:
`{shape}.{f}` makes `point.x` on purpose. A name a quote introduces
itself (a loop variable, a temporary) is renamed per expansion (`x` to
`x·12`), so it can't capture or shadow the caller's names. This matches
Rust's mixed-site hygiene. Hygiene is the default; `{!x}` is the escape
hatch, for a macro that means to define or capture a name the caller
didn't pass.

### Host calls during expansion

A macro body may make host calls (docs/host-calls.md): embed a file,
or mint a verb per name in a directory. They pass the same gate as at
run time, refused unless forthlet was started with `--allow`, so
expanding untrusted source reaches nothing by default. `Expand!` lists
each host call an expansion made (`| host fs.dir images`).

### Seeing what a macro did

- `Expand! Fold! Sum + 0` (and `EXPAND` at the Forth prompt) prints
  the expansion of one call, each row after `| `, and defines nothing,
  like `cargo expand` or `macroexpand-1`. `EXPAND-FLT ( addr len -- )`
  prints a whole source expanded, and `forthlet --stages` shows it as
  stage 2.
- `MACROS` lists the 2D macros known in the session, with their
  signatures. `1 MTRACE !` (2D) and `1 GEN-TRACE !` (Forth) print each
  step a macro takes; the live demo's Macros page
  (`pages/macros.html`) steps through those traces, one macro at a
  time, in Tuplet 2D and in Forth.
- Errors in expanded code name both places: `error: arity mismatch …
  at 6:14 in the expansion of Fields! at 9:6`. Every generated token
  carries the position of the quote it came from and the call that used
  it.

## Stages: from what you write to what runs

Every definition, with or without macros and inline Forth, goes through
the same four stages, and each one can be shown:

| Stage | What it is | Shown by |
|---|---|---|
| 1. Source | the 2D code you write: macro calls, verbs, inline Forth | the `.flt` file |
| 2. Expanded | every macro call replaced by the code it generates: 2D Forthlet (a filled-in quote, positioned at the call), or Forth for a pure-Forth macro body | `Expand!` (Tuplet), `EXPAND` (Forth), `--stages` |
| 3. Lowered | the Forth source each 2D definition becomes; inline Forth (`forth ⟦ ⟧`, `gen`) is copied in as it is, with `{slots}` filled | `Lower!`, `--stages` |
| 4. Compiled | the threaded code in the dictionary | `SEE name`, `--stages` |

A definition with no macro calls has the same stage 1 and stage 2; a
pure-Forth macro skips from stage 2 straight to stage 4's input (its
output is already Forth). Generated code keeps the position of the call
and of the quote it came from, so an error in stage 3 or 4 names the
source row in stage 1.

Worked example (the live demo's "Stages" example):

1. Source (`examples/stages-1-source.flt`): `Fold! Total + 0` and
   `Fold! Squares ⟦ DUP * + ⟧ 0`, one with an operator and one with
   inline Forth as the operator.
2. Expanded (`examples/stages-2-expanded.flt`): two 2D verbs on rails,
   `▪ Total ⎛xsːℤ…⎠ ───‣ ⎛rːℤ⎠`, whose loop variable became `x·1` and
   `x·2` (hygiene), and whose operator rows read `x·1 ❪+❫⟶` and
   `x·2 ❪⟦ DUP * + ⟧❫⟶`.
3. Lowered: `: TOTAL ( a n -- r ) 0 SWAP 0 ?DO OVER I CELLS + @ + LOOP
   SWAP DROP ;`, and for `SQUARES` the same with `DUP * +` copied in.
4. Compiled: `SEE TOTAL` gives `: TOTAL LIT 0 SWAP LIT 0 (?DO) 36 OVER
   I CELLS + @ + (LOOP) -28 SWAP DROP ;`.

Today stages 3 and 4 are produced by Forth (`EXPAND`, `SEE`); stages 1
and 2 are hand-written until the macro steps make stage 2. Each
implementation step adds its own stage view, with a fixture:

| Step | Adds |
|---|---|
| 12 power-compiled | stages 3 and 4 for 2D verbs: `LOWER-FLT` and `SEE Power`; `forthlet --stages file.flt` (done; the Tuplet-level `Lower!` comes with the macro steps) |
| 14 inline-forth-impl | inline Forth in stage 3, copied in with `{slots}` filled |
| 15 browser-demo-and-docs | a Stages view on the live page: the four stages side by side, rows linked across them |
| 31 macro-templates | stage 2: `Expand!`, with call and quote positions; `stages-2-expanded.flt` parses and equals the expander's output |
| 32 macro-procedural | stage 2 for procedural macros and hygiene renames |

## How it lowers to Forth

Forth already has compile-time execution, so the lowering is direct:

| Tuplet | Forth (lib/core/meta.fth) |
|---|---|
| a macro | a record (name, slots, a program of EMIT and EACH ops, quotes as text) that `src/macros.fth` runs while it expands the source, before parsing |
| a slot or hole value | `ARG ( addr u i -- )`, which copies, and `ARG@` |
| `⌜ … {x} … ⌟ ⟶` | `GEN{ S" … {0} …" +TEMPLATE` |
| computed text | `+GEN`, `+GEN-N`, `+GEN-C`, `+GEN-Q` |
| the expansion replaces the call | `GEN-EVAL`: `EVALUATE` the generated text |
| `Expand!` | `SHOW-GEN` on: print each `| generated line` first |
| `Expand! Fold! Sum + 0` | `EXPAND FOLD: SUM + 0`: run the generator dry, print only |

This turn added the standard words these need: `EVALUATE` (a new
`(EVALUATE)` primitive), `POSTPONE`, `COMPILE,`, `LITERAL`, `CHAR`,
`[CHAR]`, `CMOVE`, `CMOVE>`, `MOVE`, `DEFER`, `IS`, and `S"` and `."`
while interpreting. The live demo's macros example uses only these.

For a Tuplet-output macro, the generated text is Tuplet source: it is
lexed into the token buffer at the quote's origin and parsed like any
other source, so it goes through the same 2D rules.

## Examples

| File | Shows |
|---|---|
| `examples/macro-fields.flt` | templating: one accessor per field |
| `examples/macro-enum.flt` | code generation: constants, count, and a printer with generated cases |
| `examples/macro-fold.flt` | higher-order: `Fold` takes a verb; `Fold!` inlines it; `Compose!` |
| `examples/enum-app.flt` | apps using `Enum!`: a traffic light, rock paper scissors (live demo: "Macros: Enum!") |
| `examples/fold-app.flt` | an app using `Fold!`: a class report, with inline-Forth operators (live demo: "Macros: Fold!") |
| `examples/macro-examples.flt` | a 2D block argument: a table of examples becomes tests |

## Demo app

For a sizeable program that uses everything at once, the source's own 2D
grid should carry the data:

- **Life** (the cellular automaton). Patterns are drawn in the source as
  2D blocks, and `Pattern!` turns a drawing into data. A macro unrolls
  the neighbour count, and inline Forth does the bit work (`LSHIFT`,
  `RSHIFT`). It animates in the browser terminal. Recommended first: it
  is visual and small.
- **Sudoku solver.** The puzzle is a grid in the source. Macros generate
  the 27 unit checks (rows, columns, boxes), the boilerplate case, and
  inline Forth does the candidate bit masks and backtracking. It needs
  more macro features (nested loops in a macro body), so it comes second.

## Plan

Steps follow the inline Forth steps (13 and 14), because quotes share
`gen`'s `{slot}` rule:

1. **macro-forth-foundations.** Done with this design: `EVALUATE`,
   `POSTPONE`, `LITERAL` and the rest, plus `meta.fth`.
2. **macro-design-final.** Done (step 30): the decisions below are
   final and in docs/language-reference.md (Macros).
3. **macro-templates.** Done (step 31). `Name!` calls, `⌜ ⌟` quotes with `{holes}`,
   `name`, `verb` and variadic slots, the expansion loop, `Expand!`,
   and positions in errors. Make `macro-fields.flt` and `macro-fold.flt`
   run from source.
4. **macro-procedural.** Done (step 32). Lists and row splices,
   `{count of xs}` and `{length of x}`, `block` arguments, Forth numbers
   that accept `−`. `macro-enum.flt`, `macro-examples.flt`, `enum-app.flt`
   and `fold-app.flt` run.
5. **life-demo.** Life in Tuplet, with macros and inline Forth, on the
   live page.
6. **sudoku-demo.** Later.

## Decisions

Recorded 2026-12-09 and made final in step 30 (2026-12-16):

1. **Marker:** a macro's name ends in `!`, where it is minted and where
   it is called (`Fields! point x y color`), as in Rust. The first
   choice, `?`, moved to predicates (`Even?`).
2. **Quotes:** `⌜ … ⌟` rectangles, one row or several, typed `:q(` `:q)`; the ASCII
   spelling is `quote … end quote`.
3. **Hygiene:** on by default, with `{!x}` as the escape hatch. A brace
   naming a macro slot or local is a hole; other braces pass through.
4. **Bodies:** a macro body may be pure Forth (a `gen` block, with
   Forth's full compile-time power) or 2D Forthlet with inline Forth.
5. **Limits:** depth 64 and 64 KiB of generated text per top-level
   call (`MACRO-DEPTH`, `MACRO-BYTES`); the error names the chain.
6. **Host calls:** allowed while expanding, behind the same `--allow`
   gate as at run time; `Expand!` lists them.
