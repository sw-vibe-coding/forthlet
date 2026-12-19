# Changes

Every commit, newest first, grouped by day. Times are Pacific, as
committed (UTC-07:00 in April and May, UTC-08:00 from December).

Categories: `feat` new capability, `fix` a bug or wrong behavior,
`refactor` structure without behavior change, `test` tests only,
`build` build and tooling, `demo` demo programs, `docs`
documentation, `design` a language decision recorded, `plan`
saga planning and reordering, `release` milestone release,
`chore` agentrail bookkeeping (step complete, saga archive).

## 2026-12-19

- 11:40 `docs` The talk's slides as a PDF: `docs/forthlet-talk-wright-20261219.pdf`.
- 11:33 `docs` `docs/self-hosting.md`: who does what today (the Tuplet compiler is all Forth; Rust is the VM and I/O), four levels of self-hosting (compiler in Forth: done; Forth in Forth: mostly; Tuplet in Tuplet; a VM generated from Forth), the language gaps that block Tuplet in Tuplet, the port order, and a fixed-point check. Linked from the README and related docs; new-forth-design.md section 7 pointed at step 17, which is now step 42.
- 10:00 `docs` The talk's slides, `docs/forthlet-talk.odp`. `build` LibreOffice lock files are ignored.
- 09:57 `docs` `docs/implement-apl.md`: the mini APL as it stands, and a plan for arrays of any rank (a rank and shape header, `⍴` reshape and shape-of, `V[ … ]` literals, axis forms of reduce, scan and rotate) and for the next operators (`Zip!`, `⍉`, `Outer!`, `Inner!`, take, drop, compress, grade).
- 09:42 `demo` `examples/apl.flt`, a mini APL: arrays are addresses from a ring of 16; `Iota` and `Rotate` are verbs; `Reduce!`, `Scan!` and `Each!` mint verbs with the operator inlined; the APL spellings are Forth aliases, so `5 ⍳ +/ .` prints 15 and `2 5 ⍳ ⌽ ⎕` prints `3 4 5 1 2`.

## 2026-12-18

- 19:23 `docs` `docs/presentation-outline.md`: one-line descriptions, the problem and why Forthlet exists, a 15-minute demo script with exact keystrokes, what it adds to Forth, where it departs from Forth's principles, what it lacks, and fifteen questions a Forth audience will ask, with answers.
- 19:19 `plan` `ENUMS` (list each enum type and its members) planned in docs/plan.md: each enum records itself through `+ENUM`, for both the 2D `Enum!` and the Forth `ENUM:`. Deferred until after the demo.
- 19:16 `docs` ftl-vs-fth.md renamed flt-vs-fth.md (`.flt` is Tuplet's extension).
- 19:12 `feat` `forth/lib/tools.fth`, loaded only by `INCLUDE tools.fth`: `2>R 2R> 2R@ WITHIN U< /STRING`, and `WORDS-LIKE text` and `skip n WORDS-FROM` (WORDS filtered like grep, or sliced like head and tail). `docs` docs/ftl-vs-fth.md: one Enum written both ways, Forth numbered slots with EVALUATE vs a Tuplet 2D macro, with pros and cons.
- 18:40 `demo` The live demo's Enum! and Fold! examples end with `MACROS` and `.MACRO name`, so they show how to list macros and dump one.
- 18:36 `fix` The live demo's Enum! and Fold! examples compile their 2D macros, so `Enum! pet cat dog` works at the prompt afterwards (it was `unknown macro Enum!`). An echoed `INCLUDE tuplet.fth` marks the front end loaded; before, the next 2D row loaded it again and emptied the macros.
- 18:18 `chore` Step 39 (forth-source-modules) closed.
- 18:18 `refactor` `forthlet.fth` split into `src/` modules (tokens, lexer, traces, runtime, repl); forthlet.fth is now the loader. The glyph constants for ⌝ and ⌟ were swapped and are corrected. The COR24 host gains `."`.
- 17:42 `build` agentrail's shared briefing block applied to CLAUDE.md (remap, renumber, instructions, audit's first-parent scope).
- 17:39 `plan` The saga repaired after the desktop lane merged: meta steps 45-49 closed with their rebased commits, pre-rebase hashes remapped, and `045-sudoku-demo` (which shared 45) renumbered to 50.
- 15:39 `chore` Step 34 (life-demo) closed.
- 15:39 `demo` Life in Tuplet (`examples/life.flt`): a 30x16 torus of row bitmasks; `Pattern!` and `Stencil!` take patterns drawn as 2D blocks and emit one line per drawn row; the rule is a 2D choice. An animated page (`pages/life.html`). `feat` A top-level `gen do "…" end` runs Forth as the file compiles.
- 15:20 `fix` Regressions from the desktop merge: both lanes defined `MACROS` (main's signatures are kept, with the branch's `.MACRO`); a duplicate `.KIND` shadowed the parser's; `.MACRO` printed an address for a sequence slot. The web examples test answers parked host calls as the worker does.
- 14:14 `release` Pull request #1 merged: the desktop app (step 38), its Linux bring-up, ▪ rows at the prompt, and the macro listing words.
- 12:29 `chore` Meta step 49 (macro-listing-words) recorded with its commit.
- 12:29 `feat` `MACROS` lists the minted macros; `.MACRO name` dumps one: slots, kinds, and quotes with their source positions.
- 11:28 `chore` Meta step 48 (prompt-mint-rows) recorded with its commit.
- 11:28 `feat` The live demo's and desktop app's terminal compile one-row definitions (`▪ Sq ⎛xːℤ⎠ ───‣ ⎛yːℤ⎠ ⟵ forth ⟦ DUP * ⟧`) as 2D source, like the CLI's REPL.
- 10:52 `chore` Meta step 47 (desktop-linux-icon-fix) recorded with its commit.
- 10:52 `fix` The desktop app's icon set is generated from the dragon; the placeholder icons crashed the Linux app in gdk-pixbuf. `docs` The icon command's path corrected.
- 10:39 `build` Tauri's generated `gen/` directory and `tmp/` ignored.
- 10:39 `chore` Meta step 46 (desktop-linux-build-fix) recorded with its commit.
- 10:39 `fix` The desktop app's first build: the builder's `run` entry collided with the `run` command (E0428, E0061).
- 10:21 `chore` Meta step 45 (drives-smart-report) recorded with its commit.
- 10:21 `docs` `docs/drives-report.md`, a SMART wear and life analysis of three drives (a side request).
- 10:09 `chore` Step 33 (macros page) closed.
- 10:09 `demo` The Macros page (`pages/macros.html`): 17 macros, each in Tuplet 2D and in Forth, with a stepper over the expander's real trace (arguments bound, loops, quotes filled, lists, the output). `examples/macros/` has one small file per macro.
- 09:58 `chore` Step 38 (desktop-tauri) closed on its branch.
- 09:58 `feat` The desktop app (`forthlet-desktop`): the demo's pages over forthlet-vm in Rust, Tauri 2 behind the `app` feature, and the `--allow` gate as a per-session permission prompt. The VM parks host calls so a host can answer them later; the browser worker answers `net.get` with fetch.
- 09:33 `docs` The README points to the Forth Timeline and lists docs/rationale.md.
- 09:27 `plan` Step 38 (desktop-tauri) reserved for the `step-038-desktop-tauri` branch.

## 2026-12-17

- 20:52 `plan` The macros page is step 33; Life moves to 34 and Sudoku to 45.
- 20:04 `chore` Step 32 (procedural macros) closed.
- 20:03 `feat` Procedural macros: `⌜ … ⌟ ⟶ L` adds a quote's rows to list L and `{L…}` splices them onto a rail; `{count of xs}` and `{length of x}` compute while expanding; `block` slots take the rows drawn under the call.
- 18:48 `chore` Step 31 (macro docs and examples) closed.
- 18:48 `feat` Macros: `⌟` ends every quote (`⌝` is an error naming it); a macro call may start a rail row; `text` slots; `CATCH`, `THROW` and `HALT`. `docs` The macros user guide and examples.
- 17:08 `feat` Template macros: `Name!` calls, `⌜ ⌝` quotes with `{holes}`, hygiene (a quote's loop variables renamed, `x·1`), rails kept aligned, re-expansion to depth 64 or 64 KiB (`MACRO-DEPTH`, `MACRO-BYTES`), and errors that name the quote and the call. `Expand!` shows one expansion.
- 17:08 `chore` Step 31 closed.

## 2026-12-16

- 19:06 `design` Macros settled: names end in `!` (`?` stays for predicates), `⌜ ⌝` quotes with an ASCII spelling, holes vs pass-through braces, depth 64 and 64 KiB per call, host calls while expanding behind `--allow`. The language reference gains a Macros section.
- 19:06 `chore` Step 30 closed.
- 17:28 `feat` Host calls: the VM's `HOST` primitive; the CLI answers `net.get`, `fs.dir`, `proc.run` (30 s limit) and `env.get`, each refused until `--allow` grants it. Tuplet text is a tuple (address, length). Demos `host-*.flt`; docs/host-calls.md.
- 17:28 `chore` Step 26 closed.

## 2026-12-15

- 16:10 `plan` Host calls are next: pending steps 26 and 38 swapped.
- 16:07 `chore` Step 24 closed.
- 16:07 `feat` Tuple showcase: slots typed by a tuple shape (`aːcoord₂` gives `a.x` and `a.y`), call rows splice a tuple variable's values, and `÷₂` gives quotient and remainder. `demo` `vectors.flt`, with a README section.

## 2026-12-14

- 12:06 `chore` Step 23 closed.
- 12:06 `feat` A tuple word set in plain Forth (`lib/core/tuples.fth`): `TUPLE:`, field words, N-wide stack operations, `BOX`/`UNBOX`, `[T … T]`, `CHECKED`. `docs` docs/tuples-in-forth.md.
- 08:03 `chore` Step 18 closed.
- 08:03 `feat` At the CLI prompt, a pasted 2D definition compiles: lines are read until every rail is closed.

## 2026-12-13

- 17:51 `chore` Step 17 closed.
- 17:51 `feat` `forthlet --tui`: a 2D editor over a REPL, in one VM (ratatui).
- 08:46 `feat` Inline Forth compiles: `forth ⟦ … ⟧`, `prim/forth "…"` and `gen do … end` blocks; `{x}` fetches slot x and `{x!}` stores it; each fragment's stack effect is checked at run time.
- 08:46 `chore` Step 16 closed.

## 2026-12-12

- 16:02 `fix` The editor's compile hint gives an example call with the verb's own arity.
- 16:00 `chore` Step 15 closed.
- 16:00 `design` Inline Forth designed: `forth ⟦ ⟧`, `gen do … end`, slots, contracts, per-host blocks.

## 2026-12-11

- 20:27 `chore` Step 14 closed.
- 20:27 `feat` The gallery compiles from 2D: expressions, conditions, `loop i over A‥B`, `loop while`, flows into a name, parallel assignment, locals, and choices (a rail with `otherwise`).
- 17:14 `chore` Step 13 closed; its remainder becomes step 42.
- 17:14 `feat` The live demo gets a 2D editor that compiles with Ctrl-Enter.
- 13:22 `plan` The browser editor is next (13), then the gallery's row kinds (14).
- 12:57 `chore` Step 12 closed.
- 12:57 `feat` Power compiles from its own 2D source, in Forth: a verb's rail is lowered to Forth with row:col notes and EVALUATEd, and its registry entry points at the new word. Calls like `Power(2, 10)` run through the registry with arity checks. Views: `LOWER-FLT`, `SEE Power`, `STAGES`.
- 09:22 `plan` The TUI, multi-line prompt and Emacs steps move to 16-18.
- 09:01 `plan` Interactive 2D definitions planned: a browser editor, pasting at the REPL, Emacs, a TUI.

## 2026-12-10

- 19:56 `chore` The macro pages split recorded as a closed step.
- 19:56 `demo` The Macros demo split into an Enum? page (a traffic light, days of the week, rock paper scissors) and a Fold? page (run time vs compile time, a family of folds, a class report).
- 13:23 `design` Every definition goes through four stages: source, expanded, lowered and compiled. docs/macros.md says how each is shown; the live demo gets a Stages example.
- 13:23 `chore` The stages design recorded as a closed step.
- 13:17 `feat` A 2D parser in Forth (`src/parser.fth`): variables, tuple variables and verbs from `.flt` source, a verb's rail checked to run in one column from `╭` to `╰`. Errors are `PERR kind row:col`.
- 13:17 `chore` Step 11 closed.

## 2026-12-09

- 13:29 `design` Macro decisions recorded: a `?` marker, hygiene with `{!x}`, Forth or 2D bodies, depth 64.
- 13:23 `plan` The macro design recorded as a closed step; steps 30-34 planned.
- 13:23 `feat` Metaprogramming words: `EVALUATE`, `POSTPONE`, `LITERAL`, `COMPILE,`, `DEFER`/`IS`, `MOVE`, and a source-generation kit (`GEN{`, `+TEMPLATE` with `{0}`-`{9}` holes, `GEN-EVAL`, `SHOW-GEN`). `S"` and `."` work while interpreting.
- 13:23 `design` Macro design (docs/macros.md): macros are minted verbs that run while compiling, take syntax and give code; quotes are 2D rectangles with `{holes}`. `demo` Four macro examples and a live macro demo.
- 12:48 `demo` Hybrid 2D definitions with inline Forth: `sum-squares.flt` (`forth ⟦ {i} DUP * ⟧` in a loop) and `collatz.flt` (a `gen do` block).
- 12:48 `chore` Glyph input and the hybrid examples recorded as a closed step.
- 12:48 `feat` A glyph input method: one table of 64 aliases (`:mint` is ▪, `:Z` is ℤ, `:<-` is ⟵) for the CLI REPL, the live demo, Emacs and Espanso. Every example typed as aliases expands back to itself.
- 12:48 `feat` `LSHIFT` and `RSHIFT` primitives, and `2*` and `2/`.
- 12:29 `chore` The `.flt` gallery recorded as a closed step.
- 12:29 `demo` Six more 2D definitions in Power's style: factorial, triangle, clamp, abs, gcd, and `Near` (≈ within p %). The live demo shows each.
- 12:21 `feat` The registry built from data: `CREATE`/`DOES>` in the new Forth, and `MINT` in `src/registry.fth`. Minted verbs are callable from Forth (`2 10 Power .`).
- 12:21 `chore` Step 10 closed.
- 11:04 `chore` The live demo's font and footer work recorded as a closed step.
- 11:03 `build` The live demo versions every asset URL with the published commit.
- 11:01 `build` forthlet-web depends on forthlet-version (Cargo.lock).
- 11:00 `demo` The live demo uses JuliaMono, shows power.flt as 2D source, and gets the standard footer.
- 10:52 `feat` Forth reads `.flt` itself: token records with row and column, `SPANS` (replacing a Perl script), and `FLT path` to read a file.
- 10:52 `chore` Step 9 closed; step 25 (token buffer) closed as done in step 9.
- 09:36 `build` Forthlet runs on the new Forth (`FORTHLET_HOST=new`, the default) or on sw-cor24-forth; the scripts share `scripts/forth-host.sh`. The suite passes 106/106 on both.
- 09:36 `plan` Step 8 closed; the saga reordered (token buffer into 9, demo to 15).

## 2026-12-08

- 21:34 `chore` Step 7 closed.
- 21:33 `feat` The live demo: Forthlet's Forth in the browser (forthlet-web, `pages/`).
- 17:08 `plan` Step 7 is a live Forth REPL demo on GitHub Pages; modules move to step 26.
- 16:10 `chore` Step 6 closed.
- 16:10 `refactor` The `reva-*` crates renamed `forthlet-*`; `forth/port` dropped.
- 12:39 `plan` Step 6 renames the reva-* crates; the harness moves to step 25.
- 11:58 `chore` Step 5 closed.
- 11:58 `feat` The kernel image is built by Forth: `lib/xcomp.fth` compiles `lib/kernel.fth` (`PRIM:` headers plus `INTERPRET` and `QUIT` in Forth) into `kernel.img`, which forthlet boots by default. File words and `SAVE-IMAGE`.
- 10:37 `plan` Tuple word set and tuple showcase steps (23, 24) planned.
- 10:28 `docs` The README draws the Power examples in JuliaMono, so the rails line up.
- 10:28 `chore` The README's JuliaMono images recorded as a closed step.
- 10:25 `chore` The Power rail change recorded as a closed step.
- 10:25 `design` Power's branch rail sits on the mint row.
- 10:22 `docs` The README gains inline Forth examples, and the current build and status.
- 10:22 `chore` The README's inline-Forth examples recorded as a closed step.
- 10:21 `feat` sw-cor24-forth's Forth-in-Forth layers load on the Forthlet VM (cells sized by `CELL`), with `S"`, `."` and an `INCLUDE` primitive that reads the embedded library first, then disk.
- 10:21 `chore` Step 4 closed.
- 09:55 `plan` Step 18 detailed: a GitHub Pages live demo.
- 09:53 `chore` Step 3 closed.
- 09:53 `feat` The Forthlet VM runs Forth: flat byte memory, stacks in memory, a token-threaded inner interpreter, and 61 primitives after forth-in-forth's kernel.
- 09:24 `chore` Step 19 (README refresh, done in b1cac7d) closed.
- 09:23 `chore` The README refresh recorded as step 19.
- 09:23 `docs` The README: the Forthlet Dragon logo, intro, goals, status, build and license.
- 09:22 `chore` Step 2 closed.
- 09:22 `build` reva-fork's host crates (vfs, line editing, terminal, files, heap) imported into `forth/` as a Cargo workspace, with a stub VM and CLI.
- 08:59 `design` New-Forth decisions: 32-bit cells, token threading, case-sensitive upper-case core words, and the Forth is named Forthlet. `chore` Step commits remapped after session logs were removed from history.
- 08:51 `chore` Step 1 closed.
- 08:51 `design` The new Forth designed (docs/new-forth-design.md): a COR24-shaped Rust VM with reva-fork's primitives, Forth-in-Forth layers, a Forth-built boot image, and a path to self-hosting.
- 08:42 `plan` The forth-first-reva saga replanned around a new Forth in this repository.
- 08:28 `plan` The forth-first-reva saga started; tuplet-demo-generalization archived.

## 2026-05-08

- 11:53 `chore` Step 31 closed; step 32 queued.
- 11:53 `docs` Research doc paths updated after the move from sw-embed to sw-vibe-coding.

## 2026-05-06

- 16:12 `feat` The parser recognizes a mint anchor row.
- 15:17 `plan` Parser clause recognizers planned.

## 2026-05-04

- 11:51 `chore` The source parser status doc recorded as done.
- 11:50 `docs` What the source parser covers, documented.
- 09:41 `chore` The typed variable structure parser recorded as done.
- 09:41 `feat` The typed variables source is parsed by row shape.
- 09:24 `chore` The parser helper cleanup recorded as done.
- 09:24 `refactor` The source parser's row checks compacted.

## 2026-05-02

- 16:20 `chore` The flow and approx structure parser recorded as done.
- 16:20 `feat` The flow and approx sources are parsed by row shape.
- 15:43 `chore` The tuple operators structure parser recorded as done.
- 15:43 `feat` The tuple operators source is parsed by row shape.
- 13:39 `chore` The plot splicing structure parser recorded as done.
- 13:38 `feat` The plot splicing source is parsed by row shape.
- 12:22 `chore` The Power structure parser recorded as done.
- 12:21 `feat` The Power source is parsed by the shape of its branch rail.
- 12:11 `chore` The tuple variable structure parser recorded as done.
- 12:10 `feat` The tuple variable source is parsed by row shape.
- 11:16 `chore` The parser structure roadmap recorded as done.
- 11:16 `docs` A roadmap for a structure-aware parser.
- 09:19 `chore` The source parser failure tests recorded as done.
- 09:19 `test` Failure tests for the source parser.
- 09:06 `chore` The parser helper refactor recorded as done.
- 09:06 `refactor` The source demo parser's helpers refactored.

## 2026-05-01

- 19:15 `chore` The source-backed flow and approximate demos recorded as done.
- 19:15 `demo` Flow and approximate demos backed by their source files.
- 19:08 `chore` The canonical syntax correction recorded as done.
- 19:08 `fix` The canonical Tuplet source syntax corrected.
- 18:56 `plan` The canonical syntax correction queued.
- 17:51 `chore` The source-backed Power parser recorded as done.
- 17:50 `feat` The Power demo is parsed from token spans.
- 17:20 `chore` The source-backed operator and plot parser recorded as done.
- 17:19 `feat` The operator and plot demos are parsed from token spans.
- 17:14 `chore` The registry-backed parser recorded as done.
- 17:13 `feat` The demo `.flt` files are parsed from token spans.
- 17:09 `chore` Source token spans recorded as done.
- 17:09 `feat` A source token span demo.
- 17:03 `chore` The demo command recorded as done.
- 17:02 `feat` A labeled demo command.
- 16:48 `chore` Approximate predicates recorded as done.
- 16:47 `feat` Traces for approximate predicates (≈).
- 16:36 `chore` Flow notation recorded as done.
- 16:35 `feat` Traces for flow notation.
- 16:19 `chore` Call-site splicing recorded as done.
- 16:19 `feat` Traces for splicing a tuple into a call.
- 16:12 `chore` Tuple-valued operators recorded as done.
- 16:12 `demo` Tuple-valued operator demos.
- 14:49 `chore` The tuple arity checker recorded as done.
- 14:48 `feat` A tuple arity checker, with traces.

## 2026-04-30

- 16:28 `chore` Tuple variable minting recorded as done.
- 16:27 `feat` Minting a tuple variable is parsed.
- 16:19 `chore` Typed variable minting recorded as done.
- 16:19 `feat` Minting a typed variable is parsed.
- 16:00 `chore` The registry table recorded as done.
- 15:59 `feat` A dump of the registry table.
- 14:02 `chore` Lexer alias coverage recorded as done.
- 14:01 `test` Lexer coverage of the ASCII aliases.
- 13:44 `chore` The demo source fixtures recorded as done.
- 13:44 `test` Tuplet demo source fixtures.
- 13:26 `chore` The implementation roadmap recorded as done.
- 13:25 `plan` The Tuplet demo generalization planned.
- 12:53 `chore` The ideas capture recorded as done.
- 12:52 `docs` Tuplet ideas captured (docs/ideas.md).
- 12:47 `chore` Tuple variable verbs recorded as done.
- 12:46 `docs` Tuple variable verbs documented.
- 12:41 `chore` Power completeness recorded as done.
- 12:39 `docs` The motivation for power completeness.
- 12:36 `chore` The language motivation recorded as done.
- 12:36 `docs` Background on language motivation.
- 12:34 `chore` Demure typing recorded as done.
- 12:33 `design` Demure typing rules.
- 12:29 `chore` Flow notation recorded as done.
- 12:29 `docs` Tuplet's flow notation clarified.
- 12:26 `chore` Typed variable mint recorded as done.
- 12:26 `test` Lexer coverage of typed variable mints.
- 12:20 `chore` The mint rationale recorded as done.
- 12:20 `design` Why one mint form serves variables, tuples and verbs.
- 12:16 `chore` Verb refinements recorded as done.
- 12:16 `design` Tuplet verb refinements.
- 11:55 `chore` The implementation doc recorded as done.
- 11:55 `docs` An overview of Forthlet's implementation.
- 11:53 `chore` The source alias step recorded as done.
- 11:52 `docs` Tuplet's source spellings (glyphs and ASCII aliases) clarified.
- 11:50 `chore` The Tuplet reference focus recorded as done.
- 11:49 `docs` The language reference focused on Tuplet.
- 11:33 `chore` The terminology correction recorded as done.
- 11:33 `docs` The reference's terminology corrected.
- 11:31 `chore` The language reference saga closed.
- 11:28 `docs` A language reference.
- 11:24 `release` The Power MVP saga completed: `Power(2, 8)` is 256, `Power(3, 4)` is 81, and `Power(5, 0)` fails its precondition.
- 09:55 `feat` Power's multiply goes through the primitive registry.

## 2026-04-29

- 15:10 `fix` The 2D Power source as requested.
- 15:06 `feat` A runner for editable Forthlet source.
- 14:45 `feat` A scripted Forthlet REPL session.
- 14:20 `test` Fixtures for Power's errors.
- 14:02 `feat` Successful Power calls run.
- 13:55 `feat` Power's mint signature is parsed.
- 13:12 `test` Lexer fixture support for Power.
- 13:05 `test` A Forthlet smoke harness.
- 12:44 `plan` The Forthlet planning saga initialized.
- 12:31 `chore` The first commit.
