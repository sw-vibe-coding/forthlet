\ Macros: code that writes code at compile time. The .flt sources above
\ show the proposed Tuplet macros; here each one is lowered by hand to the
\ Forth it becomes: a word that builds source text and EVALUATEs it.
\ SHOW-GEN prints every generated line (a | line), like `cargo expand`.
1 SHOW-GEN !

\ ---- 1. Templating: Fields! point x y color --------------------------------
\ One accessor per field name: a template with holes {0} (shape), {1} (field).
: FIELDS ( "shape" "field..." -- )
  WORD COUNT 0 ARG  0
  BEGIN WORD DUP C@ WHILE
    COUNT 1 ARG
    GEN{ S" : {0}.{1} ( p -- addr ) " +TEMPLATE DUP CELLS +GEN-N S"  + ;" +GEN GEN-EVAL
    1+
  REPEAT DROP
  GEN{ S" : /{0} ( -- bytes ) " +TEMPLATE CELLS +GEN-N S"  ;" +GEN GEN-EVAL ;
FIELDS POINT X Y COLOR
CREATE P1  /POINT ALLOT
3 P1 POINT.X !  9 P1 POINT.Y !  P1 POINT.X @ . P1 POINT.Y @ . /POINT . CR

\ ---- 2. Code generation: Enum! color red green blue --------------------------
\ Constants, a count, and a printer whose cases are generated.
: ENUM ( "type" "name..." -- )
  WORD COUNT 0 ARG  0
  BEGIN WORD DUP C@ WHILE
    COUNT 1 ARG  DUP 2 + >R           \ names live in holes 2..9
    1 ARG@ R> ARG
    GEN{ DUP +GEN-N S"  CONSTANT {1}" +TEMPLATE GEN-EVAL
    1+
  REPEAT DROP                          ( count )
  GEN{ S" : .{0} ( n -- ) " +TEMPLATE
  DUP 0 ?DO
    S" DUP " +GEN I +GEN-N S"  = IF DROP ." +GEN +GEN-Q +GEN-BL
    I 2 + ARG@ +GEN +GEN-Q S"  EXIT THEN " +GEN
  LOOP
  S" DROP ." +GEN +GEN-Q S"  ?" +GEN +GEN-Q S"  ;" +GEN GEN-EVAL
  GEN{ +GEN-N S"  CONSTANT #{0}" +TEMPLATE GEN-EVAL ;
ENUM COLOR RED GREEN BLUE
GREEN .COLOR SPACE BLUE .COLOR SPACE #COLOR . CR

\ ---- 3. Higher-order functions -----------------------------------------------
CREATE XS 3 , 1 , 4 , 1 , 5 ,
: SQ ( n -- n*n ) DUP * ;
\ At run time: pass an execution token (' SQ), as Forth always could.
: MAP ( addr n xt -- ) ROT ROT 0 ?DO DUP I CELLS + DUP @ 3 PICK EXECUTE SWAP ! LOOP DROP DROP ;
: FOLD ( addr n init xt -- r ) ROT 0 ?DO 2 PICK I CELLS + @ SWAP DUP >R EXECUTE R> LOOP DROP SWAP DROP ;
XS 5 0 ' + FOLD .  XS 5 1 ' * FOLD .  CR
\ At compile time: Fold! makes a specialised verb with the operator
\ inlined (no EXECUTE per element), as Rust's iterators do.
: FOLD: ( "name" "op" "init" -- )
  WORD COUNT 0 ARG  WORD COUNT 1 ARG  WORD COUNT 2 ARG
  GEN{ S" : {0} ( a n -- r ) {2} SWAP 0 ?DO OVER I CELLS + @ {1} LOOP SWAP DROP ;" +TEMPLATE GEN-EVAL ;
FOLD: SUM + 0
FOLD: PRODUCT * 1
FOLD: BIGGEST MAX -1000000
XS 5 SUM . XS 5 PRODUCT . XS 5 BIGGEST . CR
\ Compose! f g: a new verb that runs f then g.
: COMPOSE: ( "name" "f" "g" -- )
  WORD COUNT 0 ARG  WORD COUNT 1 ARG  WORD COUNT 2 ARG
  GEN{ S" : {0} {1} {2} ;" +TEMPLATE GEN-EVAL ;
COMPOSE: FOURTH SQ SQ
3 FOURTH .  XS 5 ' FOURTH MAP  XS 5 SUM . CR

\ ---- 4. Tests from a table: Examples! sq 3 9 4 16 5 25 ------------------------
: CHECK ( got want -- ) = IF ." ok " ELSE ." FAIL " THEN ;
: EXAMPLES: ( "verb" "in" "out" ... -- )
  WORD COUNT 0 ARG
  GEN{ S" : TEST-{0} " +TEMPLATE
  BEGIN WORD DUP C@ WHILE
    COUNT +GEN +GEN-BL 0 ARG@ +GEN +GEN-BL WORD COUNT +GEN S"  CHECK " +GEN
  REPEAT DROP
  S" ;" +GEN GEN-EVAL ;
EXAMPLES: SQ 3 9 4 16 5 25 -2 4
TEST-SQ CR
0 SHOW-GEN !
