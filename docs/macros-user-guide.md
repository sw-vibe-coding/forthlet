| list rows per call / their text | 256 / 16 KiB | `LELS`, `LTXT` |
# Macros in Forthlet: a user guide

A macro is code that runs while your program is being compiled, and
whose output is more program. Forthlet has two kinds:

- **2D macros**, written in Tuplet: `▪ Fold! ⎛…⎠ ───‣ ⎛code⎠ ⟵ ⌜ … ⌟`.
  Implemented by `src/macros.fth` (step 31).
- **Forth macros**, written as ordinary Forth words that build source
  text and evaluate it, using the kit in `forth/lib/core/meta.fth`.

This guide gives the specification of both, piece by piece: every input,
every output, and the type of each. It then works through examples
traced from real runs. For Rust's macros (`dbg!`, `println!`, `assert_eq!`,
`panic!`, try/catch/finally, `include_str!`) written both ways, see
[docs/macro-examples.md](macro-examples.md). The design and its reasons are in
[docs/macros.md](macros.md); the language summary is in
[docs/language-reference.md](language-reference.md) (Macros).

Diagrams use plain ASCII boxes (`+--+`, `-->`), so they can't be
confused with Tuplet's own rail glyphs (`╭ ┊ ╰`).

## Contents

1. [The one idea: macros turn text into text](#1-the-one-idea-macros-turn-text-into-text)
2. [Types: what exists when](#2-types-what-exists-when)
3. [2D macros: the specification](#3-2d-macros-the-specification)
4. [2D macros: worked examples](#4-2d-macros-worked-examples)
5. [Forth macros: the specification](#5-forth-macros-the-specification)
6. [Forth macros: worked examples](#6-forth-macros-worked-examples)
7. [The two side by side](#7-the-two-side-by-side)
8. [Limits](#8-limits)
9. [Not yet built](#9-not-yet-built)

---

## 1. The one idea: macros turn text into text

Both kinds do the same thing. They read some source text, make new
source text, and hand it on to be compiled as if you had typed it.

```
            compile time                                        run time
 +--------------------------------------------------------+   +-----------+
 |                                                        |   |           |
 |  your source ---> MACRO ---> generated source --->     |   |  the      |
 |   (text)          runs        (text)          compiler |-->|  compiled |
 |                                                  |     |   |  words    |
 |                                         threaded code  |   |  run      |
 +--------------------------------------------------------+   +-----------+
```

The difference is where the macro runs, and in what language.

```
 2D (Tuplet)                                  Forth
 -----------                                  -----
 .flt source                                  Forth input line
     |                                            |
     v                                            v
 EXPAND-SRC  (src/macros.fth)                 the Forth interpreter finds
   mints macros, expands calls,                 FOLD: and runs it
   repeats until none are left                    |
     |                                            v
     v                                        FOLD: reads words (WORD),
 expanded .flt text                             fills holes (ARG, +TEMPLATE)
     |                                            |
     v                                            v
 parser + lowering (src/parser.fth,           GEN-EVAL: EVALUATE the text
   src/compiler.fth): Forth source text           |
     |                                            v
     v                                        the interpreter compiles
 EVALUATE: threaded code                        ": SUM ... ;"
```

---

## 2. Types: what exists when

The most important fact about macros: **at expansion time there are no
numbers, tuples or strings as values. There is only text.** Types appear
when the generated code is compiled and run.

```
 +-------------------+     +-------------------+     +----------------------+
 | EXPANSION TIME    |     | COMPILE TIME      |     | RUN TIME             |
 |                   |     |                   |     |                      |
 | every argument is |     | the generated     |     | cells on the stack:  |
 | a piece of source |---->| verb has a        |---->|  ℤ        1 cell     |
 | text: (addr, len) |     | signature with    |     |  text     2 cells    |
 |                   |     | types:            |     |  xsːℤ…    2 cells    |
 | "0" is two chars, |     |  ⎛xsːℤ…⎠ ───‣ ⎛rːℤ⎠|     |  coord₂   2 cells    |
 | not the number 0  |     |                   |     |  verb     1 cell (xt)|
 +-------------------+     +-------------------+     +----------------------+
```

### 2.1 Expansion time: slot kinds (2D macros)

A macro's slots don't have value types. They have **syntax kinds**,
which say which tokens an argument may be. Whatever matches is bound as
**text**: the address and length of those characters in the source.

| Kind, as written in the mint | Kind code | Matches at the call (tokens) | Bound to (text) | Example |
|---|---|---|---|---|
| `name` | 0 | one identifier | its characters | `Sum`, `point`, `point.x` |
| `verb` | 1 | any one token: an identifier, an operator, inline Forth, a string | its characters, brackets included | `+`, `×`, `MAX`, `Square`, `⟦ DUP * + ⟧` |
| `ℤ` (or `Z`, `Int`, `int`) | 2 | a number, or `−`/`-` followed by a number on the same row | its characters, sign included | `0`, `−1` |
| `text` | 4 | a string `"…"` | the text inside the quotes | `Say! "done"` gets `done` |
| `block` | 5 | the rows under the call that begin with a rail `┊` to the right of the call's column | a list of texts, one per row: the text after the `┊`, trimmed | `rowsːblock` gets `3 ⟶ 9`, `4 ⟶ 16` |
| `code` | 3 | accepted in a mint; a call reports "a quote (not yet)" | none yet | a later step |
| *kind*`…` (any kind, then `…`) | the kind, plus sequence = true | zero or more of that kind, to the end of the row | a list of texts | `fieldsːname…` gets `x y color` |

Inside the macro, two more kinds of text are bound by `for each`:

| Bound by | Name | Text |
|---|---|---|
| `for each f , i in fields` | `f` | the current element of the sequence (one argument's text) |
| | `i` | the element's index, written in decimal: `0`, `1`, `2` |
| `for each in , out in rows` (over a `block` slot) | `in`, `out` | the row's two sides of `⟶`, trimmed (`3`, `9`). With one name, the whole row |
| `⌜ … ⌟ ⟶ cases` | `cases` | a **list**: the filled rows of every such quote, in order. `{cases…}` splices them |

### 2.2 Run time: the types of generated verbs

Once expanded, the code is an ordinary Tuplet verb, and its slots have
real types. A Tuplet signature is a Forth stack effect: each slot is one
or more cells.

| Slot in a signature | Cells | Slot names in the lowered Forth | A call row passes |
|---|---|---|---|
| `nːℤ` | 1 | `n` | a number |
| `sːtext` (with `▪ text ───‣ ⎛addr len⎠` minted) | 2 | `s.addr s.len` | a string literal `"…"`, spliced as its address and length |
| `aːcoord₂` (a tuple type) | 2 | `a.x a.y` | a tuple variable, spliced as its cells |
| `xsːℤ…` (a sequence) | 2 | `xs xs.n` (address, count) | any number of arguments, copied to a buffer |
| `opːverb` | 1 | `op` (an execution token) | none from a row yet (Forth can pass `' +`) |

Text and sequences have the same shape, an address and a count:

```
   text  "abc"           sequence  Sum(4, 5, 6)
   +------+-----+        +------+-----+
   | addr | len |        | addr |  n  |        two cells on the stack
   +------+-----+        +------+-----+
      |                     |
      v                     v
   +---+---+---+         +---+---+---+
   | a | b | c | bytes   | 4 | 5 | 6 | cells
   +---+---+---+         +---+---+---+
```

---

## 3. 2D macros: the specification

### 3.1 The whole path

```
  TUPLET ( addr len -- )   or LOWER-FLT, STAGES, EXPAND-FLT, TUPLET-ROWS
     |
     v
  EXPAND-SRC ( addr len -- addr' len' )          src/macros.fth
     |
     |   +--------------------- one PASS ------------------------------+
     |   |                                                             |
     +-->| 1. TOKENIZE the text; find each row's first token           |
     |   | 2. MINT every  ▪ Name! …  row: record the macro, mark its   |
     |   |    rows as definition rows                                   |
     |   | 3. COPY rows to the output buffer, row by row:              |
     |   |      definition row      --> an empty row                   |
     |   |      row starting Name!  --> the rows the macro makes       |
     |   |      any other row       --> copied as it is                 |
     |   | 4. record, for every output row, where it came from          |
     |   +-------------------------------------------------------------+
     |         |
     |         | found a mint or a call?  yes: the output is the next
     |<--------+                               pass's input
     |
     | no: this text is final (with its row map)
     v
  PARSE-FLT: the 2D parser and the compiler see ordinary Tuplet
```

If a pass finds no mint and no call, the original text is used
unchanged and no map is kept. A source without macros pays for one
extra tokenizing pass and nothing else.

### 3.2 Minting a macro

**Grammar** (each piece is one or more tokens on the anchor row):

```
mint      ::=  ▪  NAME!  ⎛ slot { [,] slot } ⎠  ───‣  ⎛ code ⎠  ⟵  body
slot      ::=  NAME ː kind [ … ]          (the … slot, if any, comes last)
kind      ::=  name | verb | ℤ | Z | Int | int | text | block | code
body      ::=  ⌜ … ⌟                       a one-row quote, on the anchor row
            |  (end of row) then ⌜ … ⌟     a rectangle on the rows below
            |  ┊ rail-rows                 a rail (╭ above, ╰ below)
rail-row  ::=  for each NAME [ , NAME ] in SEQ-SLOT
            |  ⌜ … ⌟ [⟶ [LIST]]           ⟶ alone: to the output; ⟶ LIST: to a list
```

The pieces of a mint row, labelled:

```
     ▪ Compose! ⎛nameːname  fːverb  gːverb⎠ ───‣ ⎛code⎠ ⟵  ⌜ ▪ {name} … ⌟
     | |        |  |   |    |                 |    |    |   |           |
     | |        |  |   |    +- more slots     |    |    |   |           +- quote end
     | |        |  |   +- kind: name          |    |    |   +- quote start: the body
     | |        |  +- ː                       |    |    +- ⟵ then the body
     | |        +- slot name                  |    +- output: must be ⎛code⎠
     | +- the macro's name: a letter first,   +- the mapping arrow
     |    then letters/digits, ending in !
     +- mint
```

What the lexer makes of it (real output, `.TOKPOS`: row:col, kind, text):

```
1:8 I Compose!     identifier (! is part of the name)
1:17 (             ⎛
1:18 I name        slot name
1:22 :             ː
1:23 I name        kind
1:29 I f  1:30 :  1:31 I verb
1:37 I g  1:38 :  1:39 I verb
1:43 )             ⎠
1:45 MAP           ───‣
1:50 (  1:51 I code  1:55 )
1:57 LA            ⟵
1:60 QL            ⌜   (a new token kind, K-QL)
1:62 S             ▪
1:64 E 123         {   (not a token of its own: the expander reads the text)
1:65 I name
1:69 E 125         }
1:71 QBR           ⌟   (K-QBR)
```

**What minting does, step by step** (`DEFINE`):

1. Mark the anchor row as a definition row.
2. Read the slots into a table: (name token, kind, sequence?). Errors
   such as "a slot needs a kind" print `PERR MACRO row:col …`.
3. Check `───‣ ⎛code⎠ ⟵`.
4. Read the body:
   - `⌜` on the anchor row: a one-row quote, from `⌜` to the next `⌟`.
   - Nothing after `⟵`, and the next token is `⌜` on a later row: a
     rectangle from `⌜` (its top-left corner) to the next `⌟` (its
     bottom-right corner). `⌝` (top-right) in its place is an error that
     names `⌟`.
   - `┊`: a rail. The rows from `╭` to `╰` are the body; each row right
     of the rail is `for each …` or a quote.
5. Mark every row of the body as a definition row.
6. Lay down the macro's record in the dictionary, and register it by
   name. A later mint of the same name replaces it.

**The record**, as laid down in the dictionary:

```
 macro record                           slots (3 cells each)
 +-------------------+                  +--------+------+-----------+
 | +0  name ---------+--> "Fold!"       | name --+-> "name"         |
 | +1  #slots   (3)  |                  | kind 0 (name)  | seq? 0    |
 | +2  slots --------+----------------> +--------+------+-----------+
 | +3  #ops     (1)  |                  | name --+-> "op"           |
 | +4  ops ----------+--+               | kind 1 (verb)  | seq? 0    |
 +-------------------+  |               +--------+------+-----------+
                        |               | name --+-> "init"         |
                        |               | kind 2 (ℤ)     | seq? 0    |
                        |               +--------+------+-----------+
                        v
 ops (5 cells each): code  a      b       c      d
 +------+--------------------+-------+------+-----+
 | 1    | quote -------------+--+    |      |     |     EMIT: add the quote
 +------+--------------------+--|----+------+-----+
                                |
                                v
 quote record
 +-----------------------+
 | +0 text -------------+--> the rows, dedented, joined by newlines
 | +1 length            |
 | +2 source row   (11) |    where the quote's first row is
 | +3 source col   (14) |    the column of its left edge
 +-----------------------+
```

Op codes: **1 EMIT** (a: the quote) and **2 EACH** (a: the element
name, b: the index name or 0, c: the sequence slot, d: the op just after
the loop's rows).

Real records, printed by a small dump word over the structures above:

```
macro Fold!: 3 slots, 1 ops
  slot 0: name name  kind 0  sequence 0
  slot 1: name op  kind 1  sequence 0
  slot 2: name init  kind 2  sequence 0
  op 0: EMIT quote, from source 11:14, text:
      |                                      ╭|
      |                                      ┊ {init} ⟶|
      |▪ {name} ⎛xsːℤ…⎠ ───‣ ⎛rːℤ⎠ ⟵         ┊ loop x over xs|
      |                                      ┊    x ❪{op}❫⟶|
      |                                      ╰|

macro Fields!: 2 slots, 2 ops
  slot 0: name shape  kind 0  sequence 0
  slot 1: name fields  kind 0  sequence true
  op 0: EACH f, i in slot 1; its rows are ops up to 2
  op 1: EMIT quote, from source 7:64, text:
      |▪ {shape}.{f} ⎛pːaddr⎠ ───‣ ⎛aːaddr⎠ ⟵ forth ⟦ {i} CELLS + ⟧|
```

### 3.3 Quotes: rectangles of text

A quote is stored as text. For a rectangle:

```
 column:  11                                       52               69
           |                                        |                |
 row 11    ⌜                                        ╭                .
 row 12    .                                        ┊ {init} ⟶       .
 row 13    .  ▪ {name} ⎛xsːℤ…⎠ ───‣ ⎛rːℤ⎠ ⟵         ┊ loop x over xs .
 row 14    .                                        ┊    x ❪{op}❫⟶   .
 row 15    .                                        ╰                ⌟
           +------------------ the rectangle ------------------------+
```

1. Take columns 11 to 69 of rows 11 to 15 (columns count characters,
   not bytes).
2. Replace `⌜` and `⌟` by blanks.
3. Find the smallest indent of a non-blank row (here 3, the `▪` row),
   and remove it from every row. This is *dedenting*.
4. Remove the blanks that end each row.
5. Record the source position of the left edge: row 11, column
   11 + 3 = 14.

A one-row quote is the same with one row: the text between `⌜` and `⌟`.

**Everything else on a definition row is dropped.** The anchor row, the
rail rows and the rectangle's rows become empty rows in the output, so
don't put other code on them.

### 3.4 Calling a macro

**Grammar:**

```
call  ::=  NAME!  arg*          the first token on its row, at any column,
                                or the first token after a rail ┊
```

A row whose first token is an identifier ending in `!` is a macro call.
So is a rail row whose first token after `┊` is one: the call is then a
statement inside a verb (docs/macro-examples.md has `Dbg!`, `Say!`,
`Assert!`). Its generated rows keep the rail: the first one starts with
the text left of the call, and the rest with that text's `┊` only. A call
that makes no rows (an empty quote, `⌜ ⌟`) leaves an empty row, or just
the rail.

**Matching arguments** (`CALL-ARGS`), left to right:

```
 Fold! Squares ⟦ DUP * + ⟧ −1         the call row
       |       |           |
       v       v           v
 slots: name   op          init        (from the record)
 kinds: name   verb        ℤ
       |       |           |
 tokens:
   2:12 I Squares    -> name: an identifier          OK  bind name = "Squares"
   2:20 FTH ⟦ … ⟧    -> verb: any one token          OK  bind op   = "⟦ DUP * + ⟧"
   2:32 OP −, 2:33 N 1 -> ℤ: a sign and a number     OK  bind init = "−1"
   end of row        -> all slots filled; nothing left over
```

| What goes wrong | Message |
|---|---|
| no macro has that name | `PERR MACRO 7:6 unknown macro Nope!` |
| a token of the wrong kind | `PERR MACRO 8:13 Twice! wants a name for name` |
| the row ends before a slot is filled | `PERR MACRO 9:end Twice! wants a verb for f` |
| tokens left after the last slot | `PERR MACRO 10:25 Twice! has too many arguments` |

After an error, the call row becomes an empty row and nothing is
generated for it.

**Bindings.** Each non-sequence slot binds its name to its argument's
text. A sequence slot remembers where its arguments start and how many
there are.

```
 Fields! point x y color
         |     |  |    |
         |     +--+----+--- sequence slot "fields": 3 texts
         +----------------- "shape" = "point"

 bindings (newest last)          sequence
 +---------+---------+          +--------+-----------------+
 | shape   | "point" |          | fields | "x" "y" "color" |
 +---------+---------+          +--------+-----------------+
```

### 3.5 Running the macro's program

The program is a list of ops, run in order:

```
 EMIT q          fill quote q and add its rows to the output
 EMIT q ⟶ L      fill quote q and add its rows to list L (not the output)
 EACH f,i in xs  for each element of the sequence:
                   bind f = element text, i = index text ("0", "1", …)
                   (over a block slot, with two names: f = left of ⟶, i = right)
                   run the ops of the loop's rows
                   unbind f and i
```

For `Fields! point x y color`:

```
 op 0  EACH f, i in fields
         |
         +-- f="x"     i="0"  --> op 1 EMIT --> ▪ point.x     … ⟦ 0 CELLS + ⟧
         +-- f="y"     i="1"  --> op 1 EMIT --> ▪ point.y     … ⟦ 1 CELLS + ⟧
         +-- f="color" i="2"  --> op 1 EMIT --> ▪ point.color … ⟦ 2 CELLS + ⟧
```

### 3.6 Filling a quote row

Each quote row is copied one piece at a time (`QFILL`):

| The template has | Rule | Output |
|---|---|---|
| `{x}`, where `x` is bound | a **hole** | the bound text |
| `{xs…}`, where `xs` is the sequence slot | a **splice** | the elements, separated by single blanks |
| `{L…}`, where `L` is a list (`⟶ L`) | a **row splice** | the list's first row where the hole is; each later row on a row of its own below it, with the rails (`┊`) to its left copied |
| `{count of xs}` | a **hole function** | the number of elements of a sequence or block slot, or of rows in a list, in decimal |
| `{length of x}` | a **hole function** | the number of characters in bound text `x` |
| `{y}`, where `y` is not bound | left alone | `{y}` as written: an inline-Forth slot of the *generated* verb |
| an identifier that is the quote's loop variable (`loop x over …`) | **hygiene** | `x·k`, where k is the call's number in this expansion |
| any other identifier | copied | as written |
| a run of 2 or more blanks | **drift**: absorbs width changes (3.7) | fewer or more blanks, at least 1 |
| anything else | copied | as written |

Each generated row starts with the call's column less one blanks (or,
after a rail, the row's text up to the call), so the quote's left edge
lands exactly where the call's name was. Trailing
blanks are removed.

**Hygiene.** The expander scans the quote for `loop NAME over` and
renames `NAME` everywhere in that quote, to `NAME·1` for the first macro
call of the expansion, `NAME·2` for the second, and so on. The count
covers every call in every pass. Two expansions of the same macro then
never share a loop variable, and neither can capture a name of yours.
Names in the signature (`xs`, `r`) aren't renamed: they belong to the
generated verb alone.

### 3.7 Drift: keeping rails straight

A filled hole is rarely as wide as `{name}`. If nothing compensated, a
rail to its right would move. The expander keeps a running **drift**:
the output's column less the template's column. The next run of two or
more blanks takes it up.

```
 template:  ▪ {name} ⎛xsːℤ…⎠ ───‣ ⎛rːℤ⎠ ⟵         ┊ loop x over xs
              ^^^^^^                    ^^^^^^^^^        ^
              6 chars                   9 blanks         x
 output:    ▪ Sum ⎛xsːℤ…⎠ ───‣ ⎛rːℤ⎠ ⟵            ┊ loop x·1 over xs
              ^^^                       ^^^^^^^^^^^^       ^^^
              3 chars:                  12 blanks:         3 chars:
              drift -3                  drift back to 0    drift +2
                                        (┊ stays put)      (end of row: harmless)
```

Each change of drift is recorded as an **anchor** (generated column,
drift from there on), so error positions can be mapped back exactly
(3.9). These are the real anchors for that row (generated row 9 of the
expansion):

```
row 9 anchors: (gen col 11, drift -3) (gen col 44, drift 0) (gen col 54, drift 2)
```

### 3.8 Passes, origins and limits

Generated text may itself call macros. They are expanded in the next
pass. Each call gets an **origin**, which records:

```
 origin: macro | row:col of the call | parent origin | depth | root | bytes made
```

- A call in your source has parent 0, depth 1, and is its own root.
- A call inside generated text has its parent's origin as parent, and
  depth one more. Its row:col is the position in the parent macro's
  quote.
- Depth over `MACRO-DEPTH` (64): `PERR MACRO … macro calls nested
  deeper than 64 (MACRO-DEPTH): Again! at 12:6 → Again! at 5:43 → …`.
- More than `MACRO-BYTES` (65536) bytes generated for one call in your
  source (its root): `PERR MACRO … generated more than 65536 bytes`.

Both limits are values: `1000 TO MACRO-DEPTH`.

### 3.9 The row map: errors point at what you wrote

Every output row records where it came from:

```
 map > 0  : that row of your source (column unchanged)
 map = -o : made by origin o, from quote row QR; source column =
            generated column - drift(at that column) + QC
            (QC = the quote's left column - the call's column)
```

An error is then printed in one of two forms:

```
 full (errors):      PERR BODY 4:69 in the expansion of Bad! at 11:6
                               ^^^^                         ^^^^
                       position in the quote       the call that used it
 short (comments in lowered Forth):   ( 22:6 x·1 ❪+❫⟶ )
                                        ^^^^ the call in your source
```

Worked calculation, from `macro-fields.flt`. The word `forth` in the
generated row `▪ point.x … ⟵ forth ⟦ 0 CELLS + ⟧` is at generated
column 41. That row's anchors are (13, −2), (15, −4) and (50, −6), so
the drift at 41 is −4. The row's QC is +58. So:

```
 source column = 41 - (-4) + 58 = 103      and 103 is where "forth" is in row 7
```

which is why the compiled check reads
`S" point.x 7:103 in the expansion of Fields! at 10:6 forth"`.

### 3.10 Seeing expansions

| Ask | Where | Prints |
|---|---|---|
| `Expand! Name! args` | a row in a .flt source, or at the REPL | the rows one call makes, each after `\| `, indented as the macro wrote them; defines nothing; nested calls aren't expanded |
| `addr len EXPAND-FLT` | Forth | the whole source, expanded |
| `forthlet --stages file.flt` | shell | 1 source, 2 expanded, 3 lowered Forth, 4 compiled |
| `addr len STAGES` | Forth | the same |
| `MACROS` | Forth, or the browser's prompt | every 2D macro known now, with its signature: `Fold! ⎛nameːname  opːverb  initːℤ⎠ ───‣ ⎛code⎠`. Macros stay known across compiles, so this is what `Expand!` and a call can use. Forth macros are ordinary words: `WORDS` lists them |
| `1 MTRACE !` | Forth, before compiling | each call's steps, one per line after `§`: `call`, `bind`, `seq`, `each`, `emit` (with the quote's row), `to`, `fn`, `splice`, `rename`, `row` (each row made), `end` |
| `1 GEN-TRACE !` | Forth | a Forth macro's steps: `bind {i}` (`ARG`), `template`, `eval` (the text `GEN-EVAL` runs), and `compile` / `run` for each word a macro `POSTPONE`s |

The two traces are the data of the **Macros page** of the live demo
(`pages/macros.html`, from the files in `examples/macros/` by
`scripts/macro-pages.sh`): each macro in Tuplet 2D and in Forth, with its
definition, its call sites and every step, highlighted as you step.

### 3.11 At the prompt

| Typed | CLI REPL, TUI REPL, browser |
|---|---|
| a row whose first word starts with a letter, contains a lower-case letter and ends in `!` (`Fold! Sum + 0`) | sent as 2D source (`FLT{ … }FLT FLT-SRC TUPLET`) |
| `▪ … ⟵` with nothing after `⟵` | starts a block, kept open until its quote's `⌟` |
| `C!`, `SLOT!` (all upper case) | Forth, as before |

Macros stay defined across lines: mint at one prompt and call at the
next. They also stay defined across compiles: a macro minted by a file
you compiled can be called, or `Expand!`ed, at the prompt. A call to a
macro nobody minted is `PERR MACRO … unknown macro Name!`; `MACROS`
shows the ones there are.

---

## 4. 2D macros: worked examples

Each example gives the input, every intermediate stage, and the output,
all from real runs.

### 4.1 Compose!: a one-row quote, three slots

**Input:**

```
     ▪ Square ⎛xːℤ⎠ ───‣ ⎛yːℤ⎠ ⟵ forth ⟦ DUP * ⟧
     ▪ Compose! ⎛nameːname  fːverb  gːverb⎠ ───‣ ⎛code⎠ ⟵  ⌜ ▪ {name} ⎛xːℤ⎠ ───‣ ⎛yːℤ⎠ ⟵ forth ⟦ {f} {g} ⟧ ⌟
     Compose! Fourth Square Square
Fourth(3)
```

**Pass 1:**

```
 row 1  ▪ Square …            copied (an ordinary verb)
 row 2  ▪ Compose! …          a mint: recorded, row emptied
 row 3  Compose! Fourth …     a call:
                                name = "Fourth"  f = "Square"  g = "Square"
                                EMIT the quote:
                                  ▪ {name} ⎛xːℤ⎠ ───‣ ⎛yːℤ⎠ ⟵ forth ⟦ {f} {g} ⟧
                                  ▪ Fourth ⎛xːℤ⎠ ───‣ ⎛yːℤ⎠ ⟵ forth ⟦ Square Square ⟧
 row 4  Fourth(3)             copied
```

Note `{f}` and `{g}` inside `⟦ ⟧`: they name macro slots, so they are
holes. Pass 2 finds nothing, so this text is final.

**Stages** (`forthlet --stages`):

```
== 2. Expanded: each macro call replaced by the code it makes
     ▪ Square ⎛xːℤ⎠ ───‣ ⎛yːℤ⎠ ⟵ forth ⟦ DUP * ⟧

     ▪ Fourth ⎛xːℤ⎠ ───‣ ⎛yːℤ⎠ ⟵ forth ⟦ Square Square ⟧
Fourth(3)

== 3. Lowered: the Forth each definition becomes
: Fourth ( x -- y )   ( 3:6 ▪ Fourth ⎛xːℤ⎠ ───‣ ⎛yːℤ⎠ ⟵ )
  DEPTH 1 - GEN(  Square Square  1 )GEN IF S" Fourth 2:90 in the expansion of Compose! at 3:6 forth" GEN-ABORT THEN ;

== 4. Compiled: the threaded code in the dictionary
81
```

**Types:**
- At expansion, `Fourth` and `Square` are text.
- At run time, `Fourth` is `( x -- y )`: one cell in, one cell out.
- `Square` inside the Forth is the registry word, which runs the
  compiled `Square`.
- `Fourth(3)` pushes 3; the result is 81.

### 4.2 Fields!: a rail, `for each`, a sequence slot

**Input** (`examples/macro-fields.flt`):

```
                                                        ╭
     ▪ Fields! ⎛shapeːname  fieldsːname…⎠ ───‣ ⎛code⎠ ⟵ ┊ for each f , i in fields
                                                        ┊    ⌜ ▪ {shape}.{f} ⎛pːaddr⎠ ───‣ ⎛aːaddr⎠ ⟵ forth ⟦ {i} CELLS + ⟧ ⌟ ⟶
                                                        ╰

     Fields! point x y color

point.x(1000)
point.y(1000)
point.color(1000)
```

**The mint:**
- Rows 5 to 8 are definition rows.
- Slot 1, `fieldsːname…`, is a sequence of names.
- The program: op 0 is `EACH f, i in fields` (its rows are op 1); op 1
  is `EMIT` of the one-row quote, which came from row 7, column 64.

**The call** `Fields! point x y color` (row 10, column 6):

```
 bindings: shape = "point"        sequence fields = "x" "y" "color"

 EACH iteration   f        i     generated row
 --------------   -------  ---   ------------------------------------------------------------
 0                "x"      "0"   ▪ point.x ⎛pːaddr⎠ ───‣ ⎛aːaddr⎠ ⟵ forth ⟦ 0 CELLS + ⟧
 1                "y"      "1"   ▪ point.y ⎛pːaddr⎠ ───‣ ⎛aːaddr⎠ ⟵ forth ⟦ 1 CELLS + ⟧
 2                "color"  "2"   ▪ point.color ⎛pːaddr⎠ ───‣ ⎛aːaddr⎠ ⟵ forth ⟦ 2 CELLS + ⟧
```

**Row map of the output** (map −1 is origin 1, `Fields!` at 10:6):

```
 output row 10: map -1  quote row 7  QC +58  anchors (13,-2) (15,-4) (50,-6)
 output row 11: map -1  quote row 7  QC +58  anchors (13,-2) (15,-4) (50,-6)
 output row 12: map -1  quote row 7  QC +58  anchors (13,-2) (19, 0) (54,-2)
```

In the `color` row the drift goes back to 0 at column 19, because
`color` is wider than `{f}`.

**Run:**

```
point.x(1000)       1000
point.y(1000)       1004        (cells are 4 bytes)
point.color(1000)   1008
```

**Types:**
- At expansion, `point`, `x`, `y` and `color` are names (text), and `i`
  is a decimal number written as text.
- `{i}` lands inside inline Forth, where Forth reads `0`, `1` and `2` as
  numbers.
- At run time, each accessor is `( p -- a )`, an address in and an
  address out.

### 4.3 Fold!: a rectangle, hygiene, a sequence in the generated verb

**Input** (from `examples/macro-fold.flt`):

```
     ▪ Fold! ⎛nameːname  opːverb  initːℤ⎠ ───‣ ⎛code⎠ ⟵
          ⌜                                        ╭
                                                   ┊ {init} ⟶
             ▪ {name} ⎛xsːℤ…⎠ ───‣ ⎛rːℤ⎠ ⟵         ┊ loop x over xs
                                                   ┊    x ❪{op}❫⟶
                                                   ╰                ⌟
     Fold! Sum + 0
     Fold! Squares ⟦ DUP * + ⟧ 0
```

**The calls:**

```
 call 1 (hygiene k=1)  name="Sum"      op="+"              init="0"
 call 2 (hygiene k=2)  name="Squares"  op="⟦ DUP * + ⟧"    init="0"
```

**Expanded** (the quote's left edge, `▪`, lands at column 6, where each
call was):

```
                                           ╭
                                           ┊ 0 ⟶
     ▪ Sum ⎛xsːℤ…⎠ ───‣ ⎛rːℤ⎠ ⟵            ┊ loop x·1 over xs
                                           ┊    x·1 ❪+❫⟶
                                           ╰
                                           ╭
                                           ┊ 0 ⟶
     ▪ Squares ⎛xsːℤ…⎠ ───‣ ⎛rːℤ⎠ ⟵        ┊ loop x·2 over xs
                                           ┊    x·2 ❪⟦ DUP * + ⟧❫⟶
                                           ╰
```

**The anchors** (the drift at each change), showing why the rails line
up:

```
 Sum row      (11,-3) {name}->Sum      (44, 0) blanks absorb   (54,+2) x->x·1
 Squares row  (15,+1) {name}->Squares  (44, 0) blanks absorb   (54,+2) x->x·2
 Squares op   (52,+2) x->x·2           (65,+9) {op}->⟦ DUP * + ⟧ (end of row)
```

**Lowered:**

```
: Sum ( xs xs.n -- r )
  0 3 FRAME                                   xs, xs.n and the local x·1
  0                                           {init} ⟶ : the output starts at 0
  1 SLOT 0 ?DO 0 SLOT I CELLS + @ 2 SLOT!     loop x·1 over xs
    2 SLOT +                                  x·1 ❪+❫⟶ : output = output + x·1
  LOOP
  UNFRAME ;
```

**Types:**
- The generated verb takes a sequence, `xsːℤ…`: two cells, the address
  of the elements and their count, lowered as the slots `xs` and `xs.n`.
- A call row `Sum(1, 2, 3, 4)` copies its four arguments to a buffer
  and pushes (buffer, 4).

```
 Sum(1, 2, 3, 4)
        |
        v
 +---+---+---+---+          stack before Sum:  ( buffer 4 )
 | 1 | 2 | 3 | 4 |  buffer
 +---+---+---+---+          result: 10
```

Results: `Sum(1, 2, 3, 4)` is 10, `Product(1, 2, 3, 4)` is 24, and
`Squares(1, 2, 3)` is 14. `Sum()` is 0: an empty sequence is (buffer, 0).

### 4.4 Sums!: a macro that calls a macro (three passes)

**Input:**

```
     ▪ Fold! …                                 (as in 4.3, rows 1-6)
                                         ╭
     ▪ Sums! ⎛namesːname…⎠ ───‣ ⎛code⎠ ⟵ ┊ for each n in names
                                         ┊    ⌜ Fold! {n} + 0 ⌟ ⟶
                                         ╰
     Sums! Total Tally
Total(1, 2, 3)
Tally(10, 20)
```

**Pass by pass** (real runs):

```
 PASS 1: mints Fold! and Sums!; expands Sums! (origin 1, at 11:6)
   output rows 11-12:   Fold! Total + 0          map -1, quote row 9, QC +43
                        Fold! Tally + 0          map -1, quote row 9, QC +43

 PASS 2: expands the two Fold! calls
   origin 2: Fold! at 9:49  parent 1  depth 2  root 1
   origin 3: Fold! at 9:49  parent 1  depth 2  root 1
   output rows 11-15: the Total verb (map -2)   rows 16-20: the Tally verb (map -3)
   loop variables: x·2 and x·3 (Sums! was call 1)

 PASS 3: no mints, no calls: done.
```

```
     origin 1  Sums! at 11:6 (your source)
        |
        +-- origin 2  Fold! at 9:49 (in Sums!'s quote) --> Total
        +-- origin 3  Fold! at 9:49 (in Sums!'s quote) --> Tally
```

An error in `Total` would name the whole chain: "… in the expansion of
Fold! at 9:49 in the expansion of Sums! at 11:6".

Results: `Total(1, 2, 3)` is 6 and `Tally(10, 20)` is 30.

### 4.5 Errors (`examples/macro-wrong.flt`)

```
     ▪ Twice! ⎛nameːname  fːverb⎠ ───‣ ⎛code⎠ ⟵ ⌜ ▪ {name} ⎛xːℤ⎠ ───‣ ⎛yːℤ⎠ ⟵ forth ⟦ {f} {f} ⟧ ⌟
     ▪ Bad! ⎛nameːname⎠ ───‣ ⎛code⎠ ⟵ ⌜ ▪ {name} ⎛xːℤ⎠ ───‣ ⎛yːℤ⎠ ⟵ x ⌟
     ▪ Again! ⎛nameːname⎠ ───‣ ⎛code⎠ ⟵ ⌜ Again! {name} ⌟

     Nope! a                         PERR MACRO 7:6 unknown macro Nope!
     Twice! 12 +                     PERR MACRO 8:13 Twice! wants a name for name
     Twice! Quad                     PERR MACRO 9:end Twice! wants a verb for f
     Twice! Quad Square Square       PERR MACRO 10:25 Twice! has too many arguments
     Bad! Broken                     PERR BODY 4:69 in the expansion of Bad! at 11:6
     Again! forever                  PERR MACRO 12:6 macro calls nested deeper than 64
                                       (MACRO-DEPTH): Again! at 12:6 → Again! at 5:43 → …
```

`Bad!`'s error comes from the parser, not the expander. `▪ Broken … ⟵ x`
has no body it understands. The row map turns the generated position
back into 4:69, the `x` in `Bad!`'s quote, and names the call.

### 4.6 Enum!: lists, a row splice, `{count of …}` (`examples/macro-enum.flt`)

`Enum! color red green blue` makes a constant per name, a count, a
printer and a successor. The printer is the new part. It's one verb
whose body has one row per name, so the macro builds those rows in a
loop, keeps them in a **list**, and splices the list into the printer's
quote afterwards.

```
                                                     ╭
                                                     ┊ for each n , i in names
                                                     ┊    ⌜ ▪ {n} ⎛⎠ ───‣ ⎛vːℤ⎠ ⟵ forth ⟦ {i} ⟧ ⌟ ⟶
                                                     ┊    ⌜ gen do "{v} {i} = IF ."" {n}"" THEN" end ⌟ ⟶ cases
     ▪ Enum! ⎛tːname  namesːname…⎠ ───‣ ⎛code⎠ ⟵     ┊ ⌜ ▪ {t}.count ⎛⎠ ───‣ ⎛nːℤ⎠ ⟵ forth ⟦ {count of names} ⟧ ⌟ ⟶
                                                     ┊ ⌜                                  ╭
                                                     ┊    ▪ {t}.print ⎛vːℤ⎠ ───‣ ⎛⎠ ⟵     ┊ {cases…}
                                                     ┊                                    ╰           ⌟ ⟶
                                                     ┊ ⌜ ▪ {t}.next ⎛vːℤ⎠ ───‣ ⎛wːℤ⎠ ⟵ forth ⟦ 1+ {count of names} MOD ⟧ ⌟ ⟶
                                                     ╰

     Enum! color red green blue
```

**Inputs.** `t` = `color`; `names` = `red green blue` (3 elements).

**The program** (one op per rail row; the printer's quote covers 3 rows,
so its inner rails are not macro rows):

```
 op 0  EACH n, i in names
 op 1     EMIT ⌜ ▪ {n} ⎛⎠ … forth ⟦ {i} ⟧ ⌟              → output
 op 2     EMIT ⌜ gen do "{v} {i} = IF …" end ⌟ ⟶ cases   → list cases
 op 3  EMIT ⌜ ▪ {t}.count … {count of names} ⌟           → output
 op 4  EMIT ⌜ ▪ {t}.print … ┊ {cases…} ⌟                 → output
 op 5  EMIT ⌜ ▪ {t}.next … {count of names} MOD ⌟        → output
```

**Step by step.**

```
 EACH  n="red"   i="0" ─▶ output: ▪ red   … ⟦ 0 ⟧
                        ─▶ cases[0]: gen do "{v} 0 = IF ."" red"" THEN" end
       n="green" i="1" ─▶ output: ▪ green … ⟦ 1 ⟧
                        ─▶ cases[1]: gen do "{v} 1 = IF ."" green"" THEN" end
       n="blue"  i="2" ─▶ output: ▪ blue  … ⟦ 2 ⟧
                        ─▶ cases[2]: gen do "{v} 2 = IF ."" blue"" THEN" end
 {count of names}  ─▶ "3"   (the sequence slot has 3 elements)
 {cases…}          ─▶ cases[0] where the hole is,
                      cases[1], cases[2] on new rows, under it,
                      each with the ┊ to its left copied
```

`{v}` is not a slot or a list of the macro, so it passes through: it
becomes the printer's own inline-Forth slot. Each `cases` row is the
filled quote less the quote's left margin, so it starts at the hole's
column wherever it lands.

**Output** (stage 2):

```
     ▪ red ⎛⎠ ───‣ ⎛vːℤ⎠ ⟵ forth ⟦ 0 ⟧
     ▪ green ⎛⎠ ───‣ ⎛vːℤ⎠ ⟵ forth ⟦ 1 ⟧
     ▪ blue ⎛⎠ ───‣ ⎛vːℤ⎠ ⟵ forth ⟦ 2 ⟧
     ▪ color.count ⎛⎠ ───‣ ⎛nːℤ⎠ ⟵ forth ⟦ 3 ⟧
                                     ╭
     ▪ color.print ⎛vːℤ⎠ ───‣ ⎛⎠ ⟵   ┊ gen do "{v} 0 = IF ."" red"" THEN" end
                                     ┊ gen do "{v} 1 = IF ."" green"" THEN" end
                                     ┊ gen do "{v} 2 = IF ."" blue"" THEN" end
                                     ╰
     ▪ color.next ⎛vːℤ⎠ ───‣ ⎛wːℤ⎠ ⟵ forth ⟦ 1+ 3 MOD ⟧
```

**Running it:** `green()` prints `1`, `color.count()` prints `3`,
`color.next(2)` wraps to `0`, `color.print(1)` prints `green`.
`examples/enum-app.flt` builds a traffic light and rock, paper,
scissors on it.

A list exists for one call: it starts empty each time the macro runs.
A name is a list when some `⌜ … ⌟ ⟶ name` row of the macro adds to
it; `{name…}` only splices once the rows are in, so add before you
splice.

### 4.7 Examples!: a `block` argument (`examples/macro-examples.flt`)

A `block` slot takes **rows**, not tokens: the rows under the call that
begin with a rail `┊` to the right of the call's column. They belong to
the call, so they leave the source (they become blank rows).

```
                                                       ╭
                                                       ┊ for each in , out in rows
                                                       ┊    ⌜ gen do "{in} {verb} {out} = IF ."" ok: {verb}({in}) = {out}"" ELSE ."" FAIL: {verb}({in}) is not {out}"" THEN CR" end ⌟ ⟶ checks
     ▪ Examples! ⎛verbːname  rowsːblock⎠ ───‣ ⎛code⎠ ⟵ ┊ ⌜                                     ╭
                                                       ┊    ▪ {verb}.examples ⎛⎠ ───‣ ⎛⎠ ⟵     ┊ {checks…}
                                                       ┊                                       ╰           ⌟ ⟶
                                                       ┊ ⌜ {verb}.examples() ⌟ ⟶
                                                       ╰

     ▪ Square ⎛xːℤ⎠ ───‣ ⎛yːℤ⎠ ⟵ forth ⟦ DUP * ⟧

     Examples! Square
        ┊ 3   ⟶ 9
        ┊ 4   ⟶ 16
        ┊ −2  ⟶ 4
        ┊ 5   ⟶ 24
```

**Inputs.**

```
 verb = "Square"
 rows = [ "3   ⟶ 9", "4   ⟶ 16", "−2  ⟶ 4", "5   ⟶ 24" ]   (block: 4 rows)
                 │
                 └─ for each in , out in rows: two names over a block
                    split each row at ⟶, both sides trimmed
                      in="3"  out="9"
                      in="4"  out="16"
                      in="−2" out="4"
                      in="5"  out="24"
```

With one name (`for each r in rows`) the loop gets the whole row. Over
a block there is no index: the second name is always the right side.

**The program:** the loop adds one `gen do` check per row to `checks`;
then one quote makes the verb `Square.examples`, with `{checks…}` as its
rail, and the last quote calls it.

**Output** (stage 2, shortened):

```
                                        ╭
     ▪ Square.examples ⎛⎠ ───‣ ⎛⎠ ⟵     ┊ gen do "3 Square 9 = IF ."" ok: … THEN CR" end
                                        ┊ gen do "4 Square 16 = IF ."" ok: … THEN CR" end
                                        ┊ gen do "−2 Square 4 = IF ."" ok: … THEN CR" end
                                        ┊ gen do "5 Square 24 = IF ."" ok: … THEN CR" end
                                        ╰
     Square.examples()
```

**Running it:**

```
ok: Square(3) = 9
ok: Square(4) = 16
ok: Square(−2) = 4
FAIL: Square(5) is not 24
```

The last row is wrong on purpose. `−2` reaches Forth as written: Forth
numbers accept Tuplet's minus sign `−` as well as `-`.

---

## 5. Forth macros: the specification

A Forth macro is an ordinary word. When the interpreter meets it, it
runs at once: it reads the words after it, builds Forth source text, and
evaluates that text, which compiles new words. Nothing here is special
to Forthlet except the small kit in `lib/core/meta.fth`.

### 5.1 The kit

| Word | Stack effect | What it does | Notes |
|---|---|---|---|
| `WORD` | `( "name" -- c-addr )` | the next blank-delimited word of input, as a counted string | **transient**: the interpreter reuses the buffer for the next word |
| `COUNT` | `( c-addr -- addr u )` | a counted string as an address and a length | |
| `ARG` | `( addr u i -- )` | copy text into hole `i` (0 to 9) | each hole holds up to 63 bytes; copying keeps it safe from `WORD` |
| `ARG@` | `( i -- addr u )` | hole `i`'s text | |
| `GEN{` | `( -- )` | empty the generation buffer, `GEN-BUF` | 4 KiB, not checked: keep generated text short |
| `+GEN` | `( addr u -- )` | append text | |
| `+GEN-C` | `( c -- )` | append one character | |
| `+GEN-BL` | `( -- )` | append a blank | |
| `+GEN-Q` | `( -- )` | append `"` (`S"` can't hold one) | |
| `+GEN-N` | `( n -- )` | append a number in decimal | |
| `+TEMPLATE` | `( addr u -- )` | append text with each `{0}`…`{9}` replaced by that hole's text | one digit per hole |
| `}GEN` | `( -- addr u )` | the generated text | |
| `GEN-EVAL` | `( -- )` | evaluate the generated text (or only print it: see `DRY` and `SHOW-GEN`) | |
| `EVALUATE` | `( addr u -- )` | interpret text, then go on with this line | copies the text first, so a generator may run another generator |
| `CATCH` | `( xt -- 0 \| n )` | run xt; if it throws n, put the stacks (and Tuplet's frames) back and give n | standard |
| `THROW` | `( n -- )` | 0: nothing; else back to the nearest `CATCH` | uncaught: prints `uncaught error n` and stops with exit status n |
| `HALT` | `( status -- )` | stop the program; `forthlet` exits with that status | a VM primitive |
| `SHOW-GEN` | variable | when on (`1 SHOW-GEN !`), `GEN-EVAL` prints `\| text` before evaluating | like `Expand!`, but still defines |
| `DRY` | variable | when on, `GEN-EVAL` prints only | `EXPAND` turns it on for one call |
| `EXPAND` | `( "macro" "args…" -- )` | run a macro dry: print what it would generate | the Forth `Expand!` |
| `POSTPONE`, `LITERAL`, `COMPILE,`, `CHAR`, `[CHAR]`, `DEFER`, `IS`, `VALUE`, `TO`, `CMOVE`, `MOVE` | standard | for macros that compile code directly instead of generating text | |

### 5.2 Types in Forth macros

Forth has no types, only conventions:

```
 counted string   c-addr --> +---+---+---+---+
 (from WORD)                 | 3 | S | U | M |    the first byte is the length
                             +---+---+---+---+
 string           ( addr u )  two cells: where the bytes are, how many
 (from COUNT, S", ARG@, }GEN)
 number           one cell
 array            ( a n )     two cells: address of n cells, the count
 tuple            several cells on the stack (lib/core/tuples.fth names them)
```

A macro's inputs are words of source, read with `WORD`: always text. Its
output is text (`}GEN`) that becomes code when evaluated. A number
argument such as `0` stays text all the way: it is pasted into the
template, and the interpreter makes it a number when it compiles the
generated `: SUM … 0 … ;`.

### 5.3 How one call runs

```
 input line:   FOLD: SUM + 0
                 |
 interpreter:    finds FOLD: (an ordinary word) and executes it
                 |
 FOLD:           WORD COUNT 0 ARG   reads "SUM"  --> hole 0 = "SUM"
                 WORD COUNT 1 ARG   reads "+"    --> hole 1 = "+"
                 WORD COUNT 2 ARG   reads "0"    --> hole 2 = "0"
                 GEN{               GEN-BUF = ""
                 +TEMPLATE          GEN-BUF = ": SUM ( a n -- r ) 0 SWAP 0 ?DO
                                               OVER I CELLS + @ + LOOP SWAP DROP ;"
                 GEN-EVAL           EVALUATE GEN-BUF
                 |
 interpreter:    reads ":" "SUM" ... ";" from the generated text: SUM is compiled
                 |
 back on the input line, after "0": nothing left
```

---

## 6. Forth macros: worked examples

### 6.1 FOLD:, one piece at a time

The macro:

```forth
: FOLD: ( "name" "op" "init" -- )
  WORD COUNT 0 ARG
  WORD COUNT 1 ARG
  WORD COUNT 2 ARG
  GEN{ S" : {0} ( a n -- r ) {2} SWAP 0 ?DO OVER I CELLS + @ {1} LOOP SWAP DROP ;" +TEMPLATE
  GEN-EVAL ;
```

The same steps typed by hand (real output; `S"` stands in for `WORD`,
because at the prompt `WORD`'s buffer is overwritten by the very next
word, which is why `ARG` copies):

```
A. holes:       S" SUM" 0 ARG  S" +" 1 ARG  S" 0" 2 ARG   -->  SUM + 0
B. GEN{ then +TEMPLATE, }GEN TYPE:
   : SUM ( a n -- r ) 0 SWAP 0 ?DO OVER I CELLS + @ + LOOP SWAP DROP ;
C. GEN-EVAL compiles it; SEE SUM:
   : SUM LIT 0 SWAP LIT 0 (?DO) 36 OVER I CELLS + @ + (LOOP) -28 SWAP DROP ;
D. CREATE XS 3 , 1 , 4 , 1 , 5 ,   XS 5 SUM .   -->  14
E. FOLD: BIGGEST MAX -1000000      XS 5 BIGGEST . -->  5
```

`EXPAND` prints and defines nothing:

```
EXPAND FOLD: PRODUCT * 1
| : PRODUCT ( a n -- r ) 1 SWAP 0 ?DO OVER I CELLS + @ * LOOP SWAP DROP ;
```

`1 SHOW-GEN !` prints, then defines: `XS 5 PRODUCT .` gives 60.

**Types:**
- In: three words of text.
- Out: one colon definition, `( a n -- r )`: an array (address and
  count) in, one cell out. That's the same shape as Tuplet's `xsːℤ…`,
  and the same code `Fold!` generates.

### 6.2 ENUM:, a loop that generates many definitions

From the live demo page "Macros: Enum!" (`pages/examples/10-macro-enum.fth`):

```forth
: ENUM: ( "type" "name..." -- )
  WORD COUNT 0 ARG  0
  BEGIN WORD DUP C@ WHILE                 \ until the line ends
    COUNT 1 ARG  DUP 2 + >R               \ names live in holes 2..9
    1 ARG@ R> ARG
    GEN{ DUP +GEN-N S"  CONSTANT {1}" +TEMPLATE GEN-EVAL
    1+
  REPEAT DROP                             ( count )
  GEN{ S" : .{0} ( n -- ) " +TEMPLATE
  DUP 0 ?DO
    S" DUP " +GEN I +GEN-N S"  = IF DROP ." +GEN +GEN-Q +GEN-BL
    I 2 + ARG@ +GEN +GEN-Q S"  EXIT THEN " +GEN
  LOOP
  S" DROP ." +GEN +GEN-Q S"  ?" +GEN +GEN-Q S"  ;" +GEN GEN-EVAL
  GEN{ DUP +GEN-N S"  CONSTANT #{0}" +TEMPLATE GEN-EVAL
  GEN{ S" : {0}.NEXT ( n -- n' ) 1+ DUP " +TEMPLATE +GEN-N S"  = IF DROP 0 THEN ;" +GEN GEN-EVAL ;
```

```
 ENUM: LIGHT RED GREEN YELLOW
         |     |    |      |
         |     +----+------+--- read one at a time with WORD in a loop
         +--------------------- hole 0
 per name:  GEN-EVAL "0 CONSTANT RED"   (and 1 GREEN, 2 YELLOW)
 after:     GEN-EVAL ": .LIGHT ( n -- ) DUP 0 = IF DROP ." RED" EXIT THEN … ;"
            GEN-EVAL "3 CONSTANT #LIGHT"
            GEN-EVAL ": LIGHT.NEXT ( n -- n' ) 1+ DUP 3 = IF DROP 0 THEN ;"
```

Real `EXPAND ENUM: LIGHT RED GREEN YELLOW`:

```
| 0 CONSTANT RED
| 1 CONSTANT GREEN
| 2 CONSTANT YELLOW
| : .LIGHT ( n -- ) DUP 0 = IF DROP ." RED" EXIT THEN DUP 1 = IF DROP ." GREEN" EXIT THEN DUP 2 = IF DROP ." YELLOW" EXIT THEN DROP ." ?" ;
| 3 CONSTANT #LIGHT
| : LIGHT.NEXT ( n -- n' ) 1+ DUP 3 = IF DROP 0 THEN ;
```

This is what a *procedural* macro does: it loops, counts and computes
the text it emits. The 2D form, `Enum!`, is section 4.6.

**Types:**
- In: words of text.
- Out: constants (one cell each) and words over one cell (`( n -- )`,
  `( n -- n' )`).
- `+GEN-N` turns a number the macro computed (the count, an index) into
  text, so it can be pasted into code.

---

## 7. The two side by side

| | 2D macro | Forth macro |
|---|---|---|
| Written as | `▪ Name! ⎛slots⎠ ───‣ ⎛code⎠ ⟵ body` | `: NAME: … ;` |
| Called as | a row starting `Name! args` | `NAME: args` anywhere on a Forth line |
| Runs | in `EXPAND-SRC`, before the 2D parser | at once, when the interpreter meets it |
| Arguments | the call row's tokens, checked by slot kind | whatever the word reads (`WORD`), unchecked |
| Argument type | text, with a syntax kind (name, verb, ℤ, sequence) | text (counted string, then `addr u`) |
| Template | a quote, `⌜ … {hole} … ⌟`, 2D layout kept | a string, `S" … {0} …"`, one line |
| Holes | named (`{name}`), plus `{xs…}` splices | numbered, `{0}` to `{9}` |
| Loops | `for each x , i in xs` rows | any Forth (`BEGIN`, `DO`, …) |
| Hygiene | loop variables renamed (`x·1`) | none: choose names with care |
| Output | 2D Tuplet rows, parsed again | Forth text, evaluated |
| Nested macros | expanded in later passes, depth-limited | a generator may call one (`EVALUATE` copies its text) |
| Errors | `PERR MACRO …`, mapped to the quote and the call | Forth's own (`?` for an unknown word) |
| See it | `Expand! Name! args`, `--stages` | `EXPAND NAME: args`, `1 SHOW-GEN !` |

---

## 8. Limits

| Limit | Value | Where |
|---|---|---|
| macro nesting depth | 64 (`MACRO-DEPTH`, a value) | src/macros.fth |
| text generated per call in your source | 65536 bytes (`MACRO-BYTES`, a value) | src/macros.fth |
| an expanded text | 64 KiB, 4096 rows | `XMAX`, `XROWS` |
| macros | 64 (redefining a name reuses its place) | `MACS` |
| slots per macro / ops per macro | 16 / 32 | `TSL`, `MOPS` |
| arguments per call / bindings in force | 32 / 32 | `ARGT`, `BINDS` |
| renamed loop variables per quote | 8 | `REN` |
| a quote's text | 4096 bytes | `QTXT` |
| origins (calls) per expansion | 1024 | `ORIGS` |
| drift anchors | 2048 per pass, 15 per row | `APA`, `APB` |
| tokens in one source | 2000 | `TOKS` (forthlet.fth) |
| sequence arguments in a call row | 16 | `ARGV`, `VARGV` |
| Forth: holes / bytes per hole / generated text | 10 / 63 / 4 KiB | meta.fth |

A larger use of block arguments: `examples/life.flt` (the live demo's Life
page) draws each pattern under a `Pattern!` call, one row per drawn row
after its offset (`0 ⟶ .#.`), and draws the neighbourhood under
`Stencil!`; each macro turns every drawn row into one line of code whose
bit mask is worked out while compiling (`[ S" #.#" BITS ] LITERAL`).
Over a block, `for each` has no index, so the offsets are drawn. A
minted verb's rail moves right when `{name}` fills in longer: leave
enough spaces between `⟵` and the rail in the quote for the longest name
(the extra spaces absorb the growth).

---

## 9. Not yet built

Step 32 added lists (`⌜ … ⌟ ⟶ L`, `{L…}`), hole functions
(`{count of xs}`, `{length of x}`) and `block` slots (4.6, 4.7). Still
to come:

- A 2D mint whose body is pure Forth, `⟵ gen do "…" end`. It would join
  the two kinds: a 2D call, with a Forth body generating the text.
- `code` slots (a quote as an argument).
- Arithmetic while expanding beyond the hole functions (a 2D macro can
  leave it to the generated code: `forth ⟦ 1+ {count of names} MOD ⟧`).
- Host calls while expanding, behind `--allow`.
- A guard (`iff …`) after a call's arguments.
- A tuple slot kind, so a macro can take a tuple value and know its
  parts.
