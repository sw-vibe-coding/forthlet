# Valence and axes for Forthlet's APL, with ideas from X_eTaL

[implement-apl.md](implement-apl.md) plans the next layer of the mini
APL in [`examples/apl.flt`](../examples/apl.flt). Several of its open
problems come from one clash: **APL decides how many arguments a
function takes, and which axis it works on, from how the line is
written; Forth's stack can't show either.** This document looks at how
[X_eTaL](https://github.com/softwarewrighter/X_eTaL), an experimental
statically typed APL-family language by the same author, settles these
questions, and proposes how each idea could be expressed in Forthlet.

It is a design note. Nothing in it is built yet. The X_eTaL rules are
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
7. [What not to borrow](#7-what-not-to-borrow)
8. [One expression, four ways](#8-one-expression-four-ways)
9. [Changes to the plan in implement-apl.md](#9-changes-to-the-plan-in-implement-aplmd)

---

## 1. The limitations, as documented and as observed

From implement-apl.md sections 2.3, 3.4 and 3.5, each checked against
the current build (`forthlet -e 'INCLUDE tuplet.fth' -e 'FLT
examples/apl.flt TUPLET'`):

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

## 7. What not to borrow

- **Currying.** X_eTaL builds a two-argument function from one-argument
  ones. Forthlet's verbs take tuples, which is X_eTaL's own convention
  for three or more arguments, and Forth gets partial application from
  the stack. Adding currying would add a second calling model.
- **Right-to-left juxtaposition.** Postfix is already one uniform rule
  with no precedence, the benefit X_eTaL wants from right-to-left.
  `5 ⍳ +/` and `+/ ⍳ 5` are the same idea mirrored.
- **Full type inference.** The registry counts cells, and 6.1 adds one
  type distinction. A Hindley–Milner checker is far beyond what a
  ~2,100-line front end in Forth should carry.
- **`!` for effects.** Taken by macros here; use a registry flag
  (4.3).
- **ASCII as the only canonical source.** X_eTaL's ASCII-in,
  typography-out answers Forthlet's "source can't be fully ASCII" gap,
  and is worth a separate note. It is not needed for valence or axes.

## 8. One expression, four ways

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

## 9. Changes to the plan in implement-apl.md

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
- nested calls in Tuplet syntax (V8), needed by 4.2 and section 8;
- `Valence!` (4.2), the effect flag (4.3), the scalar prelude (6.2),
  derived functions on first use (6.3), and the train macros (6.6).
