\ meta.fth -- metaprogramming words (Forthlet): the standard ones Forth
\ code generators use, and a small kit for generating source text, which
\ Tuplet macros lower to (docs/macros.md).

\ ---- Standard words -------------------------------------------------------
\ COMPILE, ( xt -- ) compile a call (token threading: the xt itself).
: COMPILE,  , ;
\ LITERAL ( x -- ) compile x as a literal.
: LITERAL  ['] LIT , , ; IMMEDIATE
\ GEN-TRACE on: macros print their steps, one per line, each starting
\ with § (bind, template, eval, compile, run): the Macros page's data.
VARIABLE GEN-TRACE  0 GEN-TRACE !
: .XT ( xt -- )  >NAME DUP IF TYPE ELSE 2DROP ." ?" THEN ;
\ (POSTPONED) ( xt -- ) compile xt; (POSTPONED-RUN) ( xt -- ) run it.
: (POSTPONED)  GEN-TRACE @ IF ." §compile " DUP .XT CR THEN , ;
: (POSTPONED-RUN)  GEN-TRACE @ IF ." §run " DUP .XT CR THEN EXECUTE ;
\ POSTPONE ( "name" -- ) compile name's compilation behavior: an
\ IMMEDIATE word is called; any other word is compiled when this runs.
: POSTPONE
  WORD FIND DUP 0= IF DROP (UNDEFINED) THEN
  1 = IF ['] LIT , , ['] (POSTPONED-RUN) ,
  ELSE ['] LIT , , ['] (POSTPONED) , THEN ; IMMEDIATE
\ CHAR ( "c" -- c ) and [CHAR] the first character of the next word.
: CHAR  WORD 1+ C@ ;
: [CHAR]  CHAR ['] LIT , , ; IMMEDIATE
\ CMOVE, CMOVE> and MOVE ( src dst u -- ) copy u bytes.
: CMOVE  0 ?DO OVER I + C@ OVER I + C! LOOP DROP DROP ;
: CMOVE>  BEGIN DUP WHILE 1- >R OVER R@ + C@ OVER R@ + C! R> REPEAT DROP DROP DROP ;
: MOVE  >R OVER OVER < IF R> CMOVE> ELSE R> CMOVE THEN ;
\ DEFER ( "name" -- ) and IS ( xt "name" -- ): a word to fill in later.
: (UNSET)  ." error: deferred word not set" CR ;
: DEFER  CREATE ['] (UNSET) , DOES> @ EXECUTE ;
: IS  ' >BODY ! ;
\ EVALUATE ( addr u -- ) interpret the text, then go on with this line.
: EVALUATE  (EVALUATE) INTERPRET ;

\ ---- Generating source -----------------------------------------------------
\ Text is built in GEN-BUF, then evaluated. (EVALUATE) copies it into
\ the input, so a generator may run another generator.
VARIABLE GEN-BUF 4095 ALLOT
VARIABLE #GEN
: GEN{  0 #GEN ! ;
: }GEN ( -- addr u )  GEN-BUF #GEN @ ;
: +GEN ( addr u -- )  >R GEN-BUF #GEN @ + R@ CMOVE R> #GEN +! ;
: +GEN-C ( c -- )  GEN-BUF #GEN @ + C!  1 #GEN +! ;
: +GEN-BL  32 +GEN-C ;
: +GEN-Q  34 +GEN-C ;   \ a quote: S" text cannot hold one
\ +GEN-N ( n -- ) a number, as text.
: (+DIGITS) ( u -- )  10 /MOD ?DUP IF RECURSE THEN 48 + +GEN-C ;
: +GEN-N ( n -- )  DUP 0< IF 45 +GEN-C NEGATE THEN (+DIGITS) ;

\ SHOW-GEN on: GEN-EVAL prints what it generates first (an expansion view).
VARIABLE SHOW-GEN  0 SHOW-GEN !
\ DRY on: GEN-EVAL only prints (EXPAND turns it on for one generator).
VARIABLE DRY  0 DRY !
: GEN-EVAL ( -- )
  }GEN DRY @ IF ." | " TYPE CR EXIT THEN
  GEN-TRACE @ IF ." §eval " OVER OVER TYPE CR THEN
  SHOW-GEN @ IF ." | " OVER OVER TYPE CR THEN EVALUATE ;
\ EXPAND ( "generator" "args..." -- ) show what a code generator (a
\ macro, lowered) would generate, without defining anything: the
\ Forth form of Tuplet's Expand!, like cargo expand or macroexpand-1.
: EXPAND  -1 DRY !  ' EXECUTE  0 DRY ! ;

\ ---- Templates: text with {0}..{9} holes --------------------------------------
\ ARG ( addr u i -- ) set hole i; +TEMPLATE ( addr u -- ) append the text
\ with each {i} replaced by hole i. This is what a quoted macro body
\ ⌜ ... {name} ... ⌟ lowers to.
\ Each hole keeps its own copy (up to 63 bytes): arguments often come from
\ WORD or S", whose buffers are reused.
VARIABLE ARGS 639 ALLOT
: ARG ( addr u i -- )
  GEN-TRACE @ IF ." §bind {" DUP 48 + EMIT ." } = " >R OVER OVER 63 MIN TYPE CR R> THEN
  64 * ARGS + >R  63 MIN DUP R@ C!  R> 1+ SWAP CMOVE ;
: ARG@ ( i -- addr u )  64 * ARGS + COUNT ;
: HOLE? ( addr -- i -1 | 0 )  \ addr points at "{d}"?
  DUP C@ 123 = IF DUP 2 + C@ 125 = IF
    1+ C@ 48 - DUP 0 < OVER 9 > OR IF DROP 0 ELSE -1 THEN EXIT
  THEN THEN DROP 0 ;
: +TEMPLATE ( addr u -- )
  GEN-TRACE @ IF ." §template " OVER OVER TYPE CR THEN
  BEGIN DUP 0 > WHILE
    OVER HOLE? IF ARG@ +GEN  3 - SWAP 3 + SWAP
    ELSE OVER C@ +GEN-C  1- SWAP 1+ SWAP THEN
  REPEAT DROP DROP ;

\ VALUE ( x "name" -- ) a named number that TO ( x "name" -- ) changes:
\ 1000 TO MACRO-DEPTH.
: VALUE  CREATE , DOES> @ ;
: TO  ' >BODY STATE @ IF POSTPONE LITERAL POSTPONE ! ELSE ! THEN ; IMMEDIATE

\ ---- CATCH and THROW (standard) ----------------------------------------------
\ xt CATCH runs xt; if it (or a word it calls) does n THROW with n not 0,
\ the stacks go back to how they were at CATCH and CATCH gives n, else 0.
\ CATCH-SAVE ( -- a b ) and CATCH-RESTORE ( a b -- ) keep two more cells
\ of state (Tuplet's frame stack sets them). An uncaught THROW prints
\ "uncaught error n" and stops with exit status n (HALT).
DEFER CATCH-SAVE     :NONAME 0 0 ; IS CATCH-SAVE
DEFER CATCH-RESTORE  ' 2DROP IS CATCH-RESTORE
VARIABLE HANDLER  0 HANDLER !
: CATCH ( xt -- 0 | n )
  CATCH-SAVE >R >R  SP@ >R  HANDLER @ >R  RP@ HANDLER !
  EXECUTE
  R> HANDLER !  R> DROP  R> R> 2DROP  0 ;
: UNCAUGHT ( n -- )  ." uncaught error " DUP . CR HALT ;
: THROW ( n -- )
  ?DUP IF
    HANDLER @ 0= IF UNCAUGHT THEN
    HANDLER @ RP!  R> HANDLER !  R> SWAP >R SP! DROP R>  R> R> CATCH-RESTORE
  THEN ;
