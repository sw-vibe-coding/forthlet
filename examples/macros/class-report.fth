\ FOLD-WITH: name init op... defines name ( a n -- r ): the words to the
\ end of the line fold the array, each step seeing ( acc x ). A class
\ report, every statistic one line.
\ == macro
: FOLD-WITH: ( "name" "init" "op..." -- )
  WORD COUNT 0 ARG  WORD COUNT 1 ARG
  GEN{ S" : {0} ( a n -- r ) {1} SWAP 0 ?DO OVER I CELLS + @" +TEMPLATE
  BEGIN WORD DUP C@ WHILE  +GEN-BL COUNT +GEN  REPEAT DROP
  S"  LOOP SWAP DROP ;" +GEN GEN-EVAL ;
\ == support
CREATE MARKS 72 , 95 , 58 , 81 , 64 ,
\ == uses
FOLD-WITH: TOTAL 0 +
FOLD-WITH: BEST -1000000 MAX
FOLD-WITH: WORST 1000000 MIN
FOLD-WITH: PASSED 0 60 < 0= -
FOLD-WITH: HONOURS 0 90 < 0= -
MARKS 5 TOTAL . MARKS 5 BEST . MARKS 5 WORST . MARKS 5 PASSED . MARKS 5 HONOURS . CR
