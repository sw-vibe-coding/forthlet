# Macros two ways: traditional Forth slots (.fth) vs Tuplet 2D macros (.flt)

Forthlet has two ways to write a macro, a word that writes other words
while the program compiles:

- **Forth (.fth):** a word that fills numbered *slots* in a text template
  and `EVALUATE`s the result. This is the traditional Forth approach,
  string building plus the compiler at run time, with slots added for
  readability (`forth/lib/core/meta.fth`).
- **Tuplet (.flt):** a 2D macro minted with `▪ Name! ⎛slots⎠ ───‣ ⎛code⎠`.
  It has named, typed slots, and quotes (`⌜ … ⌟`) that look like the code
  they make (`src/macros.fth`).

Both run in the same Forth and both end up as ordinary compiled words. This
page puts one macro, Enum, side by side in both forms, then weighs them. For
the full grammar, see [macros-user-guide.md](macros-user-guide.md). For why
Forthlet has 2D macros at all, see [rationale.md](rationale.md).

## The same macro, twice

The job: given a type and some names, make one constant per name (0, 1,
2, …), a count, a printer that prints a value's name, and a successor that
wraps around.

### Forth: numbered slots and a text template

From `pages/examples/10-macro-enum.fth` (the live demo's "Macros: Enum!"):

```forth
: ENUM: ( "type" "name..." -- )
  WORD COUNT 0 ARG  0
  BEGIN WORD DUP C@ WHILE
    COUNT 1 ARG  DUP 2 + >R           \ names live in holes 2..9
    1 ARG@ R> ARG
    GEN{ DUP +GEN-N S"  CONSTANT {1}" +TEMPLATE GEN-EVAL
    1+
  REPEAT DROP                          ( count )
  GEN{ S" : .{0} ( n -- ) " +TEMPLATE
  DUP 0 ?DO
    S" DUP " +GEN I +GEN-N S"  = IF DROP ." +GEN +GEN-Q +GEN-BL
    I 2 + ARG@ +GEN +GEN-Q S"  EXIT THEN " +GEN
  LOOP
  S" DROP ." +GEN +GEN-Q S"  ?" +GEN +GEN-Q S"  ;" +GEN GEN-EVAL
  GEN{ DUP +GEN-N S"  CONSTANT #{0}" +TEMPLATE GEN-EVAL
  GEN{ S" : {0}.NEXT ( n -- n' ) 1+ DUP " +TEMPLATE +GEN-N S"  = IF DROP 0 THEN ;" +GEN GEN-EVAL ;

ENUM: LIGHT RED GREEN YELLOW
```

How it works:

- **Slots are numbered holes, `{0}` to `{9}`.** `addr u i ARG` copies a
  string into hole `i`, and `ARG@` reads it back. `{0}` in a template is
  replaced by hole 0's text.
- **The output is built as text, a piece at a time.** `GEN{` starts it.
  `+TEMPLATE` adds text with its holes filled in. `+GEN` adds text as it
  is, `+GEN-N` adds a number, and `+GEN-Q` adds a quote character.
  `GEN-EVAL` hands the finished text to `EVALUATE`, which compiles it
  like typed source.
- **The macro reads its own arguments** from the input with `WORD`, one at
  a time, until the line ends.
- **To see what it makes:** `EXPAND ENUM: …` prints the text without
  defining anything, and `1 SHOW-GEN !` prints each piece as it is compiled.

### Tuplet: named slots and quotes that look like their output

From `examples/macro-enum.flt`:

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

     Enum! pet cat dog
```

How it works:

- **The slots are named and typed in the signature.** `tːname` is one
  name. `namesːname…` is one or more names. The compiler reads the
  arguments and checks their kinds before the macro runs.
- **Each `⌜ … ⌟` is a quote: code as it will appear.** `{n}`, `{t}` and
  `{i}` are filled from the slots and the loop. `⌟ ⟶` emits the filled
  quote, and `⌟ ⟶ cases` adds it to a list instead.
- **`for each n , i in names`** runs over the sequence, with `i` as the
  index. `{count of names}` is worked out while expanding.
- **`{cases…}` splices the list in**, one row per case, on the printer's
  rail, so the printer is built from the loop's output.
- **To see what it makes:** `MACROS` lists the macros and `.MACRO Enum!`
  shows one in full. `forthlet --stages` prints the expanded source, the
  Forth it lowers to, and the compiled code. The Macros page
  (`macros.html`) steps through a real expansion.

## What each approach is good at

### Traditional Forth slots

**Pros**

- **No new language.** It is all Forth: `WORD`, strings, `EVALUATE`. Any
  Forth programmer can read it, and it works in a plain Forth session
  without the 2D front end.
- **The full language is available while generating.** The macro can
  compute anything: read files, look up tables, decide what to emit with
  any Forth logic. The 2D macro language has a fixed set of operations:
  quotes, `for each`, lists, `{count of …}` and `{length of …}`.
- **It can generate any Forth,** including defining words
  (`CREATE … DOES>`), immediate words, and code that the Tuplet compiler
  does not accept.
- **Close to the machine.** What you build is exactly the text that gets
  compiled, with no extra layer in between.

**Cons**

- **The output's shape is hidden in string pieces.** Compare the printer
  above, assembled from `S" DUP "`, `+GEN-Q`, `+GEN-BL` and so on, with
  the 2D quote, where you see the definition itself.
- **Slots are positional and few.** There are ten holes (`{0}`–`{9}`), up
  to 63 bytes each, and 4 KiB of generated text. `ENUM:` keeps names in
  holes 2–9, so it takes at most 8 names. Numbers also say nothing about
  what a slot holds.
- **No checking.** Nothing says what the arguments must be. A wrong one
  produces broken text, and the error comes from `EVALUATE`, pointing at
  generated text, not at your call.
- **Quoting is fiddly.** A `."` inside generated code needs its quotes
  added one at a time (`+GEN-Q`).
- **No hygiene.** Generated names are plain text, so they can collide
  with yours. Avoiding that is up to the macro's author.
- **Forth syntax for the user.** A call is `ENUM: LIGHT RED GREEN YELLOW`,
  and the words it makes are Forth words (`.LIGHT`, `LIGHT.NEXT`).

### Tuplet 2D macros

**Pros**

- **Quotes look like their output.** A quote is a picture of the
  definition it makes, rails and all. Reading the macro mostly means
  reading the code it produces.
- **Named, typed slots.** `tːname`, `opːverb`, `initːℤ`, `xsːℤ…`, and
  `rowsːblock`, a block of rows drawn under the call. The kinds are checked
  at the call, and errors point at your call's row and column.
- **Structure without string building.** `for each`, lists and splicing
  (`⟶ cases` … `{cases…}`) build the repeated parts. There are no
  hand-made string pieces and no quote escaping inside a quote.
- **Hygiene.** A macro's loop variables are renamed (`x·1`) so they
  cannot capture names at the call site.
- **Data can be drawn.** A block argument lets the call carry a picture.
  Life's `Pattern! Glider` takes the glider drawn as rows of `.` and `#`;
  see `examples/life.flt`.
- **Visible at every stage.** `MACROS`, `.MACRO`, `--stages`, the
  expansion trace (`MTRACE`) and the Macros page show the macro, its
  expansion, the Forth that comes out, and the threaded code.
- **The results are verbs.** Generated words go through the registry, so
  calls like `pet.print(1)` are arity-checked. They are also plain Forth
  words: `1 pet.print`.

**Cons**

- **A new notation to learn:** glyphs, rails, quotes, slot kinds. It
  needs the 2D front end (`tuplet.fth`), and typing glyphs means an editor
  mode or the demo's aliases.
- **Layout matters.** Rails must line up. When a hole fills in longer
  than its name (`{name}` becomes `Rpentomino`), later columns shift, and
  a quote that mints a multi-row verb needs spare spaces before its rail
  to absorb this.
- **A fixed set of operations while expanding.** You cannot run arbitrary
  Forth to decide what to emit. For that, put Forth in the generated code
  (`forth ⟦ … ⟧`, `gen do … end`), or write a Forth macro instead.
- **Some gaps.** A block has no index in `for each`, so Life draws each
  row's offset (`0 ⟶ .#.`). There are size limits (`MACRO-BYTES`, nesting
  depth `MACRO-DEPTH`). A generated verb appears twice in `WORDS`: once as
  its code and once as its registry entry.
- **It is called from Tuplet source.** A 2D macro expands in `.flt`
  source and on the demo's prompt rows. From Forth you go through the
  front end, handing it the source text (`S" …" TUPLET`, or `FLT{ … }FLT`
  then `FLT-SRC TUPLET`), rather than calling `Enum!` like a word.

## At a glance

| | Forth slots (.fth) | Tuplet 2D macros (.flt) |
|---|---|---|
| Slots | numbered `{0}`–`{9}`, untyped | named, typed (`name`, `verb`, `ℤ`, `text`, `block`, `…`) |
| Template | text built from pieces | quote `⌜ … ⌟` that looks like the output |
| Repetition | Forth loops + string appends | `for each`, lists, `{xs…}` splicing |
| Logic while expanding | any Forth | quotes, loops, lists, `{count of}`, `{length of}` |
| Checking | none: errors come from `EVALUATE` | slot kinds checked, errors at the call's row:col |
| Hygiene | none | loop variables renamed |
| Limits | 10 holes, 63 bytes each, 4 KiB | `MACRO-BYTES`, `MACRO-DEPTH`, layout |
| See the output | `EXPAND`, `SHOW-GEN` | `MACROS`, `.MACRO`, `--stages`, `MTRACE`, Macros page |
| Needs | plain Forth | the 2D front end (`INCLUDE tuplet.fth`) |
| Best for | generators that need real computation; Forth-level tools | families of definitions whose shape you want to see; drawn data |

## Which to use

- **For definitions whose shape you want to read, use a 2D macro:** enums,
  records, folds, tables of examples, anything drawn. Most of what a macro
  usually does is stamp out a known shape with names filled in, and that is
  where seeing the shape pays off.
- **When generation needs real logic, use a Forth macro:** reading data,
  computing what to emit, making defining words, or tools that must work
  without the 2D front end.
- **They mix.** A 2D macro can emit inline Forth (`forth ⟦ … ⟧`,
  `gen do … end`), and every generated verb is a Forth word. Life does both:
  2D macros draw the patterns and unroll the neighbour count, and inline
  Forth does the bit shifting.
