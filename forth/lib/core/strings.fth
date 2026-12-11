\ strings.fth -- string literals (Forthlet; not in forth-in-forth).
\ A compiled string is (S") then a length cell then the bytes; (S")
\ pushes the address and length and returns past the bytes.

: (S")  ( -- addr len )  R> DUP CELL+ SWAP @ 2DUP + >R ;
' (S") SEE-STR !   \ so SEE shows inline strings (core/highlevel.fth)

\ S," ( "text<quote>" -- ) compile a length cell and the bytes up to ".
: S,"
  HERE @ 0 ,
  BEGIN KEY DUP 34 = 0= IF C, 0 ELSE DROP -1 THEN UNTIL
  HERE @ OVER - CELL - SWAP ! ;

\ While interpreting, S" leaves a string in one of two buffers that it
\ takes in turn (the standard allows two at a time), and ." prints.
VARIABLE S-BUFS 511 ALLOT
VARIABLE S-NEXT  0 S-NEXT !
: (S"-NOW) ( "text<quote>" -- addr len )
  S-NEXT @ 256 * S-BUFS + DUP          ( start a )
  BEGIN KEY DUP 34 = 0= WHILE OVER C! 1+ REPEAT DROP
  OVER -  S-NEXT @ 1 XOR S-NEXT ! ;
: S"  STATE @ IF ['] (S") , S," ELSE (S"-NOW) THEN ; IMMEDIATE
: ."  STATE @ IF ['] (S") , S," ['] TYPE , ELSE (S"-NOW) TYPE THEN ; IMMEDIATE

\ .( ( "text<paren>" -- ) print text now, while interpreting.
: .(  BEGIN KEY DUP 41 = IF DROP -1 ELSE EMIT 0 THEN UNTIL ; IMMEDIATE

: VER  ." Forthlet Forth" CR ;
