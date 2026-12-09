\ More definitions in Power's 2D style (shown above), each with the Forth it
\ stands for. Each signature is the stack effect.
: FACTORIAL ( n -- f )  1 SWAP 1+ 1 ?DO I * LOOP ;
: TRIANGLE ( n -- t )  0 SWAP 1+ 1 ?DO I + LOOP ;
: CLAMP ( x lo hi -- y )  ROT MIN MAX ;
: ABS' ( x -- y )  DUP 0< IF 0 SWAP - THEN ;
: GCD ( a b -- g )  BEGIN DUP WHILE SWAP OVER MOD REPEAT DROP ;
: NEAR ( a b p -- ok )  >R OVER OVER - ABS 100 * SWAP ABS R> * <= SWAP DROP ;
5 FACTORIAL .   0 FACTORIAL .
10 TRIANGLE .
15 0 10 CLAMP .   -3 0 10 CLAMP .   7 0 10 CLAMP .
-9 ABS' .   9 ABS' .
48 36 GCD .   17 5 GCD .
100 102 5 NEAR .   100 120 5 NEAR .
