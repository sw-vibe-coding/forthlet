\ lowlevel.fth: stack, arithmetic, and division helpers built from primitives.
\ (0= and = moved up to minimal.fth because the comment parsers depend on them.)

\ ---- Single-cell stack helpers ----
: NIP   SWAP DROP ;
: TUCK  SWAP OVER ;
: ROT   >R SWAP R> SWAP ;
: -ROT  ROT ROT ;
\ PICK ( xn..x0 n -- xn..x0 xn ). 0 PICK = DUP; 1 PICK = OVER.
\ Forthlet: (n+1) CELLS, not (n+1)*3 (COR24 cells are 3 bytes).
: PICK  1 + CELLS SP@ + @ ;

\ ---- GH #3: comparison and stack words built on < ----
: ?DUP    DUP IF DUP THEN ;
: >       SWAP < ;
: <=      1 + < ;
: >=      1 - > ;
: <>      = 0= ;
: MIN     OVER OVER < IF DROP ELSE NIP THEN ;
: MAX     OVER OVER < IF NIP ELSE DROP THEN ;

\ RECURSE ( -- )  IMMEDIATE — at compile time, compile the CFA of
\ the in-progress colon-def. CFA = LATEST + CELL + 1 + namelen.
: RECURSE  LATEST @ DUP CELL + C@ 63 AND + CELL 1 + + , ; IMMEDIATE

\ ROLL ( xu xu-1 ... x0 u -- xu-1 ... x0 xu )  rotate u+1 items.
\ 0 ROLL is no-op; 1 ROLL = SWAP; 2 ROLL = ROT.
: ROLL    ?DUP IF SWAP >R 1 - RECURSE R> SWAP THEN ;

\ J ( -- index ) — outer loop index when called from within
\ a nested DO body. Reads RS at offset 3 CELLS (skipping J's own
\ caller IP + inner loop's index/limit).
: J        RP@ 3 CELLS + @ ;

\ ---- Double-cell stack helpers ----
: 2DUP  OVER OVER ;
: 2DROP DROP DROP ;
\ Forthlet: 2SWAP and 2OVER were wrong (2SWAP gave b a d c, 2OVER a b a c d b).
: 2SWAP ( a b c d -- c d a b ) ROT >R ROT R> ;
: 2OVER ( a b c d -- a b c d a b ) 3 PICK 3 PICK ;

\ ---- 0< : signed compare with 0 (Forthlet: was the 24-bit sign bit) ----
: 0<  0 < ;

\ ---- Arithmetic shorthand ----
: 1+      1 + ;
: 1-      1 - ;
: NEGATE  0 SWAP - ;
: ABS     DUP 0< IF NEGATE THEN ;
\ Forthlet: 2* and 2/ (standard; 2/ is an arithmetic shift, so -7 2/ is -4).
: 2*      1 LSHIFT ;
: 2/      DUP 0< IF -1 XOR 1 RSHIFT -1 XOR ELSE 1 RSHIFT THEN ;

\ ---- Division helpers on top of /MOD ----
: /     /MOD SWAP DROP ;
: MOD   /MOD DROP ;

\ ---- CONSTANT / VARIABLE: CREATE a headed entry, then stamp a
\ colon-def CFA at HERE with ,DOCOL and compile a LIT-based body.
\ n CONSTANT NAME   → NAME pushes n
\ VARIABLE NAME     → NAME pushes the address of a cell initialised to 0
\ VARIABLE body layout after ,DOCOL: LIT , <addr> , EXIT , <cell>
\ so the address pushed is HERE + 3 CELLS at definition time (LIT, addr, EXIT).
: CONSTANT  CREATE ,DOCOL ['] LIT , , ['] EXIT , ;
: VARIABLE  CREATE ,DOCOL HERE @ 3 CELLS + ['] LIT , , ['] EXIT , 0 , ;

\ ---- DO / LOOP / ?DO — IMMEDIATE compilers for the (DO)/(LOOP)/(?DO)
\ primitives. Compile-stack convention during a DO-loop definition:
\   ( body-addr  patch-addr-or-0 )   with patch-addr != 0 only for ?DO.
\ LOOP compiles the backward branch, then patches the forward branch
\ reserved by ?DO if present. DO reserves no forward branch, so it
\ leaves a 0 marker that LOOP's IF/ELSE handles.
: DO    ['] (DO) , HERE @ 0 ; IMMEDIATE
: ?DO   ['] (?DO) , HERE @ 0 , HERE @ SWAP ; IMMEDIATE
: LOOP
  ['] (LOOP) ,
  OVER HERE @ - ,                 \ backward offset to body
  DUP IF
    HERE @ OVER - SWAP !          \ patch ?DO's forward branch
  ELSE
    DROP
  THEN
  DROP
; IMMEDIATE
