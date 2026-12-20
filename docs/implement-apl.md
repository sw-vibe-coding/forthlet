# A mini APL in Forthlet: what exists, and a plan for more

`examples/early-apl-subset.flt` (first written as `examples/apl.flt`) is
a small APL-inspired array language built from Tuplet verbs, three
macros, and a few lines of Forth. This document explains it (section 2)
and plans the next layer: arrays of any rank (matrices and beyond), `⍴`
for shape and reshape, and the operators worth adding next.

**The plan is now built,** as amended by section 12 of
apl-from-xetal.md: `examples/apl.flt` on `forth/lib/apl.fth`. Section 7
says what it implements, where it differs from this plan, and what
still needs work in the compiler.

[apl-from-xetal.md](apl-from-xetal.md) revisits the valence
(monadic, dyadic, niladic) and axis questions below with ideas from
X_eTaL: one arity per verb, the leading axis by default, and an
explicit `Verb[k]` axis specifier.

## 1. Why APL fits Forthlet

APL and Forth are both small languages of composable words, and both
read as a pipeline. APL evaluates right to left; Forth is postfix, so
APL's `+/ ⍳ 5` is Forthlet's `5 ⍳ +/`: the same words in reverse order,
and no parentheses. Forthlet adds the piece APL builds into its syntax,
**operators**: in APL `/` takes a function and makes a new one (`+/` is
sum). In Forthlet a macro does that, at compile time: `Reduce! Sum +`
mints a verb with `+` inlined.

## 2. The early subset (`examples/early-apl-subset.flt`)

### 2.1 The array representation

An array is an **address**: one cell holding the length, then the
elements.

```
a →  [ n ][ e0 ][ e1 ] … [ e(n-1) ]
```

The Forth block at the top of the file (a top-level `gen do … end`)
provides:

| Word | Effect | Meaning |
|---|---|---|
| `NEWARR` | `( n -- a )` | the next array from a ring of 16, length n |
| `LEN` | `( a -- n )` | the length |
| `AT` | `( a i -- addr )` | the address of element i |
| `WRAP` | `( i n -- i' )` | i mod n, never negative (for rotate) |
| `.ARR` | `( a -- )` | print the elements |

Arrays come from a **ring of 16 slots, 64 cells each** (`SLOTS`, `CAP`).
Nothing is freed and nothing grows: the 17th array reuses the first
slot. Any array more than 16 allocations old is overwritten. That is
plenty for one-line expressions, and wrong for anything kept.

### 2.2 Verbs and macros

| Name | APL | Kind | Example | Result |
|---|---|---|---|---|
| `Iota` | `⍳` | verb | `5 ⍳ ⎕` | `1 2 3 4 5` |
| `Rotate` | `⌽` (dyadic) | verb | `2 5 ⍳ ⌽ ⎕` | `3 4 5 1 2` |
| `Show` | `⎕` | verb | `… ⎕` | prints the elements |
| `Reduce! name op` | `op/` | macro | `Reduce! Sum +` → `5 ⍳ +/ .` | `15` |
| `Scan! name op` | `op\` | macro | `Scan! Sums +` → `5 ⍳ +\ ⎕` | `1 3 6 10 15` |
| `Each! name f` | `f¨` | macro | `Each! Squares Square` → `10 ⍳ *¨ +/ .` | `385` |

The file mints `Sum`, `Product`, `Biggest`, `Sums`, `Factorials` and
`Squares`. The APL spellings (`⍳ ⌽ +/ ×/ ⌈/ +\ ×\ *¨ ⎕`) are Forth
aliases, one colon definition each, so they work at the Forth prompt.

**Why macros, not higher-order verbs.** Tuplet does have higher-order
verbs (`Fold` takes `opːverb` and calls it per element), but the macro
writes a loop with the operator inlined: no dispatch per element. It is
the same trade as `Fold!` in `examples/macro-fold.flt`.

### 2.3 Limits of the current version

- **Rank 1 only.** There are vectors, no scalars-as-arrays, and no
  matrices.
- **64 elements, 16 live arrays.**
- **Reduce and scan go left to right.** APL reduces right to left:
  `-/ 1 2 3` is `1-(2-3)` = 2 in APL, and would be `(1-2)-3` = −4 here.
  For associative operators (`+ × ⌈ ⌊`) the results are the same. Scan
  is likewise left to right, which differs from APL for `-` and `÷`.
- **Operators must be Tuplet verbs.** `+` works as `opːverb`, but `×`
  and `MAX` had to be wrapped as the verbs `Times` and `Max`.
- **No nested calls in Tuplet syntax:** `Sum(Iota(5))` is `PERR CALL`.
  The Forth form `5 ⍳ +/` is the way to write expressions.
- **APL names are Forth-only.** A Tuplet verb can't be named `+/`.
- **No dyadic scalar functions on arrays:** `a b +` adds the addresses.

## 3. Plan: arrays of any rank

### 3.1 The representation

Add a rank and a shape to the header:

```
a →  [ r ][ d0 ][ d1 ] … [ d(r-1) ][ e0 ][ e1 ] … [ e(N-1) ]      N = d0 × d1 × … × d(r-1)
```

Elements are stored in **row-major order** (the last axis varies
fastest), as in APL, so ravel is free and every rank shares one element
loop.

- **A vector** has rank 1: `[1][5][1 2 3 4 5]`.
- **A 2×3 matrix** has rank 2: `[2][2][3][1 2 3 4 5 6]`.
- **A scalar** has rank 0, and one element: `[0][7]`. It is used where
  an array is needed (for scalar extension); plain numbers on the stack
  stay plain numbers.

The new core words, replacing `LEN` and `AT`:

| Word | Effect | Meaning |
|---|---|---|
| `RANK` | `( a -- r )` | `@` |
| `DIM` | `( a k -- d )` | the length of axis k |
| `COUNT#` | `( a -- N )` | the product of the shape: the element count |
| `DATA` | `( a -- addr )` | the address of the first element: `a + (r+1) cells` |
| `EL` | `( a i -- addr )` | element i in row-major order: `DATA + i cells` |
| `NEWARR` | `( d0 … dr-1 r -- a )` | allocate, writing the rank and shape |
| `SAMESHAPE` | `( a -- a' )` | a new array with a's shape (for each, scalar ops) |

Every rank-1 word in `early-apl-subset.flt` changes in one way: `LEN` becomes
`COUNT#` and `AT` becomes `EL`. `Each!` then works on any rank, because
it only walks the elements.

### 3.2 Memory

64 cells per slot is too small for matrices. Two options:

1. **A bigger ring:** 16 slots of 1,024 cells each, with `NEWARR`
   refusing (with an error) arrays larger than a slot. It's simple, and
   the rule is unchanged: the last 16 arrays are valid.
2. **An arena reset per line:** allocate upward from a mark, and reset
   to the mark at the start of each prompt line, except for arrays saved
   by name. It has no size limit per array, but needs a hook in the REPL.

Start with option 1. Add a named save, `a Keep: M`, which copies the
array to dictionary space with `ALLOT`, so values outlive the ring.

### 3.3 Printing

`⎕` prints by rank:

- **Rank 0:** the value.
- **Rank 1:** one line.
- **Rank 2:** one row per line, columns right-aligned to the widest
  number (one pass for the width, one to print).
- **Rank 3 and up:** each rank-2 slice printed, with a blank line
  between slices (APL's layout).

### 3.4 Shape and reshape (`⍴`)

- **Shape-of (monadic `⍴`), `( a -- s )`:** a vector of the dimensions,
  rank 1, length r. For example `2 3 ⍴ ⍳6` gives `2 3`. A scalar's shape
  is the empty vector.
- **Reshape (dyadic `⍴`), `( s a -- b )`:** a new array with shape `s`
  (a vector), filled from a's elements in row-major order, **cycling**
  when a runs out: `2 3 ⍴ ⍳4` is `1 2 3 / 4 1 2`. An empty `a` fills
  with 0.

Forth has a problem APL doesn't: **a shape is several numbers.** Two
ways to write `2 3 ⍴ ⍳6`:

- **A vector literal word:** `V[ 2 3 ]` makes a rank-1 array from the
  numbers up to `]`, using a depth mark. Then `V[ 2 3 ] 6 ⍳ ⍴` reads
  naturally. This is the general answer, also for data:
  `V[ 3 1 4 1 5 ] ⎕`.
- **Counted shape words:** `2 3 2 RESHAPE`. This is cheaper, but the
  count is a trap.

Plan: `V[ … ]` for literals, and `⍴` dyadic takes a shape vector.
Monadic and dyadic `⍴` must be **two words** in Forth, because Forth
can't tell from the stack whether there are one or two arguments.
Proposal: `⍴` is reshape (dyadic, the one used most) and `⍴?` is
shape-of, or the APL-flavoured `≢` (tally, the length of the first axis)
plus `⍴?` for the full shape. The same monadic/dyadic split comes up for
`⌽` (reverse vs rotate), `⍳`, `↑` and `,`: each gets two names. Decide
the naming rule once (a `?` or `1` suffix for the monadic form) and
apply it everywhere.

### 3.5 Axes for reduce, scan and rotate

On a matrix, APL `+/` reduces along the **last** axis (row sums) and
`+⌿` along the **first** (column sums). `⌽` reverses rows and `⊖`
reverses columns. The macros grow an axis:

- `Reduce! RowSums +` (last axis) and `Reduce1! ColSums +` (first axis).
  The result has rank r−1, so a vector gives a scalar. Keep returning a
  plain number for rank 1 so `5 ⍳ +/ .` keeps working.
- `Scan!` and `Scan1!` likewise, with the same shape as the input.
- `⌽` rotates along the last axis, `⊖` along the first.

One loop serves every axis. For axis k with length L, the stride is the
product of the dimensions after k, and an outer loop runs over the other
indices. Write it once in Forth (`AXIS-LOOP ( a k xt -- )`), and have
the macros generate only the inlined operator part.

## 4. Operators to add next

Ranked by value to a demo and by cost. Each row says whether it is a
verb or a macro. Macros are needed only where the operator takes a
function.

### 4.1 First: needed to make rank useful

| APL | Name | Kind | What | Cost |
|---|---|---|---|---|
| `⍴` | reshape, shape-of | verbs | see 3.4 | small |
| `V[ … ]` | vector literal | Forth word | see 3.4 | small |
| `,` | ravel / catenate | verbs | ravel: same data, rank 1 (a copy). Catenate: join along the last axis | small / medium |
| `⍉` | transpose | verb | reverse the axes; for rank 2, swap rows and columns | small (rank 2), medium (general) |
| scalar `+ - × ⌈ ⌊ =  <` | element-wise dyadic | **macro** `Zip! Plus +` | `a b Plus`: same shape → element by element; a scalar on either side is extended (`V[ 1 2 3 ] 10 S Plus`) | small |

`Zip!` is the most important addition: it is what makes `a + b` work on
arrays, and it is a three-line macro in the style of `Each!`. Scalar
extension needs a scalar wrapper (`S`, which boxes a number as a rank-0
array) or a convention that a small number is not an address. Use the
explicit `S`: guessing breaks on real data.

### 4.2 Second: the classic APL demos

| APL | Name | Kind | What | Cost |
|---|---|---|---|---|
| `∘.f` | outer product | **macro** `Outer! Table ×` | `a b Table`: shape `(⍴a),(⍴b)`, every pair. `V[ 1 2 3 ] 3 ⍳ Table ⎕` is a times table | small |
| `f.g` | inner product | **macro** `Inner! MatMul + ×` | matrix product when f=+ and g=×; generalises to any pair | medium |
| `↑` `↓` | take, drop | verbs | the first or last n along the first axis; take pads with 0 | small |
| `/` (dyadic) | compress, replicate | verb | `V[ 1 0 1 ] a Compress` keeps marked elements: the filter primitive | small |
| `⍋` `⍒` | grade up and down | verbs | the permutation that sorts; `a ⍋ a Index` sorts | medium (a sort in Forth) |
| `⌷` | index | verb | `a V[ i j ] Pick`: one element | small |

With these, the classic one-liners become demos:

- a times table, `n ⍳ n ⍳ Table ⎕`;
- primes by the outer-product trick, `(~R∊R∘.×R)/R←1↓⍳N`;
- matrix multiply;
- **Life**, in the APL style: rotations of the board, summed with
  `Zip!`. That makes a nice comparison with `examples/life.flt`.

### 4.3 Later, or not at all

- **Dyadic `⍳` (index-of) and `∊` (membership):** easy, and useful for
  the primes demo. They belong with 4.2 if that demo is wanted.
- **`?` (roll, deal):** needs a random-number word. Small, if wanted.
- **Characters and strings as arrays:** a type tag in the header. It
  touches printing and every comparison. Defer.
- **Nested arrays (`⊂ ⊃`, boxes):** elements that are arrays need either
  tagged cells or a pointer type, and memory management for the inner
  arrays. That is a real design step, with garbage collection in sight.
  Out of scope for a mini APL.
- **Rank operator `⍤`, each over higher ranks, axis brackets `f[k]`:**
  powerful, but they need a function-composition story beyond
  macro-per-name.
- **Floating point:** the VM has integers only, so `÷` is integer
  division. A fixed-point convention (scaled integers) is possible, but
  real floats need VM support.
- **True right-to-left reduce:** easy to fix (loop from the end, and
  apply `op` with the accumulator on the right). Do it when `-/` or
  `÷/` matter, and fix scan to match.

## 5. Cross-cutting decisions

1. **Monadic vs dyadic names:** one naming rule for the pairs (3.4).
2. **Scalars:** plain numbers stay plain. Words that combine arrays take
   arrays, and `S` boxes a number. `+/` on a vector returns a plain
   number, to stay convenient for `.`.
3. **Errors:**
   - **Length and rank mismatches** (`a b Plus` with different shapes)
     print `LENGTH ERROR` or `RANK ERROR` and abort, using APL's names.
   - **The contract checker already catches arity.** `Plus` has the
     signature `⎛aːℤ  bːℤ⎠ ───‣ ⎛cːℤ⎠`, so a missing argument is reported
     as one, before any array code runs.
4. **Where the code lives:**
   - Keep `examples/apl.flt` as the readable demo: verbs, macros and
     aliases.
   - Move the Forth core (header words, allocation, axis loop, printing)
     to `forth/lib/apl.fth`. It loads on demand like `tools.fth`, so the
     Forth and the Tuplet layers can both use it.
   - The demo file then starts with `gen do "INCLUDE apl.fth" end`.
5. **Tests:** one test.sh check per operator, with APL's own results as
   the expected output. For example, `V[ 2 3 ] 6 ⍳ ⍴ ⎕` prints two rows,
   `1 2 3` and `4 5 6`. Also add a fixture for `--stages` of one macro,
   so the generated loop is visible and stays stable.

## 6. Suggested order of work

Each step is small, testable, and leaves a working demo.

1. **Header with rank and shape:** port today's verbs to it (`COUNT#`,
   `EL`), with a bigger ring. There are no new features yet, and every
   current example still prints the same.
2. **`V[ … ]`, `⍴` (both forms), `,` (ravel) and the rank-aware `⎕`:**
   matrices can now be made and seen.
3. **`Zip!`, with scalar extension (`S`):** arithmetic on arrays.
4. **`⍉`, `Outer!`:** times tables.
5. **Axis versions of reduce, scan and rotate:** `Reduce1!`, `Scan1!`,
   `⊖`.
6. **`Inner!`:** matrix product.
7. **`↑ ↓`, compress, `⍋`, `⌷`, dyadic `⍳` and `∊`:** the primes
   one-liner, then Life the APL way.
8. **Optional:** true right-to-left reduce and scan, and `Keep:` for
   named arrays.

Steps 1 to 4 are about a day's work and give the headline demo:
`V[ 2 3 ] 6 ⍳ ⍴ ⎕`, then `4 ⍳ 4 ⍳ Table ⎕`, then a matrix plus a
matrix.

## 7. Status: what `examples/apl.flt` implements

Load order: `INCLUDE tuplet.fth`, `INCLUDE apl.fth`, then
`FLT examples/apl.flt TUPLET`. (A top-level `gen` can't do the
`INCLUDE`: the file would be read after the compile, too late for the
verbs that use it.) `scripts/apl-demo.sh` replays
`examples/apl-demo.txt` against `examples/apl-demo.out`, and
`scripts/test.sh` runs it.

**Built** (the section 6 order, as amended by apl-from-xetal.md 12):

| Item | Where |
|---|---|
| A tag, rank and shape header; row-major data; rank-0 scalars (`S`, `Scalar`); a ring of 16 slots × 3,072 cells; `KEEP`, `Keep: name`, `SET` | apl.fth |
| A number used as an array is a `DOMAIN ERROR`, never a memory read (6.1 of apl-from-xetal) | `ARR?`, `ARR` |
| `V[ … ]` literals: a ring array when interpreting, a pooled one inside a definition | `V[` |
| Printing by rank: vectors on a line, matrices right-aligned, a blank line between planes; APL's high minus (`¯1`) | `SHOW` (`⎕`) |
| One arity per verb: `Shape`/`Reshape`, `Reverse`/`Rotate`, `Ravel`/`Catenate`, `Tally`, `First`/`Take`, `Drop`, `Transpose`, `Compress`, `GradeUp`/`GradeDown`, `Index`, `IndexOf`, `Member`, `Match`, `Iota`, `Offsets` | apl.flt |
| The leading axis by default; `AXIS` and `AXIS2` for any axis (from 1, negative from the end; `AXIS ERROR` beyond the rank); `Axis! f k` mints the Forth word `f[k]` (`Sum[2]`, `Rotate[-1]`) | apl.fth, apl.flt |
| Right-to-left `Reduce!` and `Scan!` (`-/⍳3` is 2) | apl.flt |
| `Each!`, `Zip!` (rank-0 extension, `LENGTH`/`RANK ERROR`), `Outer!` (`∘.×`), `Inner!` (`+.×`) | apl.flt |
| A scalar prelude as lower-case verbs (`add mul max eq …`), so operators take any of them | apl.flt |
| Trains as macros: `Fork!`, `Atop!`, `Selfie!`, `Commute!` (`Mean` is `Sum quot Tally`) | apl.flt |
| APL glyphs as Forth aliases, with APL's axis: `+/` and `⌽` are the last axis, `+⌿` and `⊖` the first | apl.flt |
| Life the APL way: `Rotations` (every rotation by `-1 0 1` on both axes, shape 3 3 n m), summed twice | `LifeStep`, `Life`, `Glider` |

**Different from the plan:**

- **Arrays are typed `array`, not `ℤ…`.** The checker already reads
  `ℤ…` as a two-cell sequence (address and length), so apl-from-xetal
  6.1's spelling would change the meaning of existing code. An unknown
  type name is one cell, and `array` reads clearly.
- **Scalar extension needs `Scalar` (or `S`) in both surfaces.** The
  compile-time extension of 6.1 needs the checker to know argument
  types.
- **Scalar verbs are lower case** (`max`, `eq`), the array verbs
  capitalised (`Max`, `Eq`). The logical ones are `land`, `lor` and
  `lnot`, and multiply is `mul`, so they don't read as the 2D syntax's
  `and`, `or`, `not` and `loop … times` (they would work as names). Comparisons
  give 1 and 0, as in APL, not Forth's −1.
- **`Rotations` is rank 2 only:** it is the `Rotate[1 2]` of 5.4, kept
  to what Life needs.
- **The macros' loops use global variables,** so an operator's function
  must not itself call an operator-made verb.

**Not built: these need the compiler, not a library:**

- APL glyphs as Tuplet names, and derived functions minted on first use
  (apl-from-xetal 6.3): today the glyphs are Forth aliases.
- `Verb[k]` in Tuplet call syntax (5.2): today `f[k]` is a Forth word.
- Nested calls (V8): `Sum(Iota(5))` is still `PERR CALL`, so use the
  postfix form.
- Strands inside call arguments (6.4), call shapes, placeholders and
  overloading by count (section 7), partial application (section 8).
- The `effect` flag in the registry (4.3).
- `apl ⟦ … ⟧` and a hosted APL\360 (section 9): see
  `examples/apl360.fth`.
- An APL REPL that reads ordinary APL syntax over these arrays, with
  ambivalent glyphs minted in Tuplet: planned in
  [apl-repl.md](apl-repl.md) (saga step `apl-repl`).
