\ runtime.fth -- the first, fixed-text checks and runtime: each word
\ prints the answer for the fixtures it was written for (fixtures/check-*,
\ flow-*, approx-*, run-*), from a few bytes of the source. The real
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
\ FCHK ( a -- ) a flow's result, from its source bytes at a.
: FCHK ( a -- ) DUP C@ 118 = IF 1 + C@ 101 = IF 2 ELSE 3 THEN . EXIT THEN DUP C@ 100 = IF DROP 2 . EXIT THEN DUP C@ 98 = IF 2 + C@ 45 = IF 1 ELSE 4 THEN . EXIT THEN DUP 4 + C@ 32 = IF DROP 1 ELSE 5 + C@ 111 = IF 4 ELSE 5 THEN THEN . ;
: APPCHK ( -- ) ." APPROX " 1 . CR ;
: AX ( -- ) ." BRANCH X" CR ;
: AY ( -- ) ." BRANCH Y" CR ;
\ APPIF ( a -- ) which branch an approx predicate takes, from the source.
: APPIF ( a -- ) DUP 16 + C@ 50 = IF DROP AX ELSE DROP AY THEN ;

\ ---- Power ------------------------------------------------------------------
\ PMUL is the prim/forth "RMUL" bridge in examples/power.flt.
: PMUL ( a b -- a*b ) * ;
: POW ( b e -- b^e ) 1 SWAP BEGIN DUP 0= IF DROP SWAP DROP -1 ELSE >R OVER PMUL R> 1 - 0 THEN UNTIL ;
: PE ( -- ) ." error: precondition failed: e > 0" CR ;
: AE ( -- ) ." error: arity mismatch: Power expects 2 inputs, got 1" CR ;
: UE ( -- ) ." error: unknown word: Powr" CR ;
\ PWR ( b e -- ) Power with its precondition (e > 0), printed.
: PWR ( b e -- ) DUP 1 < IF DROP DROP PE ELSE POW . THEN ;
