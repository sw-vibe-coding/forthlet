# Why Forthlet: a rationale

This document explains why Forthlet exists, what it adds to Forth, where
it parts with Forth's traditions, and where its claims stop. It is
opinionated, but it tries not to oversell: each claim points at
something in the repo you can run.

The background vocabulary (kinds of language motivation,
"power-complete") is in [motivation.md](motivation.md). The language
itself is in [language-reference.md](language-reference.md).

## Contents

1. [What Forthlet is](#1-what-forthlet-is)
2. [Why build on Forth](#2-why-build-on-forth)
3. [What Forth leaves to the programmer](#3-what-forth-leaves-to-the-programmer)
4. [What Forthlet adds](#4-what-forthlet-adds)
5. [Is the 2D syntax optional?](#5-is-the-2d-syntax-optional)
6. [Code generated while compiling, then compiled](#6-code-generated-while-compiling-then-compiled)
7. [What macros can and can't claim](#7-what-macros-can-and-cant-claim)
8. [Where Forthlet breaks with tradition](#8-where-forthlet-breaks-with-tradition)
9. [Costs](#9-costs)
10. [Summary](#10-summary)

---

## 1. What Forthlet is

Forthlet is three things, stacked:

```
 ┌────────────────────────────────────────────────────────────┐
 │ Tuplet: 2D glyph source (.flt)                              │
 │   verbs minted on anchor rows, tuple signatures, rails,     │
 │   macros (Name!), inline Forth (forth ⟦ ⟧, gen do … end)    │
 ├────────────────────────────────────────────────────────────┤
 │ The Tuplet compiler, written in Forth (src/*.fth)           │
 │   lexer, parser, registry, checker, macro expander,         │
 │   lowering to colon definitions                             │
 ├────────────────────────────────────────────────────────────┤
 │ Forthlet's Forth: a token-threaded VM in Rust (forth/)      │
 │   a kernel rebuilt from Forth source, lib/core (meta.fth:   │
 │   templates, CATCH/THROW), host calls behind --allow        │
 └────────────────────────────────────────────────────────────┘
```

Every Tuplet verb becomes an ordinary Forth colon definition plus a
registry entry that records its shape. The signature
`⎛nːℤ eːℤ⎠ ───‣ ⎛pːℤ⎠` is the stack effect `( n e -- p )`, so tuples
live on the data stack and verbs are dictionary entries. Nothing runs
"in Tuplet": everything runs as Forth.

## 2. Why build on Forth

Forth gives a language implementer things that are hard to get anywhere
else in so little code:

- **A whole system you can hold in your head.** The kernel is small
  enough to rebuild from its own source (the live demo does this, and
  `forth/lib/kernel.fth` is that source). There is no hidden runtime.
- **The compiler is open.** Words can run while compiling (`IMMEDIATE`),
  compile other words (`POSTPONE`), read the source (`WORD`, `PARSE`)
  and compile new text (`EVALUATE`). A compiler written in Forth can
  extend itself while it runs.
- **Compile time and run time use one language.** The code that
  generates code is the same Forth as the code it generates. There is
  no separate macro language to learn.
- **Small targets.** The same words run on this VM and on a
  small machine (sw-cor24-forth); `gen cor24 do … end` holds the
  words one host lacks.
- **Self-hosting as a goal you can reach.** A Tuplet compiler written in
  Forth, running on a Forth whose kernel is written in Forth, is a
  short chain to keep honest. Where it stands, and the plan:
  [self-hosting.md](self-hosting.md).

## 3. What Forth leaves to the programmer

Forth's power comes from trusting the programmer completely. That trust
has a price, and it is the price Forthlet is trying to lower:

| Forth leaves you to | What goes wrong |
|---|---|
| keep the stack's layout in your head | `ROT`, `SWAP`, `OVER` chains that are hard to read and easy to get wrong |
| write stack effects as comments `( n e -- p )` | the comment and the code drift apart, and nothing checks either |
| check arity yourself | a word called with one cell too few reads garbage, silently |
| make control flow visible with indentation and discipline | nested `IF … ELSE … THEN` inside `BEGIN … WHILE … REPEAT` is one long line of words |
| write and debug immediate words | compile-time code is powerful but invisible: you see the threaded result, not the text that made it |

None of these is a flaw in Forth's design. They are the tradeoff Forth
chose. Forthlet keeps Forth underneath and moves some of the burden to
the machine.

## 4. What Forthlet adds

Each row is something Tuplet does that plain Forth leaves to the
programmer, and where to see it:

| Addition | What it means | See |
|---|---|---|
| **Signatures are checked** | the stack effect is the signature, not a comment; `Square(7, 8)` is an arity error before anything runs | `examples/power.flt` |
| **Named slots** | `{x}` in Forth text fetches slot `x`, so inline Forth needs no stack juggling | `examples/inline-forth.flt` |
| **Contracts on inline Forth** | each fragment's stack effect is checked at run time, and compiled alone first so a Forth error has a row and column | language reference, "Checking the contract" |
| **Control flow you can see** | branches sit on a rail down the side of the definition, one per row, with guards (`iff`) on the right | `examples/clamp.flt`, `examples/gcd.flt` |
| **Tuples as values** | many inputs and outputs, by name, in signature order | docs/tuples-in-forth.md |
| **Macros that check their arguments** | `Fields! point x y color` checks each argument's kind (`name`, `verb`, `ℤ`, `text`, `block`) before it writes any code | docs/macros-user-guide.md |
| **Hygiene** | a loop variable a macro introduces is renamed (`x·3`), so it can't capture yours | user guide 3.6 |
| **Errors that point at your source** | an error in generated code names the macro call and the row in the quote that made it | user guide 3.9 |
| **Every stage is visible** | `forthlet --stages file.flt`: source, expanded, lowered Forth, threaded code | `fixtures/stages-*.out` |
| **Host calls behind a gate** | file and process access is refused unless forthlet was started with `--allow` | docs/host-calls.md |

Forth can do all of this by convention. Tuplet makes it the default and
checks it.

## 5. Is the 2D syntax optional?

**Yes, as a way to run code: everything bottoms out in Forth.** You can
write every program in plain Forth, from the prompt or a `.fth` file:

- Every Tuplet verb lowers to a colon definition you could have written
  by hand (`--stages` shows it).
- Tuples have a plain-Forth word set: `NDUP`, `BOX`, `[T … T]`,
  `CHECKED` (docs/tuples-in-forth.md).
- Forth macros (`GEN{ … +TEMPLATE GEN-EVAL`, `lib/core/meta.fth`) need
  no 2D source at all. Every 2D macro in docs/macro-examples.md has a
  Forth twin.

**No, if the question is whether the 2D layer adds nothing.** These
come from the Tuplet side and have no automatic Forth equivalent:

- the arity checker and the registry's shapes;
- checked slot kinds for macro arguments, hygiene, and error positions
  mapped back through expansion;
- layout as structure: rails, rectangles, quotes that keep their 2D
  shape.

So the fair statement is this: **the 2D syntax is optional, and it is
also the part that does the checking.** Forthlet without Tuplet is a
small, clean Forth with a macro kit. Tuplet is what turns Forth's
conventions into rules.

## 6. Code generated while compiling, then compiled

A macro generates text while the program is compiling, and that text is
then compiled like the rest. That sounds circular. It pays off in
specific situations, and in each one the alternative is a run-time
cost, repeated code, or a name the program can't otherwise see.

| Situation | Without generation | With it | Example |
|---|---|---|---|
| **Boilerplate from a list of names** | write `point.x`, `point.y`, `point.color` by hand, keep the offsets in step | one row: `Fields! point x y color` | `macro-fields.flt` |
| **A family of definitions** | constants, a count, a printer and a successor, each kept in step with the others | `Enum! color red green blue`; adding a name updates all four | `macro-enum.flt`, `enum-app.flt` |
| **Specialisation** | a general `Fold` that takes the operator as a value and `EXECUTE`s it per element | `Fold! Sum + 0` writes a verb with `+` inlined: no dispatch | `macro-fold.flt`, `fold-app.flt` |
| **Values computed once** | compute the values at run time, every run | `Table! fact Factorial 5 10` writes `fact10` as `[ 10 Factorial ] LITERAL`: computed while compiling, a constant at run time | `macro-rust.flt` (`Table!`) |
| **Code that knows names** | type the name twice: `." a = " a .` | `Dbg! a b` prints `a = … b = …`; the macro has the names as text | `macro-rust.flt` |
| **Tests from a table** | one hand-written check per case | a `block` of `in ⟶ out` rows becomes one verb of checks | `macro-examples.flt` |
| **New control structures** | the pattern written out at each use | `Try!`, `Aif!`, `Awhile!` | `macro-rust.flt`, `macro-anaphors.flt` |

**Is it abstraction?** Yes, of a particular kind: abstraction that
leaves nothing behind at run time. A verb abstracts by being called; a
macro abstracts by writing the code you would have written. The reader
of the call sees the intent (`Enum! color red green blue`); the program
that runs is as direct as hand-written code; and `Expand!` or
`--stages` shows exactly what was written.

**When not to.** If the value is only known at run time, a verb is
right. `Boxed("…")` is a verb in docs/macro-examples.md for that
reason. If a function call costs nothing that matters, a function is
simpler to read, test and debug. Generate code when there is something
to gain while compiling: names, layout, a value worth fixing, a dispatch
worth removing.

## 7. What macros can and can't claim

It is tempting to say macros "add language features that can't be added
with ordinary words". **In Forth, that claims too much.** Forth's
compiler is open: an `IMMEDIATE` word can read the source, compile
anything, and build any control structure. `IF`, `DO` and `."` are
themselves ordinary Forth words. Forthlet's Forth macros are ordinary
Forth words too, and `AIF` / `AWHILE` in `examples/macro-anaphors.fth`
are written with `POSTPONE`, as Forth always has.

What is fair to claim:

- **In languages whose compiler is closed** (C, Rust, most others),
  macros do add what functions can't: new syntax, names as text,
  definitions generated from lists. Forth never had that gap.
- **In Forthlet, 2D macros add structure and safety to something Forth
  could already do.**
  - Arguments are checked by kind before any code is written.
  - Templates are text you can read, with named holes, not strings built
    up word by word.
  - Hygiene keeps a macro's own names away from yours.
  - Errors in generated code point at the call and at the quote.
  - The output is source you can inspect (`Expand!`, `--stages`), not
    only threaded code.
  - They work with 2D layout: rectangles, rails, rows spliced into a
    rail, blocks of rows as arguments. No Forth word sees the source as
    a grid.
- **Forth macros (`meta.fth`) add convenience, not power.** Named holes
  (`{0}` … `{9}`), `+TEMPLATE`, and `EXPAND` to preview the text make
  `EVALUATE`-style generation readable and inspectable. Anything they
  do, raw `EVALUATE` or `POSTPONE` can do.

In short: Forthlet's macros make compile-time code **visible, checked
and laid out**. They don't make it possible; Forth already did that.

## 8. Where Forthlet breaks with tradition

Forthlet keeps Forth's machine model and breaks with several of its
customs, on purpose:

| Forth tradition | Forthlet | Why |
|---|---|---|
| ASCII words, whitespace as the only syntax | Unicode glyphs (`▪ ⎛ ⎠ ───‣ ⟵ ┊ ⌜ ⌟`), with ASCII spellings and editor aliases | the glyphs carry structure the eye can follow |
| layout is free; indentation means nothing | layout is syntax: rails and quotes are columns | the shape of the code is the shape of the program |
| read a word, act on it, read the next | Tuplet reads a whole file, expands macros as a text pass, then parses and checks | macros and checks need the whole picture first |
| stack effects are comments | stack effects are signatures, and the checker uses them | the contract can't drift from the code |
| few or no locals; keep values on the stack | named slots in a frame, `{x}` in Forth text | readability over stack gymnastics |
| no hygiene; names are global | macro loop variables are renamed per expansion | generated code can't capture your names |
| trust: anything goes | inline Forth is trusted but marked `host`; host calls need `--allow` | trust is explicit, and visible in the registry |
| a kernel in assembly | a VM in Rust, a kernel rebuilt from Forth source | portability, tests, and a browser demo |
| upper or mixed case, by taste | Forth words are upper case and case sensitive | Tuplet's own names are distinct from Forth's |

What it keeps: the data stack as the meeting point, the dictionary,
colon definitions, `IMMEDIATE`, `POSTPONE`, `EVALUATE`, and the rule
that a word exists once its definition ends (a macro is usable from the
line after its mint).

## 9. Costs

The approach has real costs, and they are worth stating:

- **Glyphs need tooling.** The source needs a font where columns line
  up and an input method (espanso aliases, the editor's `:q(`).
- **Layout errors are a new kind of error.** A rail one column off is a
  `PERR RAIL`. The row map and positions help, but this is a class of
  mistake plain Forth doesn't have.
- **Two languages to learn.** Tuplet on top and Forth underneath. Inline
  Forth means a reader may need both.
- **Expansion is text.** Macros work on source text, before parsing.
  That keeps them simple and inspectable, but they can't ask the
  checker about types while expanding.
- **Gaps today.** Some base-language forms aren't built yet: a print
  statement, constants minted directly, nested calls in expressions,
  `code` macro arguments, host calls while expanding.
  docs/macros-user-guide.md section 9 and docs/plan.md track them.

## 10. Summary

- Forthlet exists to keep Forth's small, open, self-hosting machine and
  move the bookkeeping Forth leaves to the programmer (stack layout,
  arity, effects, visible structure) onto the machine.
- The 2D syntax is optional for running code: everything lowers to
  Forth you can write by hand. It is not optional for the checks: they
  live in Tuplet.
- Generating code while compiling pays when it removes repetition, a
  run-time dispatch, or a value computed every run, or when the code
  needs names as text. It is abstraction with nothing left at run time.
- In Forth, macros don't add power; Forth's compiler was always open.
  Forthlet's macros add checking, hygiene, readable templates, visible
  output, and 2D layout.
