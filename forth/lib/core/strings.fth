\ strings.fth -- string literals (Forthlet; not in forth-in-forth).
\ A compiled string is (S") then a length cell then the bytes; (S")
\ pushes the address and length and returns past the bytes.

: (S")  ( -- addr len )  R> DUP CELL+ SWAP @ 2DUP + >R ;

\ S," ( "text<quote>" -- ) compile a length cell and the bytes up to ".
: S,"
  HERE @ 0 ,
  BEGIN KEY DUP 34 = 0= IF C, 0 ELSE DROP -1 THEN UNTIL
  HERE @ OVER - CELL - SWAP ! ;

: S"  ['] (S") , S," ; IMMEDIATE
: ."  ['] (S") , S," ['] TYPE , ; IMMEDIATE

\ .( ( "text<paren>" -- ) print text now, while interpreting.
: .(  BEGIN KEY DUP 41 = IF DROP -1 ELSE EMIT 0 THEN UNTIL ; IMMEDIATE

: VER  ." Forthlet Forth" CR ;
