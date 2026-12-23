# Self-hosting Forthlet

Where Forthlet stands on self-hosting, what "self-hosted" means at each
level, and the plan for the levels not reached yet. The detailed roadmap,
with measurements, the order of work and a recommendation, is
[self-hosting-roadmap.md](self-hosting-roadmap.md) (saga step 42).

Related:
- [new-forth-design.md](new-forth-design.md): the VM and boot image
  design. Its section 7 is the original four-stage outline.
- [forth-first-plan.md](forth-first-plan.md): the saga's plan.
- [rationale.md](rationale.md): why build on Forth.
- [plan.md](plan.md): the language roadmap. The language gaps listed in
  section 4 below are its items too.

## 1. Who does what today

Is the 2D syntax parsed by Forth or by Rust? **By Forth.** Rust is the
machine Forth runs on.

| Layer | Written in | Size | Does |
|---|---|---|---|
| Tuplet compiler | Forth: `forthlet.fth` and `src/*.fth` | ~2,100 lines | the lexer (decodes UTF-8 itself), the 2D parser (rails, columns, row maps), the registry and arity checker, the macro expander, the lowering to colon definitions |
| Forth system | Forth: `forth/lib/kernel.fth`, `forth/lib/core/*.fth` | ~730 lines | `INTERPRET`, `QUIT`, `EVALUATE`, control structures, defining words, strings, tuples, `GEN{` macros |
| Kernel image | built by Forth: `forth/lib/xcomp.fth` writes `kernel.img` | 167 lines | the boot dictionary, cross-compiled from `kernel.fth` |
| VM | Rust: `forth/crates/forthlet-vm` | ~2,150 lines | the inner interpreter and about 70 primitives |
| Hosts | Rust, plus JS for the page | | the terminal, TUI, line editing, browser (wasm) and desktop (Tauri), host calls, files |

The Rust primitives (from `PRIM:` in `kernel.fth`) fall into these
groups:

- **Machine:** `EXIT LIT BRANCH 0BRANCH EXECUTE`, the arithmetic and
  logic words (`+ - * /MOD AND OR XOR NAND < LSHIFT RSHIFT`), the stack
  words (`DROP DUP SWAP OVER >R R> R@ SP@ SP! RP@ RP!`), memory
  (`@ ! C@ C!`), and the loop words (`(DO) (?DO) (LOOP) I UNLOOP`).
  These stay native at every level.
- **Dictionary and compiler:** `HERE LATEST STATE BASE , C, ALLOT [ ]
  CREATE : ; ,DOCOL IMMEDIATE ['] FIND WORD NUMBER (EVALUATE)`. Most of
  these can move to Forth (level 2).
- **I/O and system:** `EMIT KEY TYPE . INCLUDE OPEN-FILE CREATE-FILE
  READ-FILE WRITE-FILE CLOSE-FILE SAVE-IMAGE HOST BYE HALT`. These stay
  native, as the boundary to the host.

**Rust touches Tuplet only at input, never when parsing:**

- `forth/crates/forthlet-cli/src/glyphs.rs` expands typed aliases
  (`:mint` → `▪`) from `input/glyphs.tsv`, the table the editors share.
- `rows.rs` decides when a pasted 2D block is complete (every `╭` has
  its `╰`), then hands it whole to the Forth word `TUPLET-ROWS`.
- In the browser, `pages/app.js` routes prompt lines and expands
  aliases.

The accurate one-line summary: **the Tuplet compiler is written
entirely in Forth; Rust is the virtual CPU and the I/O.**

## 2. The levels of self-hosting

| Level | Meaning | Status |
|---|---|---|
| 1 | The Tuplet compiler is written in Forth | **done** |
| 2 | The Forth system is written in Forth, down to a minimal primitive set | **mostly done**: the kernel image is built by Forth (`xcomp.fth`), and `INTERPRET`/`QUIT` are Forth; `WORD FIND NUMBER : ;` are still Rust |
| 3 | The Tuplet compiler is written in Tuplet, and compiles itself | **not started**: blocked by language gaps (section 4) |
| 4 | The VM is described in Forth, and its Rust, COR24 or wasm versions are generated | **not started**: a long-term option |

There is no level 5 with "no host": something has to execute
instructions and do I/O. Here that is Rust; on COR24 it was assembly. The
aim is that the host is *small and generated*, not that it disappears.

## 3. Level 2: fewer primitives

Move the outer-interpreter primitives into Forth, as sw-cor24-forth's
forth-from-forth kernel already does in assembly:

1. **`WORD`, `NUMBER`, `FIND`:** byte loops over the input buffer and
   the dictionary links. These are straightforward in Forth.
2. **`:`, `;`, `CREATE`, `IMMEDIATE`:** header building, using `,`,
   `C,` and `LATEST`.
3. **`(EVALUATE)`:** save and restore the input source. It needs the
   input buffer's variables to be visible to Forth.

**Bootstrapping order:** `xcomp.fth` must compile the new Forth versions
into `kernel.img`, so the stage that builds the image still runs on the
Rust words, then switches over. That matches section 6 of
`new-forth-design.md`.

**Also in level 2** (not strictly primitives): move glyph alias
expansion and 2D block detection from Rust and JS into Forth. The CLI,
browser and desktop then share one implementation instead of three.

**Cost and risk:**
- **Cost:** about 2 or 3 days for the primitives, and about 1 day for
  the alias and block work.
- **Risk:** boot and compile speed. `FIND` in Forth is slower than in
  Rust. Measure `scripts/test.sh` before and after, and keep a Rust
  `FIND` as an optional accelerator if the difference matters.
- **Check:** the full suite (173 checks), and a rebuilt `kernel.img`
  that boots to the same `WORDS`.

## 4. Level 3: Tuplet in Tuplet

A compiler is mostly byte, table and string work. Today Tuplet drops
into `forth ⟦ … ⟧` for exactly that. Writing the compiler in Tuplet
needs the language to cover it first.

### 4.1 Language gaps to close first

| Gap | Today | Needed for |
|---|---|---|
| Assignment from a call, `x ⟵ Next(x)` | use `forth ⟦ … ⟧` | every loop that advances a cursor |
| Nested calls, `Sum(Iota(5))` | `PERR CALL` | any expression-shaped code |
| Global storage and records | a top-level `gen do … end` with `CREATE` / `VARIABLE` | the token buffer, row map, registry tables |
| Byte and memory access as verbs | inline Forth `C@ C! @ !` | the lexer's input, the output buffer |
| Strings as a type (address and length, slices) | two cells, by convention | names, quoted text, macro templates |
| A case or dispatch form over many values | chains of `iff` rows | the lexer's character classes, token kinds |
| Constants minted directly | `forth ⟦ 42 ⟧` or `Enum!` | the glyph code points (`G-*` in `src/tokens.fth`) |

Several of these are already listed as gaps in
[plan.md](plan.md), in section 9 of the macros user guide, and in
[presentation-outline.md](presentation-outline.md) section 8. Closing
them is worth doing for the language anyway; self-hosting is the test
that proves them.

### 4.2 Port order

Port one module at a time, from the leaves up. Each `.flt` module is
compiled by the current Forth-hosted compiler, and replaces its `.fth`
twin.

1. **`src/tokens.fth` → `tokens.flt`:** character classes, token kinds
   and glyph constants. This is mostly tables, and macros can generate
   them (`Enum!`-style), which makes it a good first module.
2. **`src/lexer.fth`:** byte loops and dispatch. It is the first real
   test of the gaps in 4.1.
3. **`src/traces.fth`:** printing, small.
4. **The parser:** rails, columns and row maps. It is the largest, and
   the most 2D-specific.
5. **The checker and registry.**
6. **The macro expander, then lowering.**
7. **`src/runtime.fth` and `src/repl.fth` last:** frames, slots, the
   prompt.

### 4.3 How to know it works

- **The suite is the specification.** After each module is swapped in,
  all 173 checks in `scripts/test.sh` must pass, including the
  `--stages` fixtures. Those compare the expanded, lowered and threaded
  output byte for byte.
- **Fixed point:** level 3 is reached when the Tuplet-written compiler,
  compiled by the Forth-written one (stage 1), compiles its own source
  (stage 2), and stage 2 compiling the source again gives identical
  lowered Forth (stage 3 = stage 2). Keep the Forth-written compiler as
  the bootstrap seed, as `kernel.img` is checked in today.

### 4.4 Cost

These are guesses, not commitments:
- **The language gaps:** 1–2 weeks of saga steps.
- **The `tokens` and lexer ports:** a few days after that.
- **The whole compiler:** several weeks.

Level 3 is realistic over a month or two of steady steps.

## 5. Level 4: the VM described in Forth

The idea is in section 7 of `new-forth-design.md`. Write the primitive
set and the inner interpreter once, as Forth or a small VM description,
and generate the Rust (and COR24 assembly, or wasm directly) from it.
The Rust then becomes generated output, not the source of truth.

This one is the least certain:
- **It helps** when there are several hosts to keep in step.
- **But there is only one host now.** COR24 is no longer maintained
  beyond the shared lexer.
- **Doing it later is no harder:** levels 2 and 3 don't depend on it.

Step 42 decided: defer it until two hosts are live
([self-hosting-roadmap.md](self-hosting-roadmap.md) A5).

## 6. Suggested sequence

1. **Step 42 (done):** [self-hosting-roadmap.md](self-hosting-roadmap.md)
   measures the layers, orders the work and recommends phase A first.
2. **Level 2:** steps to move `WORD`, `NUMBER` and `FIND`, then `:`, `;`
   and `CREATE`, then aliases and block detection into Forth.
3. **The language gaps in 4.1:** one saga step each, each with examples.
   They are useful on their own.
4. **Level 3 ports:** in the order of 4.2, one module per step, with the
   suite as the gate, ending in the fixed-point check.

## 7. For the talk

> The Tuplet front end is self-hosted on Forth today: Rust is only the
> virtual CPU and the I/O. The next goal is Tuplet written in Tuplet,
> and the language gaps we just listed are what stand in the way.
