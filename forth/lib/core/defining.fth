\ defining.fth -- standard CREATE, DOES> and >BODY (Forthlet; not in
\ forth-in-forth, whose CREATE primitive only lays down a header).
\
\ A word made by CREATE is a colon definition with a fixed shape:
\   xt:      DOCOL
\   xt+1c:   LIT
\   xt+2c:   body address (xt+5c)
\   xt+3c:   EXIT            DOES> makes these two cells
\   xt+4c:   0               BRANCH <offset to the DOES> code>
\   xt+5c:   body: the data ALLOT and , lay down
\ so it pushes its body address, and DOES> sends it on to the code that
\ follows DOES> in the defining word.

\ The primitive, which only makes a header, under another name.
: (CREATE)  CREATE ;
: CREATE ( "name" -- )
  (CREATE) ,DOCOL ['] LIT ,  HERE @ 3 CELLS + ,  ['] EXIT ,  0 , ;

\ >BODY ( xt -- addr ) the body of a CREATEd word.
: >BODY  5 CELLS + ;

\ LATEST-XT ( -- xt ) the newest word's execution token.
: LATEST-XT  LATEST @ CELL+ DUP C@ 63 AND + 1+ ;

\ (DOES>) runs inside the defining word: its return address is the EXIT
\ that DOES> compiled after it, and the DOES> code starts one cell on.
\ Point the newest word's spare cells at that code, then return.
: (DOES>) ( -- )
  R@ CELL+                      ( does-code )
  LATEST-XT 3 CELLS +           ( does-code slot )
  ['] BRANCH OVER !
  CELL+ DUP >R - R> ! ;         \ offset from the offset cell

: DOES>  ['] (DOES>) , ['] EXIT , ; IMMEDIATE
