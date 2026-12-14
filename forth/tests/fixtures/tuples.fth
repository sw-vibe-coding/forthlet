\ Tuples in plain Forth (lib/core/tuples.fth, docs/tuples-in-forth.md).
\ A shape, its field words (PICK on a stack-resident tuple), .SHAPE.
TUPLE: Point x y ;
Point .SHAPE CR
Point SHAPE-N . Point SHAPE-ID . CR
3 4 Point.x . Point.y . DEPTH . 2DROP CR
\ Field words inside a definition: the squared length of a Point.
: NORM2 ( Point -- n )  Point.x DUP * >R  Point.y DUP * >R  2DROP R> R> + ;
3 4 NORM2 . CR
\ Whole tuples: n NDUP, n NDROP, n NSWAP, n NOVER.
1 2 2 NDUP .S CR 4 NDROP
1 2 3 4 2 NSWAP .S CR 4 NDROP
1 2 3 4 2 NOVER .S CR 6 NDROP
1 2 3 3 NDROP DEPTH . CR
\ Boxes: store a tuple, nest one in another, take it apart again.
5 6 Point BOX CONSTANT P1
P1 BOX? . P1 BOX-SHAPE SHAPE-NAME TYPE CR
P1 UNBOX . . CR
P1 Point UNBOX-AS . . CR
TUPLE: Rect origin size ;
P1 10 20 Point BOX Rect BOX CONSTANT R1
R1 UNBOX UNBOX . . UNBOX . . CR
\ Errors: the wrong shape, and something that is not a box.
P1 Rect UNBOX-AS . .
DEPTH . CR
HERE @ UNBOX
DEPTH . CR
\ Counted tuples: [T ... T] gives the cells and their count; they nest.
[T 1 2 3 T] .T CR
[T T] .T CR
[T 1 [T 2 3 T] .T T] .T CR
: THREE  [T 7 8 9 T] ;
THREE . 3 NDROP CR
\ Checked words: a depth guard around a definition.
: ADD + ;
2 1 CHECKED ADD
3 4 ADD . CR
5 ADD
DEPTH . CR
: BAD DUP ;
1 1 CHECKED BAD
7 BAD
DEPTH . CR
: CALLS-ADD ( a b c -- n )  ADD ADD ;
1 2 3 CALLS-ADD . CR
0 0 CHECKED NOSUCH
\ A shape with no fields.
TUPLE: Unit ;
Unit .SHAPE SPACE Unit SHAPE-N . CR
