\ macros.fth -- template macros (docs/macros.md): Tuplet code that writes
\ Tuplet code, at compile time. New Forth only.
\
\   ▪ Fold! ⎛nameːname  opːverb  initːℤ⎠ ───‣ ⎛code⎠ ⟵ ⌜ … {name} … ⌟
\   Fold! Sum + 0
\
\ Expansion is a pass over the source text, before the parser sees it
\ (EXPAND-SRC, which TUPLET and LOWER-FLT call). A macro's mint is
\ recorded and its rows blanked; each row that calls a macro is replaced
\ by the rows its quotes make, with the holes filled. The result is
\ expanded again, until no calls are left. A row map keeps where each
\ row came from, so errors name the source, or the quote and the call
\ (POS+: "12:9 in the expansion of Fold! at 3:6").
\
\ A macro's body is a quote (one row, ⌜ … ⌟ after ⟵; or a rectangle on
\ the rows below), ⌜ its top-left corner and ⌟ its bottom-right; or a
\ rail whose rows are  for each x [, i] in xs  and  ⌜ … ⌟ ⟶.

\ ---- Limits -------------------------------------------------------------------
64 VALUE MACRO-DEPTH       \ macro calls inside expansions, nested
65536 VALUE MACRO-BYTES    \ text generated for one macro call in the source

\ ---- Text buffers and row maps ------------------------------------------------
65536 CONSTANT XMAX   4096 CONSTANT XROWS
CREATE XA XMAX ALLOT  CREATE XB XMAX ALLOT
\ Where a row came from: MAP > 0 is that row of the source; MAP = -o was
\ made by call o (an origin, below) from its quote's row QR, and its
\ column col is the quote's column col + QC.
CREATE MA XROWS CELLS ALLOT  CREATE QRA XROWS CELLS ALLOT  CREATE QCA XROWS CELLS ALLOT
CREATE MB XROWS CELLS ALLOT  CREATE QRB XROWS CELLS ALLOT  CREATE QCB XROWS CELLS ALLOT
VARIABLE XIN   VARIABLE #XIN   VARIABLE IM  VARIABLE IQR  VARIABLE IQC   \ a pass's input (IM 0: the source)
VARIABLE XOUT  VARIABLE #XOUT  VARIABLE OM  VARIABLE OQR  VARIABLE OQC   \ and its output
VARIABLE XROW   VARIABLE XFULL
\ The map positions are read through (POS+): a pass's input map while
\ expanding, the final one while parsing. CM 0: no map.
VARIABLE CM  VARIABLE CQR  VARIABLE CQC  VARIABLE #CROWS  0 CM !
\ Anchors: where a filled hole made a generated row wider or narrower than
\ its quote. Each is (gen col, drift): from that column on, the quote's
\ column is col less drift. A row's anchors are a run in the pool,
\ start*16 + count.
2048 CONSTANT #ANCH
CREATE APA #ANCH 2* CELLS ALLOT  CREATE APB #ANCH 2* CELLS ALLOT
CREATE ARA XROWS CELLS ALLOT  CREATE ARB XROWS CELLS ALLOT
VARIABLE IAP  VARIABLE IAR  VARIABLE OAP  VARIABLE OAR  VARIABLE #OAP  VARIABLE RANCH0
VARIABLE CAP  VARIABLE CAR
: ANCH+ ( gcol drift -- )
  #OAP @ #ANCH < IF #OAP @ 2* CELLS OAP @ + TUCK CELL+ ! ! 1 #OAP +! ELSE 2DROP THEN ;
\ COPY-ANCH ( r -- ) input row r's anchors, for the row copied out.
: COPY-ANCH
  IAR @ 0= IF DROP EXIT THEN
  1- CELLS IAR @ + @ DUP 16 / SWAP 15 AND OVER + SWAP ?DO
    I 2* CELLS IAP @ + DUP @ SWAP CELL+ @ ANCH+ LOOP ;
\ DRIFT-AT ( col r -- drift ) in the final (or a pass's input) map.
: DRIFT-AT
  CAR @ 0= IF 2DROP 0 EXIT THEN
  1- CELLS CAR @ + @ 0 SWAP DUP 16 / SWAP 15 AND OVER + SWAP ?DO   ( col drift )
    I 2* CELLS CAP @ + DUP @ 3 PICK > IF DROP ELSE CELL+ @ NIP THEN LOOP NIP ;

\ IN-MAP ( r -- m qr qc ) where input row r came from.
: IN-MAP  IM @ 0= IF 0 0 EXIT THEN 1- CELLS >R  R@ IM @ + @  R@ IQR @ + @  R> IQC @ + @ ;
: X+ ( addr u -- )
  DUP #XOUT @ + XMAX > IF 2DROP -1 XFULL ! EXIT THEN
  >R XOUT @ #XOUT @ + R@ CMOVE R> #XOUT +! ;
: X+C ( c -- )  #XOUT @ XMAX < IF XOUT @ #XOUT @ + C! 1 #XOUT +! ELSE DROP -1 XFULL ! THEN ;
: X-SP ( n -- )  0 ?DO 32 X+C LOOP ;
\ X-TRIM ( start -- ) drop the blanks that end the row begun at start.
: X-TRIM  BEGIN #XOUT @ OVER > IF XOUT @ #XOUT @ + 1- C@ 32 = ELSE 0 THEN WHILE -1 #XOUT +! REPEAT DROP ;
\ ROW-END ( m qr qc -- ) end an output row, and record where it came from.
: ROW-END
  XROW @ XROWS < IF XROW @ CELLS >R  R@ OQC @ + !  R@ OQR @ + !  R> OM @ + !
    RANCH0 @ 16 * #OAP @ RANCH0 @ - 15 MIN +  XROW @ CELLS OAR @ + !  #OAP @ RANCH0 !
  ELSE DROP 2DROP -1 XFULL ! THEN
  10 X+C  1 XROW +! ;

\ ---- The input's rows ----------------------------------------------------------
CREATE LST XROWS CELLS ALLOT  VARIABLE #LINES
: LINE+ ( a -- )  #LINES @ XROWS < IF #LINES @ CELLS LST + ! 1 #LINES +! ELSE DROP THEN ;
: LINES! ( -- )
  0 #LINES !  XIN @ LINE+
  XIN @ #XIN @ + XIN @ ?DO I C@ 10 = IF I 1+ XIN @ #XIN @ + < IF I 1+ LINE+ THEN THEN LOOP ;
\ XLINE ( r -- addr u ) row r of the input, without its newline.
: XLINE
  1- DUP CELLS LST + @ SWAP 1+ DUP #LINES @ < IF CELLS LST + @ 1- ELSE DROP XIN @ #XIN @ + THEN
  OVER -  DUP IF 2DUP + 1- C@ 10 = IF 1- THEN THEN  DUP IF 2DUP + 1- C@ 13 = IF 1- THEN THEN ;
\ The first token of each row (-1: none), and the rows that mint macros.
CREATE RTOK XROWS CELLS ALLOT  CREATE DEFROW XROWS ALLOT
: ROWTOKS ( -- )
  #LINES @ 0 ?DO -1 I CELLS RTOK + ! 0 I DEFROW + C! LOOP
  #TOK @ 0 ?DO I TOK T.ROW 1- DUP #LINES @ < IF
    CELLS RTOK + DUP @ 0< IF I SWAP ! ELSE DROP THEN ELSE DROP THEN LOOP ;
: FIRST-TOK ( r -- i | -1 )  1- CELLS RTOK + @ ;
: DEF! ( r1 r2 -- )  #LINES @ MIN 1+ SWAP 1 MAX ?DO 1 I 1- DEFROW + C! LOOP ;

\ ---- Text helpers --------------------------------------------------------------
\ SPLIT ( addr u -- addr' u' row u ) the first row of a text, and the rest.
: SPLIT
  OVER >R 0 BEGIN 2DUP > IF 2 PICK OVER + C@ 10 = 0= ELSE 0 THEN WHILE 1+ REPEAT
  >R  R@ - SWAP R@ + SWAP  DUP IF 1- SWAP 1+ SWAP THEN  R> R> SWAP ;
: -TRAIL ( addr u -- addr u' )  BEGIN DUP IF 2DUP + 1- C@ 32 = ELSE 0 THEN WHILE 1- REPEAT ;
: TRIM ( addr u -- addr' u' )  BEGIN DUP IF OVER C@ 32 = ELSE 0 THEN WHILE 1 /STRING REPEAT -TRAIL ;
: STARTS? ( addr u p n -- f )  2SWAP 2 PICK OVER > IF 2DROP 2DROP 0 EXIT THEN DROP OVER S= ;
\ SPLIT-ARROW ( addr u -- a1 u1 a2 u2 ) the two sides of a row's ⟶, trimmed.
: ARROW-AT ( addr u -- n | -1 )
  DUP 3 < IF 2DROP -1 EXIT THEN
  2 - 0 ?DO DUP I + 3 S" ⟶" S= IF DROP I UNLOOP EXIT THEN LOOP DROP -1 ;
: SPLIT-ARROW
  2DUP ARROW-AT DUP 0< IF DROP TRIM 0 0 EXIT THEN
  >R OVER R@ TRIM  2SWAP R> 3 + /STRING TRIM ;
\ LEAD ( addr u -- n ) leading blanks (-1: the row is blank).
: LEAD  0 ?DO DUP I + C@ 32 = 0= IF DROP I UNLOOP EXIT THEN LOOP DROP -1 ;
: CHARS# ( addr u -- n )  0 -ROT 0 ?DO DUP I + C@ CONT? 0= IF SWAP 1+ SWAP THEN LOOP DROP ;
VARIABLE CEND
: CHAR+ ( a -- a' )  DUP CEND @ < IF 1+ BEGIN DUP CEND @ < IF DUP C@ CONT? ELSE 0 THEN WHILE 1+ REPEAT THEN ;
\ COL-A ( addr u col -- a ) where column col (from 1) of a row starts.
: COL-A  >R OVER + CEND ! R> 1- 0 ?DO CHAR+ LOOP ;
: XALIGN ( -- )  HERE @ 3 + -4 AND HERE ! ;

\ ---- Positions through the map ------------------------------------------------
\ An origin is one macro call: its macro, its position (in the source, or
\ in its parent's quote), its parent, depth, root call, and the bytes
\ generated for the root.
1024 CONSTANT #OMAX  CREATE ORIGS #OMAX 7 * CELLS ALLOT  VARIABLE #ORIG
: ORIG ( o -- a )  1- 7 * CELLS ORIGS + ;
: O.MAC  ORIG @ ;  : O.ROW  ORIG CELL+ @ ;  : O.COL  ORIG 2 CELLS + @ ;
: O.PARENT  ORIG 3 CELLS + @ ;  : O.DEPTH  ORIG 4 CELLS + @ ;  : O.ROOT  ORIG 5 CELLS + @ ;
: O.BYTES ( o -- a )  ORIG 6 CELLS + ;
: M.NAME ( m -- $ )  @ ;
\ .ORIGIN ( o -- ) " in the expansion of Fold! at 3:6", and its parents.
: .ORIGIN
  BEGIN ?DUP WHILE
    S"  in the expansion of " P+  DUP O.MAC M.NAME COUNT P+  S"  at " P+
    DUP O.ROW OVER O.COL 0 (POS)  O.PARENT
  REPEAT ;
: ROOT-POS ( o -- )  O.ROOT DUP O.ROW SWAP O.COL 0 (POS) ;
\ (XPOS) ( row col full -- ) POS+ through the map: the source row, or the
\ quote's position and the call (full), or the call alone (short).
: (XPOS)
  CM @ 0= IF (POS) EXIT THEN
  >R OVER 1 < 2 PICK #CROWS @ > OR IF R> (POS) EXIT THEN
  SWAP 1- CELLS >R                                ( col )  \ R: full off
  R@ CM @ + @ DUP 0 > IF SWAP R> DROP R> (POS) EXIT THEN
  NEGATE SWAP DUP IF DUP R@ CELL / 1+ DRIFT-AT - R@ CQC @ + @ + THEN  R> CQR @ + @ SWAP   ( o qr qc )
  R> IF 0 (POS) .ORIGIN ELSE 2DROP ROOT-POS THEN ;
' (XPOS) IS POS+

\ ---- Macros ------------------------------------------------------------------------
\ A macro's record, laid down when it is minted:
\   +0 name (counted string)  +1 #slots  +2 slots: name kind seq? (3 cells each)
\   +3 #ops  +4 ops: code a b c d (5 cells each)
\ Ops: 1 EMIT (a: a quote, b: a list's name or 0: the output) | 2 EACH (a: element name, b: index name or
\ 0, c: the sequence slot, d: the op after the loop's rows).
\ A quote: +0 text +1 length (rows joined by newlines, dedented) +2 its
\ source row +3 the source column of its left edge.
: KIND-NAME 0 ;  : KIND-VERB 1 ;  : KIND-INT 2 ;  : KIND-CODE 3 ;  : KIND-TEXT 4 ;  : KIND-BLOCK 5 ;
CREATE MACS 64 CELLS ALLOT  VARIABLE #MACS  0 #MACS !
: M.#SL  CELL+ @ ;  : M.SL ( m i -- a )  3 * CELLS SWAP 2 CELLS + @ + ;
: M.#OPS  3 CELLS + @ ;  : M.OP ( m i -- a )  5 * CELLS SWAP 4 CELLS + @ + ;
\ MACRO# ( addr u -- i | -1 ) MACRO ( addr u -- m | 0 ) a macro by name.
: MACRO#
  #MACS @ 0 ?DO I CELLS MACS + @ M.NAME COUNT 2OVER S= IF 2DROP I UNLOOP EXIT THEN LOOP
  2DROP -1 ;
: MACRO  MACRO# DUP 0< IF DROP 0 ELSE CELLS MACS + @ THEN ;
\ MAC+ ( m -- ) register a macro; minting a name again replaces it.
: MAC+
  DUP M.NAME COUNT MACRO# DUP 0< IF DROP #MACS @ 64 < IF #MACS @ CELLS MACS + ! 1 #MACS +! ELSE DROP THEN
  ELSE CELLS MACS + ! THEN ;

\ ---- Minting a macro -------------------------------------------------------------
: MERR ( addr u -- )
  ." PERR MACRO " HERE-ROW? IF CUR T.ROW CUR T.COL ELSE PROW @ 0 THEN .POS SPACE TYPE CR 1 XERRS +! ;
\ MTRACE on: each call prints its steps, one per line, each starting with §
\ (call, bind, seq, each, emit, to, splice, fn, rename, row, end): the data
\ the Macros page steps through (scripts/macro-pages.sh).
VARIABLE MTRACE  0 MTRACE !
\ The slots and the program, while a mint is read (token indices).
CREATE TSL 16 3 * CELLS ALLOT  VARIABLE #TSL
CREATE MOPS 32 5 * CELLS ALLOT  VARIABLE #MOPS
CREATE MLOOPS 16 2* CELLS ALLOT  VARIABLE #MLOOPS
VARIABLE MNAME  VARIABLE MREC
: SLOT-KIND ( rec -- kind | -1 )
  DUP T.KIND K-INT = IF DROP KIND-INT EXIT THEN
  DUP S" name" TEXT= IF DROP KIND-NAME EXIT THEN
  DUP S" verb" TEXT= IF DROP KIND-VERB EXIT THEN
  DUP S" code" TEXT= IF DROP KIND-CODE EXIT THEN
  DUP S" text" TEXT= IF DROP KIND-TEXT EXIT THEN
  DUP S" block" TEXT= IF DROP KIND-BLOCK EXIT THEN
  Z? IF KIND-INT ELSE -1 THEN ;
\ MSLOTS ( -- ok ) after ⎛: name ː kind, or name ː kind … (a sequence: the
\ rest of the call's row), up to ⎠.
: MSLOTS
  0 #TSL !
  BEGIN CLOSE? 0= WHILE
    K-ID K? 0= IF S" a slot is name ː kind" MERR 0 EXIT THEN
    #TSL @ 16 < 0= IF S" too many slots" MERR 0 EXIT THEN
    #TSL @ IF #TSL @ 1- 3 * 2 + CELLS TSL + @ IF S" a sequence slot comes last" MERR 0 EXIT THEN THEN
    P @ #TSL @ 3 * CELLS TSL + !  ADV
    COLON? 0= IF S" a slot needs a kind: name, verb, ℤ, text or block" MERR 0 EXIT THEN ADV
    HERE-ROW? IF CUR SLOT-KIND ELSE -1 THEN
    DUP 0< IF DROP S" slot kinds are name, verb, ℤ, text and block" MERR 0 EXIT THEN
    #TSL @ 3 * 1+ CELLS TSL + !  ADV
    K-ELL K? DUP IF ADV THEN  #TSL @ 3 * 1+ CELLS TSL + @ KIND-BLOCK = OR  #TSL @ 3 * 2 + CELLS TSL + !
    1 #TSL +!  COMMA? IF ADV THEN
  REPEAT ADV -1 ;
\ TSLOT# ( addr u -- i | -1 ) which slot has this name.
: TSLOT#
  #TSL @ 0 ?DO I 3 * CELLS TSL + @ TOK TEXT 2OVER S= IF 2DROP I UNLOOP EXIT THEN LOOP 2DROP -1 ;

\ ---- Quotes: a rectangle of rows, as text ----------------------------------------
CREATE QRAW 4096 ALLOT  VARIABLE #QRAW  CREATE QTXT 4096 ALLOT  VARIABLE #QTXT
VARIABLE IND  VARIABLE QR1  VARIABLE QC1  VARIABLE QR2  VARIABLE QC2
: QR+C ( c -- )  #QRAW @ 4096 < IF QRAW #QRAW @ + C! 1 #QRAW +! ELSE DROP THEN ;
: QTC ( c -- )  #QTXT @ 4096 < IF QTXT #QTXT @ + C! 1 #QTXT +! ELSE DROP THEN ;
: QT+ ( addr u -- )  4096 #QTXT @ - MIN >R QTXT #QTXT @ + R@ CMOVE R> #QTXT +! ;
: CORNER? ( a -- f )  DUP C@ 226 = IF G3 DUP 35996 = OVER 35997 = OR SWAP 35999 = OR ELSE DROP 0 THEN ;
\ QSLICE ( a1 a2 -- ) copy a row's part of the rectangle; the corners are blanks.
: QSLICE  SWAP BEGIN 2DUP > WHILE DUP CORNER? IF 32 QR+C 3 + ELSE DUP C@ QR+C 1+ THEN REPEAT 2DROP ;
\ DEDENT ( -- ) QRAW to QTXT: the common indent and trailing blanks go.
: DEDENT
  9999 IND !
  QRAW #QRAW @ BEGIN DUP WHILE SPLIT LEAD DUP 0< IF DROP ELSE IND @ MIN IND ! THEN REPEAT 2DROP
  IND @ 9999 = IF 0 IND ! THEN
  0 #QTXT !  -1 >R
  QRAW #QRAW @ BEGIN DUP WHILE
    SPLIT R> 0= IF 10 QTC THEN 0 >R
    2DUP LEAD 0< IF 2DROP ELSE IND @ /STRING -TRAIL QT+ THEN
  REPEAT 2DROP R> DROP ;
\ QUOTE, ( row col -- q ) lay down QTXT as a quote.
: QUOTE,
  XALIGN HERE @ >R  R@ 4 CELLS + , #QTXT @ , SWAP , ,
  QTXT HERE @ #QTXT @ CMOVE  #QTXT @ ALLOT XALIGN  R> ;
\ QUOTE-RECT ( -- q ) the rectangle QR1:QC1 to QR2:QC2.
: QUOTE-RECT
  0 #QRAW !
  QR2 @ 1+ QR1 @ ?DO
    I QR1 @ > IF 10 QR+C THEN
    I XLINE 2DUP QC1 @ COL-A >R  QC2 @ 1+ COL-A R> SWAP QSLICE
  LOOP
  DEDENT  QR1 @ QC1 @ IND @ + QUOTE, ;
VARIABLE QUSED  0 QUSED !   \ the last row a quote in this mint covers
\ QUOTE-AT ( -- q | 0 ) at ⌜: the quote up to its bottom-right corner ⌟, on
\ the same row or a later one; P goes past it. ⌝ (top-right) is an error.
: CLOSER? ( i -- f ) TOK T.KIND DUP K-QR = SWAP K-QBR = OR ;
: QUOTE-AT
  P @ BEGIN 1+ DUP #TOK @ < IF DUP CLOSER? 0= ELSE 0 THEN WHILE REPEAT
  DUP #TOK @ < 0= IF DROP S" ⌜ has no ⌟" MERR 0 EXIT THEN
  DUP TOK T.KIND K-QR = IF
    S" a quote ends with ⌟ (its bottom-right corner), not ⌝" CUR T.ROW PROW ! MERR DROP 0 EXIT THEN
  CUR T.ROW QR1 !  CUR T.COL QC1 !  DUP TOK T.ROW QR2 !  DUP TOK T.COL QC2 !
  QR2 @ QUSED !
  1+ P !  QR1 @ QR2 @ DEF!  QUOTE-RECT ;

\ ---- A macro's program ------------------------------------------------------------
: OP+ ( code a b c -- )
  #MOPS @ 32 < 0= IF 2DROP 2DROP EXIT THEN
  #MOPS @ 5 * CELLS MOPS + >R  0 R@ 4 CELLS + !  R@ 3 CELLS + !  R@ 2 CELLS + !  R@ CELL+ !  R> !
  1 #MOPS +! ;
\ MCLOSE ( col -- ) end the for-each loops a row at col is not inside.
: MCLOSE
  BEGIN #MLOOPS @ IF DUP #MLOOPS @ 1- 2* CELLS MLOOPS + @ > 0= ELSE 0 THEN WHILE
    -1 #MLOOPS +!  #MOPS @  #MLOOPS @ 2* CELLS MLOOPS + CELL+ @ 5 * 4 + CELLS MOPS + !
  REPEAT DROP ;
\ RTOKS ( r -- first end ) the tokens of row r right of the rail.
: RTOKS
  DUP FIRST-TOK DUP 0< IF 2DROP 0 0 EXIT THEN
  BEGIN DUP #TOK @ < IF DUP TOK T.ROW 2 PICK = IF DUP TOK T.COL RCOL @ > 0= ELSE 0 THEN ELSE 0 THEN
  WHILE 1+ REPEAT
  DUP BEGIN DUP #TOK @ < IF DUP TOK T.ROW 3 PICK = ELSE 0 THEN WHILE 1+ REPEAT
  ROT DROP ;
: ROW-ERR  S" a macro's rows are  for each x in xs  and  ⌜ … ⌟ ⟶" MERR ;
\ EACH-ROW ( col -- ) for each x [, i] in xs
: EACH-ROW
  ADV  HERE-ROW? IF CUR S" each" TEXT= ELSE 0 THEN 0= IF DROP ROW-ERR EXIT THEN ADV
  K-ID K? 0= IF DROP ROW-ERR EXIT THEN P @ ADV
  COMMA? IF ADV K-ID K? 0= IF 2DROP ROW-ERR EXIT THEN P @ ADV ELSE -1 THEN   ( col a b )
  HERE-ROW? IF CUR S" in" TEXT= ELSE 0 THEN 0= IF DROP 2DROP ROW-ERR EXIT THEN ADV
  K-ID K? IF CUR TEXT TSLOT# ELSE -1 THEN
  DUP 0< IF DROP 2DROP DROP S" for each … in: a sequence slot (xsːname…)" MERR EXIT THEN
  DUP 3 * 2 + CELLS TSL + @ 0= IF DROP 2DROP DROP S" for each … in: a sequence slot (xsːname…)" MERR EXIT THEN
  ADV  >R >R >R 2 R> R> R> OP+
  #MLOOPS @ 16 < IF #MLOOPS @ 2* CELLS MLOOPS + TUCK ! #MOPS @ 1- SWAP CELL+ !  1 #MLOOPS +! ELSE DROP THEN ;
\ MROW ( r -- ) one row of a macro's rail.
: MROW
  DUP QUSED @ > 0= IF DROP EXIT THEN      \ inside a quote that a row above began
  DUP PROW !  RTOKS 2DUP = IF 2DROP EXIT THEN DROP  P !
  CUR T.COL DUP MCLOSE
  CUR S" for" TEXT= IF EACH-ROW EXIT THEN DROP
  K-QL K? IF QUOTE-AT ?DUP 0= IF EXIT THEN
    K-RA K? IF ADV THEN
    HERE-ROW? IF K-ID K? IF P @ ADV ELSE -1 THEN ELSE -1 THEN   \ ⟶ name: to a list
    HERE-ROW? IF 2DROP ROW-ERR EXIT THEN
    1 -ROT 0 OP+ EXIT THEN
  ROW-ERR ;
\ MAC, ( -- m ) lay down the macro read into MNAME, TSL and MOPS.
: MAC,
  XALIGN HERE @ MREC !  5 CELLS ALLOT
  HERE @ MNAME @ TOK TEXT $, XALIGN  MREC @ !
  #TSL @ MREC @ CELL+ !  HERE @ MREC @ 2 CELLS + !  #TSL @ 3 * CELLS ALLOT
  #TSL @ 0 ?DO
    HERE @ I 3 * CELLS TSL + @ TOK TEXT $, XALIGN  MREC @ I M.SL !
    I 3 * 1+ CELLS TSL + @  MREC @ I M.SL CELL+ !
    I 3 * 2 + CELLS TSL + @  MREC @ I M.SL 2 CELLS + !
  LOOP
  #MOPS @ MREC @ 3 CELLS + !  HERE @ MREC @ 4 CELLS + !  #MOPS @ 5 * CELLS ALLOT
  #MOPS @ 0 ?DO
    5 0 DO J 5 * I + CELLS MOPS + @  MREC @ J M.OP I CELLS + ! LOOP
    I 5 * CELLS MOPS + @ 1 = IF                      \ EMIT: the list's name
      I 5 * 2 + CELLS MOPS + @ DUP 0 > IF HERE @ SWAP TOK TEXT $, XALIGN ELSE DROP 0 THEN
      MREC @ I M.OP 2 CELLS + !
    THEN
    I 5 * CELLS MOPS + @ 2 = IF                      \ EACH: names as strings
      HERE @ I 5 * 1+ CELLS MOPS + @ TOK TEXT $, XALIGN  MREC @ I M.OP CELL+ !
      I 5 * 2 + CELLS MOPS + @ DUP 0< IF DROP 0 ELSE HERE @ SWAP TOK TEXT $, XALIGN THEN
      MREC @ I M.OP 2 CELLS + !
    THEN
  LOOP  MREC @ ;
\ DEFINE ( i -- ) the mint at token i: ▪ Name! ⎛slots⎠ ───‣ ⎛code⎠ ⟵ body
: DEFINE
  0 QUSED !
  DUP TOK T.ROW DUP PROW !  DUP DEF!  1+ P !  P @ MNAME !  ADV
  OPEN? 0= IF S" a macro is ▪ Name! ⎛slots⎠ ───‣ ⎛code⎠ ⟵ body" MERR EXIT THEN ADV
  MSLOTS 0= IF EXIT THEN
  MAP? 0= IF S" a macro is ▪ Name! ⎛slots⎠ ───‣ ⎛code⎠ ⟵ body" MERR EXIT THEN ADV
  OPEN? 0= IF S" a macro gives ⎛code⎠" MERR EXIT THEN ADV
  HERE-ROW? IF CUR S" code" TEXT= ELSE 0 THEN 0= IF S" a macro gives ⎛code⎠" MERR EXIT THEN ADV
  CLOSE? 0= IF S" a macro gives ⎛code⎠" MERR EXIT THEN ADV
  K-LA K? 0= IF S" a macro needs ⟵ and a body" MERR EXIT THEN ADV
  0 #MOPS !  0 #MLOOPS !
  K-QL K? IF QUOTE-AT ?DUP 0= IF EXIT THEN 1 SWAP 0 0 OP+ ELSE
  K-RAIL K? IF
    CUR T.COL RCOL !
    UP 0= IF S" the rail has no ╭" MERR EXIT THEN  DOWN 0= IF S" the rail has no ╰" MERR EXIT THEN
    RTOP @ RBOT @ DEF!  PROW @ >R
    RBOT @ RTOP @ 1+ ?DO I MROW LOOP  0 MCLOSE  R> PROW !
  ELSE
  HERE-ROW? 0= IF P @ #TOK @ < IF P @ TOK T.KIND K-QL = ELSE 0 THEN ELSE 0 THEN IF
    QUOTE-AT ?DUP 0= IF EXIT THEN 1 SWAP 0 0 OP+
  ELSE S" a macro body is a quote ⌜ … ⌟ or a rail" MERR EXIT THEN THEN THEN
  MAC, MAC+ ;

\ ---- Calls ---------------------------------------------------------------------------
VARIABLE CMAC  VARIABLE CCOL  VARIABLE CORIG  VARIABLE HYG
CREATE ARGT 32 2* CELLS ALLOT  VARIABLE #ARGT
VARIABLE VS0  VARIABLE VSN  VARIABLE VSNAME
: ARGT+ ( addr u -- )  #ARGT @ 32 < IF #ARGT @ 2* CELLS ARGT + TUCK CELL+ ! ! 1 #ARGT +! ELSE 2DROP THEN ;
: ARGT@ ( j -- addr u )  2* CELLS ARGT + DUP @ SWAP CELL+ @ ;
\ ONE-ARG ( kind -- ok ) take one argument of this kind.
: ONE-ARG
  HERE-ROW? 0= IF DROP 0 EXIT THEN
  DUP KIND-NAME = IF DROP K-ID K? IF CUR TEXT ARGT+ ADV -1 ELSE 0 THEN EXIT THEN
  DUP KIND-VERB = IF DROP CUR TEXT ARGT+ ADV -1 EXIT THEN
  DUP KIND-TEXT = IF DROP K-STR K? IF CUR TEXT 2 - SWAP 1+ SWAP ARGT+ ADV -1 ELSE 0 THEN EXIT THEN
  DUP KIND-INT = IF DROP
    K-NUM K? IF CUR TEXT ARGT+ ADV -1 EXIT THEN
    CUR S" −" TEXT= CUR S" -" TEXT= OR IF
      P @ 1+ DUP #TOK @ < IF TOK DUP T.KIND K-NUM = SWAP T.ROW PROW @ = AND ELSE DROP 0 THEN IF
        CUR T.START  P @ 1+ TOK DUP T.START SWAP T.LEN +  OVER - ARGT+ ADV ADV -1 EXIT THEN THEN
    0 EXIT THEN
  DROP 0 ;
: .KIND ( k -- )
  DUP KIND-NAME = IF DROP ." a name" EXIT THEN  DUP KIND-VERB = IF DROP ." a verb" EXIT THEN
  DUP KIND-TEXT = IF DROP ." a string" EXIT THEN
  DUP KIND-BLOCK = IF DROP ." rows on a rail under the call" EXIT THEN
  KIND-INT = IF ." a number" ELSE ." a quote (not yet)" THEN ;
\ WANTS ( slot -- ) the argument here does not fit the slot.
: WANTS
  ." PERR MACRO " HERE-ROW? IF CUR T.ROW CUR T.COL ELSE PROW @ 0 THEN .POS SPACE
  CMAC @ M.NAME $TYPE ."  wants " DUP CELL+ @ .KIND ."  for " @ $TYPE CR 1 XERRS +! ;
\ BLOCK-ARGS ( -- ) a block slot's rows: those under the call that begin
\ with a rail ┊ right of the call's column, one element each (the text
\ after the ┊). They belong to the call, so they leave the output.
: ROW-CELL ( r -- addr u )  DUP XLINE + >R  FIRST-TOK TOK TEXT +  R> OVER -  TRIM ;
: BLOCK-ROW? ( r -- f )
  DUP #LINES @ > IF DROP 0 EXIT THEN
  FIRST-TOK DUP 0< IF DROP 0 EXIT THEN
  TOK DUP T.KIND K-RAIL = SWAP T.COL CCOL @ > AND ;
: BLOCK-ARGS
  PROW @ 1+ BEGIN DUP BLOCK-ROW? WHILE
    DUP ROW-CELL ARGT+  1 OVER 1- DEFROW + C!  1+ REPEAT DROP ;
\ CALL-ARGS ( -- ok ) the call's arguments, one per slot; a sequence slot
\ takes the rest of the row.
: CALL-ARGS
  0 #ARGT !  0 VSN !  0 VSNAME !
  CMAC @ M.#SL 0 ?DO
    CMAC @ I M.SL DUP 2 CELLS + @ IF
      DUP @ VSNAME !  #ARGT @ VS0 !
      DUP CELL+ @ KIND-BLOCK = IF DROP BLOCK-ARGS ELSE
      BEGIN HERE-ROW? WHILE DUP CELL+ @ ONE-ARG 0= IF WANTS 0 UNLOOP EXIT THEN REPEAT DROP
      THEN
      #ARGT @ VS0 @ - VSN !
    ELSE DUP CELL+ @ ONE-ARG 0= IF WANTS 0 UNLOOP EXIT THEN DROP THEN
  LOOP
  HERE-ROW? IF ." PERR MACRO " CUR T.ROW CUR T.COL .POS SPACE CMAC @ M.NAME $TYPE
    ."  has too many arguments" CR 1 XERRS +! 0 EXIT THEN -1 ;

\ ---- Running a macro: bindings, and filling in quotes -----------------------------
CREATE BINDS 32 4 * CELLS ALLOT  VARIABLE #BINDS
CREATE NUMB 32 12 * ALLOT
\ BIND ( vaddr vu naddr nu -- ) name means value, until #BINDS goes back.
: BIND
  #BINDS @ 32 < 0= IF 2DROP 2DROP EXIT THEN
  MTRACE @ IF ." §bind " 2DUP TYPE ."  = " 2OVER TYPE CR THEN
  #BINDS @ 4 * CELLS BINDS + >R  R@ CELL+ ! R@ ! R@ 3 CELLS + ! R> 2 CELLS + !  1 #BINDS +! ;
: LOOKUP ( addr u -- vaddr vu -1 | 0 )
  #BINDS @ BEGIN DUP WHILE 1-
    DUP 4 * CELLS BINDS + >R  R@ @ R@ CELL+ @ 4 PICK 4 PICK S= IF
      DROP 2DROP R@ 2 CELLS + @ R> 3 CELLS + @ -1 EXIT THEN R> DROP
  REPEAT DROP 2DROP 0 ;
\ NUM$ ( u -- addr u ) a number as text, kept for the binding about to be made.
: NUM$  0 #PBUF ! P#  #BINDS @ 12 * NUMB + DUP >R PBUF SWAP #PBUF @ CMOVE R> #PBUF @ ;
\ The quote's own loop variables (loop x over …): renamed per call, x·1.
CREATE REN 8 2* CELLS ALLOT  VARIABLE #REN
VARIABLE W1A  VARIABLE W1U  VARIABLE W2A  VARIABLE W2U  VARIABLE QREC
: BL? ( c -- f )  DUP 32 = OVER 10 = OR SWAP 13 = OR ;
: NEXT-WORD ( addr u -- addr' u' wa wu )
  BEGIN DUP IF OVER C@ BL? ELSE 0 THEN WHILE 1 /STRING REPEAT
  OVER >R 0 BEGIN 2DUP > IF 2 PICK OVER + C@ BL? 0= ELSE 0 THEN WHILE 1+ REPEAT
  DUP >R /STRING R> R> SWAP ;
: RENAMES ( -- )
  0 #REN !  0 W1U !  0 W2U !
  QREC @ @ QREC @ CELL+ @
  BEGIN DUP WHILE
    NEXT-WORD
    2DUP S" over" S= W1A @ W1U @ S" loop" S= AND IF #REN @ 8 < IF
      W2A @ #REN @ 2* CELLS REN + !  W2U @ #REN @ 2* CELLS REN + CELL+ !  1 #REN +!
      MTRACE @ IF ." §rename " W2A @ W2U @ TYPE ."  -> " W2A @ W2U @ TYPE ." ·" HYG @ N. CR THEN THEN THEN
    W2A @ W1A !  W2U @ W1U !  W2U ! W2A !
  REPEAT 2DROP ;
: RENAMED? ( addr u -- f )
  #REN @ 0 ?DO 2DUP I 2* CELLS REN + DUP @ SWAP CELL+ @ S= IF 2DROP -1 UNLOOP EXIT THEN LOOP 2DROP 0 ;
\ Filling a quote row. DRIFT: the output's columns less the template's,
\ so far; a run of two or more blanks takes it up, so the columns to its
\ right (a rail) stay where the quote has them.
VARIABLE DRIFT  VARIABLE FPREV  VARIABLE TCOL  VARIABLE QA  VARIABLE DRIFT0
: XV+ ( addr u -- )  2DUP CHARS# DRIFT +! X+ ;
\ SEQ? ( addr u -- f ) is this hole {xs…}, the sequence slot, spliced?
: SEQ?
  DUP 3 > 0= IF 2DROP 0 EXIT THEN
  2DUP + 3 - 3 S" …" S= 0= IF 2DROP 0 EXIT THEN
  VSNAME @ 0= IF 2DROP 0 EXIT THEN
  3 - VSNAME @ COUNT S= ;
: SPLICE ( -- )  VSN @ 0 ?DO I IF S"  " XV+ THEN VS0 @ I + ARGT@ XV+ LOOP ;
\ ---- Lists: ⌜ … ⌟ ⟶ name adds the quote's rows to list name; {name…} in a
\ later quote splices them in, one row each ---------------------------------------
CREATE LTXT 16384 ALLOT  VARIABLE #LTXT
CREATE LELS 256 3 * CELLS ALLOT  VARIABLE #LEL
: LEL ( i -- a )  3 * CELLS LELS + ;
: LEL-TEXT ( i -- addr u )  LEL DUP CELL+ @ SWAP 2 CELLS + @ ;
: LIST-ADD ( addr u name$ -- )
  #LEL @ 256 < 0= IF DROP 2DROP EXIT THEN
  OVER #LTXT @ + 16384 > IF DROP 2DROP EXIT THEN
  #LEL @ LEL !
  LTXT #LTXT @ + #LEL @ LEL CELL+ !  DUP #LEL @ LEL 2 CELLS + !
  LTXT #LTXT @ + SWAP DUP #LTXT +! CMOVE  1 #LEL +! ;
\ LIST? ( addr u -- f ) does the macro add to a list of this name?
: LIST?
  CMAC @ M.#OPS 0 ?DO CMAC @ I M.OP DUP @ 1 = IF 2 CELLS + @ ?DUP IF
    COUNT 2OVER S= IF 2DROP -1 UNLOOP EXIT THEN THEN ELSE DROP THEN LOOP 2DROP 0 ;
: LIST-COUNT ( addr u -- n )
  0 #LEL @ 0 ?DO 2 PICK 2 PICK I LEL @ COUNT S= IF 1+ THEN LOOP NIP NIP ;
: ELLIPSIS? ( addr u -- f )  DUP 3 > IF + 3 - 3 S" …" S= ELSE 2DROP 0 THEN ;
: LSEQ? ( addr u -- f )  2DUP ELLIPSIS? IF 3 - LIST? ELSE 2DROP 0 THEN ;
VARIABLE QROW#  VARIABLE QSTART  VARIABLE BIGREPORTED
\ A call after a rail's ┊ (RAILROW: its row) keeps the row's text left of
\ the call on its first generated row (PRE1), and only the rails (┊) on
\ the rest, so the rail goes on through the generated rows.
VARIABLE RAILROW  0 RAILROW !  VARIABLE PRE1
: SKELETON ( addr n -- )
  BEGIN DUP 0 > WHILE
    OVER C@ CONT? IF 1 /STRING ELSE
    DUP 2 > IF OVER 3 S" ┊" S= ELSE 0 THEN IF OVER 3 X+ 3 /STRING ELSE 32 X+C 1 /STRING THEN THEN
  REPEAT 2DROP ;
: PREFIX ( -- )
  RAILROW @ 0= IF CCOL @ 1- X-SP EXIT THEN
  RAILROW @ XLINE 2DUP CCOL @ COL-A NIP OVER -
  PRE1 @ IF X+ 0 PRE1 ! ELSE SKELETON THEN ;
\ ROW-HERE ( -- ) end the row being filled (a list splice starts another).
: ROW-HERE  QSTART @ X-TRIM  CORIG @ NEGATE  QREC @ 2 CELLS + @ QROW# @ +  QREC @ 3 CELLS + @ CCOL @ -  ROW-END ;
\ LSPLICE ( addr u -- ) list name's rows: the first where the hole is, each
\ later one on a row of its own, under it, with the rails (┊) left of it.
VARIABLE LS-D  VARIABLE LS-P  VARIABLE LS-N  VARIABLE LS-1
: LSPLICE
  MTRACE @ IF ." §splice " 2DUP TYPE CR THEN
  DRIFT @ LS-D !  QSTART @ LS-P !  #XOUT @ QSTART @ - LS-N !  -1 LS-1 !
  #LEL @ 0 ?DO
    2DUP I LEL @ COUNT S= IF
      LS-1 @ 0= IF ROW-HERE  #XOUT @ QSTART !  XOUT @ LS-P @ + LS-N @ SKELETON  LS-D @ DRIFT ! THEN
      0 LS-1 !  I LEL-TEXT XV+
    THEN
  LOOP 2DROP ;
\ HOLE-FN ( addr u -- -1 | addr u 0 ) {count of xs} (a sequence or block
\ slot, or a list) and {length of x} (characters), as numbers.
: COUNT-OF ( addr u -- n | -1 )
  2DUP VSNAME @ ?DUP IF COUNT S= ELSE 2DROP 0 THEN IF 2DROP VSN @ EXIT THEN
  2DUP LIST? IF LIST-COUNT EXIT THEN 2DROP -1 ;
: TRFN ( addr u v vu -- v vu )  MTRACE @ IF ." §fn {" 2OVER TYPE ." } = " 2DUP TYPE CR THEN 2SWAP 2DROP ;
: HOLE-FN
  2DUP S" count of " STARTS? IF 2DUP 9 /STRING COUNT-OF DUP 0< IF DROP 0 EXIT THEN
    NUM$ TRFN XV+ -1 EXIT THEN
  2DUP S" length of " STARTS? IF 2DUP 10 /STRING LOOKUP IF CHARS# NUM$ TRFN XV+ -1 EXIT THEN THEN
  0 ;
\ XHOLE ( addr u -- addr' u' -1 | addr u 0 ) at {: a hole whose name is
\ bound (a slot or a for-each name) is filled; other braces stay.
: XHOLE
  2DUP CLOSE-AT DUP 1 < IF DROP 0 EXIT THEN >R
  OVER 1+ R@ 1-
  2DUP SEQ? IF 2DROP SPLICE ELSE
  2DUP LSEQ? IF 3 - LSPLICE ELSE
  HOLE-FN 0= IF LOOKUP 0= IF R> DROP 0 EXIT THEN XV+ THEN THEN THEN
  OVER R@ 1+ CHARS# NEGATE DRIFT +!
  R> 1+ /STRING -1 ;
: IDCHAR? ( c -- f )  DUP ALP OVER DIG OR OVER 46 = OR OVER 33 = OR SWAP 63 = OR ;
: IDEND ( addr u -- n )
  0 BEGIN 2DUP > IF 2 PICK OVER + IDLEN ELSE 0 THEN ?DUP WHILE + REPEAT NIP NIP ;
\ IDENT ( addr u -- addr' u' ) at a name: copied, renamed if it is the quote's
\ loop variable.
: IDENT
  2DUP IDEND >R  OVER R@ X+  OVER R@ RENAMED? IF
    194 X+C 183 X+C 1 DRIFT +!  0 #PBUF ! HYG @ P# PBUF #PBUF @ XV+ THEN
  97 FPREV !  R> /STRING ;
: XBLANKS ( addr u -- addr' u' )
  0 BEGIN 2DUP > IF 2 PICK OVER + C@ 32 = ELSE 0 THEN WHILE 1+ REPEAT
  DUP 1 > DRIFT @ 0= 0= AND IF DUP DRIFT @ - 1 MAX DUP X-SP OVER - DRIFT +! ELSE DUP X-SP THEN
  /STRING ;
: QFILL ( addr u -- )
  0 DRIFT !  32 FPREV !  0 TCOL !
  BEGIN DUP 0 > WHILE
    OVER QA !  DRIFT @ DRIFT0 !
    OVER C@ 123 = IF XHOLE IF 125 FPREV ! ELSE OVER C@ DUP FPREV ! X+C 1 /STRING THEN ELSE
    OVER C@ 32 = IF XBLANKS 32 FPREV ! ELSE
    OVER C@ ALP FPREV @ IDCHAR? 0= AND IF IDENT ELSE
    OVER C@ DUP FPREV ! X+C 1 /STRING THEN THEN THEN
    QA @ 2 PICK QA @ - CHARS# TCOL +!
    DRIFT @ DRIFT0 @ = 0= IF CCOL @ TCOL @ + DRIFT @ + DRIFT @ ANCH+ THEN
  REPEAT 2DROP ;
\ EMIT-QUOTE ( q -- ) the quote's rows, filled in, at the call's column.
VARIABLE TSTART
\ .ROWS ( start -- ) the output rows made since start, as §row lines.
: .ROWS  XOUT @ + XOUT @ #XOUT @ + OVER - BEGIN DUP WHILE SPLIT ." §row " TYPE CR REPEAT 2DROP ;
: EMIT-QUOTE
  QREC !  MTRACE @ IF ." §emit " QREC @ 2 CELLS + @ N. CR THEN  #XOUT @ TSTART !
  RENAMES  0 QROW#  !
  QREC @ @ QREC @ CELL+ @
  BEGIN DUP WHILE
    SPLIT
    CORIG @ O.ROOT O.BYTES @ MACRO-BYTES > IF
      2DROP BIGREPORTED @ CORIG @ O.ROOT = 0= IF CORIG @ O.ROOT BIGREPORTED !
        ." PERR MACRO " 0 #PBUF ! CORIG @ ROOT-POS PBUF #PBUF @ TYPE SPACE CORIG @ O.ROOT O.MAC M.NAME $TYPE
        ."  generated more than " MACRO-BYTES N. ."  bytes (MACRO-BYTES)" CR 1 XERRS +! THEN
    ELSE
      #XOUT @ QSTART !  PREFIX  QFILL  QSTART @ X-TRIM
      #XOUT @ QSTART @ - CORIG @ O.ROOT O.BYTES +!
      CORIG @ NEGATE  QREC @ 2 CELLS + @ QROW# @ +  QREC @ 3 CELLS + @ CCOL @ -  ROW-END
    THEN
    1 QROW# +!
  REPEAT 2DROP
  MTRACE @ IF TSTART @ .ROWS THEN ;
\ EMIT-TO ( q name$ -- ) fill the quote, and add its rows to the list.
VARIABLE LNAME  VARIABLE LX  VARIABLE LR  VARIABLE LA  VARIABLE LRR
: EMIT-TO
  LNAME !  #XOUT @ LX !  XROW @ LR !  #OAP @ LA !  RAILROW @ LRR !  0 RAILROW !
  MTRACE @ IF ." §to " LNAME @ COUNT TYPE CR THEN
  EMIT-QUOTE
  XOUT @ LX @ + #XOUT @ LX @ - BEGIN DUP WHILE SPLIT CCOL @ 1- OVER MIN /STRING LNAME @ LIST-ADD REPEAT 2DROP
  LX @ #XOUT !  LR @ XROW !  LA @ DUP #OAP ! RANCH0 !  LRR @ RAILROW ! ;
DEFER RUN-OPS ( pc to -- )
: OP-A ( pc -- x )  CMAC @ SWAP M.OP CELL+ @ ;
: OP-B ( pc -- x )  CMAC @ SWAP M.OP 2 CELLS + @ ;
: OP-D ( pc -- x )  CMAC @ SWAP M.OP 4 CELLS + @ ;
\ EACH-OP ( pc to -- d to ) the loop's rows, once per element.
VARIABLE EPC
: BLOCK-LOOP? ( pc -- f )  CMAC @ SWAP M.OP 3 CELLS + @  CMAC @ SWAP M.SL CELL+ @ KIND-BLOCK = ;
\ BIND-ELEM ( i -- ) the loop's names for element i (EPC: the op). Over a
\ block, two names are the row's two sides of ⟶; one name, the whole row.
: BIND-ELEM
  VS0 @ + ARGT@
  EPC @ BLOCK-LOOP? EPC @ OP-B AND IF SPLIT-ARROW EPC @ OP-B COUNT BIND THEN
  EPC @ OP-A COUNT BIND ;
: .EACH ( pc -- )
  ." §each " DUP OP-A COUNT TYPE  OP-B ?DUP IF ."  , " COUNT TYPE THEN
  ."  in " VSNAME @ COUNT TYPE CR ;
: EACH-OP
  MTRACE @ IF OVER .EACH THEN
  SWAP VSN @ 0 ?DO
    #BINDS @ SWAP
    DUP EPC !  I BIND-ELEM
    DUP BLOCK-LOOP? 0= IF DUP OP-B ?DUP IF I NUM$ ROT COUNT BIND THEN THEN
    DUP 1+ OVER OP-D RUN-OPS
    SWAP #BINDS !
  LOOP OP-D SWAP ;
:NONAME ( pc to -- )
  BEGIN 2DUP < WHILE
    OVER CMAC @ SWAP M.OP DUP @ 1 = IF DUP 2 CELLS + @ ?DUP IF SWAP CELL+ @ SWAP EMIT-TO ELSE CELL+ @ EMIT-QUOTE THEN
      SWAP 1+ SWAP ELSE DROP EACH-OP THEN
  REPEAT 2DROP ; IS RUN-OPS

\ ---- Expanding one call ------------------------------------------------------------
\ ORIGIN+ ( r col -- o | 0 ) a new origin for the call at row r, column col.
: ORIGIN+
  #ORIG @ #OMAX < 0= IF 2DROP 0 EXIT THEN
  1 #ORIG +!  #ORIG @ ORIG >R
  CMAC @ R@ !  0 R@ 6 CELLS + !
  SWAP IN-MAP                                     ( col m qr qc )
  2 PICK 0 > IF 2DROP R@ CELL+ ! R@ 2 CELLS + !  0 R@ 3 CELLS + !  1 R@ 4 CELLS + !  #ORIG @ R@ 5 CELLS + !
  ELSE 3 ROLL + R@ 2 CELLS + !  R@ CELL+ !  NEGATE DUP R@ 3 CELLS + !
    DUP O.DEPTH 1+ R@ 4 CELLS + !  O.ROOT R@ 5 CELLS + ! THEN
  R> DROP #ORIG @ ;
CREATE CHAIN 80 CELLS ALLOT
\ TOO-DEEP ( o -- ) the error for a call nested deeper than MACRO-DEPTH.
: TOO-DEEP
  ." PERR MACRO " 0 #PBUF ! DUP ROOT-POS PBUF #PBUF @ TYPE ."  macro calls nested deeper than "
  MACRO-DEPTH N. ."  (MACRO-DEPTH):"
  0 SWAP BEGIN ?DUP WHILE OVER 80 < IF 2DUP SWAP CELLS CHAIN + ! THEN SWAP 1+ SWAP O.PARENT REPEAT
  80 MIN DUP 3 MIN 0 ?DO
    DUP 1- I - CELLS CHAIN + @ SPACE DUP O.MAC M.NAME $TYPE ."  at " 0 #PBUF ! DUP O.ROW SWAP O.COL 0 (POS)
    PBUF #PBUF @ TYPE ."  →"
  LOOP DROP ."  …" CR 1 XERRS +! ;
: BLANK-ROW ( r -- )  RAILROW @ IF PREFIX THEN IN-MAP ROW-END ;
\ EXPAND-CALL ( r i -- ) row r calls the macro named by token i.
: EXPAND-CALL
  OVER PROW !  DUP P !  CUR T.COL CCOL !
  CUR TEXT MACRO ?DUP 0= IF
    ." PERR MACRO " CUR T.ROW CUR T.COL .POS ."  unknown macro " CUR TEXT TYPE CR 1 XERRS +!
    DROP BLANK-ROW EXIT THEN
  CMAC !  CUR T.COL CCOL !  ADV
  OVER CCOL @ ORIGIN+ DUP CORIG ! 0= IF DROP BLANK-ROW EXIT THEN
  CORIG @ O.DEPTH MACRO-DEPTH > IF DROP CORIG @ TOO-DEEP BLANK-ROW EXIT THEN
  DROP CALL-ARGS 0= IF BLANK-ROW EXIT THEN
  MTRACE @ IF ." §call " CMAC @ M.NAME $TYPE SPACE PROW @ N. ." :" CCOL @ N. CR
    VSNAME @ IF ." §seq " VSNAME @ COUNT TYPE ."  =" VSN @ 0 ?DO ."  | " VS0 @ I + ARGT@ TYPE LOOP CR THEN THEN
  0 #BINDS !
  CMAC @ M.#SL 0 ?DO CMAC @ I M.SL DUP 2 CELLS + @ 0= IF I ARGT@ ROT @ COUNT BIND ELSE DROP THEN LOOP
  1 HYG +!  0 #LEL !  0 #LTXT !  XROW @ >R  0 CMAC @ M.#OPS RUN-OPS  0 #BINDS !
  MTRACE @ IF ." §end" CR THEN
  XROW @ R> = IF BLANK-ROW ELSE DROP THEN ;   \ it made nothing: an empty row (or the rail)
\ Expand! Name! args: print the expansion of one call (| rows); define nothing.
VARIABLE ES-X  VARIABLE ES-R  VARIABLE ES-A
: SHOW-ROWS ( from -- )
  XOUT @ OVER + #XOUT @ ROT - BEGIN DUP WHILE SPLIT
    2DUP LEAD CCOL @ 1- MIN 0 MAX /STRING ." | " TYPE CR REPEAT 2DROP ;
: CALL-ROW-X ( r i -- )
  DUP TOK S" Expand!" TEXT= 0= IF EXPAND-CALL EXIT THEN
  OVER PROW !  1+ DUP P !  HERE-ROW? IF K-ID K? ELSE 0 THEN 0= IF
    DROP S" Expand! a call: Expand! Name! args" MERR BLANK-ROW EXIT THEN
  #XOUT @ ES-X !  XROW @ ES-R !  #OAP @ ES-A !
  OVER SWAP EXPAND-CALL
  PMODE @ 2 = 0= IF ES-X @ SHOW-ROWS THEN
  ES-X @ #XOUT !  ES-R @ XROW !  ES-A @ DUP #OAP ! RANCH0 !  BLANK-ROW ;

\ ---- The passes --------------------------------------------------------------------
VARIABLE FOUND
: BANG? ( i -- f )  TOK DUP T.KIND K-ID = IF TEXT + 1- C@ 33 = ELSE DROP 0 THEN ;
\ CALL-TOK ( r -- i | -1 ) the row's macro call: its first token, or the
\ token after a rail ┊ on it (RAILROW is then r).
: CALL-TOK
  0 RAILROW !  DUP FIRST-TOK DUP 0< IF NIP EXIT THEN
  DUP BANG? IF NIP EXIT THEN
  BEGIN DUP 1+ #TOK @ < IF DUP 1+ TOK T.ROW 2 PICK = ELSE 0 THEN WHILE
    DUP TOK T.KIND K-RAIL = IF DUP 1+ BANG? IF 1+ SWAP RAILROW ! -1 PRE1 ! EXIT THEN THEN 1+
  REPEAT 2DROP -1 ;
\ PASS ( -- found ) one pass, XIN to XOUT: mint the macros, expand the calls.
: PASS
  XIN @ DUP #XIN @ + TOKENIZE  LINES! ROWTOKS
  IM @ IF IM @ CM ! IQR @ CQR ! IQC @ CQC ! IAP @ CAP ! IAR @ CAR ! ELSE 0 CM ! 0 CAR ! THEN
  #LINES @ #CROWS !
  0 FOUND !
  #TOK @ 0 ?DO I TOK T.KIND K-MINT = IF I 1+ #TOK @ < IF I 1+ BANG? IF
    I DEFINE -1 FOUND ! THEN THEN THEN LOOP
  0 #XOUT !  0 XROW !  0 XFULL !  0 #OAP !  0 RANCH0 !
  #LINES @ 1+ 1 ?DO
    I 1- DEFROW + C@ IF I BLANK-ROW ELSE
    I CALL-TOK DUP 0< 0= IF -1 FOUND ! I SWAP CALL-ROW-X 0 RAILROW !
    ELSE DROP I XLINE X+ I COPY-ANCH I IN-MAP ROW-END THEN THEN
  LOOP
  XFULL @ IF ." PERR MACRO the expanded source is too large" CR 1 XERRS +! THEN
  FOUND @ XFULL @ 0= AND ;
\ EXPAND-SRC ( addr len -- addr' len' ) the source with its macros expanded
\ (the same text when it has none).
: (EXPAND-SRC)
  0 XERRS !  0 #ORIG !  0 HYG !  0 CM !  0 BIGREPORTED !
  #XIN ! XIN !  0 IM !
  XA XOUT !  MA OM !  QRA OQR !  QCA OQC !  APA OAP !  ARA OAR !  0 IAR !
  BEGIN PASS WHILE
    XOUT @ XIN !  #XOUT @ #XIN !  OM @ IM !  OQR @ IQR !  OQC @ IQC !
    XIN @ XA = IF XB ELSE XA THEN XOUT !
    OAP @ IAP !  OAR @ IAR !
    IM @ MA = IF MB QRB QCB ELSE MA QRA QCA THEN OQC ! OQR ! OM !
    IAP @ APA = IF APB ARB ELSE APA ARA THEN OAR ! OAP !
  REPEAT
  XIN @ #XIN @ ;
' (EXPAND-SRC) IS EXPAND-SRC

\ ---- Views ---------------------------------------------------------------------------
\ MACROS ( -- ) list the 2D macros known now (minted by any compile in this
\ session), each with its signature: what Expand! and a call can use.
\ Forth macros are ordinary words: WORDS lists them with the rest.
: .KIND-SHORT ( k -- )
  DUP KIND-NAME = IF DROP ." name" EXIT THEN  DUP KIND-VERB = IF DROP ." verb" EXIT THEN
  DUP KIND-INT = IF DROP ." ℤ" EXIT THEN  DUP KIND-TEXT = IF DROP ." text" EXIT THEN
  KIND-BLOCK = IF ." block" ELSE ." code" THEN ;
: .MACRO ( m -- )
  DUP M.NAME $TYPE ."  ⎛"
  DUP M.#SL 0 ?DO I IF ."   " THEN DUP I M.SL DUP @ $TYPE ." ː" DUP CELL+ @ DUP .KIND-SHORT
    KIND-BLOCK = IF DROP ELSE 2 CELLS + @ IF ." …" THEN THEN LOOP
  DROP ." ⎠ ───‣ ⎛code⎠" ;
: MACROS
  #MACS @ 0= IF ." no macros yet: compile a file that mints one (▪ Name! …)" CR EXIT THEN
  #MACS @ 0 ?DO I CELLS MACS + @ .MACRO CR LOOP ;
VARIABLE LB
\ .EXPANDED ( addr u -- ) a text, with at most one blank row in a row.
: .EXPANDED
  -1 LB !  BEGIN DUP WHILE SPLIT -TRAIL DUP 0= IF 2DROP LB @ 0= IF CR THEN -1 LB !
    ELSE TYPE CR 0 LB ! THEN REPEAT 2DROP ;
\ EXPAND-FLT ( addr len -- ) print the source with its macros expanded
\ (stage 2 of docs/macros.md).
: EXPAND-FLT  EXPAND-SRC .EXPANDED ;
\ STAGES ( addr len -- ) the four stages of docs/macros.md for a source.
: STAGES
  ." == 1. Source" CR  2DUP TYPE CR
  2DUP EXPAND-SRC CM @ IF
    ." == 2. Expanded: each macro call replaced by the code it makes" CR .EXPANDED CR
  ELSE 2DROP ." == 2. Expanded: no macro calls, so the same as the source" CR CR THEN
  COMPILE-SHOW ;

\ $. ( $0 -- ) a counted string or -: zero means "none" (an EACH op's
\ optional index or sequence slot prints -).
: $.  DUP 0= IF DROP ." -" ELSE COUNT TYPE THEN ;
\ .KIND ( n -- ) a slot's declared kind, from KIND-NAME .. KIND-BLOCK.
: .KIND ( n -- )
  DUP 0 = IF ." name" ELSE DUP 1 = IF ." verb" ELSE DUP 2 = IF ." int"
  ELSE DUP 3 = IF ." code" ELSE DUP 4 = IF ." text" ELSE ." block"
  THEN THEN THEN THEN THEN DROP ;
\ MACROS ( -- ) every minted macro's name, in minting order.
: MACROS  #MACS @ 0 ?DO I CELLS MACS + @ M.NAME COUNT TYPE SPACE LOOP CR ;
\ .MACRO ( "name" -- ) one macro: its slots (name and kind) and its ops
\ (EMIT: the quote and where it came from; EACH: element, index, sequence
\ and the op the loop's rows fold into).
: .MACRO ( "name" -- )
  WORD COUNT MACRO DUP 0= IF DROP ." not a macro" CR EXIT THEN
  DUP M.NAME COUNT TYPE ." : " DUP M.#SL . ." slots, " DUP M.#OPS . ." ops" CR
  DUP M.#SL 0 ?DO DUP I M.SL DUP @ COUNT TYPE SPACE CELL+ @ .KIND CR LOOP
  DUP M.#OPS 0 ?DO
    DUP I M.OP DUP @ 1 = IF
      ."   quote: " CELL+ @ DUP @ OVER CELL+ @ TYPE
      ."   (from row " DUP 2 CELLS + @ . ." col " DUP 3 CELLS + @ . ." )" CR DROP
    ELSE DUP @ 2 = IF
      ."   each " DUP CELL+ @ $. SPACE DUP 2 CELLS + @ $. ."  in " DUP 3 CELLS + @ $. ."   after-op " DUP 4 CELLS + @ . CR DROP
    ELSE ."   code " @ . CR DROP THEN THEN
  LOOP DROP ;
