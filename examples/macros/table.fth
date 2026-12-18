\ TABLE: name verb n ... defines one word per n whose value is computed now.
\ == macro
: TABLE: ( "name" "verb" "n..." -- )  WORD COUNT 0 ARG  WORD COUNT 1 ARG
  BEGIN WORD DUP C@ WHILE  COUNT 2 ARG
    GEN{ S" : {0}{2} [ {2} {1} ] LITERAL ;" +TEMPLATE GEN-EVAL
  REPEAT DROP ;
\ == support
: FACTORIAL ( n -- n! )  1 SWAP 1+ 1 ?DO I * LOOP ;
: FIB ( n -- fib )  0 1 ROT 0 ?DO SWAP OVER + LOOP DROP ;
\ == uses
TABLE: FACT FACTORIAL 5 10
TABLE: FIB FIB 10 30
FACT10 . FIB30 . CR
