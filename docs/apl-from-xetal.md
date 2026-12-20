# Valence and axes for Forthlet's APL, with ideas from X_eTaL

[implement-apl.md](implement-apl.md) plans the next layer of the mini
APL in [`examples/early-apl-subset.flt`](../examples/early-apl-subset.flt). Several of its open
problems come from one clash: **APL decides how many arguments a
function takes, and which axis it works on, from how the line is
written; Forth's stack can't show either.** This document looks at how
[X_eTaL](https://github.com/softwarewrighter/X_eTaL), an experimental
statically typed APL-family language by the same author, settles these
questions, and proposes how each idea could be expressed in Forthlet.

It is a design note. What could be built as a library is now built:
[`examples/apl.flt`](../examples/apl.flt) on `forth/lib/apl.fth`, listed in
section 7 of implement-apl.md, with what still needs the compiler. The
prototype of section 9 is [`examples/apl360.fth`](../examples/apl360.fth). The X_eTaL rules are
cited by their numbers in X_eTaL's `docs/lang-choices.md` (F
functions, L lambdas, A arrays and axes, D decorations, TR trains); the
explanations are in its `docs/all-about-functions.md` and
`docs/several-arguments.md`.

## Contents

1. [The limitations, as documented and as observed](#1-the-limitations-as-documented-and-as-observed)
2. [How X_eTaL answers them](#2-how-x_etal-answers-them)
3. [Forthlet already has the key piece: the registry](#3-forthlet-already-has-the-key-piece-the-registry)
4. [Proposals: valence](#4-proposals-valence)
5. [Proposals: axes, defaults and explicit specifiers](#5-proposals-axes-defaults-and-explicit-specifiers)
6. [Proposals: the remaining limits](#6-proposals-the-remaining-limits)
7. [Calls with zero, one, two or more arguments](#7-calls-with-zero-one-two-or-more-arguments)
8. [Partial application and composition](#8-partial-application-and-composition)
9. [A historical APL inside Forthlet](#9-a-historical-apl-inside-forthlet)
10. [What not to borrow](#10-what-not-to-borrow)
11. [One expression, four ways](#11-one-expression-four-ways)
12. [Changes to the plan in implement-apl.md](#12-changes-to-the-plan-in-implement-aplmd)

---

## 1. The limitations, as documented and as observed

From implement-apl.md sections 2.3, 3.4 and 3.5, each checked against
the current build (`forthlet -e 'INCLUDE tuplet.fth' -e 'FLT
examples/early-apl-subset.flt TUPLET'`; the file was then `examples/apl.flt`):

| # | Limitation | Seen as |
|---|---|---|
| V1 | **Monadic or dyadic?** Forth can't tell from the stack whether a word was given one argument or two, so `⍴`, `⌽`, `⍳`, `↑` and `,` each need two names, with no rule yet for naming them. | `⌽` silently takes whatever cell is below the array as its amount |
| V2 | **Niladic is invisible.** A Forth word with `( -- x )` runs when it is mentioned. Nothing separates "call it" from "pass it", and a niladic word that depends on hidden state (`NEWARR`'s ring, an index origin) looks like a constant. | `NEXT#` decides which array an expression gets back |
| V3 | **A number and an array look alike.** An array is an address, so both are one cell. | `5 ⍳ 3 ⍳ +/ . .` prints `6 668719`: the second number is an array's address |
| V4 | **Operators take registered verbs only.** `+` works as `opːverb`; `×` and `MAX` had to be wrapped as `Times` and `Max`. | |
| V5 | **APL names are Forth-only.** A Tuplet verb can't be named `+/`. | |
| V6 | **A shape is several numbers.** Hence the proposed `V[ … ]`. | |
| V7 | **Reduce and scan go left to right.** | `Reduce! Diff -` then `3 ⍳ Diff .` gives `-4`; APL's `-/⍳3` is `2` |
| V8 | **No nested calls in Tuplet syntax.** | `Sum(Iota(5))` is `PERR CALL 1:5` |
| A1 | **Axes double the vocabulary.** The plan adds `Reduce1!`, `Scan1!` and `⊖` beside `Reduce!`, `Scan!` and `⌽`. With V1 that is up to four names per APL glyph. | |
| A2 | **No explicit axis.** APL's `f[k]` has no Forthlet spelling, and the obvious one, a subscript, is taken: in Forthlet `₂` already counts outputs (`÷₂`, `DivMod₂`, `coord₂`). | |

## 2. How X_eTaL answers them

X_eTaL is an APL-family language with ASCII source, static types and a
typeset view. Its relevant decisions:

**Valence.**
- **One arity per function (F1).** "There is no ambivalence: each
  function has exactly one arity." Monadic meanings get their own
  names: negate is `n_eg`, reverse is `r_ev`, rotate is `o_-`. A
  symbol (`+ - * /`) is always dyadic, so `- 3` is refused
  (`symbol-needs-left`) instead of guessed.
- **Tokens decide grouping, types decide fit.** A line is grouped from
  how its tokens look, without knowing any definition. Whether a
  function got the right number of arguments is a type error at a
  place, never a different reading.
- **Niladic means "takes nothing", said out loud (L6).** A function
  that needs nothing takes the unit value `@`: `u:n_ow! := { @ -> … }`
  is called `u:n_ow! @`. A trailing `!` marks an effect.
- **Functions are passed by quoting (F4).** `'+`, `'r_ev`,
  `'u:s_quare`, a lambda, or a train. Symbols and named functions
  are passed the same way, and higher-order functions are ordinary
  functions: function on the left, data on the right, `'+ r_/ 1 2 3`.
- **Names carry their class (N2, N3).** An underlined letter marks a
  function (`r_ev`), a trailing `?` a predicate, `<` a macro, `!` an
  effect; derived-looking names such as `r_/` and `s_\` are legal.
- **Strands are one value (F1).** `1 2 3` is one array, never three
  arguments.
- **Settings left, data right.** `2 3 r_eshape v`; three or more
  values go in a tuple (`several-arguments.md`).
- **Types separate scalars from arrays,** so scalar extension is
  decided statically.
- **Reduce is a right fold,** as APL's is.
- **Trains (TR1–TR6).** `[F G H] x` is `(F x) G (H x)`, `[F G] x` is
  `F (G x)`, and `[F] x` is `x F x` (one element: selfie, or commute
  when dyadic).

**Axes.**
- **Leading axis by default (A1).** Every axis-taking function works
  on the first axis, as in J and BQN, not APL's last.
- **One rule for an explicit axis (A6).** `f_k X` moves axis k to the
  front, applies f (which works on the leading axis) and moves the axis
  back. It works for built-ins and user functions alike
  (`u:n_ormalize_2 M`), so no function is written twice for two axes.
- **On a dyadic function, the axis names the data argument's axis**,
  the right one, since control arguments sit on the left (A6).
- **Several axes, several amounts (A4).** `-1 0 1 o_-_12 B` on an n×m
  board gives every combination, shape 3 3 n m: Life's eight
  neighbours (and the cell itself) in one expression.
- **A negative axis counts from the end** (A10: `-1` means the major
  cells).
- **The index origin is 1, and fixed (A5).** Indices (`r_ange`) and
  offsets (`o_ffsets`) are different functions, and nothing global can
  change what an axis number or an index means.
- **Indexing fails, never guesses (A11, A12).** Building an array may
  pad with fill; reading a missing element is an error.

## 3. Forthlet already has the key piece: the registry

X_eTaL can afford "one arity per name, checked" because its checker
knows every function's type. Forthlet's Forth can't know that from the
stack, but **Forthlet's registry already records every verb's inputs
and outputs** (`MINT name in out` in `src/registry.fth`), and the
Tuplet call checker uses it:

```
Rotate(2)        error: arity mismatch: Rotate expects 2 inputs, got 1
```

So Forthlet has two surfaces with different powers:

| | Tuplet call syntax: `Rotate(2, a)` | Postfix Forth: `2 a ⌽` |
|---|---|---|
| Argument count | **visible in the tokens**, checked against the registry | invisible: the word takes what is on the stack |
| Which verb | resolvable at compile time | fixed by the word's name |
| Where checks happen | before anything runs | only in run-time contracts (`GEN( … )GEN`) |

X_eTaL's principle, "grouping comes from the tokens alone; never
guess", maps onto this directly. **In Tuplet syntax the argument count
is written down, so it may choose between meanings. In postfix Forth
it is not, so each word must have exactly one meaning.** Most of the
proposals below follow from that split.

## 4. Proposals: valence

### 4.1 One arity per verb, always (F1)

Every registry entry has one fixed input count. There are no ambivalent
verbs, at either surface. The monadic and dyadic meanings of an APL
glyph are two verbs with two names:

| APL glyph | Monadic verb | Dyadic verb |
|---|---|---|
| `⍴` | `Shape ⎛aːℤ…⎠ ───‣ ⎛sːℤ…⎠` | `Reshape ⎛sːℤ…  aːℤ…⎠ ───‣ ⎛bːℤ…⎠` |
| `⍳` | `Iota` (exists) | `IndexOf` |
| `⌽` | `Reverse` | `Rotate` (exists) |
| `,` | `Ravel` | `Catenate` |
| `↑` | `First` | `Take` |
| `-` | `Negate` | `Minus` |
| `≢` | `Tally` | `NotMatch` |

(`ℤ…` for an array is proposed in 6.1.)

### 4.2 A glyph may name both, only where the count is written

Implement-apl.md proposes a suffix (`⍴?`) for the monadic form. X_eTaL
reserves `?` for predicates, and in Forthlet too `⍴?` reads as "has a
shape?". Instead:

- **In Tuplet syntax, a glyph is a valence family.** `⍴(a)` resolves to
  `Shape` and `⍴(s, a)` to `Reshape`, at compile time, from the number
  of arguments written in the call. This is not guessing: the count is
  in the tokens, exactly as X_eTaL requires. The registry holds the
  family as one entry pointing at two verbs, minted by a small macro:

  ```
       Valence! ⍴ Shape Reshape
       Valence! ⌽ Reverse Rotate
       Valence! ⍳ Iota IndexOf
  ```

  The macro checks its arguments against the registry: the first verb
  must take one input and the second two. A call with any other count
  is an arity error that names both meanings
  (`⍴ takes 1 input (Shape) or 2 (Reshape), got 3`).
- **In postfix Forth, a glyph has one meaning,** fixed by one rule
  stated once: **the bare glyph is the dyadic verb, as X_eTaL's
  symbols are always dyadic; the monadic verb goes by its name.** So
  `2 a ⌽` rotates and `a Reverse` reverses. The one exception worth
  keeping is `⍳`, because `5 ⍳` is how every APL demo starts and the
  dyadic `⍳` (index-of) is rare: the Forth alias `⍳` stays monadic
  `Iota`, and index-of is `IndexOf`. The exception goes in a table in
  the docs, and the Valence! entry records which member the bare Forth
  alias is.

Section 7.2 replaces `Valence!` with something simpler: minting the
same name with a different number of inputs adds a member to its
family, and section 7 works out empty slots, defaults and
variable-length calls.

This needs two things the lexer doesn't do yet: APL glyphs as name
tokens (V5, 6.3), and nested calls in Tuplet syntax (V8), without
which `⍴(V[2 3], ⍳(6))` can't be written.

### 4.3 Niladic: explicit call, explicit reference, visible effects (L6, F4)

A Forth word `( -- x )` is niladic already; what is missing is the
difference between calling it and naming it.

- **In Tuplet syntax a niladic call is written with empty parentheses,
  `Now()`.** That is Forthlet's spelling of X_eTaL's `u:n_ow! @`: a
  call with no arguments, visible as a call. A bare name in a call
  argument is a reference, which the checker accepts only where a slot
  takes a verb (6.2). The registry already knows the count is 0, so
  `Now(3)` is an arity error.
- **Effects are a registry flag, not a name suffix.** X_eTaL marks
  them with `!`, but in Forthlet `!` already marks a macro (`Enum!`).
  The registry already marks trusted host code `host`; add `effect`
  for verbs that print or change state (`Show`, `NEWARR`), shown by
  `.REGISTRY` and `MACROS`. A macro may then refuse an effectful verb
  where it would be run once per element (`Each! Squares Show` is
  almost certainly a mistake).
- **No hidden niladic state that changes meaning.** APL's `⎕IO` is a
  niladic value that silently changes every index. Follow X_eTaL A5:
  the origin is 1, fixed, as `Iota` already returns `1 … n`. Add
  `Offsets` (`0 … n-1`) as its own verb rather than a global setting.
  `⎕` stays as `Show` (APL's `⎕←` prints), flagged as an effect.

## 5. Proposals: axes, defaults and explicit specifiers

### 5.1 The default: the leading axis (A1)

Implement-apl.md section 3.5 follows APL: `+/` on the last axis, and
`Reduce1!`, `Scan1!` and `⊖` for the first. X_eTaL's answer is fewer
names: **every axis-taking verb works on the leading axis, and any
other axis is asked for explicitly.**

Why it suits Forthlet:

- **One loop per verb.** With row-major storage, the leading axis
  splits an array into its major cells, each a contiguous block of
  `COUNT# / d0` cells. A leading-axis reduce is "fold the blocks with
  the operator, element by element": the macros write that one loop.
- **Rank 1 is unchanged.** For a vector, the first axis is the only
  one, so `5 ⍳ +/ .` still prints 15 and every current example still
  works.
- **It halves the vocabulary (A1 in section 1).** No `Reduce1!`,
  `Scan1!`, `⊖`, `⌿` or `⍀` as separate verbs.

APL readers still expect `+/` to give row sums. The glyph aliases can
keep APL's meaning by being **explicit-axis spellings** (5.2) rather
than separate verbs: `⌿` is `Sum[1]` and `/` is `Sum[-1]`. The verbs
have one default; the glyphs say which axis they mean.

### 5.2 The explicit specifier: `Verb[k]`

A subscript can't be used: Forthlet's subscripts count outputs
(`÷₂`, `DivMod₂`), and `⟦ ⟧` is inline Forth. APL's own bracket axis
is free in Tuplet and reads naturally to the intended audience:

| Written | Means |
|---|---|
| `Sum(m)` | the leading axis (axis 1): column sums of a matrix |
| `Sum[2](m)` | axis 2: row sums of a matrix |
| `Sum[-1](m)` | the last axis, whatever the rank (A10) |
| `Rotate[2](1, m)` | rotate along axis 2 of the data (A6: on a dyadic verb, the axis is the data argument's) |
| `Rotate[1 2](V[-1 0 1], b)` | every combination of amounts on axes 1 and 2: shape 3 3 n m (A4) |

The rules, after X_eTaL:

- **Axes count from 1,** like indices, and the origin is fixed (4.3).
  A negative axis counts from the end.
- **One meaning for `[k]` on every verb (A6):** move axis k to the
  front, apply the verb, move the result's axis back. A verb written
  for the leading axis gets every axis for free, user verbs included.
- **Checked against the registry.** Only verbs whose entries say they
  take an axis accept `[k]`. Element-wise verbs (`Each!` results,
  `Zip!` results) and verbs with no array input (`Iota`, `Show`) refuse
  it at compile time: `error: Iota takes no axis`. An axis beyond the
  argument's rank is a run-time `AXIS ERROR` (APL's name), never a
  silent wrap. This is X_eTaL's "fail, never guess" (A12).

### 5.3 Lowering: a literal axis specialises, a computed one dispatches

This is where Forthlet's compile-time macros earn their keep:

- **`Sum[2](m)` with a literal axis** lowers to a specialised word. The
  `Reduce!` macro has the operator inlined already; with a literal
  axis it can also inline the stride and the outer loop count, and
  mint `Sum[2]` on first use (a memoised mint, like `x·3` hygiene
  names). In plain Forth, `Sum[2]` is an ordinary word name (Forth
  names may contain brackets), so the same word works postfix:
  `m Sum[2] ⎕`.
- **A computed axis** goes through one generic Forth word, written
  once in `forth/lib/apl.fth`:

  ```forth
  \ apply the leading-axis verb xt along axis k of a
  : AXIS ( a k xt -- r )
    >R  OVER RANK AXIS-NORM      ( a k' )   \ negative k counts from the end; AXIS ERROR if out of range
    TUCK TO-FRONT                ( k' a' )  \ axis k' becomes axis 1
    R> EXECUTE                   ( k' r )
    SWAP FROM-FRONT ;            ( r )      \ put the axis back, if the verb kept it
  ```

  `TO-FRONT` is a transpose that brings axis k first (a copy now; an
  index view later, as A6 allows). `FROM-FRONT` puts the result's
  axis back when the result kept it (scan, rotate) and does nothing
  when the verb removed it (reduce).

So implement-apl.md's `AXIS-LOOP ( a k xt -- )` becomes the slow,
general path, and the macros keep generating only the leading-axis
loop. The order of arguments, data deepest and the axis next to the
verb, follows the Tuplet call `Sum[2](m)`: the axis travels with the
verb, not with the data.

### 5.4 Multiple axes and amounts: Life the APL way (A4)

X_eTaL's `-1 0 1 o_-_12 B` is the neighbour trick in one expression:
rotate a board by every combination of −1, 0 and 1 on both axes, then
sum the nine boards. With `Rotate[1 2]` and a leading-axis `Reduce!`
used twice, Forthlet's APL-style Life becomes:

```
neighbours ⟵ Sum(Sum(Rotate[1 2](V[-1 0 1], board)))
```

The two leading-axis sums collapse the 3 × 3 combination axes and
leave an n × m count. That is the comparison implement-apl.md 4.2 asks
for: the same rule as `examples/life.flt`, which draws the neighbours
with `Stencil!` instead.

## 6. Proposals: the remaining limits

### 6.1 Scalars and arrays: a type in the signature (V3)

X_eTaL tells scalars from arrays by type. Forthlet's checker counts
cells, not types, but its signatures already carry a type per slot.
Add one: **`ℤ…` is an array of integers** (an address), using the
`…` that macro slots already use for lists (`namesːname…`).

- **Tuplet calls are checked:** passing `5` where `aːℤ…` is expected
  is a compile-time error when the argument is a literal or a verb
  result whose signature says `ℤ`.
- **`Zip!` extends scalars at compile time:** when `Plus ⎛aːℤ…
  bːℤ…⎠` is called with a `ℤ` argument, the call lowers to the
  scalar-extended loop. No run-time guess, and no `S` box needed in
  Tuplet syntax. Postfix Forth keeps the explicit `S` from
  implement-apl.md, since there the types are invisible.
- **Arrays carry a tag:** one header cell with a magic value, checked
  by `RANK`. A number used as an array then fails with `DOMAIN ERROR`
  instead of reading memory, which turns `6 668719` into an error.

### 6.2 Operators take any function (V4, F4)

X_eTaL quotes symbols and named functions alike (`'+`, `'m_ax`). In
Forthlet, ship a small prelude (`lib/apl/scalar.flt`) that mints
registry entries for Forth's dyadic scalar words under their APL
glyphs: `× ÷ ⌈ ⌊ − = < ≤ > ≥ ≠ ∧ ∨`, each one line:

```
     ▪ ⌈ ⎛aːℤ  bːℤ⎠ ───‣ ⎛cːℤ⎠ ⟵ forth ⟦ MAX ⟧
```

Then `Reduce! Biggest ⌈` works without a `Max` wrapper. A `verb` slot
still accepts only registered verbs: the fix is to register the
words, not to let the macro guess a stack effect.

### 6.3 APL names as Tuplet names, and derived functions (V5)

X_eTaL allows a trailing operator character on a function name
(`r_/`, `s_\`). Two steps for Forthlet:

1. **The lexer accepts APL glyphs as name characters,** so `⍴`, `⌈`
   and `+/` can be minted and called in Tuplet syntax.
2. **An operator glyph after a verb is a derived function,** minted on
   first use: `+/` lowers to `Reduce! +/ +`, `⌈\` to `Scan! ⌈\ ⌈`,
   `×¨` to `Each! ×¨ ×`. The derived verb is minted once and then
   found in the registry like any other verb. This replaces the list
   of `Reduce! Sum +` lines with the APL spelling itself, keeps the
   operator inlined, and keeps the result checkable (`+/(1, 2)` is an
   arity error).

### 6.4 Strands for shapes and data (V6)

X_eTaL reads numbers side by side as one array. In Tuplet call syntax,
arguments are separated by commas, so a run of numbers inside one
argument can be read as a strand, from the tokens alone:
`Reshape(2 3, a)` lowers `2 3` to `V[ 2 3 ]`. Postfix Forth keeps
`V[ … ]`, where blanks already separate words.

### 6.5 Right-to-left reduce and scan (V7)

X_eTaL's `r_/` is a right fold, as APL's is. Fix `Reduce!` and `Scan!`
to fold from the end now, before more verbs depend on the left fold:
`-/⍳3` should be 2.

### 6.6 Trains as macros (TR1–TR6)

Trains are point-free composition, which Forth already writes with
`DUP` and `SWAP`. Each train shape is a three-line macro whose output
is plain Forth, with the parts' arities checked against the registry:

| Train | X_eTaL | Forthlet macro | Lowered Forth |
|---|---|---|---|
| fork | `[F G H] x` | `Fork! Avg +/ ÷ Tally` | `: Avg DUP +/ SWAP Tally ÷ ;` |
| atop | `[F G] x` | `Atop! SumSq +/ ×¨` | `: SumSq ×¨ +/ ;` |
| selfie | `[F] x` | `Selfie! Square ×` | `: Square DUP × ;` |
| commute | `x [F] y` | `Commute! Into ÷` | `: Into SWAP ÷ ;` |

The fork's lowering runs today with the existing verbs: `: AVG DUP Sum
SWAP LEN / ;` then `10 ⍳ AVG .` prints `5`. The macro's job is to
check that F and H take one input and G two, and to mint a verb with a
signature.

## 7. Calls with zero, one, two or more arguments

Section 4 gives each verb one arity and lets a glyph name two verbs in
Tuplet calls. This section works out the call side in general: how a
Tuplet call can pass nothing, one argument, two, an explicitly empty
slot, or a list, and what each costs. Four mechanisms are compared,
and they turn out to be cases of one model: **a call's arguments are a
list of tuples.**

### 7.1 What works today

Checked on the current build:

| Call | Result |
|---|---|
| `Answer()`, minted with `⎛⎠ ───‣ ⎛xːℤ⎠` | `42`: niladic calls already work |
| `Answer`, no parentheses | prints nothing and reports no error |
| `Minus(10, 3)` | `7` |
| `Minus(10)` | `error: arity mismatch: Minus expects 2 inputs, got 1` |
| `Neg` minted twice, with 1 input then 2 | the second definition replaces the first: `Neg(5)` is an arity error |
| `Answer(())`, `Minus((), 5)`, `Minus(10, ())` | `PERR CALL`: `()` is not accepted as an argument |

So the parser and the checker already count the arguments written in
a call. What is missing is a name that holds more than one input
count, and a way to write an empty slot.

### 7.2 Overloading by count

Minting the same name with a different input count adds a member to
the name's family instead of replacing it:

```
     ▪ Answer ⎛⎠           ───‣ ⎛xːℤ⎠ ⟵ forth ⟦ 42 ⟧
     ▪ Minus  ⎛bːℤ⎠        ───‣ ⎛cːℤ⎠ ⟵ forth ⟦ NEGATE ⟧
     ▪ Minus  ⎛aːℤ  bːℤ⎠   ───‣ ⎛cːℤ⎠ ⟵ forth ⟦ - ⟧
     ▪ Rot    ⎛aːℤ…⎠       ───‣ ⎛rːℤ…⎠ ⟵ …reverse…
     ▪ Rot    ⎛kːℤ  aːℤ…⎠  ───‣ ⎛rːℤ…⎠ ⟵ …rotate…
```

The count written in the call picks the member before the program
runs, so the lowered Forth is an ordinary call:

```
Answer()          niladic    → Answer·0         42
Minus(5)          monadic    → 5 Minus·1        -5
Minus(10, 3)      dyadic     → 10 3 Minus·2     7
Rot(a)            monadic    → reverse
Rot(2, a)         dyadic     → rotate
Minus(1, 2, 3)    error: Minus takes 1 input or 2, got 3
Answer            error: Answer is a verb: call it as Answer()
```

This replaces the `Valence!` macro of 4.2: minting the same name twice
does its job, and a glyph such as `⍴` is a family whose members are
`Shape` and `Reshape`.

**Defaults, for one body.** Where the monadic meaning is the dyadic one
with a fixed left argument, as APL's `{⍺←0 ⋄ ⍺-⍵}`, one definition is
enough:

```
     ▪ Minus ⎛aːℤ ≔ 0  bːℤ⎠ ───‣ ⎛cːℤ⎠ ⟵ forth ⟦ - ⟧
Minus(5)        → 0 5 Minus        -5     (the compiler fills in the left argument)
Minus(10, 3)    → 10 3 Minus       7
```

Use a default when the monadic meaning really is the dyadic one with a
fixed argument (negate is 0 minus x). Use a family when the meanings
differ: reverse is not "rotate by something", and shape is not
"reshape by something".

### 7.3 Placeholders: `()` for an empty slot

A call may write `()`, the empty tuple `⎛⎠`, for a slot it leaves
empty. A signature marks a slot that may be empty with `ℤ?`, meaning
"ℤ or `()`":

```
     ▪ Amb ⎛aːℤ?  bːℤ?⎠ ───‣ ⎛cːℤ⎠

Amb((), ())      niladic       → Amb·00
Amb(5, ())       left only     → 5 Amb·10
Amb((), 5)       right only    → 5 Amb·01      APL's monadic: ⍵ only
Amb(10, 3)       dyadic        → 10 3 Amb·11
```

**The catch: `()` is zero cells.** A tuple argument is passed as its
cells, so `Minus(10, ())` and `Minus((), 10)` both push `10`. Which
slot was empty is visible only in the source. Two lowerings follow
from that:

1. **A member per pattern, chosen before the program runs.** The
   compiler sees the positions. Each allowed pattern is a member with
   its own body; a pattern with no member is an error that names it:

   ```
        ▪ Minus ⎛()  bːℤ⎠    ───‣ ⎛cːℤ⎠ ⟵ forth ⟦ NEGATE ⟧
        ▪ Minus ⎛aːℤ  bːℤ⎠   ───‣ ⎛cːℤ⎠ ⟵ forth ⟦ - ⟧

   Minus((), 5)     -5
   Minus(10, 3)     7
   Minus(5, ())     error: Minus has no member for (ℤ, ())
   ```

   There is no run-time cost, and unlike a count it can tell `(5, ())`
   from `((), 5)`.

2. **One body and a presence mask.** One extra cell, a bit per slot,
   is the run-time form of "(nothing, nothing), (something, nothing),
   (something, something)":

   | Call | Mask | Pushes |
   |---|---|---|
   | `Amb((), ())` | `00` | `0` |
   | `Amb(5, ())` | `10` | `5 2` |
   | `Amb((), 5)` | `01` | `5 1` |
   | `Amb(10, 3)` | `11` | `10 3 3` |

   ```
        ▪ Minus ⎛aːℤ?  bːℤ⎠ ───‣ ⎛cːℤ⎠ ⟵
             gen do
               "{a?} IF {a} {b} - ELSE {b} NEGATE THEN"
             end
   ```

   `{a?}` tests the mask bit. Postfix Forth writes the mask itself:
   `5 1 Minus` negates and `10 3 3 Minus` subtracts. A count would
   carry the same information as the mask except the order; the mask
   keeps the order in the same one cell.

Every cell value is a legal ℤ, so there is no spare value to stand for
"nothing" on the stack; tagging each argument would double the stack.
The mask, or a member per pattern, is the cheap form of the idea.

**Shorthand.** Calls stay short if the short forms are defined by one
rule, APL's: the missing argument is the left one. `Minus(5)` means
`Minus((), 5)`, and `Minus()` means `Minus((), ())`. Writing `()` is
then needed only for patterns the shorthand can't express, such as
left-only `(5, ())`.

### 7.4 Variable-length arguments

```
     ▪ Largest ⎛xsːℤ*⎠ ───‣ ⎛mːℤ⎠ ⟵ forth ⟦ 1 ?DO MAX LOOP ⟧
Largest(3, 9, 4)   → 3 9 4 3 Largest      9
Largest()          error: Largest needs at least 1 input
```

The direct lowering is the classic Forth `( x1 … xn n -- )`, with the
count on top. For APL data the better lowering packs the arguments
into an array, `V[ 3 9 4 ] Largest`: it avoids the count hazard and
the data stack's size limit, and it is X_eTaL's strand idea (6.4).

### 7.5 Variable-length or placeholders?

| | Variable-length (0…n) | Placeholders (fixed slots, each optional) |
|---|---|---|
| **Best for** | lists of values of one kind: `Max`, `Sum`, shape literals | APL-style valence: niladic, monadic, dyadic, with distinct roles |
| **Names in the body** | none: arguments are counted, not named | every slot keeps its name and type (`{a}`, `{b}`, `{a?}`) |
| **Which argument is missing** | can't tell: a count of 1 doesn't say left or right | explicit: `(5, ())` and `((), 5)` differ |
| **Checking before the program runs** | only the count's bounds, and one element type | each slot's type and position; a missing pattern is an error naming it |
| **Run-time cost** | a count cell, and a loop or branch on `n` in the body | none with a member per pattern; one mask cell and a branch with one body |
| **Postfix Forth** | `( x1 … xn n -- )`: a wrong count silently corrupts the stack | a member name (`Amb·01`) or a mask the caller writes (`5 1 Amb`); a wrong mask is the same hazard, which the member names avoid |
| **Stack-effect check** | depends on `n`, known only at run time | fixed per pattern, checked like any verb |
| **Passing as a verb** (`Reduce! Diff Minus`) | poor: a macro slot needs a fixed input count | good: the slot's required count picks the member |
| **Call length** | short: `Max(3, 9, 4)` | wordy unless the shorthand applies (`F(x)` means `F((), x)`) |
| **Zero arguments** | natural: `Sum()` can return the identity, 0, as APL does for empty arrays | `F((), ())`, or `F()` by the shorthand |
| **Growth** | any length, but long lists crowd the data stack | `n` optional slots give 2ⁿ patterns; fine for 2, unwieldy past 3 |
| **New syntax** | `ℤ*` in signatures, count lowering | `()` as an argument, `ℤ?` slots, a position-based checker, `{a?}` |
| **Fit with Forthlet's model** | the "list of cells" view of the stack | the "named tuple" view; `()` is the zero-cell tuple Tuplet already has |
| **Fit with X_eTaL** | close to its strands, when packed into an array | close to its `@` for niladic and its one meaning per pattern |

They solve different problems, so use both, each for its own job, and
never both in one verb: otherwise `F(5)` could mean "a list of one" or
"the right slot only", and the tokens alone couldn't decide.

### 7.6 One model: a list of tuples

Overloading, placeholders and variable-length arguments are all cases
of one model: **a call's arguments are a list of tuples.** It is close
to how Forthlet already sees a call: a signature is a tuple of slots,
and a `coord₂` slot is passed as its two cells.

```
Amb()               0 tuples               niladic
Amb(5)              [ (5) ]                monadic
Amb((), 5)          [ (), (5) ]            a placeholder: the left is empty
Amb(10, 3)          [ (10), (3) ]          dyadic
Amb((1, 2), 3)      [ (1, 2), (3) ]        a pair on the left
Max(3, 9, 4)        [ (3), (9), (4) ]      variable-length
```

`F()` and `F(())` differ: zero tuples, versus one tuple that is empty.
That is what keeps positions when a slot is empty.

**The cost: tuple boundaries vanish on the stack.** `F((1, 2), 3)` and
`F(1, (2, 3))` both push `1 2 3`, so each element's shape has to be
known somewhere. There are three places it can be known:

1. **In the tokens, settled before the program runs: dispatch on the
   shape list.** The written call fixes the list of element sizes,
   `[1]`, `[0 1]`, `[1 1]`, `[2 1]`, and the compiler picks the member
   minted for it:

   ```
        ▪ Amb ⎛bːℤ⎠              …     shape [1]
        ▪ Amb ⎛()  bːℤ⎠          …     shape [0 1]
        ▪ Amb ⎛aːℤ  bːℤ⎠         …     shape [1 1]
        ▪ Amb ⎛aːcoord₂  bːℤ⎠    …     shape [2 1]
   ```

   No run-time cost; slots keep their names; every call is checked; a
   verb slot can pick a member. This covers overloading by count (7.2)
   and placeholders (7.3). The limit: only shapes someone minted are
   allowed.

2. **Every element the same shape: the list becomes an array.**

   ```
        ▪ Area ⎛psːcoord₂*⎠ ───‣ ⎛aːℤ⎠
   Area((0, 0), (4, 0), (4, 3))   →  a 3 × 2 array, then Area
   ```

   A list of n tuples of k cells is an n × k matrix, which is APL's own
   way of storing records, one row per point. It is checked (each
   element must be a `coord₂`), needs one count instead of a size per
   element, and the body walks it with the array words. This covers
   variable-length arguments (k = 1, 7.4), points, pairs and records.
   `T*` gathers the written arguments into a new array; a verb that
   takes an existing array has a `T…` slot (6.1) instead.

3. **Elements of mixed shapes, known only at run time: a descriptor.**

   ```
   F((1, 2), 3)   →   1 2 3   2 1   2   F       cells, then each size, then the count
   ```

   Fully general, but the body computes offsets at run time, the slots
   have no names, the signature can only say "any tuples" so nothing is
   checked, the postfix caller must write the descriptor correctly (a
   worse form of the count hazard), and the stack-effect check depends
   on run-time data. At that point it is APL2's nested arrays, which
   implement-apl.md (4.3) puts off because of memory management.

**Recommendation.** Make the list of tuples the model, and build only
the two cheap cases:

| Case | Lowering | Covers |
|---|---|---|
| a fixed set of shape patterns | a member per shape, picked before the program runs | overloading, placeholders, valence families (4.2) |
| `T*`, every element the same shape | an n × k array | variable-length arguments, records, strands |
| mixed shapes | a descriptor at run time | **not built now:** wait for nested arrays |

Use the presence mask (7.3, form 2) only where one body really is
simpler than two members, as with negate and subtract.

### 7.7 Changes needed

1. **Parser:** `()` and tuple literals such as `(0, 0)` as call
   arguments (today `PERR CALL`).
2. **Registry:** a name holds a family of members keyed by shape list
   (a count is the shape list of one-cell tuples). Minting with a new
   shape adds a member; minting with an existing shape replaces it,
   with a warning.
3. **Lowering:** each member is its own Forth word with a generated
   name (`Minus·1`, `Amb·01`). The bare name in postfix Forth is one
   declared member (4.2's rule); `Name#` dispatches on a count where
   the caller wants to state it (`10 3 2 Minus#`).
4. **Checker:** match arguments to slots by position and shape, not by
   total cells. It counts cells today (`V+(coord₂)` reports "expects 4
   inputs, got 2"); `()` has to fill a slot while adding no cells. A
   bare niladic name is an error in a call and a reference in a verb
   slot.
5. **Signatures:** `ℤ?` for a slot that may be empty; `≔` defaults on
   leading slots, filled in by the compiler (with a typed alias such as
   `:=`); `T*` for a list of one shape.
6. **Verb slots in macros:** a slot states how many inputs it needs,
   which picks the member (`Reduce! Diff Minus` takes `Minus·2`).
7. **Array header:** a rank-2 array made from a `T*` list remembers T,
   so `⎕` can print its rows as tuples.
8. **Shorthand:** `F(x)` means `F((), x)`, written in the language
   reference.

Nested calls (V8) are still needed separately for expressions such as
`Rot(2, Iota(5))`.

## 8. Partial application and composition

Both are possible, and the fast path happens before the program runs.
There are three levels, and which one applies depends on when the
values and the functions are known.

Forth gives a head start on both:

- **Composition is free in Forth.** Writing words one after another
  already composes them: `: SumSq ×¨ +/ ;` is "sum after square". Only
  functions with several inputs or outputs need stack shuffling, and
  the tuple signatures tell the compiler which.
- **Partial application is pushing a constant.** Checked on the current
  build: a run-time `PARTIAL` built with `:NONAME … LITERAL …
  COMPILE,` makes `10 ' - PARTIAL` a word that subtracts 10 (given 3 it
  returns `-7`), and a `CREATE … DOES>` adder made with `5 ADDER ADD5`
  returns `12` from `7 ADD5`:

  ```forth
  : PARTIAL ( x xt -- xt2 ) >R >R :NONAME R> POSTPONE LITERAL R> COMPILE, POSTPONE ; ;
  : ADDER ( n -- ) CREATE , DOES> @ + ;
  ```

### 8.1 A hole: fill later, don't call

Section 7 uses `()` to mean "this slot is empty, call now". Partial
application needs a different mark, "fill this later, don't call yet":
`◌` (dotted circle, typed `:hole`).

```
Minus(10, ())   call now, right slot empty   (the 7.3 placeholder)
Minus(10, ◌)    don't call: a verb ⎛bːℤ⎠ ───‣ ⎛cːℤ⎠ that computes 10 − b
Minus(◌, 2)     a verb that subtracts 2
```

Holes are counted like arguments, so they fit section 7's families:
`Minus(10, ◌)` picks the two-input member and leaves a one-input verb.
The verb a hole-call makes takes its inputs in the order of the holes.

X_eTaL gets the same effect from currying (`u:m_inus 10`, `('-)_ 10`,
section 2). Holes keep it explicit, work on any slot rather than only
the first, and suit tuple signatures; currying stays out (section 10).

### 8.2 Level 1: everything known before the program runs

Both the function and the fixed values are in the source. A macro
specialises, inlines and mints a named word, with no run-time cost:

```
     ▪ Less10 ≔ Minus(◌, 10)              →  : Less10 10 Minus ;
     ▪ From10 ≔ Minus(10, ◌)              →  : From10 10 SWAP Minus ;
     Atop! SumSq +/ ×¨                    →  : SumSq ×¨ +/ ;
     Fork! Avg +/ ÷ Tally                 →  : Avg DUP +/ SWAP Tally ÷ ;
     Each! AddTen Plus(10, ◌)             →  the loop body inlines  10 SWAP Plus
     Reduce! Biggest ⌈                    →  as today, operator inlined
```

Most APL use is here: derived functions (`+/`, `×¨`, 6.3), trains
(6.6), and operators applied to known functions. Composition is
checked against the registry: in `Atop! F G`, G's output count must
equal F's input count, and with `ℤ…` (6.1) an array must go where an
array is expected.

### 8.3 Level 2: values known only at run time, used where they are made

`Each!(a, Plus(n, ◌))`, with `n` a variable. The function is known,
`n` is not, and the partial application is used immediately and never
stored. The compiler passes `n` as an extra input of the verb it mints
(lambda lifting), so nothing is allocated:

```
Each!(a, Plus(n, ◌))
  → mints  AddEach ⎛nːℤ  aːℤ…⎠ ───‣ ⎛rːℤ…⎠     with  {n} SWAP Plus  inlined in the loop
  → call   n a AddEach
```

Composition at this level is the inlined sequence of words. This
covers nearly all the remaining cases, still with no closure objects.

### 8.4 Level 3: the function value outlives the call

Returned from a verb, stored in a variable, or chosen at run time:

```
     ▪ Adder ⎛nːℤ⎠ ───‣ ⎛fː⎛xːℤ⎠ ───‣ ⎛yːℤ⎠⎠ ⟵ Plus(n, ◌)
     add5 ⟵ Adder(5)
     add5(7)          12
```

This needs a closure: an xt plus the captured cells. Two Forth
lowerings:

| Lowering | How | Cost |
|---|---|---|
| Compile a word at run time (`PARTIAL` above) | `:NONAME n LITERAL xt COMPILE, ;` | the fastest call, but every closure takes dictionary space that is never freed |
| A record and `CALL` | `[xt][n][captured cells…]`; `CALL` pushes the cells, then runs `EXECUTE` | one indirection; the records need memory management, the same problem as arrays (ring, arena or `Keep:`) |

Composing closures at run time gives a record of two xts; `CALL` runs
one after the other.

This level needs a verb type in signatures
(`fː⎛xːℤ⎠ ───‣ ⎛yːℤ⎠`), so that `add5(7)` is checked and
`add5(7, 8)` is an arity error.

### 8.5 Comparison

| | Level 1: macro | Level 2: lifted | Level 3: closure |
|---|---|---|---|
| Function known at compile time | yes | yes | not necessarily |
| Values known at compile time | yes | no | no |
| Escapes the expression | no | no | yes |
| Run-time cost | none | an extra input | an allocation and an indirect call |
| Checked before the program runs | fully | fully | by the verb type's input count |
| Shows in `SEE` / `--stages` | a named word | a named word | a record |
| Memory | none | none | must be managed |

### 8.6 Recommendation and changes

- **Build level 1 now.** It is Forthlet's macro strength ("abstraction
  with nothing left at run time", rationale.md) and covers derived
  functions, trains, `Each!` and `Reduce!` with partial arguments, and
  named sections such as `Less10`.
- **Build level 2 next.** It is the same inlining plus one extra
  input, and removes most of the need for closures.
- **Put off level 3** until arrays have a memory story (ring, arena,
  `Keep:`), since closures have the same lifetime problem. When it is
  built, use records and `CALL`, not a `:NONAME` per closure.

Changes needed:

1. **Lexer and parser:** `◌` as a call argument, distinct from `()`.
2. **Checker:** a call with holes produces a verb whose inputs are the
   holes, in order.
3. **Macros:** verb slots accept a call with holes (`Plus(10, ◌)`) and
   inline it.
4. **Compiler:** lambda lifting when a hole-call captures a variable
   and does not escape.
5. **Composition checks** in `Atop!` and `Fork!`: output counts
   against input counts, from the registry.
6. **Later, for level 3:** verb types in signatures, closure records,
   and `CALL`.

## 9. A historical APL inside Forthlet

Sections 4 to 8 adapt APL's ideas to Forthlet's two surfaces, Tuplet
calls and postfix Forth. This section asks the opposite question: how
can Forthlet host a historical APL, APL\360 (1966) or APLSV (1973),
**as it was written**, so that a user can paste a line of APL and run
it? It needs three things:

1. a value that knows its own shape;
2. a way to mint a glyph such as `⍴` with both its meanings, monadic
   and dyadic, and pick the right one at each use;
3. a parser that reads APL right to left and lowers it to postfix
   Forth.

All three are prototyped in [`examples/apl360.fth`](../examples/apl360.fth)
(about 460 lines of Forth, loaded with `INCLUDE` or named on the command
line). Every transcript below was run on the current build with
[`scripts/apl360-demo.sh`](../scripts/apl360-demo.sh), which replays
[`examples/apl360-demo.txt`](../examples/apl360-demo.txt) and compares
the output with
[`examples/apl360-demo.out`](../examples/apl360-demo.out).

### 9.1 The answer in one paragraph

**In APL the valence of a glyph is a fact about the text, not the
stack.** A function is dyadic exactly when a value stands on its left:
a number, a name or a closing parenthesis. Anything else on its left,
such as `(`, `←`, another function or the start of the line, makes it
monadic. So an ambivalent glyph is minted as **one table entry that
holds two ordinary Forth words**, and the parser, which sees the token
on the left, chooses one of them while it lowers the line. Nothing is
decided at run time, and nothing is guessed. This is section 3's rule
again: "in syntax where the count is written down, a name may choose
between meanings". APL text always writes the count down.

### 9.2 Values: an array that knows its shape

Inside the APL island every value is an array with a header: the rank,
then each dimension, then the elements in row-major order. A scalar is
rank 0 with one element.

```
[rank][d1]..[dr][x0][x1]..       2 3⍴⍳6  is  [2][2][3][1][2][3][4][5][6]
```

This removes limitation V3 (a number and an array look alike) inside
the island, without the tag of 6.1: every cell the APL code sees is an
array address, so there is nothing to confuse it with. Arrays are never
changed after they are made, which keeps memory simple:

- results go to a **scratch arena** that is emptied before each line;
- **assignment copies** the value into the **workspace**;
- between lines, when the workspace is half full, the live values (those
  held by names) are copied out to the empty scratch arena and back. It
  is a two-space collector with nothing to fix up but the names, because
  an array never points to another array. A glider runs 1,000
  generations of Life in a 40,000-cell workspace.

### 9.3 Minting an ambivalent glyph

A scalar function is written once, on cells. `SCALAR1` and `SCALAR2`
mint the array-level word from it, with APL's scalar extension and
`LENGTH ERROR` or `RANK ERROR` for shapes that do not match:

```forth
' -      SCALAR2 Minus     ' NEGATE SCALAR1 Negate
```

A glyph then names its two meanings in one line. `_` marks a meaning
the glyph does not have. The last column is the cell-level word that
operators (`/`, `\`, `∘.`) use:

```forth
\     glyph  monadic       dyadic      cell
GLYPH -      Negate        Minus       -
GLYPH ⍴      Shape         Reshape     _
GLYPH ⌽      Reverse       Rotate      _
GLYPH =      _             Equal       EQ
GLYPH /      _             Compress    _
```

This is the `Valence!` of 4.2, or the family of 7.2, in its simplest
form. The members are ordinary Forth words, so postfix code calls them
by name, with no glyph and no ambiguity:

```
6 SCALAR Iota 2 SCALAR SWAP Rotate DISPLAY        3 4 5 6 1 2
```

A user mints a new glyph the same way. APL's `*` is power:

```forth
: POW ( a b -- a^b ) 1 SWAP 0 ?DO OVER * LOOP NIP ;
' POW SCALAR2 Power
GLYPH * _ Power POW
```

```
APL 2*⍳5             2  4  8 16 32
APL *2               SYNTAX ERROR: * has no monadic meaning
```

**Why a table, not a Forth word named `⍴`?** Forth's dictionary is one
namespace, and `+ - = < / ,` are already Forth words that the rest of
the system relies on. The glyph table is the APL island's own
namespace. Its entries name Forth words, so `SEE Reshape` and the
lowered code stay readable Forth.

**Why not a run-time valence flag?** Section 7.3's presence mask would
work, but it adds a cell and a branch to every call, and APL text never
needs it: the left argument is always visible to the parser.

### 9.4 The right-to-left parser

The line is first split into tokens: numbers (with `¯` for negative),
names, single glyphs (one UTF-8 character each), `(`, `)` and `←`.
`⍝` starts a comment. The parser then reads the tokens **from the
right**, and writes Forth in the same order it reads. That is APL's
order of evaluation: in `A f B` the right argument `B` is computed
before the left one, so it lowers to

```
B  A  SWAP  f₂            \ f₂ is the glyph's dyadic word, ( left right -- z )
```

The whole grammar, read from the right:

| Seen, from the right | Lowered Forth | Rule |
|---|---|---|
| numbers side by side `1 0 1` | `1 0 1 3 VEC` (one number: `5 SCALAR`) | a strand is one value |
| a name `X` | `$X GET` | a name with no value is a `VALUE ERROR` before the line runs |
| `( … )` | the inside, lowered by the same parser | |
| `X←` | `$X SET` | the value stays on the stack, so `(X←3)+1` is 4 |
| a value, then `f` | `A SWAP f₂` | dyadic |
| anything else, then `f` | `f₁` | monadic |
| `f/` or `f\` | `['] cell REDUCE` or `SCAN` | `/` after a function is an operator |
| a value, then `/` | `A SWAP Compress` | `/` after a value is a function |
| `∘.f` | `A SWAP ['] cell OUTER` | dyadic only |

The two `/` rows are the same token-to-the-left rule that decides
valence. A left argument is a single value (a strand, a name or a
parenthesis), and a right argument is everything to the right. That is
APL's "long right scope" with no precedence table.

`)LOWER` shows the Forth before it runs. Each line becomes one
`:NONAME` word, compiled, run once and then forgotten (`HERE` is put
back):

```
      +/⍳10
| :NONAME 10 SCALAR Iota ['] + REDUCE ;
55
      1 0 1/⍳3
| :NONAME 3 SCALAR Iota 1 0 1 3 VEC SWAP Compress ;
1 3
      (⍳3)∘.×⍳4
| :NONAME 4 SCALAR Iota 3 SCALAR Iota SWAP ['] * OUTER ;
 1  2  3  4
 2  4  6  8
 3  6  9 12
```

Reduce and scan fold from the right, as APL's do, so `-/⍳3` is 2 here
(V7 in section 1), and a result is printed the APL way: `¯` for
negatives, a matrix by rows, columns aligned. A line whose last step is
an assignment prints nothing.

### 9.5 Pasting Conway's Life

The Life one-liner most people have seen is Dyalog APL's, from John
Scholes's video:

```
life←{↑1 ⍵∨.∧3 4=+/,¯1 0 1∘.⊖¯1 0 1∘.⌽⊂⍵}
```

It is not APL\360. It uses a dfn (`{…}` with `⍵`, Dyalog), enclose
(`⊂`) and mix (`↑`), which need APL2's nested arrays, and an outer
product whose function is rotate. Pasted into the prototype, it is
refused with the reason, rather than misread:

```
      life←{↑1 ⍵∨.∧3 4=+/,¯1 0 1∘.⊖¯1 0 1∘.⌽⊂⍵}
SYNTAX ERROR: {⍵} is a dfn (Dyalog APL, 1990s); APL\360 defines functions with ∇
```

The same rule fits on one APL\360 line, with flat arrays. Summing a
board with its left and right rotations, and then that sum with its up
and down rotations, counts each cell's 3 × 3 block, the cell included;
a cell is then alive if the count is 3, or if it is alive and the count
is 4. That is Dyalog's `3 4=` and `1 ⍵∨.∧` with ordinary scalar
functions:

```
L←(3=S)∨L∧4=S←T+(1⊖T)+¯1⊖T←L+(1⌽L)+¯1⌽L
```

Read it from the right: `T` is assigned first, then `S` from `T`, then
`4=S` and `L∧`, and only then the parenthesised `(3=S)` on the left,
which uses the `S` just assigned. This works only because evaluation
really is right to left, and the lowering keeps it so. Pasted into a
session (`APL-SESSION`, then one APL line per input line, `)OFF` to
leave), with a glider on a 6 × 6 torus:

```
      L←6 6⍴0 1 0 0 0 0 0 0 1 0 0 0 1 1 1 0 0 0,18⍴0
      L
0 1 0 0 0 0
0 0 1 0 0 0
1 1 1 0 0 0
0 0 0 0 0 0
0 0 0 0 0 0
0 0 0 0 0 0
      )LOWER
      L←(3=S)∨L∧4=S←T+(1⊖T)+¯1⊖T←L+(1⌽L)+¯1⌽L
| :NONAME $L GET -1 SCALAR SWAP Rotate $L GET 1 SCALAR SWAP Rotate SWAP Plus $L GET SWAP Plus $T SET -1 SCALAR SWAP RotateFirst $T GET 1 SCALAR SWAP RotateFirst SWAP Plus $T GET SWAP Plus $S SET 4 SCALAR SWAP Equal $L GET SWAP And $S GET 3 SCALAR SWAP Equal SWAP Or $L SET ;
      )LOWER
      L
0 0 0 0 0 0
1 0 1 0 0 0
0 1 1 0 0 0
0 1 0 0 0 0
0 0 0 0 0 0
0 0 0 0 0 0
```

Three more generations (the same line pasted three times) move the
glider one cell down and to the right:

```
      L
0 0 0 0 0 0
0 0 1 0 0 0
0 0 0 1 0 0
0 1 1 1 0 0
0 0 0 0 0 0
0 0 0 0 0 0
```

From the Forth prompt a single line also works without a session:
`APL +/,L` prints `5`. On a 20 × 20 board a generation takes about
4 ms (1,000 generations in 4.4 s).

### 9.6 Errors are APL's, and never guesses

| Input | Output |
|---|---|
| `=3` | `SYNTAX ERROR: = has no monadic meaning` |
| `2+` | `SYNTAX ERROR: + needs a right argument` |
| `1 2 3+4 5` | `LENGTH ERROR` |
| `7÷2` | `DOMAIN ERROR` (integers only, so an inexact quotient is refused) |
| `Y` (never assigned) | `VALUE ERROR: Y` |
| `'abc'`, `X[2]`, `+.×` | `NONCE ERROR: …` (APL's "not implemented here") |
| `⊂`, `⍨`, `{⍵}` | `SYNTAX ERROR` naming the later APL the glyph belongs to |

Errors are `THROW`n and caught once per line, so a failed line leaves the
workspace and the stacks as they were.

### 9.7 What a later step would add

| Feature | How it fits this design |
|---|---|
| **∇ functions** (`∇Z←A LIFE B`) | APL\360 parses `F X` differently when `F` is a function, so names need a class. A ∇ header fixes the valence (niladic, monadic or dyadic), and the function is entered in the glyph table under its name, as an entry with one meaning. Ambivalence stays a property of primitives, as in APL\360. |
| **Axis brackets** `⌽[1]`, `+/[1]` | the `[k]` specifier of 5.2, with `AXIS` of 5.3 |
| **Inner product** `+.×`, `∨.∧` | one more operator row: `['] g ['] f INNER` |
| **Characters and indexing** | a type cell in the header (6.1's tag) |
| **Dyalog's Life** | dfns lower to `:NONAME` with `⍺` and `⍵` as locals; a dfn is ambivalent, and `⍺←0` is the default of 7.2. The nesting it uses (`⊂`, `↑`, `∘.⌽`) can be the rank trick of 5.4, `Rotate[1 2](V[-1 0 1], board)`, which gives a 3 × 3 × n × m array instead of nine boxes. |
| **A Tuplet spelling** | `apl ⟦ L←(3=S)∨L∧4=S←… ⟧` beside `forth ⟦ … ⟧`: the same parser, run as a macro, so `--stages` shows the lowered Forth. |

### 9.8 Design rationale and the -ilities

- **Usability.** The user pastes APL as it was printed in 1970s
  manuals, with the APL character set (Forthlet's source is already
  UTF-8). Errors carry APL's names.
- **Understandability and traceability.** Each APL line becomes one
  ordinary Forth word, and `)LOWER` prints it. Every array-level
  word is a named Forth word that can be tested postfix.
- **Reliability.** Valence comes from the tokens; shapes are checked;
  an unsupported glyph is refused by name. Nothing silently takes
  "whatever cell is below", which was V1's failure in section 1.
- **Maintainability.** A scalar function is one cell-level word and one
  `SCALAR2` line; a glyph is one `GLYPH` line. The parser has no
  per-glyph code.
- **Upgradability.** The dialect is data: APL2 or Dyalog glyphs move
  from the refusal list to the table as they are built.
- **Performance.** Valence costs nothing at run time. Scalar functions
  call their cell word through `EXECUTE` once per element; 5.3's
  specialisation by macro is the next step if that matters.
- **Reproducibility.** `scripts/apl360-demo.sh` replays the session and
  compares it with the recorded output; `--record` updates it.
- **Limits, stated:** integers only (Forthlet cells), rank 0 to 2, no
  characters, indexing, axes, ∇ functions or inner product; the
  workspace is 40,000 cells.

**Relation to section 10.** Section 10 advises against making Forthlet
itself right to left. This does not contradict it: APL is hosted as a
quoted language that lowers to postfix, the way inline Forth is hosted
in Tuplet, and Forthlet's own syntax is unchanged.

## 10. What not to borrow

- **Currying.** X_eTaL builds a two-argument function from one-argument
  ones. Forthlet's verbs take tuples, which is X_eTaL's own convention
  for three or more arguments, and Forth gets partial application from
  the stack. Adding currying would add a second calling model; holes
  (8.1) give partial application on any slot instead.
- **Right-to-left juxtaposition.** Postfix is already one uniform rule
  with no precedence, the benefit X_eTaL wants from right-to-left.
  `5 ⍳ +/` and `+/ ⍳ 5` are the same idea mirrored. (Section 9 hosts
  APL\360 as a quoted language that lowers to postfix; Forthlet's own
  syntax stays postfix.)
- **Full type inference.** The registry counts cells, and 6.1 adds one
  type distinction. A Hindley–Milner checker is far beyond what a
  ~2,100-line front end in Forth should carry.
- **`!` for effects.** Taken by macros here; use a registry flag
  (4.3).
- **ASCII as the only canonical source.** X_eTaL's ASCII-in,
  typography-out answers Forthlet's "source can't be fully ASCII" gap,
  and is worth a separate note. It is not needed for valence or axes.

## 11. One expression, four ways

The X_eTaL lines follow its documentation; they were not run here. The
"today" line was run on the current build.

The sum of the squares of 1 to 10 (385):

| Language | Expression |
|---|---|
| APL | `+/ ×⍨ ⍳10` |
| X_eTaL | `'+ r_/ [*] r_ange 10` |
| Forthlet today (runs) | `10 ⍳ *¨ +/ .` |
| Forthlet, proposed | `+/(×¨(⍳(10)))`, or `10 ⍳ ×¨ +/ .` with `×¨` minted on first use |

And row sums of a 2 × 3 matrix (`6 15`):

| Language | Expression |
|---|---|
| APL | `+/ 2 3 ⍴ ⍳6` |
| X_eTaL | `'+ r_/_2 2 3 r_eshape r_ange 6` |
| Forthlet, proposed (Tuplet) | `+/[2](⍴(2 3, ⍳(6)))` |
| Forthlet, proposed (Forth) | `V[ 2 3 ] 6 ⍳ ⍴ +/[2] ⎕` |

## 12. Changes to the plan in implement-apl.md

Against its section 6 order:

1. **Header with rank and shape:** add the array tag (6.1) and the
   1-origin, fixed axis numbering (4.3, 5.2).
2. **`V[ … ]`, `⍴`, `,`:** mint `Shape`/`Reshape` and
   `Ravel`/`Catenate` as one-arity verbs (4.1). Postfix `⍴` is
   `Reshape`.
3. **`Zip!`:** take `ℤ…` signatures, and extend scalars at compile
   time in Tuplet calls (6.1); keep `S` for postfix.
4. **`⍉`, `Outer!`:** unchanged.
5. **Axes:** replace `Reduce1!`, `Scan1!` and `⊖` with the leading-axis
   default, the `[k]` specifier and `AXIS` (5.1–5.3).
6. **`Inner!`:** unchanged.
7. **`↑ ↓`, compress, `⍋`, `⌷`, `⍳`, `∊`:** one arity per verb (4.1);
   Life the APL way with `Rotate[1 2]` (5.4).
8. **Right-to-left reduce and scan:** move this to the front (6.5).

New work items, each its own step:

- the lexer: APL glyphs as names (6.3), `[k]` after a verb (5.2), and
  strands inside call arguments (6.4);
- nested calls in Tuplet syntax (V8), needed by 4.2 and section 11;
- call shapes (section 7): families keyed by shape list (7.2, 7.6),
  `()` placeholders and `ℤ?` slots (7.3), defaults, and `T*` lists
  lowered to arrays (7.6); this replaces the `Valence!` macro of 4.2;
- the effect flag (4.3), the scalar prelude (6.2), derived functions
  on first use (6.3), and the train macros (6.6).
- a hosted APL\360 (section 9): ∇ functions with a name class, axis
  brackets and inner product on the prototype in
  `examples/apl360.fth`, then `apl ⟦ … ⟧` in Tuplet;
- partial application and composition (section 8): `◌` holes, level 1
  specialisation by macros, then level 2 lambda lifting; closures
  (level 3) wait for array memory management.
