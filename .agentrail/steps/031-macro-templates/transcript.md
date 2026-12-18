# Transcript: step 031-macro-templates

- session: `aa3c652a-6ebe-49ae-a0d6-5757bd3d981c`
- log lines: 11028–11847 (820 lines)
- log sha256: `bbb077307c838bb2ad8c13af7c9eb9c92b0953d6d8c93c550150a5d16fce1526` (the log's first 11847 lines)
- commits: 9ed271fdfe721daccac6e1f2d94b12e5224a29da
- tokens: 142 input, 156248 output, 17144619 cache read, 1034576 cache write

Prompts and replies only. Tool calls, tool results, thinking and metadata are
omitted; the full log is kept outside the repository (`agentrail sessions path`).

---

**Assistant** · 2026-12-17T03:06:58.820Z

Step 30 is done: the macro design is final, and `docs/language-reference.md` has a new Macros section. It's committed, pushed and republished to the demo site. The web examples test and all 153 `scripts/test.sh` checks pass. This step was design only, so nothing parses macros yet; that starts in step 31.

**Your decisions:**
- **Macro names end in `!`**, the Rust convention (`Fields! point x y color`, `Fold! Sum + 0`, `Expand!`).
  - `?` is left for predicates by convention: `Even?` is an ordinary verb that returns a boolean.
  - I renamed `?` to `!` throughout the macro sketches, the Enum, Fold and Stages demo pages, their recorded output, and `meta.fth`. Forth's own upper-case `?` words, such as `BOX?` and `?DO`, are unchanged.
- **Quotes are `⌜ ⌝`, now final.** The plain-text spelling for source files is `quote … end quote`. The two words mark the same rectangle the glyphs do: `quote` stands where `⌜` would, and the last letter of the closing `quote` where `⌝` would.
- **Host calls while a macro expands** go through the same `--allow` check as at run time, so expanding untrusted source reaches nothing by default. `Expand!` lists any host calls an expansion made.
- **Limits:** expansion stops at a depth of 64, or after 64 KiB of generated text for one top-level call. Both are Forth values, `MACRO-DEPTH` and `MACRO-BYTES`, so a file can raise them. The error names the chain of macros, e.g. `Fold! at 9:6 → Compose! at 3:1`.

**One rule I added that you didn't explicitly choose:** inside a quote, `{x}` is filled in at expansion only if `x` is one of the macro's own arguments or local variables. Any other `{…}`, and every `{x!}`, is left in the output for the generated verb's inline Forth. This settles a clash between the two uses of braces. If a macro argument has the same name as a slot in the generated verb, the macro argument wins.

The recorded decisions are kept unchanged at the end of `docs/macros.md`, and the "How should syntax expansion hygiene work?" open question is gone from the language reference.

Next is step 31, `macro-templates`: `Name!` calls, quotes with holes, the expansion loop, `Expand!`, and getting `macro-fields.flt` and `macro-fold.flt` to run from source. Say "go" to start it.

---

**User** · 2026-12-17T16:15:06.521Z

go

---

**Assistant** · 2026-12-17T16:15:20.092Z

I need to understand the whole Tuplet front end before designing the expander. Reading it all:

The front end is clear. Before designing the expander, I need the VM's memory and cell size, and how the CLI drives stages and rows:

I have the whole front end in view now. Checking how `.flt` files reach Forth, and the embedding, before writing the expander:

There's no `VALUE`/`TO`, which the design names for the limits. I'll add the standard pair to `meta.fth`. Checking for `STATE` and `>BODY`:

Now the lexer (`forthlet.fth`, which stays ASCII and COR24-safe):

Lexer done. Now the parser: mapped positions, macro error counting, and variadic slots.

Parser done. Now the compiler edits:

Two of those substitutions didn't match. I'll use exact edits for them instead:

They had applied; my grep pattern was what missed. Now `+LOOP-ROW`, `BRACKET` and the call rows:

Before writing the expander, a quick check that the existing fixtures still pass with these changes:

Variadic verbs already work: `stages-2-expanded.flt` now parses and compiles to the lowering the design doc gives. Next, the expander itself, `src/macros.fth`:

Two missing words: a `R:` note I left outside a comment, and `0>`, which this Forth lacks.

It loads, and the existing stage fixtures are unchanged. Next I'm updating the two acceptance examples so their bodies use features that compile now, and adding call rows that show the results:

A bad address at `0x100000` is the 1 MiB limit, so the dictionary has probably grown into the stacks. Checking how much room is left:

Memory is fine: `HERE` is about 639 KB after loading, so the stray address is a real bug. Narrowing it down:

I'm debugging a bad memory access in the new column-anchor code (the macro expander itself already works). Narrowing it down:

Found it: the anchor bookkeeping took `OVER` (the length) where it needed the address two cells down. Fixing:

Columns are exact now (`7:103` is where `forth` stands in the quote). Next, an error fixture. Here is how the existing `vectors-wrong` fixture is wired:

I'll write an error example and look at what each error says:

All six errors come out as designed. Checking the two quote positions against the source:

Both positions are exact. Now the acceptance check that `stages-2-expanded.flt` equals the expander's output for `stages-1-source.flt`:

Now I'll regenerate `stages-2-expanded.flt` from the expander, keeping its comment header, and add the checks to `test.sh`:

I'll trim the error fixture to one run, and add a fixture for the working calls, including `Expand!`:

Now the `test.sh` checks. Seeing how `forth_words` normalizes output:

You asked how executable macros are defined and run, in 2D syntax and in Forth only. To answer accurately for the Forth-only case, I'll check what the existing Forth demo actually does:

Here's how macros work in Forthlet as of this step. Both are compile time: a macro runs while your source is being read and writes code that is then compiled. The 2D case is what step 31 adds, and it runs now. The Forth-only case has worked since the macro foundations step.

**Case 1: a 2D macro (`examples/macro-fold.flt`)**

*Defining it.* You mint it like any verb. Its name ends in `!`, its slots take syntax, and it gives `⎛code⎠`:
```
     ▪ Fold! ⎛nameːname  opːverb  initːℤ⎠ ───‣ ⎛code⎠ ⟵
          ⌜                                        ╭
                                                   ┊ {init} ⟶
             ▪ {name} ⎛xsːℤ…⎠ ───‣ ⎛rːℤ⎠ ⟵         ┊ loop x over xs
                                                   ┊    x ❪{op}❫⟶
                                                   ╰                ⌝
```
1. The source goes to `TUPLET` (or `forthlet --stages`). Before the parser sees it, the expander (`src/macros.fth`, `EXPAND-SRC`) lexes it and finds `▪ Name!` mints.
2. For each mint it reads:
   - the slots: `name`, `verb` or `ℤ`, with `…` marking a sequence that takes the rest of the row;
   - the body: one quote `⌜ … ⌝`, a rectangle of rows, or a rail of `for each x , i in xs` rows and `⌜ … ⌝ ⟶` rows.
3. It saves the macro as a record in the dictionary: name, slots, a small program (EMIT a quote, or EACH over a sequence), and the quote text with its source position. Then it blanks the mint's rows, so the parser never sees them. The macro stays defined for later sources and the REPL.

*Running it.* Each row that starts with a macro name is a call: `Fold! Sum + 0`.

4. The arguments are matched to the slots: `Sum` is the name, `+` the verb, `0` the integer. A bad argument is a `PERR MACRO` naming the call.
5. The program runs:
   - Each quote row is copied to the call's column.
   - `{name}` and `{op}` are filled from the arguments.
   - The quote's own loop variable `x` is renamed `x·1` (hygiene).
   - Blank runs absorb the change in width, so the rails still line up.
6. The generated rows replace the call row. The text is expanded again until no calls are left; depth 64 and 64 KiB per call are the limits.
7. The parser and compiler then see an ordinary 2D verb, `Sum`, and lower it to Forth (`: Sum ( xs xs.n -- r ) …`). A row map lets any error point back to the quote and the call, such as `PERR BODY 4:69 in the expansion of Bad! at 11:6`.
8. `Sum(1, 2, 3, 4)` then runs the compiled word and gives 10. `Expand! Fold! …` prints what a call would make, and defines nothing.

**Case 2: Forth only (`lib/core/meta.fth`, live demo page "Macros: Fold!")**

*Defining it.* A macro is a plain colon word that parses its own arguments and builds source text:
```forth
: FOLD: ( "name" "op" "init" -- )
  WORD COUNT 0 ARG   WORD COUNT 1 ARG   WORD COUNT 2 ARG
  GEN{ S" : {0} ( a n -- r ) {2} SWAP 0 ?DO OVER I CELLS + @ {1} LOOP SWAP DROP ;" +TEMPLATE
  GEN-EVAL ;
```
1. `WORD COUNT i ARG` reads the next word of input into hole `{i}`. Each hole keeps its own copy, since `WORD`'s buffer is reused.
2. `GEN{` starts a fresh buffer. `+TEMPLATE` copies the template into it with `{0}`, `{1}` and `{2}` filled in. `+GEN`, `+GEN-N` and `+GEN-C` append computed text.

*Running it.* `FOLD: SUM + 0` runs `FOLD:` immediately, as Forth runs any word on its line.

3. `GEN-EVAL` passes the finished text to `EVALUATE`, so the Forth interpreter compiles `: SUM … + … ;` there and then. The operator is inlined, with no `EXECUTE`.
4. `1 SHOW-GEN !` prints each generated line before compiling it. `EXPAND FOLD: SUM + 0` only prints, like `Expand!`.

What's not built yet: a 2D mint whose body is a pure-Forth `gen` block (`▪ X! ⎛…⎠ ───‣ ⎛code⎠ ⟵ gen do … end`). The design decided on it, and it's step 32 (procedural macros) together with `for` loops and locals at compile time. For now, a Forth-only macro is written as in case 2.

Continuing step 31: test checks, REPL routing for `Name!` rows, docs, then the full test run.

Next, routing `Name!` rows at the CLI, the TUI and the browser prompt. Reading the rest of `rows.rs`:

Applying the routing changes to the CLI, the TUI and the browser:

Now `rows.rs`: macro rows count as calls, and a mint whose quote starts on the next row keeps the block open until the quote closes.

CLI tests pass. A smoke test of the real REPL, pasting the mint and then calling it:

I'll also document sequence slots in the language reference, since they're a new run-time type (two cells, like text):

The WORDS page changed as expected (new `VALUE`, `TO` and macro words). Running the full suite:

I'm answering now, with the focus on types (text, sequences, tuples) that you asked for. Tests are running in the background; I'll report them and finish step 31 after this. Macros run at compile time: they turn source into more source, and only the generated code has run-time types.

## Case 1: a 2D macro (`examples/macro-fold.flt`)

**Defining it**

1. **You mint it.** Its name ends in `!`, its slots take syntax, and its output type is `⎛code⎠`:
   ```
   ▪ Fold! ⎛nameːname  opːverb  initːℤ⎠ ───‣ ⎛code⎠ ⟵ ⌜ … ⌝
   ```
2. **The slot types are syntax kinds**, checked against tokens:
   - `name` is one identifier;
   - `verb` is one operator, verb name or `⟦ … ⟧`;
   - `ℤ` is a number literal (with an optional `−`);
   - `kind…` is a sequence that takes the rest of the row (`fieldsːname…`).
3. **The expander records it before the parser runs.** `src/macros.fth` lexes the source, finds the `▪ Fold!` mint, and stores a record in the dictionary:
   - the name, as a counted string;
   - the slots, as (name string, kind, sequence?);
   - a program of EMIT (a quote) and EACH (`for each f , i in fields`) ops;
   - each quote's text, as a string with its source row and column.

   Then it blanks the mint's rows, so the parser never sees them.

**Running it** (`Fold! Sum + 0`)

4. **Each argument is a piece of source text:** an address and a length into the source, which is a `text` tuple `⎛addr len⎠` in Forth terms. `Sum`, `+` and `0` are bound to `name`, `op` and `init` as text, not as values: `0` is never a number at this stage. A sequence slot binds a list of texts, and `for each f , i` binds `f` to each element and `i` to its index, written as text.
5. **Filling a quote is text substitution.** `{name}` becomes `Sum`, `{op}` becomes `+`, `{init}` becomes `0`, and `{fields…}` splices the sequence with spaces. The quote's own loop variable `x` is renamed `x·1` (hygiene), and blank runs absorb width changes so rails stay aligned.
6. **The new rows replace the call**, and the text is expanded again until no macro calls are left (limits: depth 64 and 64 KiB).
7. **Only now do real types appear.** The parser sees an ordinary verb:
   ```
   ▪ Sum ⎛xsːℤ…⎠ ───‣ ⎛rːℤ⎠
   ```
   - `xsːℤ…` is a two-cell tuple, address and count (the slots `xs` and `xs.n`), shaped like text's `⎛addr len⎠`.
   - It lowers to `: Sum ( xs xs.n -- r )`.
   - The call `Sum(1, 2, 3, 4)` copies its arguments into a buffer and pushes the address and the count 4. The result is 10.
   - Tuple-typed slots (`aːcoord₂` becoming `a.x a.y`) and text slots (`sːtext`, whose string arguments splice in as `addr len`) work in generated verbs, as in hand-written ones.
8. **Errors point back to the macro.** An error in generated code names the quote's position and the call, for example `PERR BODY 4:69 in the expansion of Bad! at 11:6`. `Expand! Fold! Max MAX 0` prints the generated rows and defines nothing.

**Gaps in the type story:**
- A macro slot can't yet be typed as a string literal or a tuple value. A `"…"` argument is accepted only by a `verb` slot, as raw text.
- A tuple variable can be passed as a `name` and used as `{t}.x`, but the macro can't see the tuple's fields.
- A `text` or tuple slot kind would be a natural addition to step 32.

## Case 2: Forth only (`lib/core/meta.fth`, the live demo's "Macros: Fold!" page)

**Defining it:** a macro is a plain colon word, and everything it handles is a string `( addr u )`.
```forth
: FOLD: ( "name" "op" "init" -- )
  WORD COUNT 0 ARG  WORD COUNT 1 ARG  WORD COUNT 2 ARG
  GEN{ S" : {0} ( a n -- r ) {2} SWAP 0 ?DO OVER I CELLS + @ {1} LOOP SWAP DROP ;" +TEMPLATE
  GEN-EVAL ;
```
1. `WORD COUNT` reads the next word of input as `( addr u )`.
2. `i ARG` copies it into hole `{i}` as a counted string of up to 63 bytes. It must copy, because `WORD`'s buffer is reused.
3. `GEN{` clears the generation buffer, `GEN-BUF`, which holds 4 KiB of text.
4. `+TEMPLATE ( addr u -- )` appends the template with `{0}` to `{9}` filled in. `+GEN`, `+GEN-N` (a number as text) and `+GEN-C` append computed text.

**Running it:** `FOLD: SUM + 0` runs `FOLD:` immediately, like any Forth word on the line.

5. `GEN-EVAL` passes `GEN-BUF`'s `( addr u )` to `EVALUATE`, which compiles `: SUM ( a n -- r ) 0 SWAP 0 ?DO … + LOOP SWAP DROP ;`.
6. Forth has no tuple types. The array is the address-and-count convention `( a n )`, the same two cells as Tuplet's `xsːℤ…`. A tuple is just cells on the stack; `lib/core/tuples.fth` adds shapes and boxes only if you want checking.
7. `1 SHOW-GEN !` prints each generated line before compiling it. `EXPAND FOLD: SUM + 0` only prints it.

**Not built yet:** a 2D mint whose body is pure Forth (`⟵ gen do … end`), which would join the two cases. It's planned for step 32.

I'll report the test results and finish step 31 once the background run completes.

---

**User** · 2026-12-18T00:45:07.995Z

<task-notification>
<task-id>b02qzhc6p</task-id>
<tool-use-id>toolu_01RQtTzFhEnDXpP2F7P7RqkX</tool-use-id>
<output-file>/private/tmp/claude-501/-Users-mike-github-sw-vibe-coding-forthlet/aa3c652a-6ebe-49ae-a0d6-5757bd3d981c/tasks/b02qzhc6p.output</output-file>
<status>completed</status>
<summary>Background command "(scripts/test.sh &gt; /private/tmp/claude-501/s/545635729047/scratchpad/t.log 2&gt;&amp;1; echo "exit $?" &gt;&gt; /private/tmp/claude-501/s/545635729047/scratchpad/t.log); tail -3 /private/tmp/claude-501/s/545635729047/scratchpad/t.log; grep -c ^PASS /private/tmp/claude-501/s/545635729047/scratchpad/t.log; grep -A4 ^FAIL /private/tmp/claude-501/s/545635729047/scratchpad/t.log | head; cd forth &amp;&amp; cargo test -q --offline 2&gt;&amp;1 | grep -E "test result|panicked" | grep -v " 0 passed" | sort | uniq -c; cargo clippy -q --offline -p forthlet-cli --tests 2&gt;&amp;1 | grep -c "^warning"" completed (exit code 1: No matches found)</summary>
</task-notification>

---

**Assistant** · 2026-12-18T00:45:12.683Z

Everything passes: 158 checks in `test.sh`, all Rust tests, and no clippy warnings. The exit code 1 only came from `grep -c` counting zero warnings. Committing, completing the step, and publishing:
