<p align="center">
  <img src="images/forthlet-dragon.jpg" alt="The Forthlet Dragon: an iridescent green-and-gold dragon coiled against a starry spiral galaxy" width="240">
</p>

<p align="center"><i>The Forthlet Dragon</i></p>

# Forthlet

Forthlet is an implementation of **Tuplet**, a tuple-first language with
editable two-dimensional glyph source, written in **Forth**, and the
**Forth it runs on**.

Tuplet source is drawn, not just typed: a verb is minted on an anchor
row, its signature maps an input tuple to an output tuple, and branch
rails run down the side of the definition. Here is the whole of
`Power`:

```
                                        ╭
                                        ┊ 1 ⟶
     ▪ Power ⎛nːℤ  eːℤ⎠ ───‣ ⎛pːℤ⎠  ⟵  loop e times     iff e is positive
                                        ┊    n ❪×❫⟶
                                        ╰
```

The mapping `⎛nːℤ eːℤ⎠ ───‣ ⎛pːℤ⎠` is also a Forth stack effect,
`( n e -- p )`. That correspondence is the core idea behind Forthlet:
Tuplet's tuples live on the data stack, minted verbs are dictionary
entries, and Tuplet source can drop into Forth where it needs to.

## Project goals

- **Forth all the way down.** The lexer, parser, registry, checker and
  runtime are Forth, not shell scripts that print expected output.
- **Its own Forth.** Forthlet's Forth is a small VM shaped like the
  COR24 Forth, written in Rust for now. Its primitives are ported from
  [reva-fork](https://github.com/softwarewrighter/reva-fork), and its
  compiler and interpreter are Forth, after
  [sw-cor24-forth](https://github.com/sw-embed/sw-cor24-forth)'s
  Forth-in-Forth layers. It has 32-bit cells, token threading, and
  case-sensitive upper-case core words.
- **Inline Forth.** A `gen` block (like PL/SW's `GEN DO`, or inline
  assembly in C and PL/M) lets Tuplet source use Forth directly. The
  verb's signature is the stack contract.
- **Self-hosting.** Later, the VM bootstraps from Forth, and Forthlet is
  written in Forthlet.
- **Two hosts.** The same Forth layers also run on the COR24 emulator and
  dev board (tag `cor24-v0.1` is the last COR24-hosted release; a
  retrofit follows).
- **In the browser.** The CLI and a WebAssembly build share one core.

## Status

Early, and mid-rebuild:

- **Tag `cor24-v0.1`.** Forthlet on sw-cor24-forth. `Power(2, 8)`,
  `Power(3, 4)` and the `Power(5, 0)` precondition error run. Seven
  `.flt` examples have lexer, parser and checker traces. Much of that
  is fixed-string matching or shell parsing, which the current plan
  replaces.
- **Now.** `forth/` holds Forthlet's own Forth as a Cargo workspace:
  host crates from reva-fork, plus a stub VM and the `forthlet` command.
  Next come the primitive set, the Forth-in-Forth layers, and a boot
  image built by a Forth cross-compiler. Then the Forthlet test suite
  moves onto it.

The plan, step by step: [`docs/forth-first-plan.md`](docs/forth-first-plan.md);
the Forth's design: [`docs/new-forth-design.md`](docs/new-forth-design.md).
Work is tracked as an [agentrail](https://github.com/sw-vibe-coding/agentrail-rs)
saga (`agentrail status`).

## Prerequisites

- [Rust](https://rustup.rs) (edition 2024, 1.89 or newer) to build
  Forthlet's Forth.
- For the `cor24-v0.1` harness only: the COR24 tools (`cor24-asm`,
  `cor24-emu`) and a checkout of sw-cor24-forth.

## Build

```bash
cd forth
cargo build --release          # builds target/release/forthlet
cargo test                     # unit and CLI tests
./target/release/forthlet -V   # version and build information
```

The `forthlet` command takes Forth files and `-e TEXT` to evaluate, and
`--max-steps N` gives deterministic test runs. It runs the 61-primitive
kernel: `forthlet -e ": SQ DUP * ; 7 SQ ."` prints `49`. The
Forth-in-Forth layers (`IF`, `DO`, `VARIABLE`, ...) come next.

The Forthlet test suite (`./scripts/test.sh`) and the editable demos
(`./scripts/run-flt.sh examples/power.flt "Power(2, 8)"`) are from the
COR24 era. They move onto the new Forth in step 6 of the plan.

## Repository layout

| Path | What |
|---|---|
| `forthlet.fth` | Forthlet in Forth (lexer, parser, registry, runtime), being split into `src/` |
| `examples/*.flt` | editable Tuplet sources in 2D glyph form |
| `fixtures/*.fth` | expected-output tests |
| `scripts/` | test harness and demo runners |
| `forth/` | Forthlet's Forth: VM, CLI and hosts (Rust), and `lib/` (Forth) |
| `forth/PROVENANCE.md` | where each copied part came from |
| `docs/` | language reference, plans and design |
| `images/` | the Forthlet Dragon |

## Documentation

- [`docs/language-reference.md`](docs/language-reference.md): Tuplet as
  Forthlet implements it
- [`docs/forth-first-plan.md`](docs/forth-first-plan.md): the current plan
- [`docs/new-forth-design.md`](docs/new-forth-design.md): Forthlet's Forth
- [`docs/tuplet-implementation-parity-plan.md`](docs/tuplet-implementation-parity-plan.md):
  how Forthlet compares with the other Tuplet implementations

## Related projects

- [reva-fork](https://github.com/softwarewrighter/reva-fork): Reva Forth
  on 64-bit hosts and WebAssembly; the source of the host crates and
  primitives
- [sw-cor24-forth](https://github.com/sw-embed/sw-cor24-forth): Forth for
  the COR24 CPU, with Forth-in-Forth and Forth-from-Forth kernels
- [web-sw-cor24-forth](https://github.com/sw-embed/web-sw-cor24-forth):
  those Forths in the browser
- [sw-cor24-plsw](https://github.com/sw-embed/sw-cor24-plsw): PL/SW, whose
  `GEN DO` inspired inline Forth

## Links

- Blog: [Software Wrighter Lab](https://software-wrighter-lab.github.io/)
- Discord: [Join the community](https://discord.com/invite/Ctzk5uHggZ)
- YouTube: [Software Wrighter](https://www.youtube.com/@SoftwareWrighter)

## Copyright

Copyright (c) 2026 Michael A Wright

## License

MIT. See [`LICENSE`](LICENSE) and [`COPYRIGHT`](COPYRIGHT). The crates
copied from reva-fork are MIT too ([`forth/LICENSE-MIT`](forth/LICENSE-MIT));
see [`forth/PROVENANCE.md`](forth/PROVENANCE.md).
