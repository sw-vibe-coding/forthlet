\ FOLD: name op init defines name ( a n -- r ): op folded over an array,
\ with the operator written in, so nothing is passed at run time.
\ == macro
: FOLD: ( "name" "op" "init" -- )
  WORD COUNT 0 ARG  WORD COUNT 1 ARG  WORD COUNT 2 ARG
  GEN{ S" : {0} ( a n -- r ) {2} SWAP 0 ?DO OVER I CELLS + @ {1} LOOP SWAP DROP ;" +TEMPLATE
  GEN-EVAL ;
\ == support
CREATE XS 1 , 2 , 3 , 4 ,
\ == uses
FOLD: SUM + 0
FOLD: PRODUCT * 1
XS 4 SUM . XS 4 PRODUCT . CR
