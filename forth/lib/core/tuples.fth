\ tuples.fth -- tuples in plain Forth (docs/tuples-in-forth.md).
\
\ Forth is untyped: a word's stack effect is a comment. A tuple names
\ the cells that travel together, so the arity and the field names are
\ in the code, not only in the comments. Two representations:
\   on the stack  x1 .. xn, top is the last field: costs nothing at run
\                 time (Point.x is a PICK, NDUP is n PICKs)
\   boxed         BOX copies the cells to the dictionary and gives one
\                 address, for storing a tuple in a variable or nesting
\                 it in another; UNBOX puts the cells back
\
\ TUPLE: Point x y ;      a shape: Point ( -- shape ), Point.x, Point.y
\ n NDUP n NDROP n NSWAP n NOVER     whole tuples of n cells
\ BOX UNBOX UNBOX-AS      boxed tuples, with a shape check
\ [T 1 2 3 T]             a counted tuple ( -- 1 2 3 3 ), .T prints it
\ in out CHECKED NAME     wrap NAME in a stack-depth guard

\ ---- Errors ------------------------------------------------------------------
\ TERR{ ( -- ) start an error message; }TERR ( -- ) report it and abort
\ the line (the stacks are reset, the next line runs).
: TERR{  GEN{ S" error: " +GEN ;
: }TERR  }GEN (ABORT) ;

\ ---- Shapes ------------------------------------------------------------------
\ A shape's body:  magic | arity | id | name | field 1 | ... | field n
\ (the names are counted strings, packed).
VARIABLE #SHAPES  0 #SHAPES !
1414548549 CONSTANT TMAGIC   \ "TPLE": marks a shape
: SHAPE-N ( shape -- n )  CELL+ @ ;
: SHAPE-ID ( shape -- id )  2 CELLS + @ ;
: SHAPE-NAME ( shape -- addr u )  3 CELLS + COUNT ;
: SHAPE? ( addr -- f )  @ TMAGIC = ;
\ SHAPE-FIELD ( shape i -- addr u ) the name of field i (from 0).
: SHAPE-FIELD
  >R SHAPE-NAME + R> 0 ?DO COUNT + LOOP COUNT ;
\ .SHAPE ( shape -- ) print it as it was declared: Point ( x y )
: .SHAPE
  DUP SHAPE-NAME TYPE ."  (" DUP SHAPE-N 0 ?DO SPACE DUP I SHAPE-FIELD TYPE LOOP DROP ."  )" ;

\ Names being declared: the shape's, then up to 16 fields of 31 bytes.
CREATE TNAME 32 ALLOT  VARIABLE #TNAME
CREATE TFIELDS 16 32 * ALLOT  VARIABLE #TF
: TFIELD ( i -- addr )  32 * TFIELDS + ;
: T$, ( addr u -- )  DUP C, 0 ?DO DUP I + C@ C, LOOP DROP ;

\ (SHAPE) ( id n "name" -- ) the shape word: it pushes its body.
: (SHAPE)  CREATE TMAGIC , , , ;
\ (FIELD) ( k "name" -- ) a field word: k PICK.
: (FIELD)  CREATE , DOES> @ PICK ;

\ TUPLE: ( "name f1 .. fn ;" -- ) declare a shape and its field words.
\ Field i of n is n-1-i deep, so Point.x is 1 PICK and Point.y is 0 PICK.
: TUPLE:
  WORD COUNT DUP 0= IF TERR{ S" TUPLE: needs a name" +GEN }TERR THEN
  31 MIN DUP #TNAME !  TNAME SWAP CMOVE
  0 #TF !
  BEGIN WORD COUNT DUP 0= IF TERR{ S" TUPLE: " +GEN TNAME #TNAME @ +GEN S"  has no ;" +GEN }TERR THEN
    2DUP S" ;" S= 0= WHILE
    #TF @ 16 = IF TERR{ S" TUPLE: more than 16 fields" +GEN }TERR THEN
    31 MIN #TF @ TFIELD 2DUP C! 1+ SWAP CMOVE  1 #TF +!
  REPEAT 2DROP
  1 #SHAPES +!
  GEN{ #SHAPES @ +GEN-N +GEN-BL #TF @ +GEN-N S"  (SHAPE) " +GEN TNAME #TNAME @ +GEN }GEN EVALUATE
  TNAME #TNAME @ T$,  #TF @ 0 ?DO I TFIELD COUNT T$, LOOP
  #TF @ 0 ?DO
    GEN{ #TF @ 1- I - +GEN-N S"  (FIELD) " +GEN TNAME #TNAME @ +GEN S" ." +GEN
    I TFIELD COUNT +GEN }GEN EVALUATE
  LOOP ;

\ ---- Whole tuples on the stack -----------------------------------------------
\ NDUP ( x1..xn n -- x1..xn x1..xn )
: NDUP  DUP 0 ?DO DUP PICK SWAP LOOP DROP ;
\ NDROP ( x1..xn n -- )
: NDROP  0 ?DO DROP LOOP ;
\ NOVER ( a1..an b1..bn n -- a1..an b1..bn a1..an )
: NOVER  DUP 0 ?DO DUP 2* PICK SWAP LOOP DROP ;
\ NSWAP ( a1..an b1..bn n -- b1..bn a1..an ) n times, roll the deepest a up.
: NSWAP  DUP 2* SWAP 0 ?DO DUP ROLL SWAP LOOP DROP ;

\ ---- Boxed tuples -------------------------------------------------------------
\ A box:  shape | id | x1 | ... | xn   in the dictionary (boxes are not
\ freed: box what you store, keep the rest on the stack).
: TALIGN ( -- )  HERE @ CELL 1- + CELL NEGATE AND HERE ! ;
\ BOX ( x1..xn shape -- addr )
: BOX
  TALIGN HERE @ >R  DUP , DUP SHAPE-ID ,  SHAPE-N DUP CELLS ALLOT
  R@ 2 CELLS + OVER CELLS + SWAP 0 ?DO CELL - TUCK ! LOOP DROP R> ;
\ BOX? ( addr -- f ) does addr hold a box (its id matches its shape)?
: BOX?  DUP @ DUP SHAPE? IF SHAPE-ID SWAP CELL+ @ = ELSE 2DROP 0 THEN ;
\ BOX-SHAPE ( addr -- shape )
: BOX-SHAPE  @ ;
\ UNBOX ( addr -- x1..xn ) the cells back on the stack.
: UNBOX
  DUP BOX? 0= IF TERR{ S" UNBOX: not a tuple box" +GEN }TERR THEN
  DUP 2 CELLS + SWAP @ SHAPE-N 0 ?DO DUP I CELLS + @ SWAP LOOP DROP ;
\ UNBOX-AS ( addr shape -- x1..xn ) UNBOX, if the box has that shape.
: UNBOX-AS
  OVER BOX? 0= IF TERR{ S" UNBOX: not a tuple box" +GEN }TERR THEN
  OVER @ OVER <> IF
    TERR{ S" wrong shape: the box is " +GEN OVER @ SHAPE-NAME +GEN
    S" , expected " +GEN DUP SHAPE-NAME +GEN }TERR THEN
  DROP UNBOX ;

\ ---- Counted tuples ------------------------------------------------------------
\ [T ... T] ( -- x1..xn n ) the cells pushed in between, and their count.
\ They nest: the depths are kept on a small stack of their own.
CREATE TDEPTHS 16 CELLS ALLOT  VARIABLE #TD  0 #TD !
: [T  #TD @ 16 = IF TERR{ S" [T nested more than 16 deep" +GEN }TERR THEN
  DEPTH #TD @ CELLS TDEPTHS + !  1 #TD +! ;
: T]  #TD @ 0= IF TERR{ S" T] without [T" +GEN }TERR THEN
  -1 #TD +!  DEPTH #TD @ CELLS TDEPTHS + @ -
  DUP 0< IF TERR{ S" T] the tuple took cells from below [T" +GEN }TERR THEN ;
\ .T ( x1..xn n -- ) print a counted tuple: ( 1 2 3 )
: .T  ." ( " DUP 0 ?DO DUP I - PICK . LOOP ." )" NDROP ;

\ ---- Checked words -------------------------------------------------------------
\ in out CHECKED NAME ( -- ) wrap NAME: the new NAME checks that the
\ stack holds `in` cells on entry and that NAME leaves `out` in their
\ place, then aborts with an error that names it. Body: out | in | xt | name.
VARIABLE CIN  VARIABLE COUT  VARIABLE CXT
: (CHECKED)  ( "name" -- )
  CREATE COUT @ , CIN @ , CXT @ ,  TNAME #TNAME @ T$,
  DOES> >R
    DEPTH R@ CELL+ @ < IF
      TERR{ S" stack effect: " +GEN R@ 3 CELLS + COUNT +GEN S"  needs " +GEN
      R@ CELL+ @ +GEN-N S" , got " +GEN DEPTH +GEN-N R> DROP }TERR THEN
    DEPTH R@ CELL+ @ - R@ @ +               ( want )
    R@ 2 CELLS + @ SWAP >R EXECUTE
    DEPTH R@ <> IF
      DEPTH R> - R@ @ +                     ( left )
      TERR{ S" stack effect: " +GEN R@ 3 CELLS + COUNT +GEN S"  left " +GEN
      +GEN-N S" , expected " +GEN R@ @ +GEN-N R> DROP }TERR THEN
    R> DROP R> DROP ;
: CHECKED ( in out "name" -- )
  COUT ! CIN !
  WORD DUP COUNT 31 MIN DUP #TNAME ! TNAME SWAP CMOVE
  FIND 0= IF (UNDEFINED) THEN CXT !
  GEN{ S" (CHECKED) " +GEN TNAME #TNAME @ +GEN }GEN EVALUATE ;
