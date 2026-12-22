\ runtime.fth -- the first checks and runtime, for the fixtures
\ (fixtures/check-*, flow-*, approx-*, run-*). The arity and plot checks
\ still read a few bytes of the source; the flow and approx words parse
\ the fixture's words, and approx computes. The real
\ checker and compiler are src/registry.fth, src/parser.fth and
\ src/compiler.fth; these stay because the fixtures run them on both
\ hosts (sw-cor24-forth has no CREATE/DOES>). ASCII only.

\ ---- Arity checks ---------------------------------------------------------
: WEXP ( -- ) ." expected " ;
: WACT ( -- ) ." actual " ;
: AOK ( -- ) ." OK ARITY " WEXP 2 . WACT 2 . CR ;
: AER ( -- ) ." error: arity mismatch: " WEXP ;
: AE12 ( -- ) AER 1 . WACT 2 . CR ;
: AE21 ( -- ) AER 2 . WACT 1 . CR ;
\ TCHK ( a -- ) a tuple assignment's arity, from its source bytes at a.
: TCHK ( a -- ) DUP 1 + C@ 44 = IF DUP 8 + C@ 99 = IF DROP AOK ELSE DROP AE21 THEN EXIT THEN DUP 5 + C@ 99 = IF DROP AE12 ELSE DROP AE21 THEN ;

\ ---- Operators --------------------------------------------------------------
: OMAX ( a b -- ) OVER OVER < IF SWAP DROP ELSE DROP THEN . ;
: OMAX2 ( a b -- ) OVER OVER < IF . . ELSE SWAP . . THEN ;
: OMIN2 ( a b -- ) OVER OVER < IF SWAP . . ELSE . . THEN ;
: ODIV ( a b -- ) /MOD . ;
: ODIV2 ( a b -- ) /MOD . . ;

\ ---- Splicing, flows, approx --------------------------------------------
: PC3 ( -- ) ." PLOT " 3 . 4 . 4 . CR ;
: PC1 ( -- ) ." PLOT " 1 . 4 . 4 . CR ;
\ PLOTCHK ( a -- ) a plot call's splice, from its source bytes at a.
: PLOTCHK ( a -- ) DUP 1 + C@ 99 = IF DROP PC3 ELSE DROP PC1 THEN ;

\ ---- Flows and approx: parsed from the fixture's words ----------------------
\ A fixture's source is ASCII words separated by blanks and ended by ~
\ (126): a <- b,  verb <| data,  var <-(+) 5,  a <-(op) b,  a <-(fact),
\ a approx b +/- p %,  if 100 approx 102 +/- 5 % then X else Y end.
: FSKIP ( a -- a' ) BEGIN DUP C@ 32 = WHILE 1 + REPEAT ;
: FEND ( a -- a' ) BEGIN DUP C@ DUP 32 = SWAP 126 = OR 0= WHILE 1 + REPEAT ;
\ FWORD ( a -- a' w n ) the next word w n, and the address after it.
: FWORD ( a -- a' w n ) FSKIP DUP FEND SWAP OVER OVER - ;
\ FIS ( w n c1 c2 -- f ) is the word the two characters c1 c2?
: FIS ( w n c1 c2 -- f ) >R >R 2 = IF DUP C@ R> = SWAP 1 + C@ R> = AND ELSE DROP R> R> DROP DROP 0 THEN ;
\ FPAREN ( w n -- c | 0 ) the first character after a ( in the word, or 0.
: FPAREN ( w n -- c ) 0 SWAP 0 DO OVER I + C@ 40 = IF DROP DUP I + 1 + C@ THEN LOOP SWAP DROP ;
: FLETTER? ( c -- f ) 32 OR DUP 97 < 0= SWAP 123 < AND ;
\ FCHK ( a -- ) a flow's kind, from the arrow between its words:
\ 1 copy (<- ->), 2 pipe (<| |>), 3 compound assignment with an operator
\ (<-(+)), 4 with a verb (<-(op) b, b (op)-> a), 5 a verb on one value (a <-(fact)).
: FCHK ( a -- ) FWORD 2DROP FWORD ROT FSKIP C@ 126 = >R
  OVER OVER FPAREN ?DUP IF R> SWAP FLETTER? IF IF 5 ELSE 4 THEN ELSE DROP 3 THEN . DROP DROP EXIT THEN
  R> DROP OVER OVER 60 124 FIS >R 124 62 FIS R> OR IF 2 ELSE 1 THEN . ;
\ FNUM ( w n -- v ) the decimal number a word spells.
: FNUM ( w n -- v ) 0 SWAP 0 DO 10 * OVER I + C@ 48 - + LOOP SWAP DROP ;
: FABS ( n -- u ) DUP 0 < IF 0 SWAP - THEN ;
\ APPROX? ( a b p -- f ) is a within p percent of b: |a - b| * 100 <= p * |b|?
: APPROX? ( a b p -- f ) >R SWAP OVER - FABS 100 * SWAP FABS R> * > 0= ;
\ APPCHK ( a -- ) a approx b +/- p %: APPROX 1 when it has that shape, else 0.
: APPCHK ( a -- ) FWORD 2DROP FWORD SWAP DROP 6 = >R FWORD 2DROP FWORD DROP C@ 43 = >R
  FWORD 2DROP FWORD DROP C@ 37 = R> AND R> AND SWAP DROP ." APPROX " IF 1 ELSE 0 THEN . CR ;
VARIABLE FA  VARIABLE FB  VARIABLE FP
\ APPIF ( a -- ) if A approx B +/- P % then X else Y end: compute the
\ predicate, then print the branch it takes.
: APPIF ( a -- ) FWORD 2DROP FWORD FNUM FA ! FWORD 2DROP FWORD FNUM FB ! FWORD 2DROP FWORD FNUM FP !
  FWORD 2DROP FWORD 2DROP FWORD >R >R FWORD 2DROP FWORD ROT DROP
  FA @ FB @ FP @ APPROX? IF DROP DROP R> R> ELSE R> R> DROP DROP THEN ." BRANCH " TYPE$ CR ;

\ ---- Power ------------------------------------------------------------------
\ PMUL is the prim/forth "RMUL" bridge in examples/power.flt.
: PMUL ( a b -- a*b ) * ;
: POW ( b e -- b^e ) 1 SWAP BEGIN DUP 0= IF DROP SWAP DROP -1 ELSE >R OVER PMUL R> 1 - 0 THEN UNTIL ;
: PE ( -- ) ." error: precondition failed: e > 0" CR ;
: AE ( -- ) ." error: arity mismatch: Power expects 2 inputs, got 1" CR ;
: UE ( -- ) ." error: unknown word: Powr" CR ;
\ PWR ( b e -- ) Power with its precondition (e > 0), printed.
: PWR ( b e -- ) DUP 1 < IF DROP DROP PE ELSE POW . THEN ;
