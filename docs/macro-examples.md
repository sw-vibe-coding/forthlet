# Macro examples: Rust's macros, in Forthlet 2D and in Forth

Each Rust macro below gets an equivalent in Forthlet, not an identical
copy: it does the same job in Forthlet's way. Each is written twice:

- as a **2D macro** (`▪ Name! … ⟵ ⌜ … ⌟`), in
  [examples/macro-rust.flt](../examples/macro-rust.flt);
- as a **Forth macro** (a word that writes Forth text and evaluates it),
  in [examples/macro-rust.fth](../examples/macro-rust.fth).

Every expansion and every output shown here was printed by a real run of
those two files. For the full specification (grammar, slot kinds, how
expansion works), see [docs/macros-user-guide.md](macros-user-guide.md).

```
forthlet -e "INCLUDE tuplet.fth" -e "FLT examples/macro-rust.flt TUPLET" -e BYE   # the 2D versions
forthlet -e "INCLUDE tuplet.fth" -e "INCLUDE examples/macro-rust.fth" -e BYE   # the Forth versions
```

Both end with `panic: out of cheese` and exit status 3: the panic example
stops the program, as Rust's `panic!` does.

## Contents

| Rust | Forthlet 2D | Forth | Section |
|---|---|---|---|
| a do-nothing `macro_rules!` | `Note!` | `NOTE{ … }` | [1](#1-a-comment-macro-it-makes-no-code) |
| `dbg!(a, b)` | `Dbg! a b` | `DBG A DBG B` | [2](#2-dbg-print-variables-by-name) |
| `println!("done")` | `Say! "done"` | `SAY" done"` | [3](#3-println-print-a-line) |
| `assert_eq!(a, 6)` | `Assert! a 6` | `ASSERT A 6` | [4](#4-assert_eq-check-a-value) |
| `panic!("…")` | `Panic! 3 "…"` | `3 PANIC" …"` | [5](#5-panic-stop-with-a-message-and-an-exit-status) |
| `?`, `catch_unwind`; try/catch/finally | `Throw! 42`, `Try! …` | `42 THROW`, `TRY: …` | [6](#6-try-catch-finally) |
| a `const` table | `Table! fact Factorial 5 10` | `TABLE: FACT FACTORIAL 5 10` | [7](#7-factorial-and-fibonacci-tables-computed-while-compiling) |
| (a function) | `Boxed("…")`, a verb | `BOXED" …"` | [8](#8-a-border-of-asterisks) |
| `include_str!("file")` | a later step | `INCLUDE-STR: NAME file` | [9](#9-include_str-and-include_bytes) |
| Lisp's `aif`, `awhen`, `awhile` | `Aif! "…"`, `Awhile! "…"` | `AIF`, `AWHILE` | [10](#10-anaphoric-macros-aif-awhen-awhile) |

Then: [what a call becomes](#how-to-read-each-example),
[can a macro compute Factorial?](#can-macros-do-factorial-fibonacci-or-a-border),
[the two kinds compared](#the-two-kinds-compared), [pitfalls](#pitfalls).

---

## How to read each example

A macro runs while your program is compiled, and writes more program.

```
  you write                the macro runs            the compiler sees
 +-------------------+    +--------------------+    +-------------------------+
 | Dbg! a b          |--->| for each v in vars |--->| gen do                  |
 |                   |    |   fill the quote   |    | "."" a = "" {a} . CR"   |
 |                   |    |   with v           |    | "."" b = "" {b} . CR"   |
 +-------------------+    +--------------------+    | end                     |
                                                    +-------------------------+
```

At expansion time the arguments are **text** (`a`, `b`, `"done"`, `42`),
never values. The macro pastes them into a template. Only the generated
code has values, when it runs.

**Slot kinds**, the "types" of a 2D macro's arguments:

| Kind | A call passes | Bound to | Used in |
|---|---|---|---|
| `name` | one identifier | its text | `Dbg!`, `Assert!`, `Try!`, `Table!` |
| `verb` | any one token: a name, an operator, `⟦ … ⟧` | its text | `Table!`, `Try!`, `Note!` |
| `ℤ` | a number, maybe with `−` | its text | `Assert!`, `Panic!`, `Throw!`, `Table!` |
| `text` | a string `"…"` | the text inside the quotes | `Say!`, `Panic!` |
| *kind*`…` | zero or more, to the end of the row | a list of texts | `Dbg!`, `Table!`, `Note!` |

**Where a 2D call can go:**

- **At the left margin**, as a row of its own. It is replaced by the
  rows the macro makes, starting at the call's column: definitions
  (`Table!`, `Try!`).
- **After a rail `┊`**, inside a verb's body. It is replaced by
  statement rows, and the rail goes on through them (`Dbg!`, `Say!`,
  `Assert!`, `Panic!`, `Throw!`, `Note!`).

```
 source rows                           after expansion
 ┊ loop while b ≠ 0                    ┊ loop while b ≠ 0
 ┊    Dbg! a b          ------->       ┊    gen do
 ┊    a , b ⟵ b , …                    ┊    "."" a = "" {a} . CR"
                                       ┊    "."" b = "" {b} . CR"
                                       ┊    end
                                       ┊    a , b ⟵ b , …
   the text left of the call ("┊    ") starts the first generated row;
   the rows after it keep only the rail (┊)
```

**A Forth macro** is an ordinary word. When the interpreter meets it, the
word reads the words after it (`WORD`, or `(S"-NOW)` for text up to a
`"`), fills a template (`+TEMPLATE`, with holes `{0}` … `{9}`), and
evaluates the result (`GEN-EVAL`). If it is `IMMEDIATE`, it also runs
inside a colon definition, where the text it makes is compiled into that
definition. `EXPAND` runs a macro dry and prints what it would make.

---

## 1. A comment macro: it makes no code

**Rust:** `macro_rules! note { ($($t:tt)*) => {} }`: accepts anything,
expands to nothing.

### 2D

```
     ▪ Note! ⎛wordsːverb…⎠ ───‣ ⎛code⎠ ⟵ ⌜ ⌟
```

- **Slot** `wordsːverb…`: any tokens, to the end of the row.
- **Body**: the empty quote `⌜ ⌟`, so it makes nothing.

At the left margin, and inside a verb:

```
     Note! The verbs below are ordinary functions; the macros only add to them.
                                          ╭
                                          ┊ 1 ⟶
     ▪ Factorial ⎛nːℤ⎠ ───‣ ⎛fːℤ⎠  ⟵      ┊ loop i over 1‥n    iff n is not negative
                                          ┊    Note! multiply the output by each i
                                          ┊    i ❪×❫⟶
                                          ╰
```

Expanded: the top-level call becomes an empty row, and the call inside
the rail leaves only the rail:

```
                                          ╭
                                          ┊ 1 ⟶
     ▪ Factorial ⎛nːℤ⎠ ───‣ ⎛fːℤ⎠  ⟵      ┊ loop i over 1‥n    iff n is not negative
                                          ┊
                                          ┊    i ❪×❫⟶
                                          ╰
```

### Forth

```forth
: NOTE{ ( "text}" -- )  BEGIN KEY 125 = UNTIL ; IMMEDIATE
```

`KEY` reads characters up to `}` (character 125), and the word makes
nothing. In use: `NOTE{ a , b <- b , a mod b }`. `EXPAND NOTE{ this makes
nothing }` prints nothing.

### Compared

| | 2D | Forth |
|---|---|---|
| Takes | tokens to the end of the row | characters up to `}` |
| Makes | nothing (the row stays, empty) | nothing |
| Rust's `//` | `#` comment rows | `\` and `( … )` |

A comment macro is useful when you want comments the tools can find, or
a switch: mint `Dbg!` again with `⌜ ⌟` as its body, and every `Dbg!`
call in the file disappears.

---

## 2. dbg!: print variables by name

**Rust:** `dbg!(a, b)` prints `[src/main.rs:3:5] a = 48` for each.

### 2D

```
                                          ╭
                                          ┊ ⌜ gen do ⌟ ⟶
     ▪ Dbg! ⎛varsːname…⎠ ───‣ ⎛code⎠ ⟵    ┊ for each v in vars
                                          ┊    ⌜    "."" {v} = "" {{v}} . CR" ⌟ ⟶
                                          ┊ ⌜ end ⌟ ⟶
                                          ╰
```

The body is a **rail**, a small program that runs at expansion time:

1. `⌜ gen do ⌟ ⟶`: emit the row `gen do`, which opens a block of Forth.
2. `for each v in vars`: for each name passed in:
3. emit one Forth line. `{v}` is filled with the name, so `."" a = ""`
   prints `a = `. `{{v}}` becomes `{a}`, which the *generated* code reads
   as "push slot a", the variable's value.
4. `⌜ end ⌟ ⟶`: close the block.

**Call**, inside Gcd's loop:

```
                                          ╭
     ▪ Gcd ⎛aːℤ  bːℤ⎠ ───‣ ⎛gːℤ⎠  ⟵       ┊ loop while b ≠ 0
                                          ┊    Dbg! a b
                                          ┊    a , b ⟵ b , a ❪mod❫ b
```

**Expanded:**

```
     ▪ Gcd ⎛aːℤ  bːℤ⎠ ───‣ ⎛gːℤ⎠  ⟵       ┊ loop while b ≠ 0
                                          ┊    gen do
                                          ┊    "."" a = "" {a} . CR"
                                          ┊    "."" b = "" {b} . CR"
                                          ┊    end
                                          ┊    a , b ⟵ b , a ❪mod❫ b
```

**Lowered to Forth** (the slots are a's and b's frame cells). The error
message records where the code came from:

```
  BEGIN 1 SLOT 0 = 0= WHILE   ( 54:45 loop while b ≠ 0 )
    DEPTH GEN( ." a = " 0 SLOT . CR
      ." b = " 1 SLOT . CR 0 )GEN IF S" Gcd 11:47 in the expansion of Dbg! at 55:48 gen" GEN-ABORT THEN
```

**Output** of `Gcd(48, 18)`:

```
a = 48
b = 18
a = 18
b = 12
a = 12
b = 6
done
6
```

### Forth

```forth
: DBG ( "name" -- )  WORD COUNT 0 ARG
  GEN{ S" ." +GEN +GEN-Q S"  {0} = " +TEMPLATE +GEN-Q S"  {0} @ . CR" +TEMPLATE GEN-EVAL ; IMMEDIATE
```

1. `WORD COUNT 0 ARG`: the next word (`A`) goes into hole 0.
2. Build `." A = " A @ . CR`. `+GEN-Q` adds the `"` that `S"` can't hold.
3. `GEN-EVAL`: because `DBG` is `IMMEDIATE` and runs inside `: GCD`, the
   text is compiled into `GCD`.

```forth
VARIABLE A  VARIABLE B
: GCD ( a b -- g )  B ! A !
  BEGIN B @ WHILE
    DBG A DBG B
    A @ B @ MOD  B @ A !  B !
  REPEAT  … ;
```

`EXPAND DBG A` prints `| ." A = " A @ . CR`. The output matches the 2D
version, with names in capitals.

### Compared

| | 2D `Dbg! a b` | Forth `DBG A DBG B` |
|---|---|---|
| Arguments | any number (`varsːname…`) | one per call |
| The variable | a slot, `{a}` (a frame cell) | a `VARIABLE`, `A @` |
| Loop over arguments | `for each v in vars` rows | none here: one call per name |
| Where it can go | after `┊` in a verb | anywhere in a colon definition |

---

## 3. println!: print a line

**Rust:** `println!("done")`.

### 2D

```
     ▪ Say! ⎛msgːtext⎠ ───‣ ⎛code⎠ ⟵ ⌜ gen do "."" {msg}"" CR" end ⌟
```

- **Slot** `msgːtext`: a string. `{msg}` is its text without the quotes.
- Inside a `gen do` string, `""` stands for one `"`, so `"."" {msg}"" CR"`
  is the Forth `." done" CR`.

Call: `┊ Say! "done"`. Expanded: `┊ gen do "."" done"" CR" end`. Lowered:
`." done" CR`.

### Forth

```forth
: SAY" ( "text<quote>" -- )  (S"-NOW) 0 ARG
  GEN{ S" ." +GEN +GEN-Q S"  {0}" +TEMPLATE +GEN-Q S"  CR" +GEN GEN-EVAL ; IMMEDIATE
```

`(S"-NOW)` reads up to the next `"`, as `S"` does. In use:
`SAY" done"`. `EXPAND SAY" done"` prints `| ." done" CR`.

### Compared

Both paste the text into `." … " CR`. Neither interpolates `{x}` inside
the string the way Rust's `println!("{x}")` does: that needs the macro to
take the string apart while expanding, which needs a hole function
that splits text, a later step. `Dbg!` covers the common case of showing a value.

---

## 4. assert_eq!: check a value

**Rust:** `assert_eq!(a, 6)` panics if `a != 6`. These versions report
and carry on; use `Panic!` (section 5) to stop instead.

### 2D

```
     ▪ Assert! ⎛xːname  wantːℤ⎠ ───‣ ⎛code⎠ ⟵ ⌜ gen do "{{x}} {want} <> IF ."" assert failed: {x} is not {want}"" CR THEN" end ⌟
```

Call: `┊ Assert! a 6`. Expanded:

```
┊ gen do "{a} 6 <> IF ."" assert failed: a is not 6"" CR THEN" end
```

Lowered: `0 SLOT 6 <> IF ." assert failed: a is not 6" CR THEN`.

`{x}` appears twice, with two meanings:
- `{{x}}` becomes `{a}`: code that reads `a` when it runs;
- `{x}` inside the message becomes `a`: the name, as text.

Rust's `stringify!` is the second case.

### Forth

```forth
: ASSERT ( "name" "n" -- )  WORD COUNT 0 ARG  WORD COUNT 1 ARG
  GEN{ S" {0} @ {1} <> IF ." +TEMPLATE +GEN-Q S"  assert failed: {0} is not {1}" +TEMPLATE
  +GEN-Q S"  CR THEN" +GEN GEN-EVAL ; IMMEDIATE
```

`EXPAND ASSERT A 6` prints
`| A @ 6 <> IF ." assert failed: A is not 6" CR THEN`.

**Output** (both): `Gcd(48, 18)` is 6 and passes. `Gcd(35, 14)` prints
`assert failed: a is not 6`, then 7.

---

## 5. panic!: stop with a message and an exit status

**Rust:** `panic!("out of cheese")` prints the message and ends the
program (exit status 101).

### 2D

```
     ▪ Panic! ⎛statusːℤ  msgːtext⎠ ───‣ ⎛code⎠ ⟵ ⌜ gen do "."" panic: {msg}"" CR {status} HALT" end ⌟
                                          ╭
     ▪ Fail ⎛⎠ ───‣ ⎛⎠  ⟵                 ┊ Panic! 3 "out of cheese"
                                          ╰
Fail()
```

Expanded: `┊ gen do "."" panic: out of cheese"" CR 3 HALT" end`.

`HALT ( status -- )` is a VM primitive: it stops the program, and
`forthlet` exits with that status.

```
$ forthlet -e "INCLUDE tuplet.fth" -e "FLT examples/macro-rust.flt TUPLET" -e BYE
…
panic: out of cheese
$ echo $?
3
```

`Check(8)` on the row after `Fail()` never runs.

### Forth

```forth
: PANIC" ( "text<quote>" -- )  (S"-NOW) 0 ARG
  GEN{ S" ." +GEN +GEN-Q S"  panic: {0}" +TEMPLATE +GEN-Q S"  CR HALT" +GEN GEN-EVAL ; IMMEDIATE
: FAIL  3 PANIC" out of cheese" ;
```

`EXPAND PANIC" out of cheese"` prints `| ." panic: out of cheese" CR HALT`.

### Compared

| | 2D | Forth |
|---|---|---|
| Exit status | an argument, pasted in at expansion: `Panic! 3 …` | from the stack when it runs: `3 PANIC" …"` |
| Message | `text` slot | read up to `"` |

The Forth version takes the status at run time, which is the Forth way.
It could be computed (`n 100 + PANIC" …"`); the 2D one is fixed when the
code is written.

---

## 6. try, catch, finally

**Rust** has no exceptions. It has `Result` and `?`, plus `panic!` and
`catch_unwind`. Other languages write `try { … } catch (e) { … } finally
{ … }`. Forthlet builds this on Forth's standard `CATCH` and `THROW`
(`lib/core/meta.fth`):

```
 xt CATCH  runs xt.
           +-- xt returns normally -----------------> CATCH gives 0
           |
           +-- xt, or anything it calls, does n THROW (n not 0):
                 the data, return and frame stacks go back to where
                 they were at CATCH ------------------> CATCH gives n

 n THROW   with no CATCH around it: prints "uncaught error n" and stops
           with exit status n.
```

### 2D

```
     ▪ Throw! ⎛errːℤ⎠ ───‣ ⎛code⎠ ⟵ ⌜ gen do "{err} THROW" end ⌟
     ▪ Try! ⎛nameːname  tryːverb  catchːverb  finallyːverb⎠ ───‣ ⎛code⎠ ⟵ ⌜ ▪ {name} ⎛⎠ ───‣ ⎛⎠ ⟵ forth ⟦ ['] {try} CATCH ?DUP IF {catch} THEN {finally} ⟧ ⌟
```

`Try!` takes the three parts as verbs and mints a new verb that ties
them together:

| Part | Verb | Its signature |
|---|---|---|
| try | `Risky` | `⎛⎠ ───‣ ⎛⎠` |
| catch | `Report` | `⎛errːℤ⎠ ───‣ ⎛⎠`: gets the error code |
| finally | `Cleanup` | `⎛⎠ ───‣ ⎛⎠`: runs either way |

```
                                          ╭
                                          ┊ Say! "checking"
     ▪ Check ⎛nːℤ⎠ ───‣ ⎛rːℤ⎠  ⟵          ┊ gen do "{n} 0= IF 42 THROW THEN" end
                                          ┊ n ⟶
                                          ┊ n ❪×❫⟶
                                          ╰
                                          ╭
                                          ┊ Say! "trying"
     ▪ Risky ⎛⎠ ───‣ ⎛⎠  ⟵                ┊ gen do "5 Check . CR 0 Check . CR" end
                                          ┊ Say! "not reached"
                                          ╰
     ▪ Report ⎛errːℤ⎠ ───‣ ⎛⎠ ⟵ forth ⟦ ." caught error " . CR ⟧
     ▪ Cleanup ⎛⎠ ───‣ ⎛⎠ ⟵ forth ⟦ ." cleanup runs either way" CR ⟧

     Try! Attempt Risky Report Cleanup
Attempt()
Check(7)
```

`Try! Attempt Risky Report Cleanup` expands to:

```
     ▪ Attempt ⎛⎠ ───‣ ⎛⎠ ⟵ forth ⟦ ['] Risky CATCH ?DUP IF Report THEN Cleanup ⟧
```

**Output:**

```
trying
checking
25                        5 Check is 25
checking                  0 Check throws 42 from inside Check's frame...
caught error 42           ...Attempt's CATCH gets it; Report prints it
cleanup runs either way   Cleanup runs
                          (the call row's empty result line)
checking
49                        Check(7) still works: the frames were put back
```

### Forth

```forth
: TRY: ( "name" "try" "catch" "finally" -- )
  WORD COUNT 0 ARG  WORD COUNT 1 ARG  WORD COUNT 2 ARG  WORD COUNT 3 ARG
  GEN{ S" : {0} ['] {1} CATCH ?DUP IF {2} THEN {3} ;" +TEMPLATE GEN-EVAL ;

: CHECK ( n -- n*n )  SAY" checking"  DUP 0= IF 42 THROW THEN  DUP * ;
: RISKY  SAY" trying"  5 CHECK . CR  0 CHECK . CR  SAY" not reached" ;
: REPORT ( err -- )  ." caught error " . CR ;
: CLEANUP  SAY" cleanup runs either way" ;
TRY: ATTEMPT RISKY REPORT CLEANUP
```

`EXPAND TRY: ATTEMPT RISKY REPORT CLEANUP` prints
`| : ATTEMPT ['] RISKY CATCH ?DUP IF REPORT THEN CLEANUP ;`. The output is
the same as the 2D version's. `THROW` needs no macro: it is a word.

### Compared

Both are **template macros**: four names in, one definition out, from the
same one-line template. A `block` slot now takes rows of
data (`Examples!`, docs/macros-user-guide.md 4.7), but not yet a block of
code to run, as `try { … }` does, so the parts are named verbs.

---

## 7. Factorial and Fibonacci tables, computed while compiling

**Rust:** `const FACT10: u64 = factorial(10);` with a `const fn`, or a
`build.rs` that writes a table. The work is done when the program is
built, not when it runs.

### 2D

The functions are ordinary verbs:

```
                                          ╭
                                          ┊ 1 ⟶
     ▪ Factorial ⎛nːℤ⎠ ───‣ ⎛fːℤ⎠  ⟵      ┊ loop i over 1‥n    iff n is not negative
                                          ┊    i ❪×❫⟶
                                          ╰
                                          ╭
                                          ┊ a , b ⟵ 0 , 1
     ▪ Fib ⎛nːℤ⎠ ───‣ ⎛fːℤ⎠  ⟵            ┊ loop n times
                                          ┊    a , b ⟵ b , a ❪+❫ b
                                          ┊ a ⟶
                                          ╰
```

One macro, `Table!`, makes a constant for each n, for **any** verb:

```
                                                       ╭
     ▪ Table! ⎛nameːname  fːverb  nsːℤ…⎠ ───‣ ⎛code⎠ ⟵ ┊ for each n in ns
                                                       ┊    ⌜ ▪ {name}{n} ⎛⎠ ───‣ ⎛vːℤ⎠ ⟵ forth ⟦ [ {n} {f} ] LITERAL ⟧ ⌟ ⟶
                                                       ╰
     Table! fact Factorial 5 10
     Table! fib Fib 10 30
```

Expanded:

```
     ▪ fact5 ⎛⎠ ───‣ ⎛vːℤ⎠ ⟵ forth ⟦ [ 5 Factorial ] LITERAL ⟧
     ▪ fact10 ⎛⎠ ───‣ ⎛vːℤ⎠ ⟵ forth ⟦ [ 10 Factorial ] LITERAL ⟧
     ▪ fib10 ⎛⎠ ───‣ ⎛vːℤ⎠ ⟵ forth ⟦ [ 10 Fib ] LITERAL ⟧
     ▪ fib30 ⎛⎠ ───‣ ⎛vːℤ⎠ ⟵ forth ⟦ [ 30 Fib ] LITERAL ⟧
```

How the value gets computed while compiling:

```
 compiling fib30:   ... [ 30 Fib ] LITERAL ...
                        |          |
                        |          +-- compile the number on the stack as a constant
                        +-- [ stop compiling: run "30 Fib" now (832040), then ] resume
 compiled:          : fib30 ... LIT 832040 ... ;      (SEE fib30 shows it)
```

`fact10()` prints 3628800 and `fib30()` prints 832040. Neither runs a
loop when it is called.

### Forth

```forth
: FACTORIAL ( n -- n! )  1 SWAP 1+ 1 ?DO I * LOOP ;
: FIB ( n -- fib )  0 1 ROT 0 ?DO SWAP OVER + LOOP DROP ;
: TABLE: ( "name" "verb" "n..." -- )  WORD COUNT 0 ARG  WORD COUNT 1 ARG
  BEGIN WORD DUP C@ WHILE  COUNT 2 ARG
    GEN{ S" : {0}{2} [ {2} {1} ] LITERAL ;" +TEMPLATE GEN-EVAL
  REPEAT DROP ;
TABLE: FACT FACTORIAL 5 10
TABLE: FIB FIB 10 30
```

`EXPAND TABLE: FACT FACTORIAL 5 10`:

```
| : FACT5 [ 5 FACTORIAL ] LITERAL ;
| : FACT10 [ 10 FACTORIAL ] LITERAL ;
```

### Compared

The same trick, `[ … ] LITERAL`, in both. The macro doesn't compute
anything itself: it writes code that the compiler runs while compiling.
`for each n in ns` in 2D is `BEGIN WORD … WHILE … REPEAT` in Forth.

---

## 8. A border of asterisks

```
*******************
* Hello, Forthlet *
*******************
```

### 2D: a verb, not a macro

```
     ▪ text ───‣ ⎛addr len⎠
     ▪ Boxed ⎛sːtext⎠ ───‣ ⎛⎠ ⟵ forth ⟦ DUP 4 + >R  R@ 0 ?DO 42 EMIT LOOP CR  ." * " TYPE ."  *" CR  R> 0 ?DO 42 EMIT LOOP CR ⟧
Boxed("Hello, Forthlet")
```

The border's width depends on the text's length. A function is the right
tool when the text is only known at run time. For a text fixed in the
source, a 2D macro can count it while expanding with `{length of t}`
and leave the repeating to the code it writes:

```
                                                    ╭
                                                    ┊ ⌜ gen do "[ {length of t} 4 + ] LITERAL 0 DO 42 EMIT LOOP CR" end ⌟ ⟶
     ▪ Boxed! ⎛tːtext⎠ ───‣ ⎛code⎠ ⟵                ┊ ⌜ gen do "."" * {t} *"" CR" end ⌟ ⟶
                                                    ┊ ⌜ gen do "[ {length of t} 4 + ] LITERAL 0 DO 42 EMIT LOOP CR" end ⌟ ⟶
                                                    ╰
```

A call on a rail, `┊ Boxed! "Hello, Forthlet"`, prints the same box.

### Forth: a macro that works out the border while compiling

```forth
: STARS ( n -- )  0 ?DO [CHAR] * +GEN-C LOOP ;
: BOXED" ( "text<quote>" -- )  (S"-NOW) 0 ARG
  GEN{ S" ." +GEN +GEN-Q +GEN-BL 0 ARG@ NIP 4 + STARS +GEN-Q S"  CR " +GEN
  S" ." +GEN +GEN-Q S"  * {0} *" +TEMPLATE +GEN-Q S"  CR " +GEN
  S" ." +GEN +GEN-Q +GEN-BL 0 ARG@ NIP 4 + STARS +GEN-Q S"  CR" +GEN GEN-EVAL ; IMMEDIATE
```

`EXPAND BOXED" Hello"`:

```
| ." *********" CR ." * Hello *" CR ." *********" CR
```

The macro counts the text (`0 ARG@ NIP`) and writes three fixed strings,
so the compiled word only prints. A Forth macro is a program, so it can
compute while expanding. A 2D template can't yet.

---

## 9. include_str! and include_bytes!

**Rust:** `include_str!("motd.txt")` reads the file when the program is
built and stores its text in the program.

### Forth

```forth
: INCLUDE-STR: ( "name" "path" -- )
  CREATE  WORD COUNT R/O OPEN-FILE IF DROP 0 , ." cannot open the file" CR EXIT THEN >R
  HOST-BUF HOST-MAX R@ READ-FILE  R> CLOSE-FILE DROP
  IF DROP 0 , ." cannot read the file" CR EXIT THEN
  DUP ,  HOST-BUF HERE @ ROT DUP ALLOT CMOVE
  DOES> ( -- addr u )  DUP CELL+ SWAP @ ;

INCLUDE-STR: MOTD motd.txt
MOTD TYPE
```

```
 INCLUDE-STR: MOTD motd.txt      (runs while compiling)
   CREATE MOTD
   read motd.txt into HOST-BUF          dictionary, after MOTD's header:
   copy it into the dictionary  ------> +-----+--------------------+
                                        | len | the file's bytes   |
                                        +-----+--------------------+
 MOTD  (when it runs: DOES>)  --------> ( addr len ) of those bytes
```

The text is stored with the program, and the file isn't read again.
`include_bytes!` is the same: the bytes are stored either way.

### 2D: a later step

A 2D macro would need to read the file *while expanding*. That is
"host calls during expansion", planned for a later step, behind the same
`--allow` gate as other host calls. Until then, use the Forth word
from a Forth line in the same session.

---

## 10. Anaphoric macros: aif, awhen, awhile

**Not Rust; Lisp.** In Paul Graham's *On Lisp*, `(aif (find x xs) (print
it))` binds `it` to the value it tested, so the body can use it without
naming it. Rust's `if let Some(it) = …` and `while let Some(it) = …` do
the same job with an explicit name. An anaphoric macro **captures a name
on purpose**: the opposite of hygiene (`x·1`), which keeps a macro's
names away from yours.

Files: [examples/macro-anaphors.flt](../examples/macro-anaphors.flt) and
[examples/macro-anaphors.fth](../examples/macro-anaphors.fth).

### 2D: the call opens a loop, and your rows below are its body

A 2D macro can't take a block of code as an argument yet (a `block`
slot takes rows of data, not code to run). But its call can be the **opening row** of a
structure, and the rows indented under the call become the body. A C
macro such as `#define forever for(;;)` works the same way.

```
                                          ╭
                                          ┊ ⌜ it ⟵ 0 ⌟ ⟶
     ▪ Awhile! ⎛exprːtext⎠ ───‣ ⎛code⎠ ⟵  ┊ ⌜ loop while forth ⟦ {expr} DUP {it!} ⟧ ≠ 0 ⌟ ⟶
                                          ╰
                                          ╭
                                          ┊ ⌜ it ⟵ 0 ⌟ ⟶
     ▪ Aif! ⎛exprːtext⎠ ───‣ ⎛code⎠ ⟵     ┊ ⌜ it·once ⟵ 1 ⌟ ⟶
                                          ┊ ⌜ loop while forth ⟦ {it·once} IF {expr} ELSE 0 THEN DUP {it!} 0 {it·once!} ⟧ ≠ 0 ⌟ ⟶
                                          ╰
```

- **The expression** is Forth text (a `text` slot), and may use the
  verb's slots: `"{n} 2/ DUP {n!}"`. The macro pastes it in unread, so
  its `{n}` is left for the generated code.
- **`it`** is a local of the verb the call is in. `it ⟵ 0` creates it,
  and `{it!}` stores the tested value each time round.
- **`Aif!`** is a loop that runs at most once. `it·once` turns it off
  after the first test. The `·` keeps that name away from yours, as
  hygiene does, while `it` is shared on purpose.
- **`awhen`** is `aif` with no else: in 2D, `Aif!` is both. An else
  branch needs a second block of code, a later step.

**In use:**

```
                                          ╭
                                          ┊ 0 ⟶
     ▪ Halves ⎛nːℤ⎠ ───‣ ⎛cːℤ⎠  ⟵         ┊ Awhile! "{n} 2/ DUP {n!}"
                                          ┊    gen do "{it} . " end
                                          ┊    1 ❪+❫⟶
                                          ╰
                                          ╭
     ▪ Leftover ⎛nːℤ  dːℤ⎠ ───‣ ⎛⎠  ⟵     ┊ Aif! "{n} {d} MOD"
                                          ┊    gen do "."" leftover "" {it} . CR" end
                                          ╰
```

**Expanded.** The call on the anchor row makes two rows: the first keeps
the anchor, and the second keeps only the rail. The body rows stay
below, now inside the loop:

```
     ▪ Halves ⎛nːℤ⎠ ───‣ ⎛cːℤ⎠  ⟵         ┊ it ⟵ 0
                                          ┊ loop while forth ⟦ {n} 2/ DUP {n!} DUP {it!} ⟧ ≠ 0
                                          ┊    gen do "{it} . " end
                                          ┊    1 ❪+❫⟶

     ▪ Leftover ⎛nːℤ  dːℤ⎠ ───‣ ⎛⎠  ⟵     ┊ it ⟵ 0
                                          ┊ it·once ⟵ 1
                                          ┊ loop while forth ⟦ {it·once} IF {n} {d} MOD ELSE 0 THEN DUP {it!} 0 {it·once!} ⟧ ≠ 0
                                          ┊    gen do "."" leftover "" {it} . CR" end
```

**Lowered** (Halves):

```
  0 1 SLOT!                                                   it ⟵ 0
  BEGIN … 0 SLOT 2/ DUP 0 SLOT! DUP 1 SLOT! … 0 = 0= WHILE    loop while …
    … 1 SLOT . …                                              {it} .
    1 +
  REPEAT
```

**Output:** `Halves(100)` prints `50 25 12 6 3 1` and gives 6.
`Leftover(17, 5)` prints `leftover 2`. `Leftover(15, 5)` prints nothing.

### Forth: compile the code directly, with POSTPONE

```forth
VARIABLE (IT)
: IT ( -- x )  (IT) @ ;
: AIF ( x -- )  POSTPONE DUP POSTPONE (IT) POSTPONE ! POSTPONE IF ; IMMEDIATE
: AWHILE ( x -- )  POSTPONE DUP POSTPONE (IT) POSTPONE ! POSTPONE WHILE ; IMMEDIATE

: HALVES ( n -- c )  0 SWAP  BEGIN 2/ DUP AWHILE  IT .  SWAP 1+ SWAP  REPEAT DROP ;
: LEFTOVER ( n d -- )  MOD AIF ." leftover " IT . CR ELSE ." none" CR THEN ;
```

These macros write no text. `POSTPONE DUP` compiles `DUP` into the
definition being compiled, and `POSTPONE IF` runs `IF`'s own compiling
action, so `AIF` is `IF` with "save the value in IT" in front:

```
 source:    MOD AIF ." leftover " IT . CR ELSE ." none" CR THEN
 SEE:       MOD DUP (IT) ! 0BRANCH 45 S" leftover " TYPE IT . CR BRANCH 24 S" none" TYPE CR
                ^^^^^^^^^^^^^^^^^^^^ what AIF compiled
```

Forth gets an `ELSE` for free, because `AIF` ends in a real `IF`.
Output: `50 25 12 6 3 1 6`, `leftover 2`, `none`.

### Compared

| | 2D `Aif!`, `Awhile!` | Forth `AIF`, `AWHILE` |
|---|---|---|
| How | writes rows: `it ⟵ 0`, `loop while …` | compiles code: `POSTPONE` |
| The body | the rows indented under the call | the words up to `THEN` / `REPEAT` |
| `it` | a local of the verb | one global variable |
| Else | not yet | yes, `ELSE` |
| Nesting | an inner one reuses the same `it` | the same |

Lisp's anaphors have the same nesting rule: an inner `aif` hides the
outer `it`.

---

## Can macros do Factorial, Fibonacci, or a border?

Yes, but most of the time you want a **verb** (a function), and a
macro only when something should happen **before the program runs**:

| You want | Use | Example |
|---|---|---|
| compute n! for an n known at run time | a verb | `Factorial(n)` |
| a value computed once, while compiling | a macro writing `[ … ] LITERAL` | `Table! fact Factorial 10` |
| the same shape of code for many names | a macro with `for each` | `Fields!`, `Table!`, `Dbg!` |
| code that knows a variable's **name** | a macro | `Dbg!`, `Assert!` |
| new control structure | a macro | `Try!` |
| print a border around any text | a verb | `Boxed("…")` |
| a border fixed in the source, worked out while compiling | a macro that computes (Forth `BOXED"`, or 2D with `{length of t}`) | `BOXED" Hello"` |

---

## The two kinds compared

| | 2D macro | Forth macro |
|---|---|---|
| Defined as | `▪ Name! ⎛slots⎠ ───‣ ⎛code⎠ ⟵ body` | `: NAME … ;` (`IMMEDIATE` to work inside definitions) |
| Arguments | checked against slot kinds (`name`, `verb`, `ℤ`, `text`, `…`) | whatever the word reads; not checked |
| Template | a quote `⌜ … ⌟` (one row), or a rectangle `⌜ … ⌟` | a string, `S" … {0} …"` |
| Holes | named: `{v}`, `{msg}`; `{{v}}` writes `{v}` | numbered: `{0}` … `{9}` |
| Repetition | `for each v , i in vars` | Forth loops |
| Computation while expanding | `{count of xs}`, `{length of x}`; the code it writes can compute while compiling (`[ … ] LITERAL`) | any Forth |
| Makes | 2D rows: definitions, or statements inside a rail | Forth text |
| Hygiene | loop variables renamed (`x·1`) | none |
| Errors | name the quote's position and the call | Forth's own |
| See the expansion | `Expand! Dbg! a b`, `forthlet --stages` | `EXPAND DBG A`, `1 SHOW-GEN !` |

---

## Pitfalls

- **A call is a row of its own**: the first thing on a row, or the first
  thing after a rail `┊`. Nothing may follow its arguments on that row,
  including a guard such as `iff n = 0`. Put the test in the generated
  code instead, as `Check` does.
- **Quotes in a `gen do` string** are doubled: `"."" done"" CR"` is
  `." done" CR`.
- **`{v}` or `{{v}}`**: `{v}` is filled by the macro. `{{v}}` writes
  `{v}` into the generated code, where it means "the value of slot v".
- **Gen blocks next to each other** are separate statements. Only blocks
  tagged for a host (`gen new do`) sit beside a plain `gen do` as one
  choice (docs/language-reference.md, Inline Forth).
- **A quote** ends with `⌟`, its bottom-right corner (type `:q)`), on
  one row or several. `⌝`, the top-right corner, is an error.
- **`EXPAND`** in Forth expects the macro's name next: write
  `EXPAND TABLE: …`, not `EXPAND 5 …`. Show a macro that takes a number
  from the stack with `1 SHOW-GEN !` instead.
