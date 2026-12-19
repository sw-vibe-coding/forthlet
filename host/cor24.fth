\ host/cor24.fth -- what Forthlet's Forth sources need from sw-cor24-forth
\ (FORTHLET_HOST=cor24), loaded before forthlet.fth. COR24 cells are 3
\ bytes. The asm kernel (forth.s) has no S", ." or file words: keep
\ forthlet.fth and its src/ modules to the words both hosts share, or add
\ them here (." is below).
: CELL ( -- n )  3 ;
: CELLS ( n -- n*3 )  CELL * ;
: CELL+ ( a -- a+3 )  CELL + ;

\ ." ( "text<quote>" -- ) print text up to the next quote. The kernel has
\ neither ." nor S", so this one is built from KEY: it reads the source
\ itself, after the space that ends ." (WORD takes that one). Compiled,
\ it lays down a call to (.") and the text as a counted string; at run
\ time (.") prints the string and returns past it. Interpreted, it
\ prints straight away. HERE here is the variable (HERE @ the address).
: (.") ( -- ) R> DUP C@ SWAP 1 + SWAP BEGIN DUP WHILE >R DUP C@ EMIT 1 + R> 1 - REPEAT DROP >R ;
\ XT ( "name" -- xt ) a word's execution token. WORD only reads the
\ source inside a definition, not when typed straight in.
: XT ( "name" -- xt ) WORD FIND DROP ;
VARIABLE '(.")
XT (.") '(.") !
: ." ( "text<quote>" -- )
  STATE @ IF
    '(.") @ , HERE @ 0 C,
    BEGIN KEY DUP 34 = 0= WHILE C, DUP C@ 1 + OVER C! REPEAT DROP DROP
  ELSE BEGIN KEY DUP 34 = 0= WHILE EMIT REPEAT DROP THEN ; IMMEDIATE
