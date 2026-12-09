# Provenance

Forthlet's Forth is built from copies of other projects (a plain copy, without their git history).
This file records where each part came from. Design:
[`../docs/new-forth-design.md`](../docs/new-forth-design.md).

## reva-fork

- Repository: https://github.com/softwarewrighter/reva-fork
  (local: `~/github/softwarewrighter/reva-fork`)
- Commit: `0cb261297ee5e394786754c53951ab41cad71e49` (2026-12-01)
- Licence: the portable core under `components/` is MIT,
  Copyright (c) 2026 Michael A. Wright (`LICENSE-MIT` here is its
  `components/LICENSE`). Reva Forth itself (`src/reva.f`, `lib/`) is
  public domain and is **not** copied.

### Built crates (`crates/`)

Copied from `components/<component>/crates/<crate>`. Path dependencies
were flattened to `../<crate>`, and package fields come from
`forth/Cargo.toml`. In step 6 every `reva-X` crate was renamed
`forthlet-X` (module paths `reva_X::` became `forthlet_X::`), since
nothing in them is specific to Reva any more; the table keeps the
original names. The `REVA_*` environment variables became
`FORTHLET_*`, the virtual install prefix is `/forthlet/`, and comments
that described `reva.f` were reworded.

| Original crate (now `forthlet-…`) | Component | Changes |
|---|---|---|
| reva-vfs, reva-memtree, reva-memfs | vfs | none |
| reva-version | host-base | `VERSION` read from `forth/VERSION`; name, banner, repository and licence text changed to Forthlet; `VER_WORD` (Reva `.ver` patch) removed |
| reva-embedded | host-base | rewritten: embeds `forth/lib/` at `/forthlet/lib`; reva.f boot patching, help index and its tests removed |
| reva-hostcall, reva-charset | host-base | none |
| reva-host-traits, reva-host-buffer, reva-host | host | none |
| reva-keys, reva-history, reva-lineedit, reva-rawterm | cli-edit | none |
| reva-term | cli-host | none |
| reva-hostpath, reva-stdfs | cli-host | `reva_vm::` imports changed to `reva_host::` (the re-exported vfs and embedded modules) |
| reva-heap | core-parts | none |
| reva-macros | macros | none |
| reva-words-text | words-base | none |

All copied crates were run through `cargo fmt`.

### Reference copies (removed in step 6)

Steps 2–5 kept unbuilt copies of `core`, `core-parts`, `core-run`,
`words`, `words-base`, `words-dict`, `words-os`, `vm` and `web` in
`forth/port/`. They were deleted in step 6; reva-fork at the commit above
remains the reference.

### Not copied

`x86*` (IA-32 emulation), `iup`, `cd`, `canvas`, `ui*`, `desktop`,
`sqlite`, `vlib`, `words-interp`, `serve`, `cli` (replaced by
`forthlet-cli`), `src/`, `lib/`, `legacy/`.

## New crates

| Crate | What |
|---|---|
| forthlet-vm | the VM: memory, stacks, token-threaded inner interpreter, 70 primitives, a Rust-built stage-A kernel with hand-assembled `INTERPRET` and `QUIT` (step 3), file words and boot images (step 5) |
| forthlet-cli | the `forthlet` command: boots `lib/kernel.img` (or `--stage-a`, `--image`), then files, `-e`, standard input; `--max-steps` |
| forthlet-web | the VM in the browser: a wasm32 `cdylib` with plain C-ABI exports and no imports, the pattern of reva-fork's `components/web` (new code); `pages/` is the page around it (step 7) |

Code reused from reva-fork in `forthlet-vm`: `NUMBER` and the outer
interpreter's number conversion call `forthlet_words_text::number::parse_single`
(originally `reva_words_text`)
(so `$ff`, `-12` and `'c` all work), and `.` calls `format_r`. The stack
methods keep the names of reva-fork's `Machine` API (`upsh`, `upop`,
`rpush`, `rpop`) so gate bodies from reva-fork can be ported with few
edits. The remaining primitive bodies are new code: Reva wrote them as x86
instruction bytes.

## sw-cor24-forth

- Repository: https://github.com/sw-embed/sw-cor24-forth
  (local: `~/github/sw-embed/sw-cor24-forth`)
- Commit: `0f89bc3` (HEAD at copy time); the copied files last changed in
  `d6f66b795dc92a486133bf90e74e87873573db91` (2026-04-26).
- Licence: MIT, Copyright (c) 2026 Michael A Wright.

### Forth layers (`lib/core/`, step 4)

Copied from `forth-in-forth/core/`, the layers that run on a
primitive kernel like Forthlet's (forth-from-forth's layers are written
for its cross-compiler and come in step 5). Every edit is marked
`Forthlet:` in a comment or uses `CELL`:

| File | Changes |
|---|---|
| minimal.fth | none |
| lowlevel.fth | `PICK`, `RECURSE`, `J`, `VARIABLE` use `CELL`/`CELLS` instead of 3-byte offsets; `0<` is `0 <` instead of testing the 24-bit sign bit; `2SWAP` and `2OVER` rewritten (both gave wrong orders upstream); `2*` and `2/` added (on the new `LSHIFT`/`RSHIFT` primitives) |
| midlevel.fth | `.` takes digits from the non-positive value, so the most negative number prints |
| highlevel.fth | `DEPTH` uses `S0` and `CELL`; `.S`, `WORDS`, `>NAME`, `SEE-CFA`, `DUMP-ALL` use `CELL` header offsets; new `COLON?` replaces the COR24 opcode test in `DUMP-ALL`; `VER` moved to strings.fth |

New Forthlet files: `lib/host.fth` (`CELL`, `CELLS`, `CELL+`, `S0`: what
a host differs in), `lib/core/strings.fth` (`S"`, `."`, `.(`, `VER`),
and `lib/boot.fth` (load order).

### Cross-compiler (`lib/xcomp.fth`, step 5)

After `forth-from-forth/compiler/xcomp.fth`: its design is kept
(a `PRIM:` registry, colon bodies resolved against the target
dictionary, control flow resolved at compile time with offsets relative
to the offset cell) but the code is rewritten. It writes target cells
into a buffer and saves a Forthlet boot image instead of emitting COR24
assembler text, and it drops the COR24 assembler vocabulary.
`lib/kernel.fth` is new; its `INTERPRET` follows forth-in-forth's.

`lib/core/files.fth` (COUNT, +!, S=, R/O W/O R/W) is new.
