# Forthlet: presentation outline

For a talk or demo to a Forth audience. It covers what to say, what to
show (with exact clicks and keystrokes), and the questions and criticisms
to expect. Background: [rationale.md](rationale.md) (the long argument),
[flt-vs-fth.md](flt-vs-fth.md) (macros two ways),
[language-reference.md](language-reference.md).

Every output quoted here was checked against the current build
(2026-12-18).

---

## 1. One-line descriptions

Pick one for the opening slide:

- **Short:** Forthlet is a small Forth, and a 2D language called Tuplet
  written in that Forth, that makes stack effects checked signatures
  instead of comments.
- **For Forth people:** Forth underneath, unchanged in spirit (stack,
  dictionary, colon definitions, `IMMEDIATE`, `EVALUATE`), with a front
  end that turns Forth's conventions into rules the machine checks.
- **For everyone else:** a programming language whose source you draw: a
  definition has a rail of branches down its right side, and its
  signature `⎛nːℤ eːℤ⎠ ───‣ ⎛pːℤ⎠` is also its Forth stack effect
  `( n e -- p )`.

The idea to land: **a Tuplet signature is a Forth stack effect.** Tuples
live on the data stack, verbs are dictionary entries, and you can drop
into Forth at any point.

## 2. The problem it addresses

Forth trusts the programmer completely. That is its power, and it leaves
the programmer some bookkeeping:

- **Stack effects are comments.** `( n e -- p )` can drift from the
  code, and nothing checks it.
- **Arity is on you.** A word called with one cell too few reads
  garbage, silently.
- **Stack juggling.** `ROT SWAP OVER` chains are hard to read and easy to
  get wrong.
- **Control flow is a line of words.** Nested `IF … ELSE … THEN` inside
  `BEGIN … WHILE … REPEAT` has no visible shape.
- **Compile-time code is invisible.** You see the threaded result, not
  the text an immediate word made.

Forthlet keeps Forth underneath and moves this bookkeeping to the machine.
The framing for this audience: **these are Forth's chosen trade-offs, not
flaws.** Forthlet is an experiment in choosing differently on top of
Forth, not a fix for Forth.

## 3. Why it exists

- **To test an idea:** can 2D, glyph-based source plus checked tuple
  signatures make stack code easier to read and write, without leaving
  Forth's model?
- **Forth is the right host for that experiment.** Its compiler is open
  (`IMMEDIATE`, `POSTPONE`, `WORD`, `EVALUATE`), so a whole language
  front end can be written in Forth and extend the system while it runs.
  There is no hidden runtime: the kernel rebuilds itself from Forth
  source.
- **Self-hosting as the direction:** a Tuplet compiler written in Forth,
  on a Forth whose kernel is written in Forth, on a small VM. The chain
  is short enough to keep honest. Levels and plan: [self-hosting.md](self-hosting.md).

## 4. What it is, concretely

```
Tuplet 2D source (.flt)       verbs, rails, tuples, macros (Name!), inline Forth
   │  the Tuplet compiler, written in Forth (src/*.fth, ~2,100 lines)
   ▼
colon definitions             ordinary Forth: --stages shows them
   │  Forthlet's Forth: kernel + core library in Forth (~730 lines)
   ▼
a token-threaded VM in Rust   (~2,150 lines): CLI, browser (WebAssembly,
                              ~310 KB), desktop app (Tauri)
```

- **Runs in:** the browser (live demo), a CLI with a REPL and a TUI, and
  a desktop app.
- **Its history:** it started on sw-cor24-forth, an assembly Forth for
  the COR24 CPU. Tag `cor24-v0.1` is that version, and the shared lexer
  still loads there.

## 5. Demo script (about 15 minutes)

Use the live demo: https://sw-vibe-coding.github.io/forthlet/ . Reload
it with ⌘⇧R before you start.

### 5.1 It is a Forth (1 minute)

At the prompt, type:

```
2 3 + .
: SQ DUP * ;  7 SQ .
```

It prints `5` and `49`. Say: "a real Forth: token-threaded, with a kernel
rebuilt from Forth source." Optionally click **The kernel rebuilds
itself**.

### 5.2 Power: a signature is a stack effect (3 minutes)

The 2D editor opens on `Power`. Press **Ctrl-Enter** (⌘-Enter on a Mac)
to compile it, then type:

```
Power(2, 10)
Power(2)
2 10 Power .
```

| Line | Prints | Point to make |
|---|---|---|
| `Power(2, 10)` | `1024` | a Tuplet call |
| `Power(2)` | `error: arity mismatch: Power expects 2 inputs, got 1` | the signature is checked, not a comment |
| `2 10 Power .` | `1024` | the same verb is a plain Forth word |

Point at the rail: `1 ⟶` starts the result, `loop e times iff e is
positive` is a guarded branch, and `n ❪×❫⟶` multiplies into the result.

### 5.3 What it compiles to (2 minutes)

From a terminal (or the **Stages** example in the picker):

```
forth/target/debug/forthlet --stages examples/power.flt
```

Show stage 3, the lowered Forth:

```forth
: Power ( n e -- p )
  2 FRAME
  1 SLOT 0 > 0= IF ." error: precondition failed: e > 0" CR PRECONDITION UNFRAME 0 EXIT THEN
  1
  1 SLOT 0 ?DO
    0 SLOT *
  LOOP
  UNFRAME ;
```

Say: "Nothing magic: this is Forth you could write by hand. Each line
carries a comment with the source row and column it came from."

### 5.4 Macros: code that writes code, checked (4 minutes)

Click **Macros: Enum!** in the left list. The screen fills: that is the
example's script running. First the Forth-only version (`ENUM:`, built
with `EVALUATE`), then the 2D macro is compiled. It ends with `MACROS`
and `.MACRO Enum!`. Then type:

```
Enum! pet cat dog
pet.print(1)
1 pet.next pet.print
MACROS
```

These print `dog`, then `cat`, then the macro's signature,
`Enum! ⎛tːname  namesːname…⎠ ───‣ ⎛code⎠`.

Say: "The macro's arguments are typed (`name`, `name…`) and checked. Its
quotes look like the code they make. The output is ordinary verbs, which
are also Forth words." Open **Macros, step by step** (header link) to
step through an expansion if there is time.

### 5.5 Life: the showcase (3 minutes)

Open https://sw-vibe-coding.github.io/forthlet/life.html and press
**Play**.

- **The patterns are drawn in the source** (right pane): `Pattern!
  Glider` takes rows of `.` and `#`, and the macro turns each row into
  code, its bits worked out at compile time.
- **The neighbour count is drawn too** (`Stencil!`), and the macro
  unrolls it into one line per drawn row.
- **The bit work is inline Forth** (`LSHIFT`, `RSHIFT`, `AND`), and the
  board is storage declared in a top-level `gen` block.

Click cells to flip them, and choose **Rpentomino** from the menu.

### 5.6 Optional extras

- **Desktop app:** `open forth/target/release/bundle/macos/Forthlet.app`.
  It is the same page, with the VM in Rust and host calls (files,
  commands, HTTP) behind a permission prompt.
- **Tools on demand:** `INCLUDE tools.fth`, then `WORDS-LIKE print`,
  which works like `WORDS | grep`.

### 5.7 If something goes wrong

- **Reset** (top right of the terminal) boots a fresh system.
- **Macros reset too:** after Reset, run the example again before using
  `Enum!`.
- **A printing verb leaves no value.** `1 pet.print .` gives "stack
  underflow"; it prints and returns nothing.

## 6. What it adds to Forth

| Addition | In one line |
|---|---|
| Checked signatures | the stack effect is the signature; wrong arity is an error before anything runs |
| Named slots | `{x}` in inline Forth fetches slot `x`, with no stack juggling |
| Contracts on inline Forth | each `forth ⟦ … ⟧` fragment's stack effect is checked at run time |
| Visible control flow | branches on a rail, one per row, with guards (`iff`) |
| Tuples as values | many inputs and outputs, by name, in signature order |
| Checked, hygienic macros | typed slots, renamed loop variables, errors that point at the call |
| Every stage visible | `--stages`: source → expanded → Forth → threaded code |
| Host calls behind a gate | files and processes only with `--allow` (or the desktop prompt) |

Framing: **Forth can do all of this by convention. Tuplet makes it the
default and checks it.**

## 7. Where it departs from Forth principles

Say these plainly. This audience will notice anyway.

| Forth principle | Forthlet | The defence |
|---|---|---|
| Minimal syntax: words and whitespace | glyphs, rails, quotes; layout is syntax | Moore's colorForth already made presentation carry meaning; here it is columns instead of colours |
| Interpret a word at a time | Tuplet reads a whole file, expands macros, then parses | macros and checks need the whole picture; plain Forth still works word by word underneath |
| Keep values on the stack, few locals | named slots in a frame (`FRAME`, `SLOT`) | readability first; inline Forth can still use the stack directly |
| Stack effects are comments | signatures are checked | the contract cannot drift |
| Factor into tiny words | a verb can be a larger 2D picture | rails make the structure visible, and small verbs are still the norm |
| Trust the programmer | inline Forth marked `host`; host calls gated | trust is explicit, not removed |
| Kernel in assembly, on the metal | a VM in Rust | portability, tests, a browser demo; the kernel is still Forth source |
| One size: the whole system in your head | a ~2,100-line front end on top | the Forth underneath stays small; the front end is optional |

## 8. What it is missing (be upfront)

- **Types:** essentially integers (`ℤ`), text and tuples. There is no
  floating point.
- **Language gaps:**
  - You cannot assign from a verb call (`l ⟵ light.next(l)`): use
    `forth ⟦ … ⟧`.
  - Nested calls in expressions, a print statement and directly minted
    constants are not built yet.
  - A top-level `gen` block is the only way to declare global storage
    in `.flt`.
- **Macro gaps:**
  - No `code` slots (a quote as an argument).
  - Arithmetic while expanding is limited to `{count of …}` and
    `{length of …}`.
  - `for each` over a block has no index.
  - A long name filling `{name}` can push a quote's rail out of line.
- **Standards:** not tested against ANS Forth or Forth-2012. It is a
  Forth, not a conforming one.
- **Rough edges:**
  - Source can't be fully ASCII: the mapping arrow, rails and tuple
    brackets must be glyphs (typed through aliases).
  - Each Tuplet verb appears twice in `WORDS`: its code, then its
    registry entry.
  - Error messages are terse (`PERR RAIL 45:97`).
  - Typing glyphs needs an editor mode or the demo's aliases.
- **Performance:** not measured or tuned. Frames and run-time contract
  checks cost something.
- **COR24:** the original host is no longer maintained beyond the shared
  lexer.
- **Small user base:** one author, AI-assisted, a few weeks old. Treat
  it as a research prototype.

## 9. Questions and criticisms to expect

### "This isn't Forth. Forth is about minimalism."

Agreed that Tuplet is not minimal. Forth underneath is, and Tuplet is a
front end written in Forth. It runs on any program you could write in
plain Forth, and you can ignore it entirely. The claim is not that Forth
needed this; it is that Forth makes it cheap to build.

### "Stack comments are enough. Good Forth programmers don't make arity mistakes."

Comments are not checked, and they drift. For one programmer, discipline
works. For code read by others, or generated by macros, a checked
signature catches the mistake at the call. `Power(2)` is a demo you can
run.

### "Locals are a crutch. If you need them, factor better."

The `FRAME` / `SLOT` lowering is a choice for readability in a 2D
notation where values have names. Inline Forth can still work on the
stack directly, and short verbs are still encouraged. It is a trade-off,
not a correction of Forth.

### "Glyphs? I want to type my code."

Every glyph has a typed alias, such as `:mint` for `▪`, `:maps` for
`───‣`, `:<-` for `⟵` and `:q(` for `⌜`. Espanso, an Emacs mode and the
live demo's editor expand them as you type. The lexer also accepts a few
ASCII forms directly (`:mint`, `<-`, `->`, `[[ ]]`). A fully ASCII
source file is not possible yet, though: the mapping arrow, the rails
and the tuple brackets need their glyphs. The glyphs are for reading,
the aliases for typing.

### "2D layout is fragile. One column off and it breaks."

True: a rail one column out is a `PERR RAIL` with a row and column. It is
a new class of error, and the cost is real. It is the price of making
structure visible. Fixed-width fonts and the editor mode help.

### "colorForth already did presentation-as-syntax. Why not that?"

colorForth is the best precedent, and a good answer to "this isn't the
Forth way": Moore himself moved meaning out of plain text. Tuplet uses
position (columns and rails) and glyphs rather than colour, which
survives plain text files, diffs and monochrome terminals.

### "Why not just use CREATE … DOES> and IMMEDIATE words? Forth already has metaprogramming."

It does, and Forthlet uses them: the registry is `CREATE … DOES>`, and the
Forth macros are `EVALUATE` and `POSTPONE`. 2D macros don't add power.
They add typed arguments, hygiene, readable templates, error positions
and visible output. [flt-vs-fth.md](flt-vs-fth.md) shows the same macro
both ways.

### "A VM in Rust? Real Forth runs on the metal."

The VM is small and portable, and it buys a browser demo and a test
suite. The kernel is Forth source that rebuilds itself. The project
started on bare-metal-style hardware (COR24, in assembly), so the design
is not tied to Rust.

### "What's the overhead?"

Unmeasured. Frames, slot access and run-time contract checks
(`GEN( … )GEN`) add work per call compared with hand-written stack
code. `--stages` shows exactly what is generated, so the cost is visible.
Optimising is future work.

### "Is it ANS / Forth-2012 compliant?"

Not tested. Many standard words are there, but some are not (`2>R` and
`WITHIN` live in an optional `tools.fth`). Treat it as a Forth dialect.

### "Who is this for?"

- People who like Forth's model but want checked interfaces.
- People teaching stack languages who want the structure visible.
- Anyone curious whether 2D source can be practical.

It is a research prototype, not a production system.

### "Why tuples? Forth has the stack."

A tuple *is* stack cells, named and counted. The signature
`⎛nːℤ eːℤ⎠ ───‣ ⎛pːℤ⎠` is `( n e -- p )`. Tuples make several inputs and
outputs first-class without leaving the stack model.

### "What happens when the front end has a bug?"

Every stage is inspectable (`--stages`, `MTRACE`, `.MACRO`), and the
generated Forth carries the source row and column of each line. You can
always fall back to plain Forth.

### "Was this written by AI?"

It was built with AI assistance (Claude Code) under a recorded step-by-step
plan (agentrail: each step's prompt, commits and summary are in
`.agentrail/`). The design and direction are the author's. Every claim in
the demo is backed by a test in `scripts/test.sh` (173 checks).

## 10. Closing slide

- **Forth stays:** stack, dictionary, colon definitions, open compiler,
  a self-rebuilding kernel.
- **Tuplet adds:** checked signatures, visible control flow, typed
  hygienic macros, inspectable stages.
- **The 2D layer is optional for running code** (everything lowers to
  Forth) **and essential for the checks.**
- Try it: https://sw-vibe-coding.github.io/forthlet/ · source:
  https://github.com/sw-vibe-coding/forthlet
