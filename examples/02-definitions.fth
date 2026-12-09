\ New words with : NAME ... ;  The ( -- ) comment is the stack effect.
: SQUARE ( n -- n*n )  DUP * ;
: CUBE   ( n -- n^3 )  DUP SQUARE * ;
5 SQUARE .
3 CUBE .
: GREET ( -- )  ." Hello from Forthlet's Forth" CR ;
GREET
