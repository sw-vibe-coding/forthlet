# Language Motivation Background

## Purpose

This document captures background vocabulary for discussing why a
programming language exists. It is not the Tuplet language specification;
that belongs in `docs/language-reference.md`.

Language motivations can overlap. A language may begin in one category
and migrate toward another as its design and user community mature.

## Motivation Types

| Type | Motivation | Examples |
|---|---|---|
| Pragmatic | Flexible use across multiple domains. | Fortran, Algol, PL/1, Seed7 |
| Dogmatic | Insists problems be framed and expressed through an enforced paradigm. | Smalltalk, Java, C#, Haskell |
| Pedagogic | Teaches programming concepts. | BASIC, Pascal, Logo, Scratch |
| Academic | Explores programming-language ideas through research. | Lisp, Scheme, ML, Haskell |
| Monotonic | Has one chief distinguishing reason to exist. | Rust, Hylo |
| Incrementic | Improves syntax, workflow, or known flaws in earlier languages. | D, Go, Odin, Zig, Clojure |
| Specific | Serves a niche domain particularly well. | Forth, Cobol, APL, C, Prolog, SQL, MongoDB, HTML, CUDA |
| Antic | Supports self-learning language construction techniques such as parsing, ASTs, compilers, and optimization. | small experimental language projects |
| Emetic | Deliberately painful or maximally inefficient to use. | INTERCAL, brainfuck, Dreamberd |
| Acmatic | Attempts to approximate a hypothetical ideal language. | ideal-language research projects |

## Tuplet Positioning

Tuplet is primarily monotonic and academic:

- Monotonic: its central reason to exist is a 2D, tuple-first language
  where minting is the unified act of definition.
- Academic: it explores language ideas around 2D syntax, tuple-shaped
  computation, extensible syntax, and directional data flow.

Tuplet also has pragmatic and incrementic concerns:

- Pragmatic: the source must be enterable from any device through glyphs,
  ASCII spellings, or mnemonic aliases.
- Incrementic: it directly addresses weak tuple support, ambiguous
  assignment, and limited user-defined syntax in existing languages.

The current Forthlet implementation also has an antic aspect because it
is being used to learn and validate parsing, lexing, lowering, and runtime
techniques in Forth.
