\ parser.fth -- Forthlet's 2D parser: mint definitions read from the token
\ buffer that forthlet.fth's lexer fills (TOKENIZE). New Forth only, like
\ src/registry.fth; sw-cor24-forth gets it with the COR24 retrofit.
\
\ Recognised, row by row:
\   ▪ name ː type                      a variable          REG name VAR ...
\   ▪ name ───‣ ⎛f g …⎠  [⟵ v , w …]    a tuple variable    REG name TVAR ...
\   ▪ name ⎛ins⎠ ───‣ ⎛outs⎠ ⟵ body     a verb              REG name in … out …
\   name ⟵ v , w …                     set a tuple         SET name n v …
\   a , b … ⟵ name                     take a tuple apart  GET name n a …
\ A verb's body may hang on a rail: ┊ in the anchor row, in one column
\ from ╭ above to ╰ below (RAIL col top bottom). Any other rail is an
\ error, as is a rail glyph out of its column.
\ Errors print PERR kind row:col and parsing goes on at the next row.

\ ---- The token cursor ---------------------------------------------------
VARIABLE P        \ index of the current token
VARIABLE PROW     \ the row being parsed
VARIABLE PERRS    \ errors so far
VARIABLE PMODE    \ 0 trace (REG, RAIL, SET, GET lines), 1 compile, 2 lower
0 PMODE !
VARIABLE XERRS    \ errors the macro expander found (src/macros.fth)
0 XERRS !
: TRACE? ( -- f )  PMODE @ 0= ;
: CUR ( -- rec )  P @ TOK ;
: END? ( -- f )  P @ #TOK @ < 0= ;
: ADV  1 P +! ;
: HERE-ROW? ( -- f )  END? IF 0 ELSE CUR T.ROW PROW @ = THEN ;
: KIND ( -- k )  HERE-ROW? IF CUR T.KIND ELSE 0 THEN ;
: K? ( k -- f )  KIND = ;
: PUNCT? ( c -- f )  K-PUNCT K? IF CUR T.START C@ = ELSE DROP 0 THEN ;
: OPEN? ( -- f )  K-OPEN K? 40 PUNCT? OR ;
: CLOSE? ( -- f )  K-CLOSE K? 41 PUNCT? OR ;
: COLON? ( -- f )  K-COLON K? 58 PUNCT? OR ;
: COMMA? ( -- f )  44 PUNCT? ;
\ MAP? ( -- f ) the mapping: ───‣, or -> (its ASCII spelling) in a signature.
: MAP? ( -- f )  K-MAP K? K-RA K? OR ;
: TEXT ( rec -- addr u )  DUP T.START SWAP T.LEN ;
: TEXT= ( rec addr u -- f )  ROT TEXT S= ;

\ ---- Positions ----------------------------------------------------------
\ Errors and generated comments name a token as row:col (row:end for col
\ 0). After macro expansion the rows are the expanded text's, so POS+ is
\ deferred: src/macros.fth maps them back to the source, or to the quote
\ and the call ("12:9 in the expansion of Fold! at 3:6").
CREATE PBUF 240 ALLOT  VARIABLE #PBUF
: P+ ( addr u -- )  240 #PBUF @ - MIN 0 MAX >R PBUF #PBUF @ + R@ CMOVE R> #PBUF +! ;
: (P#) ( u -- )  10 /MOD ?DUP IF RECURSE THEN 48 + PBUF #PBUF @ + C! 1 #PBUF +! ;
: P# ( n -- )  DUP 0< IF S" -" P+ NEGATE THEN (P#) ;
\ (POS) ( row col full -- ) row:col, as written.
: (POS)  DROP SWAP P# S" :" P+ ?DUP IF P# ELSE S" end" P+ THEN ;
\ POS+ ( row col full -- ) append a position to PBUF; full 0 is the short
\ form, for comments in generated Forth.
DEFER POS+  ' (POS) IS POS+
: POS$ ( row col full -- addr u )  0 #PBUF ! POS+ PBUF #PBUF @ ;
: .POS ( row col -- )  -1 POS$ TYPE ;

\ PERR ( addr u -- ) report an error at the current token (or the row's end).
: PERR
  ." PERR " TYPE SPACE
  HERE-ROW? IF CUR T.ROW CUR T.COL ELSE PROW @ 0 THEN .POS
  CR 1 PERRS +! ;
\ NEXT-ROW ( -- ) skip to the first token of a later row.
: NEXT-ROW  BEGIN HERE-ROW? WHILE ADV REPEAT ;

\ .NAME ( rec -- ) an identifier, with subscript digits (₂) as digits.
: .NAME
  TEXT OVER + SWAP                     ( end a )
  BEGIN OVER OVER > WHILE
    DUP C@ 226 = IF DUP G3 33408 - 48 + EMIT 3 + ELSE DUP C@ EMIT 1+ THEN
  REPEAT DROP DROP ;

\ ---- Types --------------------------------------------------------------
\ Z? ( rec -- f ) an integer type: ℤ, Z, Int or int.
: Z? ( rec -- f )
  DUP T.KIND K-INT = IF DROP -1 EXIT THEN
  DUP T.KIND K-ID = 0= IF DROP 0 EXIT THEN
  DUP S" Z" TEXT= OVER S" Int" TEXT= OR SWAP S" int" TEXT= OR ;

\ ---- Slot lists: ⎛a b⎠, ⎛nːℤ  eːℤ⎠, (x, y) ---------------------------------
\ Slot names are kept as token indices, cells 0..15; cell 16+i is slot i's
\ field: 0, or 1 + the field's token index when the slot's type is a
\ tuple (aːcoord₂ is the two slots a.x and a.y: see SLOT-TEXT).
CREATE INS 32 CELLS ALLOT   VARIABLE #INS
CREATE OUTS 32 CELLS ALLOT  VARIABLE #OUTS
\ SL+ ( arr n name fld -- arr n' ok ) add slot n (at most 16).
: SL+  2OVER NIP 16 < 0= IF 2DROP 0 EXIT THEN
  >R >R  2DUP CELLS + R> SWAP !  2DUP 16 + CELLS + R> SWAP !  1+ -1 ;
VARIABLE SLN  VARIABLE SLJ
\ ---- Tuple variables minted so far (for SET and GET) ----------------------
CREATE TVARS 32 CELLS ALLOT   VARIABLE #TVARS  \ (token index, fields) pairs
\ TVFLDS: the field names (token indices) of tuple variable j, 16 cells each.
CREATE TVFLDS 16 16 * CELLS ALLOT
: TVFLD ( j i -- tok )  SWAP 16 * + CELLS TVFLDS + @ ;
: TVN ( j -- n )  2* CELLS TVARS + CELL+ @ ;
\ TVAR+ ( i n -- ) record a tuple variable; its fields are in OUTS.
: TVAR+
  #TVARS @ 16 < 0= IF 2DROP EXIT THEN
  DUP 0 ?DO I CELLS OUTS + @  #TVARS @ 16 * I + CELLS TVFLDS + ! LOOP
  #TVARS @ 2* CELLS TVARS + >R  R@ CELL+ !  R> !  1 #TVARS +! ;
\ TVAR# ( rec -- j -1 | 0 ) which tuple variable this name is.
: TVAR#
  TEXT #TVARS @ 0 ?DO
    I 2* CELLS TVARS + @ TOK TEXT 2OVER S= IF 2DROP I -1 UNLOOP EXIT THEN
  LOOP 2DROP 0 ;
\ TVAR? ( rec -- n -1 | 0 ) is this name a tuple variable? n: its fields.
: TVAR?
  TEXT #TVARS @ 0 ?DO
    I 2* CELLS TVARS + @ TOK TEXT 2OVER S= IF
      2DROP I 2* CELLS TVARS + CELL+ @ -1 UNLOOP EXIT THEN
  LOOP 2DROP 0 ;

\ SLOTS ( arr -- n ok ) after ⎛: names (each with an optional ːtype),
\ separated by blanks or commas, up to ⎠.
: SLOTS
  0                                    ( arr n )
  BEGIN
    CLOSE? IF ADV NIP -1 EXIT THEN
    K-ID K? 0= IF NIP 0 EXIT THEN
    P @ SLN !  ADV
    COLON? IF ADV
      K-ID K? IF CUR TVAR# ELSE 0 THEN IF   \ a tuple type: one slot per field
        SLJ !  ADV
        SLJ @ TVN 0 ?DO
          SLN @ SLJ @ I TVFLD 1+ SL+ 0= IF DROP NIP 0 UNLOOP EXIT THEN
        LOOP
      ELSE
        K-INT K? K-ID K? OR IF ADV ELSE NIP 0 EXIT THEN
        K-ELL K? IF ADV                \ a sequence: two cells, xs and xs.n
          SLN @ 0 SL+ 0= IF NIP 0 EXIT THEN  SLN @ -1 SL+ 0= IF NIP 0 EXIT THEN
        ELSE SLN @ 0 SL+ 0= IF NIP 0 EXIT THEN THEN
      THEN
    ELSE SLN @ 0 SL+ 0= IF DROP NIP 0 EXIT THEN THEN
    COMMA? IF ADV THEN
  0 UNTIL ;
: .SLOTS ( arr n -- )
  0 ?DO SPACE DUP I CELLS + @ TOK .NAME  DUP I 16 + CELLS + @ 0< IF ." .n" THEN LOOP DROP ;

\ ---- Rails -------------------------------------------------------------
\ RAIL-AT ( row col -- kind | 0 ) the rail glyph at row:col, if any.
: RAIL-AT
  #TOK @ 0 ?DO
    I TOK T.ROW 2 PICK = IF I TOK T.COL OVER = IF
      I TOK T.KIND DUP K-RTOP = OVER K-RAIL = OR OVER K-RBOT = OR IF
        NIP NIP UNLOOP EXIT THEN DROP
    THEN THEN
  LOOP DROP DROP 0 ;
\ Rails that start with ╭ (row col pairs): each must be claimed by a verb.
CREATE TOPS 64 CELLS ALLOT   VARIABLE #TOPS   VARIABLE CLAIMED  \ bit i: claimed
: TOP+ ( row col -- )  #TOPS @ 2* CELLS TOPS + >R  R@ CELL+ !  R> !  1 #TOPS +! ;
: CLAIM ( row col -- )
  #TOPS @ 0 ?DO
    I 2* CELLS TOPS + DUP @ 3 PICK = SWAP CELL+ @ 2 PICK = AND IF
      1 I LSHIFT CLAIMED @ OR CLAIMED ! THEN
  LOOP 2DROP ;

\ PERR-AT ( addr u row col -- ) report an error at row:col.
: PERR-AT  2SWAP ." PERR " TYPE SPACE .POS CR 1 PERRS +! ;

VARIABLE RCOL  VARIABLE RTOP  VARIABLE RBOT  VARIABLE RBAD
\ UP ( -- ok ) walk the rail up from the anchor row to ╭ (row in RTOP).
: UP
  PROW @ BEGIN 1- DUP RBAD !
    DUP 1 < IF DROP 0 EXIT THEN
    DUP RCOL @ RAIL-AT
    DUP K-RTOP = IF DROP RTOP ! -1 EXIT THEN
    K-RAIL = 0= IF DROP 0 EXIT THEN
  AGAIN ;
\ DOWN ( -- ok ) walk it down to ╰ (row in RBOT).
: DOWN
  #TOK @ 1- TOK T.ROW >R
  PROW @ BEGIN 1+ DUP RBAD !
    DUP R@ > IF DROP R> DROP 0 EXIT THEN
    DUP RCOL @ RAIL-AT
    DUP K-RBOT = IF DROP RBOT ! R> DROP -1 EXIT THEN
    K-RAIL = 0= IF DROP R> DROP 0 EXIT THEN
  AGAIN ;
\ RAIL ( -- ok ) the current token is ┊ in the anchor row.
: RAIL
  CUR T.COL RCOL !
  UP 0= IF S" RAIL" RBAD @ RCOL @ PERR-AT 0 EXIT THEN
  DOWN 0= IF S" RAIL" RBAD @ RCOL @ PERR-AT 0 EXIT THEN
  RTOP @ RCOL @ CLAIM
  TRACE? IF ." RAIL " RCOL @ N. SPACE RTOP @ N. SPACE RBOT @ N. CR THEN -1 ;

\ ---- Definitions -----------------------------------------------------------
\ VERB-BODY ( name -- ) compile or lower a verb whose signature is in INS
\ and OUTS and whose rail is RCOL RTOP RBOT: src/compiler.fth sets it.
DEFER VERB-BODY
\ TAIL: for a verb whose body is inline Forth on its anchor row (forth ⟦ ⟧,
\ prim/forth "…", gen … end, as in examples/inline-forth.flt), the index of
\ its first token; 0 for a verb with a rail.
VARIABLE TAIL  0 TAIL !
: INLINE? ( -- f )
  K-ID K? HERE-ROW? AND 0= IF 0 EXIT THEN
  CUR S" forth" TEXT= CUR S" gen" TEXT= OR CUR S" prim" TEXT= OR ;
\ VERB ( name -- ) after ▪ name ⎛: the signature, then the body.
: VERB  ( name -- )
  ADV INS SLOTS 0= IF DROP DROP S" SIG" PERR EXIT THEN  #INS !
  MAP? 0= IF DROP S" SIG" PERR EXIT THEN ADV
  OPEN? 0= IF DROP S" SIG" PERR EXIT THEN ADV
  OUTS SLOTS 0= IF DROP DROP S" SIG" PERR EXIT THEN  #OUTS !
  K-LA K? 0= IF DROP S" SIG" PERR EXIT THEN ADV
  TRACE? IF
    ." REG " DUP TOK .NAME SPACE
    #INS @ N. INS #INS @ .SLOTS SPACE #OUTS @ N. OUTS #OUTS @ .SLOTS CR
  THEN
  0 TAIL !
  K-RAIL K? IF RAIL ELSE
    INLINE? IF P @ TAIL !  0 RCOL !  PROW @ DUP RTOP ! RBOT !  -1 ELSE
    TRACE? 0= IF S" BODY" PERR THEN 0 THEN THEN   ( name ok )
  TRACE? 0= AND IF VERB-BODY ELSE DROP THEN ;

\ VAR ( name -- ) after ▪ name ː: the type.
: VAR
  ADV HERE-ROW? 0= IF DROP S" VAR" PERR EXIT THEN
  CUR Z? 0= IF DROP S" VAR" PERR EXIT THEN ADV
  TRACE? IF ." REG " TOK .NAME ."  VAR 0 1 TYPE Z HOST CELL" CR ELSE DROP THEN ;

\ VALUES ( name n -- ) after ⟵: n numbers separated by commas, to SET name.
: VALUES
  P @ >R 0                                     \ count them first
  BEGIN K-NUM K? WHILE 1+ ADV COMMA? IF ADV THEN REPEAT   ( name n count )
  TUCK = HERE-ROW? 0= AND 0= IF DROP DROP R> DROP S" TVAR" PERR EXIT THEN
  SWAP TRACE? IF ." SET " TOK .NAME SPACE DUP N. ELSE DROP THEN
  R> P !  ( count )
  0 ?DO TRACE? IF SPACE CUR .TEXT THEN ADV COMMA? IF ADV THEN LOOP
  TRACE? IF CR THEN ;

\ TVAR ( name -- ) after ▪ name ───‣: the fields, then maybe values.
: TVAR
  ADV OPEN? 0= IF DROP S" TVAR" PERR EXIT THEN ADV
  OUTS SLOTS 0= IF DROP DROP S" TVAR" PERR EXIT THEN
  DUP 2 < IF DROP DROP S" TVAR" PERR EXIT THEN     \ a tuple has two or more fields
  OVER OVER TVAR+
  TRACE? IF ." REG " OVER TOK .NAME ."  TVAR 0 " DUP N. ."  FIELDS" OUTS OVER .SLOTS ."  HOST TUPLE" CR THEN DROP
  K-LA K? IF ADV DUP TOK TVAR? DROP VALUES ELSE DROP THEN ;

\ MINT ( -- ) at ▪.
: MINT-ROW
  ADV K-ID K? 0= IF S" MINT" PERR EXIT THEN
  P @ ADV                                   ( name )
  COLON? IF VAR EXIT THEN
  MAP? IF TVAR EXIT THEN
  OPEN? IF VERB EXIT THEN
  DROP S" SIG" PERR ;

\ ---- Rows that use a tuple variable --------------------------------------
\ SET-ROW ( -- ) name ⟵ v , w …
: SET-ROW
  CUR TVAR? 0= IF S" TVAR" PERR EXIT THEN    ( n )
  P @ ADV ADV SWAP VALUES ;
\ GET-ROW ( -- ) a , b … ⟵ name
: GET-ROW
  OUTS 0                                    ( arr n )
  BEGIN K-ID K? WHILE
    OVER OVER CELLS + P @ SWAP ! 1+ ADV  COMMA? IF ADV THEN
  REPEAT NIP                                ( n )
  K-LA K? 0= IF DROP EXIT THEN ADV          \ not a GET row: leave it
  K-ID K? 0= IF DROP S" TVAR" PERR EXIT THEN
  CUR TVAR? 0= IF DROP S" TVAR" PERR EXIT THEN
  OVER = 0= IF DROP S" TVAR" PERR EXIT THEN
  TRACE? IF ." GET " CUR .NAME SPACE DUP N. OUTS SWAP .SLOTS CR ELSE DROP THEN ADV ;
\ A row's first token: what kind of row is it?
: NEXT-IS-LA? ( -- f )  P @ 1+ DUP #TOK @ < IF TOK DUP T.ROW PROW @ = SWAP T.KIND K-LA = AND ELSE DROP 0 THEN ;
: NEXT-IS-OPEN? ( -- f )  P @ 1+ DUP #TOK @ < IF TOK DUP T.ROW PROW @ = OVER T.KIND K-PUNCT = AND SWAP T.START C@ 40 = AND ELSE DROP 0 THEN ;
\ CALL-ROW ( -- ) name(a, b): run a call (src/compiler.fth sets it; compile mode).
DEFER CALL-ROW
\ TOP-GEN ( -- ) gen do "…" … end at the left margin (src/compiler.fth sets it).
DEFER TOP-GEN

\ ---- The whole buffer ------------------------------------------------------
: ROW  ( -- )
  CUR T.ROW PROW !
  K-MINT K? IF MINT-ROW NEXT-ROW EXIT THEN
  K-RTOP K? IF CUR T.ROW CUR T.COL TOP+ NEXT-ROW EXIT THEN
  K-ID K? IF CUR S" gen" TEXT= IF TOP-GEN NEXT-ROW EXIT THEN THEN
  K-ID K? IF
    NEXT-IS-OPEN? IF PMODE @ 1 = IF CALL-ROW THEN
    ELSE NEXT-IS-LA? IF SET-ROW ELSE GET-ROW THEN THEN
  THEN
  NEXT-ROW ;
\ PARSE-TOKENS ( -- ) parse the token buffer; then every ╭ must be claimed.
: PARSE-TOKENS
  0 P !  XERRS @ PERRS !  0 XERRS !  0 #TVARS !  0 #TOPS !  0 CLAIMED !
  BEGIN END? 0= WHILE ROW REPEAT
  #TOPS @ 0 ?DO
    1 I LSHIFT CLAIMED @ AND 0= IF
      S" RAIL" I 2* CELLS TOPS + DUP @ SWAP CELL+ @ PERR-AT THEN
  LOOP ;
\ PARSE-FLT ( addr len -- ) lex and parse a .flt source.
: PARSE-FLT  OVER + TOKENIZE PARSE-TOKENS ;
\ PARSE-SRC ( addr end -- ) the same, for fixtures (addr DUP END~ PARSE-SRC).
: PARSE-SRC  TOKENIZE PARSE-TOKENS ;
\ MINT-ANCHOR ( row -- ) after TOKENIZE: is there a ▪ in this row?
: MINT-ANCHOR
  0 #TOK @ 0 ?DO I TOK DUP T.KIND K-MINT = SWAP T.ROW 3 PICK = AND OR LOOP
  IF ." MINT-ANCHOR row " N. CR ELSE DROP ." PERR MINT-ANCHOR" CR THEN ;
