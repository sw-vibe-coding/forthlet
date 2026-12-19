\ Fold! -- higher-order code generation. Fold! name op init makes a
\ verb that combines the numbers in an array with op, starting at init.
\ op is an operator or inline Forth between the bracket glyphs; it sees
\ ( acc x ) and leaves the new acc. The .flt sources above show the
\ Tuplet version (proposed syntax); here it is lowered by hand to Forth.

\ ---- The macro --------------------------------------------------------
: FOLD: ( "name" "op | [[ forth ... ]]" "init" -- )
  WORD COUNT 0 ARG
  WORD COUNT 2DUP S" ⟦" S= IF
    2DROP GEN{ BEGIN WORD COUNT 2DUP S" ⟧" S= 0= WHILE #GEN @ IF +GEN-BL THEN +GEN REPEAT 2DROP
    }GEN 1 ARG
  ELSE 1 ARG THEN
  WORD COUNT 2 ARG
  GEN{ S" : {0} ( a n -- r ) {2} SWAP 0 ?DO OVER I CELLS + @ {1} LOOP SWAP DROP ;" +TEMPLATE
  GEN-EVAL ;

\ ---- Run time versus compile time --------------------------------------
CREATE XS 3 , 1 , 4 , 1 , 5 ,
\ A run-time fold takes the operator as an execution token and EXECUTEs
\ it for every element ...
: FOLD ( a n init xt -- r ) ROT 0 ?DO 2 PICK I CELLS + @ SWAP DUP >R EXECUTE R> LOOP DROP SWAP DROP ;
." Run time:     " XS 5 0 ' + FOLD . CR
\ ... Fold! writes a verb with the operator inlined: no EXECUTE.
FOLD: SUM + 0
." Compile time: " XS 5 SUM . CR
SEE FOLD
SEE SUM
CR

\ ---- A family of folds -------------------------------------------------
." What each Fold! call becomes:" CR
1 SHOW-GEN !
FOLD: PRODUCT * 1
FOLD: BIGGEST MAX -1000000
FOLD: SMALLEST MIN 1000000
FOLD: SQUARES ⟦ DUP * + ⟧ 0
FOLD: EVENS ⟦ 1 AND 0= - ⟧ 0
FOLD: DIGITS ⟦ SWAP 10 * + ⟧ 0
0 SHOW-GEN !
." XS = 3 1 4 1 5" CR
." product " XS 5 PRODUCT .  ." biggest " XS 5 BIGGEST .  ." smallest " XS 5 SMALLEST . CR
." sum of squares " XS 5 SQUARES .  ." evens " XS 5 EVENS .  ." as digits " XS 5 DIGITS . CR
CR

\ ---- App: a class report -----------------------------------------------
\ Every statistic is one Fold! call; the report just runs them.
CREATE SCORES  72 , 95 , 58 , 81 , 66 , 90 , 47 , 88 ,
8 CONSTANT #SCORES
FOLD: TOTAL + 0
FOLD: PASSED ⟦ 60 < 0= - ⟧ 0
FOLD: HONOURS ⟦ 90 < 0= - ⟧ 0
: REPORT ( -- )
  ." Scores:  " #SCORES 0 ?DO SCORES I CELLS + @ . LOOP CR
  ." Mean:    " SCORES #SCORES TOTAL #SCORES / . CR
  ." Best:    " SCORES #SCORES BIGGEST . CR
  ." Worst:   " SCORES #SCORES SMALLEST . CR
  ." Passed:  " SCORES #SCORES PASSED . ." of " #SCORES . CR
  ." Honours: " SCORES #SCORES HONOURS . CR ;
." Class report:" CR
REPORT
CR

\ ---- Composing and testing ----------------------------------------------
\ Compose! name f g: a verb that runs f, then g.
: COMPOSE: ( "name" "f" "g" -- )
  WORD COUNT 0 ARG  WORD COUNT 1 ARG  WORD COUNT 2 ARG
  GEN{ S" : {0} {1} {2} ;" +TEMPLATE GEN-EVAL ;
\ Examples! verb in out ...: a test word that checks each pair.
: CHECK ( got want -- ) = IF ." ok " ELSE ." FAIL " THEN ;
: EXAMPLES: ( "verb" "in" "out" ... -- )
  WORD COUNT 0 ARG
  GEN{ S" : TEST-{0} " +TEMPLATE
  BEGIN WORD DUP C@ WHILE
    COUNT +GEN +GEN-BL 0 ARG@ +GEN +GEN-BL WORD COUNT +GEN S"  CHECK " +GEN
  REPEAT DROP
  S" ;" +GEN GEN-EVAL ;
: SQ ( n -- n*n ) DUP * ;
1 SHOW-GEN !
COMPOSE: FOURTH SQ SQ
EXAMPLES: FOURTH 2 16 3 81 -1 1
0 SHOW-GEN !
TEST-FOURTH CR

\ The same idea as 2D macros: compile the Tuplet source that mints Fold!
\ and Compose! (macro-fold.flt, above). After this, at the prompt, try
\   Fold! Total + 0         Total(3, 9, 4)
\   MACROS                  .MACRO Fold!
INCLUDE tuplet.fth
FLT tuplet/macro-fold.flt TUPLET
MACROS
.MACRO Fold!
