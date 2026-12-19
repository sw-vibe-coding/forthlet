# New Forth for Forthlet — design

Status: design (saga `forth-first-reva`, step 1). No code yet.
Name: **Forthlet**, the same as this repository (decided 2026-12-08, §12).

## 1. Goal and constraints

Forthlet gets its own Forth, kept in this repository under `forth/`:

- a **COR24-inspired** threaded-code VM,
- written in **Rust for now**,
- whose **primitives reuse reva-fork's Rust word code**,
- with the compiler, control structures and outer interpreter written
  **in Forth**, taken from sw-cor24-forth's Forth-in-Forth layers,
- built so it can later be **self-hosting** (bootstrapped), and so that
  Forthlet can later be written in Forthlet.

It does not need Reva compatibility, and it does not emulate 32-bit x86
or Windows.

Source repositories (commits at the time of writing):

| Repo | Path | Commit |
|---|---|---|
| reva-fork | `~/github/softwarewrighter/reva-fork` | `0cb2612` |
| sw-cor24-forth | `~/github/sw-embed/sw-cor24-forth` | `0f89bc3` |
| sw-cor24-isa | `~/github/sw-embed/sw-cor24-isa` | (machine model reference only) |

## 2. What each source gives us

**reva-fork** is a Rust host for Reva. Its core is *vx86*: an IA-32
interpreter (`components/x86*`) running Reva's compiled x86 code, plus
*gates*: Rust implementations of the routines that used to be
`newcore.asm`, at fixed addresses (`components/core*`, `components/words*`).
Around it are good hosts: CLI with line editing, web/WASM, an in-memory
and real filesystem, saved images, and diagnostics with FILE:LINE.

**sw-cor24-forth** shows how to make Forth mostly out of Forth:

- `forth-in-forth/kernel.s`: about 51 asm primitives (stack, memory,
  arithmetic, `WORD`, `FIND`, `CREATE`, `INTERPRET`, `QUIT`, `(DO)`, ...)
  plus `forth-in-forth/core/{minimal,lowlevel,midlevel,highlevel}.fth`.
- `forth-from-forth/`: an even smaller primitive set (33 `PRIM:` lines in
  `core/prims.fth`; `DUP`, `DROP`, `SWAP`, `AND`, `OR`, `-` are built from
  `SP@`, `SP!`, `NAND`, `+` in `core/runtime.fth`), and a Forth
  cross-compiler `compiler/xcomp.fth` (625 lines) that emits the kernel
  as COR24 assembly. The kernel is regenerated from Forth source.

## 3. VM shape ("COR24-inspired")

COR24's Forth uses a fixed register allocation (from sw-cor24-forth
`CLAUDE.md`): `r0` = W, `r1` = RSP, `r2` = IP, `sp` = DSP, `fp` = scratch.
It is direct-threaded (DTC) with a far-CFA `DOCOL` template.

The new VM keeps that model, as a Rust struct, not an ISA:

| Register | Role |
|---|---|
| `ip` | next cell of threaded code |
| `w` | current word's CFA |
| `dsp` | data stack pointer, in VM memory, grows down |
| `rsp` | return stack pointer, in VM memory, grows down |
| (no `tos`) | the top of stack is kept in memory, not cached in a register, so `SP@` is simply the address of the top item (step 3) |

- **Threading:** indirect or token threading over a flat byte memory. A
  code field holds a primitive number (`< N_PRIMS`) or `DOCOL`/`DOVAR`/
  `DOCON`/`DODOES`. The inner loop is one Rust `match`, which is fast
  enough in WASM and keeps images position-independent and portable.
- **Memory:** one `Vec<u8>`, byte addressed, as in reva-fork's `mem`.
  Stacks live in memory so `SP@`/`SP!`/`RP@` work, which the
  forth-from-forth layers depend on.
- **Headers:** link, flags+length byte, name, CFA. This is the layout the
  sw-cor24-forth layers assume (`LATEST @ 3 + DUP C@ 64 OR`), with the
  link at cell size.
- **No machine code anywhere.** `,DOCOL` writes a code-field value, not
  instructions.

### Cell size

The COR24 layers hard-code 3-byte cells (`: DROP SP@ 3 + SP! ;`,
`: SWAP >R DUP R> SP@ 6 + ! ;`). reva's gates use `u32`. Options:

1. **32-bit cells** (chosen, §12), and change the shared layers to use
   `CELL` / `CELL+` / `CELLS` instead of `3` and `6`. On COR24, `CELL` is
   3, so the same edited files run on both VMs. That edit is what makes
   the COR24 retrofit cheap.
2. 24-bit cells stored in 32 bits: the COR24 layers run unedited, but
   arithmetic must wrap at 24 bits everywhere and reva's gates change.
3. 64-bit cells: natural on hosts and good for large addresses, but it
   costs more in WASM and moves further from COR24.

## 4. Primitive set

The VM implements the forth-from-forth set, plus the forth-in-forth
words that are worth keeping native for speed or for host access.
"reva-fork source" names the Rust code to reuse; *new* means no reva
counterpart (because Reva compiled it as x86).

| Primitive | Stack effect | reva-fork source / note |
|---|---|---|
| `EXIT` `LIT` `BRANCH` `0BRANCH` `EXECUTE` | threading | *new*: the inner interpreter (reva used x86 `call`/`ret`/`jz`) |
| `@` `!` `C@` `C!` | memory | `reva-core` `mem` (`write_u32`, reads) |
| `+` `NAND` `<` | arithmetic | *new*: trivial; reva had them as `inline{}` x86 bytes |
| `*` `/MOD` | arithmetic | *new* (x86 bytes in reva), kept native for speed |
| `SP@` `SP!` `RP@` `>R` `R>` | stacks | `reva-core` `cells.rs` (`upsh`, `upop`, `rpush`, `rpop`), `stack.rs` |
| `,` `C,` `ALLOT` `HERE` `LATEST` `STATE` `BASE` | dictionary | `reva-words-code` (`space.rs`, `emit.rs`), `reva-core` `vars.rs` |
| `CREATE` `,DOCOL` `]` `IMMEDIATE` | definitions | `reva-words-code` `header.rs`, `semi.rs`, with a new header layout |
| `FIND` | lookup | `reva-words-dict` / `reva-core-inspect` `words.rs`, adapted to the new header |
| `WORD` `NUMBER` | parsing | `reva-words-scan` (`parse.rs`), `reva-words-text` (`number.rs`, `digits.rs`) |
| `EMIT` `KEY` `TYPE` | I/O | `reva-words-os` and the `Host` trait (`host`, `host-base`) |
| `MOVE` `FILL` `COMPARE` | memory/strings | `reva-words-memory` `memory.rs`, `reva-words-text` `compare.rs` |
| file words (`OPEN-FILE`, `READ-FILE`, `INCLUDED`, ...) | files | `reva-words-os`, `reva-vm` `fileio`, `vfs` |
| `ALLOCATE` `FREE` `RESIZE` | heap | `reva-words-calls` `heap.rs`, `reva-vm` `heap` |
| `(DO)` `(?DO)` `I` `UNLOOP` | loops | *new*: native for speed (forth-in-forth keeps them in asm) |
| `BYE`, step limit, `SAVE-IMAGE` | system | `reva-words-system`, `reva-vm` `image` |
| UTF-8 helpers (`UTF8@`, `UTF8-LEN`) | text | *new*: for Tuplet glyphs |

**How reva's word code is detached from x86.** Each reva word is a gate:
`fn(m: &mut Machine, Gate, &mut dyn Host) -> Result<Next, Fault>` (see
`components/words-dict/crates/reva-words-memory/src/memory.rs`). The
bodies touch the CPU only through a small API: `upop`, `upsh`, `eax`
(TOS), `nos`, `rpush`, `rpop`, `here`, `m.mem.*`, and in a few places the
`ESI` register directly. Plan: define a `Vm` trait with that API, implement
it on the new VM, and port gate bodies by replacing `Machine` with the
trait and removing direct register access. `reva_macros::words!` tables
become the primitive-number table.

## 5. What goes in `forth/`

Copied from reva-fork (then trimmed and renamed):

| Keep | reva-fork component | Why |
|---|---|---|
| yes | `host`, `host-base` | `Host` trait, terminal and embedded hosts |
| yes | `cli`, `cli-host`, `cli-edit` | the command-line program and line editor |
| yes | `web` | WASM host and the browser page |
| yes | `vfs` | MemFs/StdFs, embedded library files |
| yes | `words-base`, `words-dict`, `words-os`, `macros` | gate bodies to port (§4) |
| parts | `core`, `core-parts`, `core-run`, `vm` | memory, heap, faults, image, diagnostics; not the dispatcher |
| no | `x86`, `x86-alu`, `x86-decode`, `x86-exec`, `x86-types` | IA-32 emulation |
| no | `iup`, `cd`, `canvas`, `ui*`, `desktop`, `sqlite`, `vlib` | not needed now |
| no | `words-interp`, `serve` | Reva's interpreter is replaced by Forth; serving comes back with the web step if needed |
| no | `src/reva.f`, `lib/`, `legacy/` | Reva's Forth system; not compatible |

Copied from sw-cor24-forth (as Forth source):

- `forth-from-forth/core/{runtime,minimal,lowlevel,midlevel,highlevel}.fth`
  → `forth/lib/core/`, with `CELL` edits (§3).
- `forth-from-forth/compiler/xcomp.fth` → `forth/lib/xcomp.fth`,
  retargeted (§6).
- `forth-in-forth/core/*.fth` as a reference for anything the
  forth-from-forth layers moved into primitives.

Each copy is recorded in `forth/PROVENANCE.md` with repo and commit.
Licensing: reva-fork's `components/` are MIT (Copyright (c) 2026 Michael
A. Wright), so they can be copied with notices kept. Reva's own
`src/`/`lib/` are public domain but aren't used.

Layout:

```
forth/            Cargo workspace for the new Forth
  crates/vm       VM, primitives, image
  crates/host*    hosts (from reva-fork)
  crates/cli      the command
  crates/web      WASM build
  lib/core/*.fth  Forth-in-Forth layers
  lib/xcomp.fth   image builder
  PROVENANCE.md
forthlet.fth, src/  Forthlet (Forth), unchanged location
host/new.fth        Forthlet's portability layer for this Forth
host/cor24.fth      ... and for sw-cor24-forth
```

## 6. Boot and the boot image

Stage A (step 4): the Rust VM starts with primitives only, and the CLI
feeds `lib/core/*.fth` as source, in order. This needs an outer
interpreter before the Forth one exists, so for stage A, `INTERPRET` and
`QUIT` are primitives (as in forth-in-forth `kernel.s`).

Stage B (step 5): `xcomp.fth` runs on the stage-A Forth and writes a
**boot image** (bytes of the dictionary plus a start CFA), the same way
forth-from-forth writes `kernel.s`. Its emit words (`EMIT-WORD-LITERAL`,
`EMIT-LABEL-DEF`, `XC-MAKE-LABEL`, ...) are replaced by words that
write cells into a target buffer. `PRIM:` lines map names to primitive
numbers instead of asm labels. The Rust VM loads the image; `INTERPRET`
and `QUIT` are then Forth, and the stage-A versions can go.

The image is checked in and also rebuildable (as forth-from-forth commits
`kernel.s`).

## 7. Path to self-hosting

1. **Now:** Rust VM with primitives; everything else Forth; image built
   by Forth.
2. **Fewer primitives:** move primitives into Forth wherever speed allows
   (the forth-from-forth set is the floor).
3. **VM described in Forth:** the primitive set and inner interpreter are
   written as Forth (or as a small VM description), from which Rust,
   COR24 assembly, or WASM is generated, so the Rust becomes generated
   output, not the source of truth.
4. **Forthlet in Forthlet:** with inline Forth (`gen`), the Forthlet
   compiler moves from Forth into `.flt` source. Saga step 42
   (`042-reva-bootstrap-investigation`, originally step 17) writes this
   roadmap in detail, starting from [self-hosting.md](self-hosting.md).

## 8. UTF-8

Tuplet source is glyph-heavy (`▪ ⎛ ⎠ ───‣ ⟵ ⟶ ❪ ❫ ╭ ┊ ╰ ℤ`). Memory is
bytes; `C@` stays a byte. Add `UTF8@ ( a -- a' cp )` and
`UTF8-LEN ( c -- n )` primitives, and treat column positions as code
points (not bytes) for 2D layout. Host I/O is bytes in and out.

## 9. Diagnostics and determinism

Keep from reva-fork: FILE:LINE in errors, the stack shown on error, the
caller chain, and a step limit (`--max-steps`) so test runs give the same
result on every machine. Forthlet's fixture tests use the step limit.

## 10. Testing

- Rust unit tests per primitive.
- Forth fixture tests (input → expected output) per layer, run through
  the CLI.
- Image round trip: the image built by `xcomp.fth` passes the same
  fixture suite as stage A.
- Forthlet's `scripts/test.sh` runs on this Forth from step 6.

## 11. Risks

- reva gate bodies that depend on x86 details (direct `ESI` use, the x86
  return convention `Next::Ret`) need more than a rename.
- The COR24 layers assume COR24 specifics beyond cell size: the 6-byte
  far-CFA `DOCOL` template and UART `EOL-FLAG`/`WORD-BUFFER` conventions.
- Stage A needs a native `INTERPRET`, which is thrown away later.

## 12. Decisions (2026-12-08)

| Question | Decision |
|---|---|
| Cell size | **32-bit.** The shared layers use `CELL` / `CELL+` / `CELLS` instead of `3` and `6`. |
| Threading | **Token threading**, dispatched by a Rust `match`. |
| Case | **Case-sensitive, upper-case core words**, as in sw-cor24-forth and Forthlet's existing source. |
| Name | **Forthlet**, the same as this repository. The language (Tuplet) runs on the Forth called Forthlet, and both live here. |
| Copy method | **Plain copy** with `forth/PROVENANCE.md` recording source repo and commit for every copied file group; no reva-fork history. |

Still open (to decide during the steps that need them): the exact header
layout, the boot image format, and which primitives can move to Forth
without hurting speed.

## 13. As built (step 3)

- Header: link cell, length+flags byte (`0x80` immediate, `0x40`
  hidden, low 6 bits length), name bytes, then the code field (one
  cell), with no alignment padding, as in sw-cor24-forth.
- Code-field tokens: primitive index, or `DOCOL` (`0x80000000`).
- Branch offsets (`BRANCH`, `0BRANCH`, `(?DO)`, `(LOOP)`) are relative
  to the offset cell, as in sw-cor24-forth.
- `/MOD` is signed (truncating); sw-cor24-forth's is unsigned.
- `WORD` consumes one blank after a token; an end of line gives an
  empty token. `EOL!` forces the next one to be empty.
- The outer interpreter is hand-assembled threaded code over two hidden
  helpers: `(TOKEN)` interprets or compiles one token, and `(MORE?)`
  says whether the line goes on. Faults print a message, reset both
  stacks and `STATE`, drop the rest of the line, and restart `QUIT`.
- About 170 million primitive steps per second in a release build
  (10 million iterations of a `BEGIN ... UNTIL` loop take 0.41 s).

## 14. As built (step 4)

- Stage A loads sw-cor24-forth's **forth-in-forth** layers, not the
  forth-from-forth ones: they are written to run interactively on a
  primitive kernel like this one. forth-from-forth's layers belong with
  its cross-compiler (step 5).
- `lib/boot.fth` loads `core/minimal.fth`, `host.fth`,
  `core/lowlevel.fth`, `core/midlevel.fth`, `core/highlevel.fth` and
  `core/strings.fth` with a new `INCLUDE` primitive. The host supplies
  file text (the CLI: embedded `forth/lib/` first, then the file
  system), and `INCLUDE` puts it in front of the remaining input.
- Cell-size knowledge lives in `host.fth` (`CELL`, `CELLS`, `CELL+`,
  `S0`); the same layer files would run on COR24 with a host file that
  sets `CELL` to 3.
- `forthlet --bare` skips the layers. Fixture tests:
  `forth/tests/fixtures/*.fth` with expected `*.out`.

## 15. As built (step 5)

The kernel image is now built by Forth from Forth source.

- **Image format** (`crates/forthlet-vm/src/image.rs`): `FLTIMG01`, then
  origin (`DICT_START`), entry (QUIT's xt), here, latest (u32 LE), then
  the dictionary bytes. `Vm::load_image` installs it and finds `LIT` and
  `EXIT` by name; `Vm::save_image` and the `SAVE-IMAGE ( c-addr u -- )`
  primitive write one from a running system.
- **File words** (`files.rs`): `OPEN-FILE CREATE-FILE READ-FILE
  WRITE-FILE CLOSE-FILE`, standard stack effects. The VM has no file
  system: reads go through the host's `include` resolver, and closed
  written files come back through `Vm::take_written_files`, so the same
  VM runs in a browser.
- **Support primitives:** `(PRIM) ( c-addr u -- token | -1 )` for
  `PRIM:`, and `(UNDEFINED) ( c-addr -- )`, the "NAME ?" error raised by
  the Forth `INTERPRET`. `(MORE?)` now reports whether `WORD`'s last
  token was the end of the line, so `INTERPRET` needs no `(TOKEN)`.
- **`lib/xcomp.fth`** runs on the stage-A kernel (the Rust-assembled one)
  and compiles `lib/kernel.fth`: 68 `PRIM:` headers (all but `(TOKEN)` and
  `(MORE?)`, which only stage A uses), plus `INTERPRET` and
  `QUIT` in Forth. The image is 1142 dictionary bytes.
- **`lib/kernel.img`** is checked in and embedded. `forthlet` boots it by
  default; `--stage-a` boots the Rust kernel and `--image FILE` boots
  another image.
- **`scripts/build-kernel.sh`** rebuilds the image on stage A, then has
  the new image rebuild itself, and fails unless both builds are
  byte-identical (a fixpoint). `--check` only verifies that the
  checked-in image is current. Tests check the same things, and run
  every fixture on both kernels.

Still Rust: the primitives and the stage-A kernel, which the bootstrap
needs. A later step can retire stage A by building from the checked-in
image only.

## 16. Renamed (step 6)

Nothing Reva-specific is left (no x86 emulation, no Win32, no `reva.f`),
so the `reva-*` crates are now `forthlet-*`, the `REVA_*` environment
variables are `FORTHLET_*`, and the unbuilt `forth/port/` copies are
gone. reva-fork is credited in `forth/PROVENANCE.md`, `forth/LICENSE-MIT`
and the README's Acknowledgements; earlier sections of this document
keep the original crate names because they record what was copied.

Noted, not fixed (behaviour was out of scope): `forthlet_hostpath::
paths::install_root()` defaults to `CARGO_MANIFEST_DIR/../../../..`,
which fit reva-fork's `components/X/crates/Y` layout; here the root is
`../..` (`forth/`). Nothing uses `StdFs` yet; fix it when the CLI does.

## 17. As built (step 7): the live demo

- **`crates/forthlet-web`**: a `cdylib` for `wasm32-unknown-unknown`
  with no imports. Exports `fl_boot`, `fl_input`/`fl_feed`,
  `fl_run(budget)`, `fl_output`/`fl_output_len`, `fl_interrupt`. It
  boots the embedded `lib/kernel.img` and then `lib/boot.fth`, the same
  as the CLI. About 115 KB.
- **`pages/`**: `index.html`, `app.js` (terminal, input history, examples
  picker), `forthlet-worker.js` (runs the VM in 250k-step slices, feeds
  queued lines one at a time and echoes each, handles Stop and Reset),
  `examples.json` plus `examples/*.fth`. Each example has a `.out`, and
  `crates/forthlet-web/tests/examples.rs` runs it through the same
  boot/run path (`BLESS=1` rewrites them).
- **VM changes**: `Vm::interrupt()` (Stop, Ctrl-C); files written in a
  session are readable by `OPEN-FILE`, so a program can read back what
  it wrote; `(OK)` prints no prompt after lines that came from an
  `INCLUDE`d file (the VM counts included bytes at the front of input).
- **Scripts**: `scripts/build-web.sh` builds `pages/forthlet.wasm`
  (not committed); `scripts/publish-pages.sh` copies `pages/` onto the
  `gh-pages` branch through a temporary worktree and pushes.

Adding a demo: put `NN-name.fth` in `pages/examples/`, list it in
`pages/examples.json`, bless its `.out`, publish.

## 18. CREATE, DOES> and the registry (step 10)

`lib/core/defining.fth` gives the new Forth a standard `CREATE` (a word
that pushes its body address: DOCOL, LIT, body, EXIT, spare cell),
`DOES>` (the spare cells become BRANCH and an offset into the code after
`DOES>`), `>BODY` and `LATEST-XT`. The primitive that only lays down a
header is kept as `(CREATE)`.

Forthlet's registry (`src/registry.fth`, loaded after `forthlet.fth` on
the new Forth) mints every name as a real word with `MINT ( xt kind in
out "name" -- )`: the body holds kind, arity in and out, the xt to run,
a variable's value cells, and counted strings (name, host word, type,
slot names). Executing a verb runs it, so `2 10 Power .` works from plain
Forth. `.REGISTRY` and `.PRIMREG` print the old trace lines from this
data. sw-cor24-forth has no working `CREATE`/`DOES>` (nor `[']`), so the
registry fixtures are skipped there, with a message, until the COR24
retrofit.

Fixed on the way: the inherited `2SWAP` and `2OVER` (forth-in-forth's
lowlevel.fth) gave the wrong orders; both are rewritten and now covered
by the stack fixture.

## 19. The 2D parser in Forth (step 11)

`src/parser.fth` (new Forth; loaded after `src/registry.fth`) parses the
token buffer: `▪ name ː type` (variable), `▪ name ───‣ ⎛f g⎠ [⟵ v , w]`
(tuple variable), `▪ name ⎛ins⎠ ───‣ ⎛outs⎠ ⟵` (verb), and the rows that
set (`name ⟵ v , w`) and take apart (`a , b ⟵ name`) tuple variables. A
verb's rail must run in one column from `╭` through the anchor row to
`╰`; a rail no verb claims is an error. Errors are `PERR kind row:col`
and parsing continues at the next row. `->` is accepted for `───‣` in a
signature, so the ASCII fixtures still parse.

The lexer (shared, in `forthlet.fth`) now knows the tuple brackets, the
mapping arrow, the typed colon, the rail, operator brackets, `×`, `⟵`
and `⟶`, and subscript digits in names (`coord₂`, printed `coord2`).
`forthlet.fth` must stay ASCII: sw-cor24-forth ends a `\` comment at any
byte whose low 7 bits are a newline, such as the rail glyph's last byte
(a test checks).

The fixed-text matchers (`PARSE`, `PVAR`, `PTS`, `PTAS`, …) are gone; the
awk demo's power, typed-var, tuple-var and mint-anchor cases are retired
in favour of `scripts/parse-flt.sh FILE [WORDS]`. Checks the awk script
made that are not parse errors were dropped: rows moved within a valid
rail (body order is step 12's semantics), and a missing or moved
optional row. On COR24 the parser checks report SKIP until the retrofit.

Also: `SEE` prints `: NAME …` and refuses unknown names; `EXPAND`
(lib/core/meta.fth) runs a code generator dry and prints what it would
generate.

## 20. Compiling 2D verbs in Forth (step 12)

`src/compiler.fth` turns a verb's rail into Forth, inside Forth. The
parser has three modes (`PMODE`): 0 traces what it finds (the `REG`,
`RAIL`, `SET`, `GET` lines the fixtures check), 1 compiles, 2 lowers.
In modes 1 and 2 a verb with a valid rail goes to `VERB-BODY` (a
`DEFER` that the compiler fills in), and a row `name(a, b)` goes to
`CALL-ROW`.

Lowering builds Forth text in `GEN-BUF`, one line per source row, each
ending with a `( row:col source )` comment:

```
: Power ( n e -- p )   ( 3:6 ▪ Power ⎛nːℤ  eːℤ⎠ ───‣ ⎛pːℤ⎠  ⟵ )
  2 FRAME
  1 SLOT 0 > 0= IF ." error: precondition failed: e > 0" CR PRECONDITION UNFRAME 0 EXIT THEN   ( 3:60 iff e is positive )
  1   ( 2:43 1 ⟶ )
  1 SLOT 0 ?DO   ( 3:43 loop e times )
    0 SLOT *   ( 4:46 n ❪×❫⟶ )
  LOOP
  UNFRAME ;
```

- Rows: seed (`value ⟶`), `loop count times` (the rows indented under it
  are its body), flow (`value ❪op❫⟶`: × is `*`, other operators are
  Forth words), and guards (`iff x is positive | negative | zero | not
  negative`, `iff x > y`), which are checked on entry.
- Inputs live in a frame (`FRAME SLOT UNFRAME`), so verbs can call
  verbs. A failed guard prints the error, sets `FAILED` and returns
  zeros; a call row then prints no outputs.
- Compiling: the registry entry is minted first if the name has none
  (`0 2 in out MINT name` plus its strings), then the text is
  `EVALUATE`d, so the colon definition is the newer word (`SEE Power`
  shows it) and the entry's xt points at it. Recompiling repoints the
  entry: calls through the registry run the new code
  (`fixtures/compile-recompile.fth`: 8, then 64).
- Calls: `Power(2, 10)` finds the entry by name (`REG-NAMED`), checks
  the argument count against its `in`, runs the xt and prints the
  outputs.

Entry points: `TUPLET ( addr len -- )` (compile and run calls),
`LOWER-FLT ( addr len -- )` (print stage 3), `STAGES ( addr len -- )`
(source, lowered, compiled). `forthlet --stages file.flt` runs
`INCLUDE tuplet.fth FLT file STAGES`. `lib/tuplet.fth` loads the front
end, which `crates/forthlet-embedded/build.rs` embeds as `lib/tuplet/`
together with `examples/*.flt`, so the browser compiles
`tuplet/power.flt` too (live demo: "Power, compiled from 2D by Forth").
`scripts/run-flt.sh` compiles the file it is given on the new Forth;
COR24, which has no compiler yet, keeps the hand-lowered `PWR`.

`SEE` gained two things on the way: inline strings (`(S")`, shown as
`S" text"`), and early exits (an `EXIT` before the furthest forward
branch target is inside the word, not its end).

## 21. The 2D editor in the live demo (step 13)

The page has a 2D editor above the terminal (`pages/app.js`, JuliaMono,
no wrapping, glyph aliases as at the prompt). Ctrl-Enter (⌘-Enter) loads
the Tuplet front end once (`INCLUDE tuplet.fth`), then sends

```
FLT{
<the editor's lines>
}FLT
FLT-SRC COMPILE-SHOW
```

`FLT{` (in `host/new.fth`) skips the rest of its own line and reads the
following lines raw with `KEY`, up to a line that is just `}FLT`, into
`FLT-BUF`; the worker feeds those lines without echoing them.
`COMPILE-SHOW` prints the lowered Forth, and if that found no errors
compiles, runs the call rows and `SEE`s each verb. The page reads the
output: a `PERR kind row:col` selects that cell in the editor and says
what the kind means; otherwise it names the verbs compiled. A prompt
line shaped like a call (`Power(3, 4)`) is sent as `S" Power(3, 4)"
TUPLET`, so it goes through the registry. Recompiling repoints the
registry entry, so the next call runs the new code. Enter on a row with
a rail (`╭` or `┊`) starts the next row on the same rail column. The
picker loads any `examples/*.flt`; the "Demo script" panel walks through
compile, call, break a rail, fix it and recompile.
`fixtures/editor-compile.fth` tests the path without a browser.

## 22. The gallery's rows (step 14)

The compiler now reads a row as expressions, so the gallery
(`factorial`, `triangle`, `clamp`, `abs`, `gcd`, `near`) compiles from
its 2D sources, in the CLI and in the live demo's editor.

- **Expressions:** a term is a number, a name (an input or a local), `⊤`
  (-1), `⊥` (0) or `|expr|` (`ABS`); terms combine left to right with
  `❪op❫` or a bare `−` `×` `÷` (`×` is `*`, `−` is `-`, `÷` is `/`,
  `mod` is `MOD`; any other operator is a Forth word).
- **Conditions:** `expr is positive | negative | zero | not negative`, or
  `expr cmp expr` with `< > = ≤ ≥ ≠`.
- **Loops:** `loop E times`, `loop i over A‥B` (inclusive; `i` is a
  local), `loop while C` (`BEGIN … WHILE … REPEAT`). The rows indented
  under a loop are its body.
- **Assignment:** `E ⟶ name` stores into a local; `a , b ⟵ e , f`
  evaluates every value, then stores them all, so it swaps safely.
- **Locals:** the names a rail assigns (loop counters, `⟶ name`, the
  left of `⟵`) get frame slots after the inputs.
- **iff and otherwise:** on a rail with an `otherwise` row, the rows
  `E ⟶ iff C` are a choice, tried top to bottom, and `E ⟶ otherwise` is
  the default (`IF … ELSE … THEN`). On a rail without one, `iff C` is a
  precondition checked on entry (Power, Factorial).

The lexer (`forthlet.fth`) gained `− ≤ ≥ ≠ ‥ ⊤ ⊥` as operators, a bare
`<` and `|` as punctuation, and four-byte glyphs (`𝔹`) as names. Call
rows take signed arguments (`Abs(-9)`). The live demo's gallery page now
compiles its examples in the browser; its results are the ones the
hand-lowered Forth gave. The editor's picker labels each example: the
ones that compile, and the design sketches with the step they wait for.

## 23. Inline Forth (step 16)

Inline Forth, as `docs/language-reference.md` ("Inline Forth") designs
it, compiles in the CLI and the browser.

- **Lexer** (`forthlet.fth`, both hosts): text between U+27E6 and U+27E7,
  or between `[[` and `]]`, is one raw token (`FTH` in the trace), and so
  is a quoted line (`STR`; `""` is one quote). `/` is punctuation, for
  `prim/forth`.
- **Parser:** an anchor row that ends in `forth`, `prim` or `gen`
  instead of a rail has an inline body (`TAIL`).
- **Compiler:** a fragment is copied in as written, with `{x}` as
  `k SLOT`, `{x!}` as `k SLOT!` and `{{` as `{`, and wrapped as
  `DEPTH GEN( ... k )GEN IF S" Verb row:col forth" GEN-ABORT THEN`.
  `k` comes from the position (a term 1, the right of `a , b <-` one per
  target, a block alone 0, a whole body the outputs, with the inputs
  already on the stack). A gen block spans rows; the rows it covers are
  skipped as statements. Adjacent gen blocks are one choice:
  `HOST-NAME` (`new` here, in `host/new.fth`) picks its block, or else
  the plain `gen do`. `{x!}` makes `x` a local if it is not a slot.
- **Run time:** `GEN-ABORT` uses a new primitive, `(ABORT) ( addr u -- )`
  (also in `lib/kernel.fth`, so `kernel.img` was rebuilt): it prints the
  message, resets both stacks and the frames, and drops the rest of the
  line, as an undefined word does. The message names the verb, the place
  and the counts: `error: stack effect: SumSquares 5:50 forth left 2,
  expected 1`.
- **Rows:** `a , b ->` now outputs several values.

`examples/sum-squares.flt` and `examples/collatz.flt` compile, and the
demo's hybrid page compiles them, and `examples/inline-forth.flt`
(whole bodies, `prim/forth "*"`, host blocks), in the browser. The
registry's `*` primitive keeps its Forth-defined entry, since the
registry loads before the compiler; `Mul` in `inline-forth.flt` is the
same bridge written in Tuplet. Not done: marking inline verbs `host` in
the registry, and static effect checks (step 41).
