<p align="center">
  <img src="images/forthlet-dragon.jpg" alt="The Forthlet Dragon: an iridescent green-and-gold dragon coiled against a starry spiral galaxy" width="240">
</p>

<p align="center"><i>The Forthlet Dragon</i></p>

<p align="center">
  <b><a href="https://sw-vibe-coding.github.io/forthlet/">Try the live demo</a></b> (runs in your browser)
  · <b><a href="docs/forthlet-talk-wright-20261219.pdf">Read the talk</a></b> (slides, PDF: SVFIG, 2026-12-19)
</p>

<p align="center">
  <a href="https://sw-vibe-coding.github.io/forthlet/"><img src="images/live-demo.jpg" alt="The Forthlet live demo: a list of examples on the left; a 2D editor holding the Power definition, its rail of branches on the right; below it the terminal, showing Power compiled and the Forth it lowers to" width="820"></a>
</p>

# Forthlet

Forthlet is an implementation of **Tuplet**, a tuple-first language with
editable two-dimensional glyph source, written in **Forth**, and the
**Forth it runs on**.

Tuplet source is drawn, not just typed: a verb is minted on an anchor
row, its signature maps an input tuple to an output tuple, and branch
rails run down the side of the definition. Here is the whole of
`Power`:

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="images/power-dark.svg">
  <img src="images/power-light.svg" alt="The Power definition in 2D Tuplet source: the anchor row mints Power with signature n of type integer, e of type integer, mapping to p of type integer; a vertical rail on the right holds the branches 1, loop e times iff e is positive, and n multiply">
</picture>

(Drawn in [JuliaMono](https://juliamono.netlify.app/) so the columns line up; the text is [`examples/power.flt`](examples/power.flt).)

The mapping `⎛nːℤ eːℤ⎠ ───‣ ⎛pːℤ⎠` is also a Forth stack effect,
`( n e -- p )`. That correspondence is the core idea behind Forthlet:
Tuplet's tuples live on the data stack, minted verbs are dictionary
entries, and Tuplet source can drop into Forth where it needs to.

**Why Forthlet?** [docs/rationale.md](docs/rationale.md) explains why it exists, what it adds to Forth, where it breaks with Forth's traditions, and where its claims stop. For where Forth itself came from, see the [Forth Timeline](https://sw-embed.github.io/web-sw-cor24-forth/forth-timeline/).

**Try it live:** <https://sw-vibe-coding.github.io/forthlet/> runs Forthlet's
Forth in your browser: examples, a 2D editor that compiles Tuplet with
Ctrl-Enter, the [Macros page](https://sw-vibe-coding.github.io/forthlet/macros.html)
and [Life](https://sw-vibe-coding.github.io/forthlet/life.html). The talk's slides are
[docs/forthlet-talk-wright-20261219.pdf](docs/forthlet-talk-wright-20261219.pdf)
(their source deck is in [docs/presentation/](docs/presentation/)).

## Forth inside Forthlet

> **Proposed syntax.** Inline Forth is designed in step 13 of the plan
> and built in step 14; none of the examples in this section run yet.

A verb can be minted with a **Forth implementation**. Its signature is
the stack contract: inputs are pushed in signature order, and outputs
are taken from the stack in signature order. The inline form puts the
Forth between `⟦ ⟧`:

```
     ▪ Square ⎛xːℤ⎠ ───‣ ⎛yːℤ⎠  ⟵  forth ⟦ DUP * ⟧
```

`Square` lowers to `: Square ( x -- y ) DUP * ;` plus a registry entry
recording one ℤ in and one ℤ out. A Tuplet call such as `Square(7)`
gives `49`, and the checker still rejects `Square(7, 8)` as an arity
error, because the shape comes from the signature, not from the Forth.

Longer Forth goes in a `gen` block, after PL/SW's `GEN DO`. Each quoted
line is Forth:

```
     ▪ Clamp ⎛vːℤ  loːℤ  hiːℤ⎠ ───‣ ⎛rːℤ⎠  ⟵
          gen do
            "ROT MIN MAX"
          end
```

Inside a `gen` block, `{name}` fetches a named tuple slot, so the Forth
doesn't need to know the stack order:

```
     ▪ Between ⎛vːℤ  loːℤ  hiːℤ⎠ ───‣ ⎛okː𝔹⎠  ⟵
          gen do
            "{v} {lo} < 0=  {v} {hi} > 0=  AND"
          end
```

Inline Forth also works in the middle of an ordinary Tuplet body. Here
is `Power` again, with its multiply step written in Forth instead of
`n ❪×❫⟶`:

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="images/power-inline-forth-dark.svg">
  <img src="images/power-inline-forth-light.svg" alt="The Power definition again, with the multiply branch written as inline Forth: forth, then in white square brackets, the slot n and a Forth multiply">
</picture>

A primitive bridge, as the language reference writes it today
(`prim/forth "RMUL"`), becomes the one-word case of the same feature.
Every verb records whether it contains host Forth, so the REPL can show
which code is trusted host code.

## Tuples: Forth stack effects with names

In Forth, adding two 2D vectors is a stack shuffle, and the meaning of
the four cells lives only in the comment:

```forth
: V+ ( x1 y1 x2 y2 -- x3 y3 )  ROT + >R + R> ;
```

In Tuplet, a shape names the cells. `aːcoord₂` is the two slots `a.x`
and `a.y`, so the signature is the stack effect, with names
([`examples/vectors.flt`](examples/vectors.flt)):

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="images/vectors-dark.svg">
  <img src="images/vectors-light.svg" alt="Tuplet source: coord-2 is a shape with fields x and y. V+ takes a and b of type coord-2 to c of type coord-2; its rail row is two inline Forth terms, a.x b.x plus and a.y b.y plus. DivMod-2 takes a and b to q and r; its rail rows assign q, r from a divide-2 b, then output q, r.">
</picture>

Both forms lower to the same stack effect. When the hand-written Forth
is the whole body, it is copied in as written, and a run-time check is
put around it:

```text
: V+forth ( a.x a.y b.x b.y -- c.x c.y )
  DEPTH 4 - GEN(  ROT + >R + R>  2 )GEN IF S" V+forth 14:56 forth" GEN-ABORT THEN ;
```

`V+(1, 2, 10, 20)` gives `11 22`, the same as the plain Forth word. A
tuple variable passed to a call is spliced in as its cells:

```text
coord₂ ⟵ 3 , 9
V+(coord₂, coord₂)        6 18
DivMod₂(17, 5)            3 2      (q , r ⟵ a ÷₂ b names /MOD's two outputs)
```

The checks name the verb
([`examples/vectors-wrong.flt`](examples/vectors-wrong.flt)):

```text
V+(coord₂)                error: arity mismatch: V+ expects 4 inputs, got 2
V+bad(1, 2, 3, 4)         error: stack effect: V+bad 6:54 forth left 3, expected 2
```

The first check runs at the call row, against the registry entry. The
second runs when the verb runs: its inline Forth leaves 3 cells where
the signature says 2. Plain Forth gets the same idioms from
`lib/core/tuples.fth` (`TUPLE:`, field words, `BOX`, `CHECKED`); see
[docs/tuples-in-forth.md](docs/tuples-in-forth.md).

## Typing glyphs

Every glyph has a short alias that starts with a colon. Type the alias and
it becomes the glyph the moment it is complete, as with Espanso:

| Type | Get | Type | Get | Type | Get |
|---|---|---|---|---|---|
| `:mint` | ▪ | `:(` `:)` | ⎛ ⎠ | `:maps` | ───‣ |
| `::` | ː | `:Z` `:R` `:B` | ℤ ℝ 𝔹 | `:<-` `:->` | ⟵ ⟶ |
| `:top` `:rail` `:bot` | ╭ ┊ ╰ | `:o(` `:o)` | ❪ ❫ | `:[` `:]` | ⟦ ⟧ |
| `:times` | × | `:approx` `:pm` | ≈ ± | `:ne` `:le` `:ge` | ≠ ≤ ≥ |
| `:..` | ‥ | `:true` `:false` | ⊤ ⊥ | `:_2` | ₂ |

So `nːℤ` is typed `n:::Z` (`::` then `:Z`). The whole table is
[`input/glyphs.tsv`](input/glyphs.tsv), and every place you can type
reads it:

- **Browser:** the live demo's input line expands as you type;
  Backspace right after an expansion puts the alias back. "Typing glyphs"
  in the sidebar lists them all; click one to insert it.
- **CLI:** the `forthlet` REPL expands each line you type (`--no-glyphs`
  turns that off); `forthlet --glyphs` lists the table, and
  `forthlet --expand < in.txt > out.flt` expands a file. `forthlet --tui` (the
  2D editor) expands as you type.
- **Emacs:** load [`input/forthlet-glyphs.el`](input/forthlet-glyphs.el)
  for `forthlet-glyphs-mode` (expand as you type, C-/ undoes,
  C-c C-g picks by name) and `forthlet-glyphs-flt-mode` for `.flt`
  files (no tabs, no re-indenting, so 2D columns stay put).
  [`input/forthlet-inferior.el`](input/forthlet-inferior.el) adds a REPL:
  `M-x forthlet-run` starts forthlet in a comint buffer, and in a `.flt`
  buffer C-c C-c sends the 2D definition at point (its `╭` to `╰`, or its
  `▪` row), C-c C-r the region, C-c C-b the buffer and C-c C-z shows the
  REPL. The verbs are callable at the prompt at once, and a `PERR
  row:col` answer moves point to that cell of the source.
- **Espanso, everywhere else:** copy
  [`input/espanso/forthlet.yml`](input/espanso/forthlet.yml) into
  Espanso's `match/` folder (`scripts/gen-espanso.sh` regenerates it).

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
- **Macros.** Compile-time Tuplet that writes Tuplet: templates whose
  quotes are 2D rectangles (`⌜ … ⌟`) with `{holes}`, code generation, and
  higher-order verbs specialised at compile time; lists of generated
  rows, `block` arguments (rows on a rail) and hole functions
  (`{count of xs}`). See
  [docs/macros.md](docs/macros.md), the user guide
  [docs/macros-user-guide.md](docs/macros-user-guide.md), Rust's macros
  done in Forthlet and in Forth in
  [docs/macro-examples.md](docs/macro-examples.md), and
  `examples/macro-*.flt`. The live demo's
  [Macros page](https://sw-vibe-coding.github.io/forthlet/macros.html)
  steps through each macro, in Tuplet 2D and in Forth.
- **Life.** [`examples/life.flt`](examples/life.flt), the showcase app:
  patterns drawn in the source as 2D blocks (`Pattern!`), a
  macro-unrolled neighbour count drawn the same way (`Stencil!`), inline
  Forth for the bit work, and top-level `gen` for the board's storage.
  The live demo's [Life page](https://sw-vibe-coding.github.io/forthlet/life.html)
  animates it.
- **Self-hosting.** The Tuplet compiler is written in Forth today, and
  Rust is only the VM and I/O. Next: fewer primitives, then Tuplet
  written in Tuplet. See [docs/self-hosting.md](docs/self-hosting.md).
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
- **Now.** `forth/` holds Forthlet's own Forth as a Cargo workspace: a
  token-threaded VM with 73 primitives, its host crates, and the
  `forthlet` command. The command boots a kernel image that Forth
  cross-compiles from Forth source (`forth/lib/kernel.fth`), then loads
  sw-cor24-forth's Forth-in-Forth layers to a working REPL. The
  Forthlet test suite runs on it (and still on COR24), and Forth now
  reads `.flt` source itself: the lexer fills token records with row
  and column, the registry mints real Forth words (`2 10 Power .`), and
  the 2D parser in Forth reads mint definitions, tuple rows and rails
  from `.flt` files (`scripts/parse-flt.sh examples/power.flt`). `Power`
  now compiles from its own 2D source, in Forth: `forthlet --stages
  examples/power.flt` shows the source, the Forth it lowers to and the
  compiled code, and `scripts/run-flt.sh examples/power.flt "Power(2, 10)"`
  prints 1024. The live demo has a 2D editor: write a verb, press
  Ctrl-Enter, call it at the prompt (`Power(2, 10)`); errors point at the
  cell. The gallery (factorial, triangle, clamp, abs, gcd, near) compiles
  from 2D too: loop counters, loop while, choices, assignment, locals.
  Inline Forth compiles too: `forth ⟦ … ⟧` terms, `gen do … end`
  blocks with `{slot}` substitution, whole bodies, host blocks, and a
  run-time stack-effect check that names the verb (sum-squares, collatz).
  In the terminal, `forthlet --tui [file.flt]` is the same pairing: a
  2D editor pane over a REPL pane in one VM. Ctrl-Enter (or Ctrl-J, F5)
  compiles the definition at the cursor, a PERR moves the cursor to its
  cell, F2 steps through the stages, and aliases expand as you type.
  Edits left of a rail keep the rail in its column. At the plain `forthlet`
  prompt, a pasted 2D definition compiles too: rows that open a rail
  (`╭`) keep the REPL reading (an `…` prompt) until every rail is
  closed, a one-row `▪ … ⟵ …` compiles from its line, and
  `Power(2, 10)` calls through the registry. Host calls reach the machine
  when granted: `forthlet --allow net,fs,exec` lets `HTTP-GET`, `DIR` and
  `RUN` (and Tuplet verbs over them, `examples/host-*.flt`) fetch a page,
  list a directory and run a command; nothing is granted by default
  ([docs/host-calls.md](docs/host-calls.md)).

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
`--max-steps N` gives deterministic test runs. It boots
`forth/lib/kernel.img`, a kernel image that Forth cross-compiles from
`forth/lib/kernel.fth` (`scripts/build-kernel.sh` rebuilds it), then loads the Forth-in-Forth layers from `forth/lib/` (`IF`,
`DO ... LOOP`, `VARIABLE`, strings, `.S`, `WORDS`, `SEE`, ...):

```bash
./target/release/forthlet -e ': SQ DUP * ; 7 SQ . CR SEE SQ' </dev/null
./target/release/forthlet          # interactive, with ` ok` prompts
```

`--bare` skips the layers and leaves only the primitives.

The live demo builds with `scripts/build-web.sh` (WebAssembly, into
`pages/`; serve that directory with any static file server) and is
published to the `gh-pages` branch by `scripts/publish-pages.sh`.

The Forthlet test suite and demos run on the new Forth:

```bash
./scripts/test.sh                                         # 106 checks
./scripts/run-flt.sh examples/power.flt "Power(2, 8)"      # 256
./scripts/demo.sh list                                    # and demo.sh run NAME
./scripts/repl.sh                                         # forthlet.fth loaded, interactive
```

`FORTHLET_HOST=cor24` runs the same scripts on sw-cor24-forth in the COR24
emulator (through that repository's `scripts/run-kernel.sh`). Host
differences live in `host/new.fth` and `host/cor24.fth`; the runner is
`scripts/forth-host.sh`. A failed run always says why.

## Repository layout

| Path | What |
|---|---|
| `forthlet.fth` | Forthlet in Forth (lexer, parser, registry, runtime), being split into `src/` |
| `examples/*.flt` | editable Tuplet sources in 2D glyph form |
| `fixtures/*.fth` | expected-output tests |
| `scripts/` | test harness and demo runners |
| `host/` | per-host Forth (new Forth, COR24) loaded before `forthlet.fth` |
| `forth/` | Forthlet's Forth: VM, CLI and hosts (Rust), and `lib/` (Forth) |
| `forth/PROVENANCE.md` | where each copied part came from |
| `pages/` | the live demo: page, Web Worker, examples (`pages/examples/*.fth` with expected output) |
| `docs/` | language reference, plans and design |
| `images/` | the Forthlet Dragon |

## Documentation

- [`docs/presentation-outline.md`](docs/presentation-outline.md): how to
  present and demo Forthlet to a Forth audience, with expected questions.
- [`docs/Forthlet-WORDS.txt`](docs/Forthlet-WORDS.txt): the 263 words a fresh
  session has, oldest first (`scripts/words-txt.sh` regenerates it).
- [`docs/self-hosting.md`](docs/self-hosting.md): who does what (Forth vs
  Rust) today, the levels of self-hosting, and the plan for the rest.
- [`docs/self-hosting-roadmap.md`](docs/self-hosting-roadmap.md): the measured
  layers, the order to replace Rust with Forth and Forth with `.flt`, and
  the next sagas.
- [`docs/implement-apl.md`](docs/implement-apl.md): the mini APL in
  `examples/early-apl-subset.flt`, and the plan that `examples/apl.flt`
  (arrays of any rank, on `forth/lib/apl.fth`) now implements.
- [`docs/apl-repl.md`](docs/apl-repl.md): the planned APL REPL (ordinary
  APL lines, ambivalent glyphs, its own page).
- [`docs/flt-vs-fth.md`](docs/flt-vs-fth.md): macros two ways, traditional
  Forth slots and text templates vs Tuplet 2D macros, with pros and cons.
- [`docs/rationale.md`](docs/rationale.md): why Forthlet exists, what it
  adds to Forth, and where it breaks with tradition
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
- [Forth Timeline](https://sw-embed.github.io/web-sw-cor24-forth/forth-timeline/):
  a timeline of Forth's history
- [sw-cor24-plsw](https://github.com/sw-embed/sw-cor24-plsw): PL/SW, whose
  `GEN DO` inspired inline Forth

## Acknowledgements

Forthlet's Forth began as a copy of parts of
[reva-fork](https://github.com/softwarewrighter/reva-fork), a Rust host
for Ron Aaron's Reva Forth: its host crates (file system, terminal, line
editing, history, version) and its number parsing and formatting. None
of Reva's x86 emulation or Win32 code came along, so the crates now
carry Forthlet's name. The Forth layers and the cross-compiler follow
[sw-cor24-forth](https://github.com/sw-embed/sw-cor24-forth).
[`forth/PROVENANCE.md`](forth/PROVENANCE.md) records what came from where.

## Links

- Blog: [Software Wrighter Lab](https://software-wrighter-lab.github.io/)
- Discord: [Join the community](https://discord.com/invite/Ctzk5uHggZ)
- YouTube: [Software Wrighter](https://www.youtube.com/@SoftwareWrighter)

## Copyright

Copyright (c) 2026 Michael A Wright

## License

MIT. See [`LICENSE`](LICENSE) and [`COPYRIGHT`](COPYRIGHT). The crates
that began as reva-fork code keep its MIT license ([`forth/LICENSE-MIT`](forth/LICENSE-MIT));
see [`forth/PROVENANCE.md`](forth/PROVENANCE.md).
