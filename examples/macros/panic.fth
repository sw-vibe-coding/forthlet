\ n PANIC" text" prints the text and stops with exit status n.
\ == macro
: PANIC" ( "text<quote>" -- )  (S"-NOW) 0 ARG
  GEN{ S" ." +GEN +GEN-Q S"  panic: {0}" +TEMPLATE +GEN-Q S"  CR HALT" +GEN GEN-EVAL ; IMMEDIATE
\ == uses
: FAIL  3 PANIC" out of cheese" ;
FAIL
