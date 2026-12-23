# Self-hosting roadmap

How Forthlet gets to its two long-term goals:

- **(a) A self-hosting VM.** The Forth builds its own machine from Forth
  source, as sw-cor24-forth's forth-from-forth kernel does, rather than
  depending on a hand-written Rust interpreter.
- **(b) Forthlet in Forthlet.** The Tuplet compiler is written in
  `.flt` and compiles itself on this Forth.

This is the roadmap that saga step 042 asked for. [self-hosting.md](self-hosting.md)
explains the levels and who does what today. This document measures the
layers, compares them with the COR24 path, sets the order of work, names
the files, and ends with a recommendation.

Related: [new-forth-design.md](new-forth-design.md) (the VM, image and
stage A/B design), [forth-first-plan.md](forth-first-plan.md) (the saga
plan), [plan.md](plan.md) (language gaps).

## 1. The layers, measured

Measured on 2026-12-22 with a release build. The VM runs about 170
million primitive steps per second (new-forth-design.md section 13).

| Layer | Files | Size | Written in |
|---|---|---|---|
| VM: inner interpreter, primitives, image loader, files | `forth/crates/forthlet-vm/src/{lib,prims,image,kernel,files}.rs` | 1,592 lines; **75 primitives** (`PRIM:` lines in `forth/lib/kernel.fth`) | Rust |
| Stage-A kernel (a Rust-built dictionary, used only to run the cross-compiler) | `forth/crates/forthlet-vm/src/kernel.rs` | 82 lines | Rust |
| Forth in Forth | `forth/lib/kernel.fth`, `forth/lib/core/*.fth` | 57 + 671 lines | Forth |
| Boot image | `forth/lib/xcomp.fth` writes `forth/lib/kernel.img`; `scripts/build-kernel.sh` | 167 lines; a 1,257-byte image | Forth |
| Forthlet runtime | `src/runtime.fth`, `src/repl.fth`, `src/traces.fth` | 126 lines | Forth |
| Forthlet compiler | `src/tokens.fth`, `lexer.fth`, `parser.fth`, `registry.fth`, `compiler.fth`, `macros.fth`; `src/demos.fth` (step 41) | about 2,000 lines | Forth |
| Tuplet input, outside the compiler | `forth/crates/forthlet-cli/src/glyphs.rs` (alias expansion), `rows.rs` (when a pasted block is complete), `pages/app.js` | | Rust, JS |
| Hosts | `forthlet-cli`, `forthlet-web` (wasm), `forthlet-desktop` (Tauri) | | Rust, JS |

What things cost today:

| What | VM steps | Time |
|---|---|---|
| Boot from `kernel.img` to `ok` | small | 0.01 s |
| `INCLUDE tuplet.fth` (the compiler, from source) | 1.66 M | 0.03 s |
| Then `INCLUDE apl.fth` and compile `examples/apl.flt` | 21.6 M in all | 0.15 s |
| Rebuild `kernel.img` | | about 1.3 s of CPU |

The dictionary has 263 words at boot ([Forthlet-WORDS.txt](Forthlet-WORDS.txt)),
952 after `tuplet.fth`, and 1,101 after `apl.fth`. The wasm build is
372 KB.

## 2. What the COR24 path teaches

sw-cor24-forth reached goal (a) on COR24 in three stages. They appear
as tabs in `~/github/sw-embed/web-sw-cor24-forth`:

1. **forth-in-forth:** a minimal assembly kernel, with the rest of
   Forth in the `core/{minimal,lowlevel,midlevel,highlevel}.fth` tiers,
   streamed in at boot. Forthlet's `forth/lib/core/*.fth` came from
   these tiers.
2. **forth-on-forthish:** `:`, `;`, `WORD`, `FIND`, `NUMBER`,
   `INTERPRET` and `QUIT` written in Forth. The stack and logic words
   are rebuilt from `SP@`/`RP@` and `NAND`, and `*` and `/MOD` from
   `+`.
   - Its `docs/kernel-sizes.md` shows that **the assembly did not
     shrink**: about 900 lines of asm `WORD`, `FIND` and `NUMBER` had to
     stay, because the streaming bootstrap still needed them to read the
     Forth versions.
3. **forth-from-forth:** `kernel.s` is **generated from Forth**:
   - `core/prims-asm.fth` holds the primitive bodies, written in an
     assembler vocabulary that `compiler/xcomp.fth` defines;
   - the same cross-compiler compiles the core tiers into the
     dictionary;
   - 32 primitives remain (`core/prims.fth`);
   - the build reproduces its own `kernel.s` exactly, so it is a fixed
     point;
   - booting from the image reaches first output after 0.71 M
     instructions, against 149.56 M for streaming the core.

**The lesson for Forthlet:** a primitive moved to Forth only pays off
once nothing needs its native version to bootstrap. Forthlet already
boots from a prebuilt image (stage B, `kernel.img`). That means it can
skip the forth-on-forthish detour: write the words in `kernel.fth`,
let `xcomp.fth` compile them into the image, and delete the Rust ones
in the same step.

## 3. Phase A: from Rust to Forth (goal a)

Each step leaves the full suite (`scripts/test.sh`, 179 checks)
passing, and reports the cost in steps and seconds of the section 1
measurements.

**A1. Retire stage A** (`retire-stage-a`)
- **The problem:** `scripts/build-kernel.sh` boots the Rust-built
  kernel (`kernel.rs`) to run `xcomp.fth`.
- **The change:** run it on the checked-in `kernel.img` instead, and
  require a **fixed point**: an image built by the current image
  rebuilds itself byte for byte, as forth-from-forth's
  `tf24a_fff_image_current` check does.
- **Then:** delete `kernel.rs`, the native outer interpreter it needs,
  and `--stage-a`. Keep the last stage-A build recorded in
  `forth/PROVENANCE.md` as the bootstrap root.
- **Risk:** low.
- **Gain:** a self-reproducing image, and no Rust `INTERPRET` path.

**A2. The outer interpreter's words in Forth** (`outer-words-in-forth`)
- **The change:** write these in `forth/lib/kernel.fth`, compiled into
  the image, and remove them from `prims.rs`:
  - `WORD`, `NUMBER`, `FIND` and `(EVALUATE)`;
  - then `:`, `;`, `CREATE`, `IMMEDIATE`, `,DOCOL` and `[']`.
- **Prerequisite:** expose the input buffer (address, length, `>IN`) as
  variables.
- **Speed risk:** `FIND` walks up to 952 headers while Tuplet loads.
  Expect `INCLUDE tuplet.fth` to cost 2 to 4 times its 1.66 M steps.
  If it is worse than 5 times, keep a Rust `(FIND)` as an accelerator
  that the Forth `FIND` calls, documented as an optimisation, not the
  definition.

**A3. Fewer machine primitives** (`derived-primitives`)
- **The change:** follow forth-on-forthish subsets 14 to 16:
  - `DUP DROP SWAP OVER R@` from `SP@ SP! RP@`;
  - `AND OR XOR` from `NAND`;
  - `-` from `+` and `NAND`.
- **Keep `*` and `/MOD` native.** The repeated-add versions are far
  slower, and `apl.fth` uses both heavily.
- **Target:** about 35 primitives, close to forth-from-forth's 32.
  Record each subset's primitive count and step costs in a
  `docs/kernel-sizes.md`, as COR24 does.

**A4. Tuplet input in Forth** (`input-in-forth`)
- **The change:** move alias expansion (`glyphs.rs`, which reads
  `input/glyphs.tsv`) and block-completion detection (`rows.rs`) into
  `src/`.
- **Gain:** the CLI, the browser and the desktop app share one
  implementation instead of Rust in one place and JS in another.
- **What Rust keeps:** reading lines and writing bytes.

**A5. The VM described in Forth** (`vm-from-forth`: level 4, optional)
- **The idea:** forth-from-forth's `prims-asm.fth` writes each
  primitive in an assembler vocabulary. Forthlet's equivalent is a
  `forth/lib/prims.fth` in which each primitive is written in a small
  stack IR. Backends in `xcomp.fth` then emit:
  - the Rust `match` arms (`forthlet-vm/src/prims_gen.rs`);
  - COR24 assembly, reusing forth-from-forth's assembler vocabulary;
  - later, possibly, wasm directly, with no Rust in the browser at all.
- **What stays hand-written:** the inner loop, memory bounds and host
  I/O. That is the 10 % no project gets rid of.
- **When it pays off:** only when two hosts are both live, which needs
  the COR24 work in section 6.

## 4. Phase B: from Forth to `.flt` (goal b)

### 4.1 What inline Forth and `gen` must support

A compiler written in Tuplet still drops into Forth for byte work at
first. These are the facilities that writing it needs, with the gaps
seen so far.

| Need | Today | Change |
|---|---|---|
| Storage the compiler reads (token buffer, row map, registry) | a top-level `gen do … end` with `CREATE`/`VARIABLE` | works; add a records form (named fields of a cell table) so rows read `tok.row`, not `3 CELLS +` |
| A file that defines words other code uses as it compiles | **gap:** a top-level `gen` runs after the file compiles, so `INCLUDE` inside it comes too late (hit while writing `examples/apl.flt`) | a compile-time `gen now do … end` that runs where it stands |
| Calling a macro in the file that defines it | **gap:** `Twice!` minted and called in one source does not expand (seen in step 40's tests) | expand per definition: each mint registers before the next row is expanded |
| Values that are two cells (strings as address and length) | two cells by convention; `ℤ…` sequences take two | a `str` type the checker counts as two cells, with slicing verbs |
| Bytes and memory | inline `C@ C! @ !` | verbs `Byte(a)`, `Store(a, x)` over an `addr` type; inline Forth is fine until then |
| Dispatch over many values (character classes, token kinds) | chains of `iff` rows | a case form, or an `Enum!`-generated table of execution tokens |
| Assignment from a call, nested calls | `x ⟵ Next(x)` and `Sum(Iota(5))` give `PERR CALL` | close both in the language (self-hosting.md 4.1) |
| Immediate (compile-time) words | none in `.flt` | a refinement on a mint, so a parser written in Tuplet can extend the compiler |

### 4.2 Port order

Port from the leaves up, one module per step. Each `.flt` module is
compiled by the Forth-written compiler, and replaces its `.fth` twin:

1. `src/tokens.fth`: tables and constants, which macros can generate.
2. `src/demos.fth`: span and row classification. It is self-contained
   and was written in step 41 as a row-shaped parser, which makes it
   the model for the real parser.
3. `src/lexer.fth`, then `src/traces.fth`.
4. `src/parser.fth`: rails, columns and row maps.
5. `src/registry.fth`, `src/macros.fth`, `src/compiler.fth`.
6. `src/runtime.fth` and `src/repl.fth`.

**The gate:** the suite after each port.

**The finish line:** the fixed point.
- The Tuplet compiler, compiled by the Forth one, compiles itself.
- Compiling it a second time gives the same lowered Forth (stage 3
  equals stage 2).
- The Forth-written compiler stays checked in as the seed, as
  `kernel.img` is.

## 5. Costs

**Speed**
- Phase A makes the interpreter slower and leaves compiled code alone.
  The words that move are used while reading source: `FIND`, `WORD`,
  `NUMBER`, `:`.
- A Tuplet-written compiler lowers to the same colon definitions, so
  compiled verbs run at today's speed. Only compiling gets slower.
  Expect 2 to 5 times the 21.6 M steps of the `apl.flt` compile.

**Boot time**
- Boot from an image stays at 0.01 s whatever moves into Forth.
- Compiling the Tuplet compiler from source is the cost that grows. It
  is 1.66 M steps today, and would be tens of millions if the compiler
  were `.flt` compiled at every start.
- **The fix:** save a second image, `tuplet.img`, built by
  `SAVE-IMAGE` after loading the compiler. It is the same idea as
  forth-from-forth's image boot (0.71 M against 149.56 M instructions).
  The CLI, the browser and the desktop app all boot it directly.

**Browser and wasm**
- The same VM runs in wasm, at a lower step rate than native.
- Embedded images keep page start-up fast, and avoid the missing file
  system (in the live demo, `FLT` cannot open files).
- Fewer primitives make the wasm a little smaller. Generating the VM
  (A5) could later remove Rust from the browser build entirely.

## 6. Why a shared Forth-in-Forth layer makes the COR24 retrofit cheap

COR24 work is deprioritised. This section only records why phase A
keeps the door open at little cost.

- **The layers are the same ones.** `forth/lib/core/*.fth` came from
  sw-cor24-forth's tiers.
  - If A2 and A3 bring Forthlet's primitive set close to
    forth-from-forth's 32, with the same names and the same stack
    effects, the core and `src/*.fth` run on both hosts unchanged.
  - The rule that makes this work is already in place: `src/` is ASCII
    and uses `CELL`/`CELLS` (3-byte cells on COR24, 4 here).
- **What COR24 needs, once:**
  - `CREATE`/`DOES>`, which `src/registry.fth` needs: a primitive pair,
    or Forth over `,DOCOL`;
  - a host file for `INCLUDE`-less loading: `scripts/forth-host.sh`'s
    `forth_core` already concatenates the sources;
  - images in place of UART streaming: forth-from-forth's
    `build-image.sh`.
- **The payoff:** one primitive table (A5's `prims.fth`) lets the Rust
  and COR24 VMs be generated from the same description, so a primitive
  added for Tuplet is added once.

## 7. Proposed next sagas

**Saga `vm-self-hosting` (phase A)**
1. `retire-stage-a`: the image rebuilds itself, with a fixed-point
   check in `scripts/test.sh`; delete `kernel.rs` and `--stage-a`.
2. `outer-words-in-forth`: `WORD`, `NUMBER`, `FIND`, `(EVALUATE)` in
   `kernel.fth`, with cost measurements.
3. `defining-words-in-forth`: `:`, `;`, `CREATE`, `IMMEDIATE`,
   `,DOCOL`, `[']`.
4. `derived-primitives`: the stack and logic words from `SP@`/`NAND`,
   plus a `docs/kernel-sizes.md` table.
5. `tuplet-image`: `tuplet.img` built and embedded; the CLI, web and
   desktop boot it.
6. `input-in-forth`: alias expansion and block detection move from
   `glyphs.rs`, `rows.rs` and `app.js` into `src/`.

**Saga `tuplet-language-gaps` (before phase B)**
- one step each: compile-time `gen now`, per-definition macro
  expansion, assignment from calls, nested calls, a `str` type,
  records, a case form, immediate mints. Each comes with examples in
  `examples/` and the macros guide.

**Saga `tuplet-in-tuplet` (phase B)**
- the ports in the order of 4.2, one module per step, then
  `fixed-point`: stage 2 equals stage 3.

**Later and optional**
- `vm-from-forth` (A5) and the COR24 retrofit, once two hosts are live.

## 8. Recommendation

1. **Do phase A first, steps 1 to 5,** before any Tuplet-in-Tuplet work.
   - They are small and each one is measurable.
   - They follow a path sw-cor24-forth has already proved.
   - Forthlet's image boot lets each moved primitive be deleted from
     Rust in the step that moves it.
   - The image fixed point (step 1) is the single most valuable check:
     it makes "the Forth builds itself" a test, not a claim.
2. **Then close the language gaps.** They are worth doing for Tuplet
   users anyway, and two of them (`gen now`, macros used in the file
   that mints them) were hit for real, writing `apl.flt` and in step 40's
   tests.
3. **Start phase B with `tokens` and `demos`.** They are the cheapest
   ports and the best test of the gaps.
4. **Ship `tuplet.img` before phase B,** so that a slower,
   Tuplet-written compiler never lengthens start-up.
5. **Defer A5 and COR24.** Phase A keeps the primitive names and the
   ASCII, `CELL`-based core shared, so both stay cheap to pick up later.
