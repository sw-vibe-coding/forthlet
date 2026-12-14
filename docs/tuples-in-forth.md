# Tuples in Forth

Forth is untyped. A word's stack effect, `( x y -- n )`, is a comment
that the system never reads, and a group of cells that belong together
(a point, a quotient and remainder) is just "the top two cells".
`forth/lib/core/tuples.fth` (loaded by `boot.fth`) names those groups.
A tuple puts the arity and the field names in the code itself, and
costs nothing at run time while it stays on the stack.

This is the Forth side of Tuplet's tuples. In Tuplet, a signature
`⎛n e⎠ ───‣ ⎛p⎠` is the stack effect `( n e -- p )`. Tuplet's own tuple
operators (steps 23–24, 39) lower to these words.

Every example below is from `forth/tests/fixtures/tuples.fth`, and its
output is in `tuples.out`.

## Two representations

| | On the stack | Boxed |
|---|---|---|
| What it is | n cells, the last field on top | one address: shape, id, then the n cells, in the dictionary |
| Cost | none: a field is a `PICK` | `BOX` copies n cells and allots n+2 |
| Use it for | passing and returning values (the normal case) | storing a tuple in a variable or constant, or nesting one in another |
| Checked | arity by the word's contract (`CHECKED`) | the shape, by `UNBOX-AS` |

Boxes are never freed. Box what you store and keep the rest on the
stack.

## Shapes and field words

`TUPLE: name f1 … fn ;` declares a shape. It makes three kinds of word:
- `name ( -- shape )`, the shape itself;
- one field word per field, `name.f ( tuple -- tuple f )`, which is a
  `PICK` (field i of n is n-1-i deep);
- a numeric shape id, so two shapes never compare equal.

```forth
TUPLE: Point x y ;
Point .SHAPE CR                 \ Point ( x y )
Point SHAPE-N . Point SHAPE-ID . \ 2 1
3 4 Point.x . Point.y .         \ 3 4   (the tuple stays on the stack)
```

A field word leaves the tuple in place, so a word can read its fields
in any order and drop the tuple at the end:

```forth
: NORM2 ( Point -- n )  Point.x DUP * >R  Point.y DUP * >R  2DROP R> R> + ;
3 4 NORM2 .                     \ 25
```

More words that read a shape:
- `SHAPE-NAME ( shape -- addr u )` gives its name;
- `SHAPE-FIELD ( shape i -- addr u )` gives the name of field i;
- `SHAPE? ( addr -- f )` tells whether addr is a shape.

A shape may have no fields at all (`TUPLE: Unit ;`).

## Whole tuples: NDUP NDROP NSWAP NOVER

These are the classic stack words for a tuple of n cells. Give them n:

```forth
1 2 2 NDUP .S                   \ <4 >1 2 1 2
1 2 3 4 2 NSWAP .S              \ <4 >3 4 1 2
1 2 3 4 2 NOVER .S              \ <6 >1 2 3 4 1 2
1 2 3 3 NDROP DEPTH .           \ 0
```

With a shape, `Point SHAPE-N NDUP` duplicates a Point, whatever its
arity becomes later.

## Boxed tuples: BOX UNBOX UNBOX-AS

- `BOX ( x1..xn shape -- addr )` copies the cells into the dictionary.
- `UNBOX ( addr -- x1..xn )` puts them back on the stack. It checks
  that `addr` really is a box.
- `UNBOX-AS ( addr shape -- x1..xn )` also checks the shape.

Because a box is one cell, it can be a field of another tuple, so
tuples nest:

```forth
5 6 Point BOX CONSTANT P1
P1 UNBOX . .                    \ 6 5
TUPLE: Rect origin size ;
P1 10 20 Point BOX Rect BOX CONSTANT R1
R1 UNBOX UNBOX . . UNBOX . .    \ 20 10 6 5
```

When a check fails, the word reports an error and abandons the rest of
the line, with the stacks reset. The next line runs.

```forth
P1 Rect UNBOX-AS                \ error: wrong shape: the box is Point, expected Rect
HERE @ UNBOX                    \ error: UNBOX: not a tuple box
```

`BOX? ( addr -- f )` and `BOX-SHAPE ( addr -- shape )` inspect a box
without opening it.

## Counted tuples: [T … T]

A counted tuple suits a group whose size is only known at run time.
`[T` records the stack depth, and `T]` pushes how many cells were added
since then. Counted tuples nest, and they work inside definitions too.
`.T` prints one and drops it.

```forth
[T 1 2 3 T] .T                  \ ( 1 2 3 )
[T T] .T                        \ ( )
[T 1 [T 2 3 T] .T T] .T         \ ( 2 3 )( 1 )
: THREE  [T 7 8 9 T] ;
THREE .                         \ 3   (and 7 8 9 below it)
```

The count is n, the same n that `NDUP` and the other whole-tuple words
take, so `[T … T] NDUP` duplicates the whole group.

## Checked words: in out CHECKED name

A stack comment says what a word takes and leaves. `CHECKED` turns that
comment into a run-time check. `in out CHECKED name` wraps an existing
word in a depth guard, under the same name. The guard checks two
things:
- on entry, the stack must hold at least `in` cells;
- on exit, the word must have replaced those `in` cells with exactly
  `out`.

Callers compiled after `CHECKED` get the guarded word.

```forth
: ADD + ;
2 1 CHECKED ADD
3 4 ADD .                       \ 7
5 ADD                           \ error: stack effect: ADD needs 2, got 1
: BAD DUP ;
1 1 CHECKED BAD
7 BAD                           \ error: stack effect: BAD left 2, expected 1
```

These messages have the same form as the errors from the inline-Forth
check in the Tuplet compiler (`error: stack effect: SumSquares 5:50
forth left 2, expected 1`). The guard costs a few `DEPTH` calls on each
call. Use it while you develop a word, or at a trust boundary such as
inline Forth.

## Summary

| Word | Effect |
|---|---|
| `TUPLE: name f1 … fn ;` | declare a shape and its field words `name.f ( t -- t f )` |
| `SHAPE-N SHAPE-ID SHAPE-NAME` | `( shape -- n )`, `( shape -- id )`, `( shape -- addr u )` |
| `SHAPE-FIELD` | `( shape i -- addr u )` |
| `.SHAPE` | `( shape -- )` prints `Point ( x y )` |
| `NDUP NDROP NSWAP NOVER` | whole tuples of n cells: `( … n -- … )` |
| `BOX` | `( x1..xn shape -- addr )` |
| `UNBOX` | `( addr -- x1..xn )` |
| `UNBOX-AS` | `( addr shape -- x1..xn )`, checks the shape |
| `BOX? BOX-SHAPE` | `( addr -- f )`, `( addr -- shape )` |
| `[T … T]` | `( -- x1..xn n )` |
| `.T` | `( x1..xn n -- )` |
| `in out CHECKED name` | wrap name in a stack-depth guard |
