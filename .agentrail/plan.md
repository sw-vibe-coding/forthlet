# Forth-First Plan: reva-fork host, real Forth, inline Forth

## Why

At tag `cor24-v0.1`, Forthlet's Forth (`forthlet.fth`, 77 lines) does
three things: a byte lexer, the Power runtime, and a lot of fixed-string
matching and `EMIT` sequences that print the expected trace. The 2D
parsing lives in bash/awk (`token-spans.sh`, `parse-flt-demo.sh`), and
`run-flt.sh` runs a hard-coded ASCII lowering of Power for three
literal calls. This plan moves the language into Forth.

## Hosts

- **reva-fork** (primary): `reva` on 64-bit macOS/Linux/Windows and in
  the browser. It has files, strings, `create`/`does>`, good error
  locations, and `--max-steps` for deterministic tests.
- **sw-cor24-forth** (secondary, later): the COR24 emulator and dev
  board. The `cor24-v0.1` tag is the last COR24 state. Improvements are
  retrofitted later through a thin portability layer.

Rule: keep host-specific words in `host/reva.fth` and `host/cor24.fth`
(I/O, file loading, cell size, char literal spelling). Everything else
is shared Forth.

## Forth used better

1. **Real source files.** Split `forthlet.fth` into `src/` modules
   (`lexer`, `tokens`, `parser`, `registry`, `checker`, `runtime`,
   `repl`). Use stack comments, string literals, and named constants for
   glyph bytes. No `nn EMIT` chains.
2. **Tokens in memory.** The lexer writes token records
   (kind, start, len, row, col) into a buffer, rather than printing.
   Traces are a *view* of that buffer (`.TOKENS`), not the product.
3. **Read `.flt` directly.** reva reads the UTF-8 file. Row and column
   tracking for the 2D layout (rails `╭ ┊ ╰`, the mint anchor `▪`,
   branch columns) moves out of awk and into Forth.
4. **Registry built with `create`/`does>`.** Minting a verb creates a
   real dictionary entry whose body records its shape (arity in/out,
   types, kind) and whose runtime is an xt. `Power(2, 10)` works for any
   arguments because calls go through the registry, not a `case`.
5. **Compile, don't interpret.** Lower Tuplet bodies to Forth source or
   directly to colon definitions (`:noname` + `compile,`). Tuple values
   live on the data stack; the mapping signature `⎛n e⎠ ───‣ ⎛p⎠` *is*
   the stack effect `( n e -- p )`.
6. **Checker in Forth.** Arity and splicing checks use the registry
   shapes, and diagnostics are produced from data, not canned text.
7. **Tests by trace.** Keep fixture-based expected-output tests, run
   with `reva --max-steps`. Shell stays only as a test runner.

## Inline Forth (the `gen` idea)

Like PL/SW's `GEN DO; "..."; END;` and inline assembly in C or PL/M,
Tuplet source can drop into the host Forth. Because a Tuplet signature
already states a tuple-to-tuple effect, the boundary is clean: inputs
are pushed in signature order, and outputs are taken from the stack in
signature order.

Proposed spellings (ASCII form first; glyph aliases to be decided):

```text
▪ Square ⎛xːℤ⎠ ───‣ ⎛yːℤ⎠  ⟵ forth ⟦ dup * ⟧

▪ Clamp ⎛vːℤ loːℤ hiːℤ⎠ ───‣ ⎛rːℤ⎠ ⟵
    gen do
      "rot min max"
    end
```

Semantics to settle in the design step:

- **Stack contract.** The checker verifies the declared effect at run
  time (depth before and after) and, where it can, statically. A
  mismatch is an error that names the verb.
- **Named slots.** `{x}` inside a `gen` line expands to a fetch of the
  named tuple slot (a local or a frame cell), as PL/SW substitutes
  `{LENGTH}`.
- **Host scoping.** `gen reva do … end` and `gen cor24 do … end` select
  per host. A plain `gen` must use only the shared core word set.
- **Relation to `prim/forth "RMUL"`.** A primitive bridge becomes the
  one-word case of inline Forth.
- **Safety.** Inline Forth is trusted code. The REPL can show which
  verbs contain host code (a refinement on the verb, like `pure`).

## Out of scope for now

- COR24 retrofit (a later saga, starting from `cor24-v0.1` and the
  matching sw-cor24-forth commit).
- Full Tuplet; the parity table in `tuplet-implementation-parity-plan.md`
  still sets the demo targets.

## Interactive 2D definitions (user request, 2026-12-11)

Classic Forth compiles a line as you type it (`: SQ DUP * ;`), and also
had a 2D unit: the block (a 16x64 screen, edited, then `LOAD`ed).
Forthlet keeps both: the one-line prompt for calls, Forth and one-row
definitions, and a 2D editor whose definition (or whole buffer) is
compiled with one key by the Forth front end in the same VM, so the word
is callable at the prompt at once. Errors (`PERR row:col`) move the
cursor to the cell. Calls to 2D verbs go through their registry entry,
so recompiling repoints the entry and existing callers use the new code
(live editing, which classic Forth redefinition does not give).

Delivered after step 12 (the Forth front end compiles a .flt source):
step 13 (browser editor and demo script), then 14 compiler-gallery-rows
(the gallery compiles, so the editor can compile it too), 17
tui-2d-editor (forthlet --tui, ratatui), 18 repl-multiline-rails (paste
at the CLI prompt), and 38 emacs-inferior-forthlet (C-c C-c).
