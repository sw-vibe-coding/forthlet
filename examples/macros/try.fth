\ TRY: name try catch finally defines name: run try; if it throws n, run
\ catch with n; then run finally, either way. n THROW is standard Forth.
\ == macro
: TRY: ( "name" "try" "catch" "finally" -- )
  WORD COUNT 0 ARG  WORD COUNT 1 ARG  WORD COUNT 2 ARG  WORD COUNT 3 ARG
  GEN{ S" : {0} ['] {1} CATCH ?DUP IF {2} THEN {3} ;" +TEMPLATE GEN-EVAL ;
\ == support
: CHECK ( n -- n*n )  ." checking" CR  DUP 0= IF 42 THROW THEN  DUP * ;
: RISKY  ." trying" CR  5 CHECK . CR  0 CHECK . CR  ." not reached" CR ;
: REPORT ( err -- )  ." caught error " . CR ;
: CLEANUP  ." cleanup runs either way" CR ;
\ == uses
: BOOM  7 THROW ;
TRY: ATTEMPT RISKY REPORT CLEANUP
TRY: ATTEMPT2 BOOM REPORT CLEANUP
ATTEMPT
ATTEMPT2
7 CHECK . CR
