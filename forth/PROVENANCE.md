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
`forth/Cargo.toml`.

| Crate | Component | Changes |
|---|---|---|
| reva-vfs, reva-memtree, reva-memfs | vfs | none |
| reva-version | host-base | `VERSION` read from `forth/VERSION`; name, banner, repository and licence text changed to Forthlet |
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

### Reference copies (`port/`, not built)

These are copied whole from `components/` so the steps that need them can port them:
`core`, `core-parts`, `core-run`, `words`, `words-base`, `words-dict`,
`words-os`, `vm`, `web` (without its built `.wasm` files). Step 3 ports
gate bodies from these into `crates/forthlet-vm` behind a `Vm` trait
(design §4). Files from here go into `crates/` only when ported, and get
a row in the table above.

### Not copied

`x86*` (IA-32 emulation), `iup`, `cd`, `canvas`, `ui*`, `desktop`,
`sqlite`, `vlib`, `words-interp`, `serve`, `cli` (replaced by
`forthlet-cli`), `src/`, `lib/`, `legacy/`.

## New crates

| Crate | What |
|---|---|
| forthlet-vm | the VM: memory, stacks, token-threaded inner interpreter, 61 primitives, and a Rust-built kernel dictionary with hand-assembled `INTERPRET` and `QUIT` (step 3) |
| forthlet-cli | the `forthlet` command: files, `-e`, then standard input; `--max-steps` |

Code reused from reva-fork in `forthlet-vm`: `NUMBER` and the outer
interpreter's number conversion call `reva_words_text::number::parse_single`
(so `$ff`, `-12` and `'c` all work), and `.` calls `format_r`. The stack
methods keep the names of reva-fork's `Machine` API (`upsh`, `upop`,
`rpush`, `rpop`) so gate bodies from `port/` can be ported with few
edits. The remaining primitive bodies are new code: Reva wrote them as x86
instruction bytes.

## sw-cor24-forth

Not copied yet. Steps 4-5 will copy `forth-from-forth/core/*.fth` and
`forth-from-forth/compiler/xcomp.fth` from
https://github.com/sw-embed/sw-cor24-forth and record the commit here.
