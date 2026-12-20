# An APL REPL for Forthlet: design note

Status: planned (saga step `apl-repl`). Not implemented yet.

The APL in `examples/apl.flt` is APL's *semantics* spelled as Forth: postfix,
`V[ 1 2 3 ]` for a vector, and a different verb name for each meaning of a
glyph. This step adds APL's *syntax*: a session that reads ordinary APL
lines, such as

```
      +/⍳10
55
      2 3⍴⍳6
1 2 3
4 5 6
      (⍳3)∘.×⍳4
1 2  3  4
2 4  6  8
3 6  9 12
```

and evaluates and prints them. It hides `V[ ]`, and it shows off the thing
Forthlet's registry gives an APL: one glyph with a niladic, monadic and
dyadic meaning, each one a verb that has its own arity check, with the parser,
not the stack, choosing among them.

Related: [implement-apl.md](implement-apl.md) (the array library and
operators), [apl-from-xetal.md](apl-from-xetal.md) section 9 (the APL\360
prototype this builds on) and section 7 (calls by argument count),
[self-hosting.md](self-hosting.md) (why the lexer is still Forth).

## 1. What exists

| Piece | File | Has | Lacks |
|---|---|---|---|
| APL\360 prototype | `examples/apl360.fth` | tokenizer, right-to-left parser that lowers a line to `:NONAME` Forth, `GLYPH` table with two meanings per glyph, `←` variables, `APL-SESSION`, `)LOWER`, APL error messages | rank 0 to 2 only, its own copy of the array code, no axis brackets, `+.×`, grade, membership or trains |
| Array library | `forth/lib/apl.fth` | arrays of any rank, structural verbs, axes, support for reduce, scan, outer and inner products | any syntax but postfix |
| Operators | `examples/apl.flt` | `Reduce!`, `Scan!`, `Each!`, `Zip!`, `Outer!`, `Inner!`, `Axis!`, trains, typed `array` verbs | a parser |

The REPL joins them: the prototype's parser, the library's arrays, and
`apl.flt`'s verbs as the meanings.

## 2. The parts

### 2.1 `forth/lib/apl-repl.fth`: the parser (Forth)

The tokenizer and the right-to-left lowering from `apl360.fth`, moved onto
`apl.fth` arrays, so that every rank and every verb is available. It
stays Forth because Tuplet has no string or character handling to write a
lexer in, which is one of the self-hosting gaps. It keeps:

- strands: `1 2 3` side by side is one vector, and `¯3` is a negative number;
- parentheses, `←` assignment to workspace variables, and the per-line scratch
  arena (the `apl.fth` ring);
- `)LOWER` (show the Forth a line became), `)OFF`, and the APL error names
  (`SYNTAX ERROR`, `RANK ERROR`, `LENGTH ERROR`, `DOMAIN ERROR`,
  `VALUE ERROR`).

### 2.2 `examples/apl-repl.flt`: the glyph table (Tuplet)

A `Glyph!` macro mints the table. Each meaning is an ordinary
registered verb, so its arity is checked like any other verb's:

```
Glyph! ⍴  Shape     Reshape
Glyph! ⍳  Iota      _
Glyph! -  Neg       Sub
Glyph! ×  Sign      Mul
Glyph! ⌽  Reverse   Rotate[-1]
Glyph! ⊖  Reverse   Rotate
Glyph! ,  Ravel     Catenate
Glyph! ↑  First     Take
```

`_` means "no such meaning". The parser picks the dyadic meaning when a value
stands to the glyph's left and the monadic one otherwise, and uses of a
missing meaning are errors (`SYNTAX ERROR: ⍳ has no dyadic meaning`), never
guesses.

**Operators** are a second table: `/ ⌿ \ ⍀ ¨ ∘. .` map to the macros
`apl.flt` already defines (`Reduce!`, `Scan!`, `Each!`, `Outer!`, `Inner!`).
The first time a line uses `+.×` the macro runs and mints a verb, and later
uses reuse it. So the REPL compiles new verbs from macros as it reads.

**Niladic functions**: a verb with no arguments that `.flt` defines, such
as `Glider` or a `Board`, can be named in a line and is called there. Its
registered arity of zero settles it.

### 2.3 `pages/apl.html`: the page

It has its own page, like `life.html`:

- an APL-style session: input indented six spaces, results flush left;
- a glyph keyboard using the `glyphs.tsv` aliases;
- a `)LOWER` toggle that shows the Forth each line becomes;
- preset lines: Life in one line, the times table, matrix product, grade.

The live demo's examples list links to it.

## 3. Checks

- `examples/apl-repl-demo.txt` and `.out`, plus `scripts/apl-repl-demo.sh`
  (`--record` rewrites the expected output), wired into `scripts/test.sh`.
- Every line is checked against real APL results, including the
  error cases and `-/⍳3` (2: APL reduces from the right).
- The existing `apl` and `apl360` demos still pass.

## 4. Not in this step

User-defined ∇ functions, characters, bracket indexing `A[i]`, and dfns.
apl-from-xetal.md section 9.7 plans all of them.
