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

## Turing Complete and Power Complete

A programming language is Turing complete when it can express the basic
control structure needed for general computation. In practical language
design terms, this means the language supports the three Ss:

| Capability | Meaning |
|---|---|
| Sequencing | Incremental execution of statements or blocks. |
| Selecting | Predicated conditional execution, such as `if` forms or matches. |
| Cycling | Repetition, including definite and indefinite loops. |

Once these are present, the language is maximally capable in the narrow
sense that it can encode solutions to computable data transformation
problems, provided those solutions are possible at all.

That is an important bar, but it is still a low one. Turing completeness
says little about elegance, simplicity, concision, readability, or beauty
of expression.

Tuplet is motivated by a higher bar: power-completeness.

A language is power-complete when it does not prevent a concept, idea, or
abstraction from being expressed with maximum eloquence. The programmer
should be able to describe the solution domain in terms of the problem
domain, rather than continually translating the problem into accidental
limitations of the language.

Extensibility is relevant but not sufficient. Allowing user extension
does not automatically prove that a language is power-complete. However,
a language that prevents augmentation is necessarily not power-complete,
because it blocks users from adding missing concepts when the fixed
language surface is not eloquent enough.

Historical footnote: one reading of the original PL/1 mandate is that it
aspired toward this kind of power-completeness. That aspiration was not
realized, but it is useful context for the difference between broad
ambition and an actually eloquent extensible language.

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
