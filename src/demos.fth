\ demos.fth -- the notation demos (scripts/demo.sh) parsed by Forth: flow
\ arrows, approx predicates, tuple operators and splicing a tuple into a
\ call. Each demo reads its example's spans (runs of non-blank characters,
\ by row), classifies every row by what it holds, prints a trace line for
\ each form it finds, and reports PERR KIND row:col where a row is not a
\ form it knows. The flow and operator examples are tours: they show their
\ forms in a set order, and a form missing or out of order is an error
\ too. Approx computes: |a - b| * 100 <= p * |b| (APPROX? in runtime.fth).
\ New Forth only (it uses S=); after forthlet.fth. ASCII only: glyphs are
\ spelled as their UTF-8 bytes.
\
\   FLT examples/flow-notation.flt FLOW-DEMO
\   FLT examples/approx-predicate.flt APPROX-DEMO
\   FLT examples/tuple-operators.flt OP-DEMO
\   FLT examples/plot-splicing.flt PLOT-DEMO

\ ---- Glyphs, as counted byte strings ------------------------------------------
CREATE $LA 3 C, 226 C, 159 C, 181 C,       \ U+27F5 long leftwards arrow
CREATE $RA 3 C, 226 C, 159 C, 182 C,       \ U+27F6 long rightwards arrow
CREATE $PL 3 C, 226 C, 138 C, 178 C,       \ U+22B2 pipe left
CREATE $PR 3 C, 226 C, 138 C, 179 C,       \ U+22B3 pipe right
CREATE $LAOP 6 C, 226 C, 159 C, 181 C, 226 C, 157 C, 170 C,   \ arrow, op open
CREATE $OPRA 6 C, 226 C, 157 C, 171 C, 226 C, 159 C, 182 C,   \ op close, arrow
CREATE $OPL 3 C, 226 C, 157 C, 170 C,      \ U+276A op open
CREATE $OPR 3 C, 226 C, 157 C, 171 C,      \ U+276B op close
CREATE $SECT 2 C, 194 C, 167 C,            \ U+00A7 section sign: any operator
CREATE $BANG 3 C, 226 C, 157 C, 162 C,     \ U+2762 heavy exclamation: factorial
CREATE $APX 3 C, 226 C, 137 C, 136 C,      \ U+2248 almost equal to
CREATE $PM 2 C, 194 C, 177 C,              \ U+00B1 plus-minus
CREATE $AND 3 C, 226 C, 139 C, 143 C,      \ U+22CF curly logical and: max
CREATE $OR 3 C, 226 C, 139 C, 142 C,       \ U+22CE curly logical or: min
CREATE $DIV 2 C, 195 C, 183 C,             \ U+00F7 division sign
CREATE $SUB2 3 C, 226 C, 130 C, 130 C,     \ U+2082 subscript two: two results
CREATE $MINT 3 C, 226 C, 150 C, 170 C,     \ U+25AA the mint anchor
CREATE $TO 3 C, 226 C, 142 C, 155 C,       \ U+239B tuple open
CREATE $TC 3 C, 226 C, 142 C, 160 C,       \ U+23A0 tuple close
CREATE $HEAD 3 C, 226 C, 128 C, 163 C,     \ U+2023 the mapping arrow's head
CREATE $SHAFT 3 C, 226 C, 148 C, 128 C,    \ U+2500 the mapping arrow's shaft

\ P! ( a n addr -- ) and P@ ( addr -- a n ): a string kept in two cells.
: P! ( a n addr -- ) TUCK CELL+ ! ! ;
: P@ ( addr -- a n ) DUP @ SWAP CELL+ @ ;

\ ---- Text -----------------------------------------------------------------------
\ PREFIX? ( a n p pn -- f ) does a n start with p pn?
: PREFIX? ( a n p pn -- f ) ROT OVER < IF DROP 2DROP 0 EXIT THEN TUCK S= ;
VARIABLE XA  VARIABLE XN
\ SUFFIX? ( a n s sn -- f ) does a n end with s sn?
: SUFFIX? ( a n s sn -- f ) 2SWAP XN ! XA ! DUP XN @ > IF 2DROP 0 EXIT THEN
  XA @ XN @ + OVER - OVER 2SWAP S= ;
\ CHOP ( a n k -- a+k n-k ) drop k bytes from the front.
: CHOP ( a n k -- a' n' ) TUCK - >R + R> ;
\ NUM? ( a n -- v -1 | 0 ) a decimal number, or not one.
: NUM? ( a n -- v -1 | 0 ) DUP 0= IF 2DROP 0 EXIT THEN 0 -ROT OVER + SWAP DO
  I C@ DUP 48 < OVER 57 > OR IF 2DROP 0 UNLOOP EXIT THEN 48 - SWAP 10 * + LOOP -1 ;
\ .GREEK ( c1 c2 -- ) the name of a Greek letter, or its two bytes.
: .GREEK ( c1 c2 -- ) OVER 206 = IF DUP 177 = IF 2DROP ." alpha" EXIT THEN
  DUP 178 = IF 2DROP ." beta" EXIT THEN DUP 179 = IF 2DROP ." gamma" EXIT THEN
  DUP 180 = IF 2DROP ." delta" EXIT THEN THEN
  OVER 207 = OVER 129 = AND IF 2DROP ." rho" EXIT THEN SWAP EMIT EMIT ;
\ .NAME ( a n -- ) a name in ASCII: subscript digits as digits, the
\ glottal stop (the "maybe" mark) as ?, Greek letters by name.
: .NAME ( a n -- ) OVER + SWAP BEGIN 2DUP > WHILE
  DUP C@ 226 = IF DUP 1 + C@ 130 = IF DUP 2 + C@ 128 - 48 + EMIT 3 + ELSE DUP C@ EMIT 1 + THEN ELSE
  DUP C@ 203 = IF [CHAR] ? EMIT 2 + ELSE
  DUP C@ 206 = OVER C@ 207 = OR IF DUP C@ OVER 1 + C@ .GREEK 2 + ELSE
  DUP C@ EMIT 1 + THEN THEN THEN REPEAT 2DROP ;

\ ---- Spans ----------------------------------------------------------------------
\ Every run of non-blank characters: row, column (in characters), address,
\ length. # starts a comment to the end of the row.
256 CONSTANT #SPMAX
CREATE SPT #SPMAX 4 * CELLS ALLOT
VARIABLE #SP
: SP ( i -- rec ) 4 * CELLS SPT + ;
: S.ROW ( i -- row ) SP @ ;
: S.COL ( i -- col ) SP CELL+ @ ;
: S$ ( i -- a n ) SP DUP 2 CELLS + @ SWAP 3 CELLS + @ ;
: SPAN-END ( a -- a' ) BEGIN DUP AT-END? IF 0 ELSE DUP C@ BLANK? 0= THEN WHILE 1 + REPEAT ;
: SPAN+ ( a a' -- ) #SP @ #SPMAX < 0= IF 2DROP EXIT THEN
  #SP @ SP >R ROW @ R@ ! OVER COL R@ CELL+ ! OVER R@ 2 CELLS + ! SWAP - R> 3 CELLS + ! 1 #SP +! ;
\ READ-SPANS ( addr len -- ) the spans of addr..addr+len.
: READ-SPANS ( addr len -- ) 0 #SP ! OVER + SRC-START BEGIN DUP AT-END? 0= WHILE
  DUP C@ 10 = IF NEWLINE ELSE DUP C@ BLANK? IF 1 + ELSE
  DUP C@ 35 = IF LCOMMENT ELSE DUP SPAN-END TUCK SPAN+ THEN THEN THEN REPEAT DROP ;

\ ---- Rows -------------------------------------------------------------------------
\ The current row is spans R0 up to (not including) R1.
VARIABLE R0  VARIABLE R1
\ ROW-AT ( i -- ) make the row of span i current.
: ROW-AT ( i -- ) DUP R0 ! DUP S.ROW >R
  BEGIN DUP #SP @ < IF DUP S.ROW R@ = ELSE 0 THEN WHILE 1 + REPEAT R> DROP R1 ! ;
: #R ( -- n ) R1 @ R0 @ - ;
: RK ( k -- i ) R0 @ + ;
: R$ ( k -- a n ) RK S$ ;
\ R= ( k c$ -- f ) is span k of the row this glyph (a counted string)?
: R= ( k c$ -- f ) >R R$ R> COUNT S= ;

\ ---- Errors -------------------------------------------------------------------------
VARIABLE DERR
: .AT ( i -- ) DUP S.ROW N. ." :" S.COL N. ;
\ DPERR ( kind n i -- ) PERR KIND row:col at span i; the demo stops.
: DPERR ( a n i -- ) ." PERR " >R TYPE SPACE R> .AT CR -1 DERR ! ;
\ DPERR-END ( kind n -- ) PERR KIND row:end, on the last row.
: DPERR-END ( a n -- ) ." PERR " TYPE SPACE #SP @ IF #SP @ 1 - S.ROW ELSE 1 THEN N. ." :end" CR -1 DERR ! ;
\ ROWS ( xt -- ) run xt once per row (R0 R1 set), until an error.
: ROWS ( xt -- ) 0 DERR ! 0 BEGIN DUP #SP @ < DERR @ 0= AND WHILE
  DUP ROW-AT OVER EXECUTE DROP R1 @ REPEAT 2DROP ;
\ SPACE.NAME ( k -- ) a blank, then span k of the row as a name.
: SPACE.NAME ( k -- ) SPACE R$ .NAME ;

\ ---- Flow notation -------------------------------------------------------------------
\ Forms: 1 copy-left a <- b, 2 copy-right b -> a, 3 pipe-left verb <| data,
\ 4 pipe-right data |> verb, 5 combo-plus var <-(+) 5, 6 combo-op-left
\ a <-(op) b, 7 combo-op-right b (op)-> a, 8 combo-unary a <-(fact); here
\ with the glyphs. The tour shows them in this order.
VARIABLE FLOW#
\ OP-INNER ( a n -- a' n' ) the operator inside an arrow's op parens.
: COMBO-L ( -- a n f ) 1 R$ 2DUP $LAOP COUNT PREFIX? >R 2DUP $OPR COUNT SUFFIX? R> AND ;
: COMBO-R ( -- a n f ) 1 R$ 2DUP $OPL COUNT PREFIX? >R 2DUP $OPRA COUNT SUFFIX? R> AND ;
: FLOW-KIND ( -- k | 0 ) \ and print the trace line
  #R 3 = IF
    1 $LA R= IF ." FLOW copy-left" 0 SPACE.NAME 2 SPACE.NAME CR 1 EXIT THEN
    1 $RA R= IF ." FLOW copy-right" 0 SPACE.NAME 2 SPACE.NAME CR 2 EXIT THEN
    1 $PL R= IF ." FLOW pipe-left" 0 SPACE.NAME 2 SPACE.NAME CR 3 EXIT THEN
    1 $PR R= IF ." FLOW pipe-right" 0 SPACE.NAME 2 SPACE.NAME CR 4 EXIT THEN
    COMBO-L IF 6 CHOP 3 - 2DUP S" +" S= IF 2DROP ." FLOW combo-plus" 0 SPACE.NAME 2 SPACE.NAME CR 5 EXIT THEN
      $SECT COUNT S= IF ." FLOW combo-op-left" 0 SPACE.NAME ."  op" 2 SPACE.NAME CR 6 EXIT THEN 0 EXIT THEN 2DROP
    COMBO-R IF 3 CHOP 6 - $SECT COUNT S= IF ." FLOW combo-op-right" 0 SPACE.NAME ."  op" 2 SPACE.NAME CR 7 EXIT THEN 0 EXIT THEN 2DROP
  THEN
  #R 2 = IF COMBO-L IF 6 CHOP 3 - $BANG COUNT S= IF ." FLOW combo-unary" 0 SPACE.NAME ."  fact" CR 8 EXIT THEN 0 EXIT THEN 2DROP THEN
  0 ;
: FLOW-ROW ( -- ) FLOW-KIND DUP 0= IF DROP S" FLOW" 0 RK #R 1 > IF 1 + THEN DPERR EXIT THEN
  DUP FLOW# @ 1 + = IF FLOW# ! ELSE DROP S" FLOW" 0 RK DPERR THEN ;
\ FLOW-DEMO ( addr len -- ) the flow-notation tour.
: FLOW-DEMO ( addr len -- ) READ-SPANS 0 FLOW# ! ['] FLOW-ROW ROWS
  DERR @ 0= FLOW# @ 8 < AND IF S" FLOW" DPERR-END THEN ;

\ ---- Approx predicates --------------------------------------------------------------
\ if A ~ B +- P % then / X / else / Y, and the bare predicate A ~ B +- P %.
\ With numbers the branch is computed; with names the form is shown.
VARIABLE AFORM   \ 0: a new form; 1: then-branch next; 2: else next; 3: else-branch next
VARIABLE AROW    \ the if row's first span
CREATE ABR 4 CELLS ALLOT   \ the then-branch and else-branch texts
\ PRED? ( k -- f ) is the row a ~ b +- p % from span k (k+5 the %)?
: PRED? ( k -- f ) DUP 1 + $APX R= OVER 3 + $PM R= AND SWAP 5 + R$ S" %" S= AND ;
: ANUMS ( -- a b p -1 | 0 ) \ the if row's three operands, if all numbers
  AROW @ ROW-AT 1 R$ NUM? 0= IF 0 EXIT THEN 3 R$ NUM? 0= IF DROP 0 EXIT THEN
  5 R$ NUM? 0= IF 2DROP 0 EXIT THEN -1 ;
: .IF ( -- ) \ the trace line of a whole if form
  ANUMS IF APPROX? >R ." APPROX branch " R@ IF ." true" ELSE ." false" THEN
    1 SPACE.NAME 3 SPACE.NAME 5 SPACE.NAME SPACE R> IF ABR P@ ELSE ABR 2 CELLS + P@ THEN .NAME CR
  ELSE ." APPROX if" 1 SPACE.NAME 3 SPACE.NAME 5 SPACE.NAME SPACE ABR P@ .NAME SPACE ABR 2 CELLS + P@ .NAME CR THEN ;
: APPROX-ROW ( -- )
  AFORM @ 0= IF
    #R 8 = IF 0 R$ S" if" S= 1 PRED? AND 7 R$ S" then" S= AND IF R0 @ AROW ! 1 AFORM ! EXIT THEN THEN
    #R 6 = IF 0 PRED? IF ." APPROX pred" 0 SPACE.NAME 2 SPACE.NAME 4 SPACE.NAME CR EXIT THEN THEN
    S" APPROX" 0 RK DPERR EXIT THEN
  AFORM @ 2 = IF #R 1 = IF 0 R$ S" else" S= IF 3 AFORM ! EXIT THEN THEN S" APPROX" 0 RK DPERR EXIT THEN
  #R 1 = IF 0 R$ S" else" S= 0= ELSE 0 THEN 0= IF S" APPROX" 0 RK DPERR EXIT THEN
  AFORM @ 1 = IF 0 R$ ABR P! 2 AFORM ! EXIT THEN
  0 R$ ABR 2 CELLS + P! R0 @ R1 @ .IF R1 ! R0 ! 0 AFORM ! ;
\ APPROX-DEMO ( addr len -- ) the approx-predicate example.
: APPROX-DEMO ( addr len -- ) READ-SPANS 0 AFORM ! ['] APPROX-ROW ROWS
  DERR @ 0= AFORM @ 0= 0= AND IF S" APPROX" DPERR-END THEN ;

\ ---- Tuple operators ----------------------------------------------------------------
\ targets <- a OP b, where OP is max (curly and), min (curly or) or div,
\ with a subscript two for the two-result form. The targets must match
\ the results. Forms: 1 max, 2 max2, 3 min, 4 min2, 5 div, 6 div2.
CREATE OP-TOUR 5 C, 1 C, 2 C, 4 C, 5 C, 6 C,
VARIABLE OP#  VARIABLE OPK  VARIABLE ARROW
\ OP-CODE ( a n -- k | 0 ) which operator a span spells.
: OP-CODE ( a n -- k ) 2DUP $SUB2 COUNT SUFFIX? IF 3 - 1 ELSE 0 THEN >R
  2DUP $AND COUNT S= IF 2DROP 1 ELSE 2DUP $OR COUNT S= IF 2DROP 3 ELSE
  $DIV COUNT S= IF 5 ELSE R> DROP 0 EXIT THEN THEN THEN R> + ;
: .OPNAME ( k -- ) DUP 1 - 2 / DUP 0= IF ." max" THEN DUP 1 = IF ." min" THEN 2 = IF ." div" THEN
  1 AND 0= IF ." 2" THEN ;
\ TARGETS ( -- n | 0 ) the targets before the arrow: name , name ...
: TARGETS ( -- n ) ARROW @ R0 @ - DUP 1 AND 0= IF DROP 0 EXIT THEN
  DUP 1 > IF DUP 1 - 1 DO I 1 AND IF I R$ S" ," S= 0= IF DROP 0 UNLOOP EXIT THEN THEN LOOP THEN 1 + 2 / ;
: OP-ROW ( -- ) -1 ARROW ! #R 0 DO I $LA R= IF I RK ARROW ! THEN LOOP
  ARROW @ 0< IF S" OP" 0 RK DPERR EXIT THEN
  R1 @ ARROW @ - 4 = 0= IF S" OP" ARROW @ DPERR EXIT THEN
  ARROW @ 2 + S$ OP-CODE DUP OPK ! 0= IF S" OP" ARROW @ 2 + DPERR EXIT THEN
  TARGETS DUP 0= IF DROP S" OP" 0 RK DPERR EXIT THEN
  OPK @ 1 AND IF 1 ELSE 2 THEN OVER = 0= IF DROP S" OP" 0 RK DPERR EXIT THEN
  OP# @ OP-TOUR C@ < IF OP-TOUR 1 + OP# @ + C@ ELSE 0 THEN
  OPK @ = 0= IF DROP S" OP" 0 RK DPERR EXIT THEN 1 OP# +!
  ." OP " OPK @ .OPNAME ."  2 " N.
  ARROW @ R0 @ ?DO I R0 @ - 1 AND 0= IF SPACE I S$ .NAME THEN LOOP
  ARROW @ 1 + S$ SPACE .NAME ARROW @ 3 + S$ SPACE .NAME CR ;
\ OP-DEMO ( addr len -- ) the tuple-operators tour.
: OP-DEMO ( addr len -- ) READ-SPANS 0 OP# ! ['] OP-ROW ROWS
  DERR @ 0= OP# @ OP-TOUR C@ < AND IF S" OP" DPERR-END THEN ;

\ ---- Splicing a tuple into a call ------------------------------------------------------
\ name (x y ...) -> (r): the verb; mint a tuple type: anchor name -> (x y);
\ assign it: name <- 3 , 9; call: verb(tuple more ...). A tuple splices
\ its fields into the call, so the values must add up to the verb's
\ inputs. A tuple used before it is assigned, assigned before it is
\ minted, or never used, is an error.
16 CONSTANT #TUPMAX
\ A tuple: name a, name n, fields, state (0 minted, 1 set, 2 used), mint span.
CREATE TUPS #TUPMAX 5 * CELLS ALLOT
VARIABLE #TUP
CREATE VERB 2 CELLS ALLOT  VARIABLE VERB-IN  VARIABLE PVALS
: TUP ( j -- rec ) 5 * CELLS TUPS + ;
: T.FIELDS ( j -- addr ) TUP 2 CELLS + ;
: T.STATE ( j -- addr ) TUP 3 CELLS + ;
: T.SPAN ( j -- addr ) TUP 4 CELLS + ;
\ TUP-FIND ( a n -- j | -1 )
: TUP-FIND ( a n -- j ) #TUP @ 0 ?DO 2DUP I TUP P@ S= IF 2DROP I UNLOOP EXIT THEN LOOP 2DROP -1 ;
\ FIELDS ( k -- n | 0 ) spans k to the row's end as (a b c): the first
\ starts with the tuple open, the last ends with the close.
: FIELDS ( k -- n ) DUP #R < 0= IF DROP 0 EXIT THEN DUP R$ $TO COUNT PREFIX? 0= IF DROP 0 EXIT THEN
  #R 1 - R$ $TC COUNT SUFFIX? 0= IF DROP 0 EXIT THEN #R SWAP - ;
\ MAP? ( k -- f ) is span k the mapping arrow (shafts, then the head)?
: MAP? ( k -- f ) R$ 2DUP $SHAFT COUNT PREFIX? >R $HEAD COUNT SUFFIX? R> AND ;
\ .FIELD ( k -- ) span k as a field name, the tuple brackets dropped.
: .FIELD ( k -- ) R$ 2DUP $TO COUNT PREFIX? IF 3 CHOP THEN 2DUP $TC COUNT SUFFIX? IF 3 - THEN SPACE .NAME ;
VARIABLE MAPK
\ PLOT-SIG ( -- ) verb (inputs) -> (outputs): the verb, and its inputs.
: PLOT-SIG ( -- ) 0 MAPK ! #R 1 ?DO MAPK @ 0= IF I MAP? IF I MAPK ! THEN THEN LOOP
  MAPK @ 2 < IF S" PLOT" 0 RK DPERR EXIT THEN
  1 R$ $TO COUNT PREFIX? 0= MAPK @ 1 - R$ $TC COUNT SUFFIX? 0= OR MAPK @ 1 + FIELDS 0= OR
  IF S" PLOT" 1 RK DPERR EXIT THEN
  0 R$ VERB P!  MAPK @ 1 - VERB-IN !
  ." PLOT-SIG" 0 SPACE.NAME SPACE VERB-IN @ N. SPACE #R MAPK @ - 1 - N.
  MAPK @ 1 ?DO I .FIELD LOOP #R MAPK @ 1 + ?DO I .FIELD LOOP CR ;
\ PLOT-MINT ( -- ) anchor name -> (x y ...): a tuple type and its fields.
: PLOT-MINT ( -- ) 0 R$ 3 CHOP 2DUP TUP-FIND 0< 0= #TUP @ #TUPMAX < 0= OR
  #R 2 < IF -1 ELSE 1 MAP? 0= 2 FIELDS 0= OR THEN OR IF 2DROP S" PLOT" 0 RK DPERR EXIT THEN
  #TUP @ TUP P!  2 FIELDS #TUP @ T.FIELDS !  0 #TUP @ T.STATE !  0 RK #TUP @ T.SPAN !  1 #TUP +! ;
\ PLOT-SET ( -- ) name <- v , v ...: as many values as the type has fields.
: PLOT-SET ( -- ) 0 R$ TUP-FIND DUP 0< IF DROP S" PLOT" 0 RK DPERR EXIT THEN
  #R 2 - DUP 1 AND 0= IF 2DROP S" PLOT" 1 RK DPERR EXIT THEN
  DUP 1 > IF DUP 1 ?DO I 1 AND IF I 2 + R$ S" ," S= 0= IF 2DROP S" PLOT" I 2 + RK DPERR UNLOOP EXIT THEN THEN LOOP THEN
  1 + 2 / OVER T.FIELDS @ = 0= IF DROP S" PLOT" #R 1 - RK DPERR EXIT THEN 1 SWAP T.STATE ! ;
\ ARG$ ( k -- a n ) argument k of a call row: the verb and the tuple
\ brackets taken off the first and last spans.
: ARG$ ( k -- a n ) DUP R$ ROT DUP 0= IF DROP VERB CELL+ @ 3 + CHOP ELSE DROP THEN
  2DUP $TC COUNT SUFFIX? IF 3 - THEN ;
\ PLOT-CALL ( -- ) verb(tuple more ...): each set tuple splices its fields.
: PLOT-CALL ( -- ) #R 1 - R$ $TC COUNT SUFFIX? 0= IF S" PLOT" #R 1 - RK DPERR EXIT THEN
  0 PVALS ! #R 0 ?DO I ARG$ TUP-FIND DUP 0< IF DROP 1 PVALS +! ELSE
    DUP T.STATE @ 0= IF DROP S" PLOT" I RK DPERR UNLOOP EXIT THEN
    DUP T.FIELDS @ PVALS +! 2 SWAP T.STATE ! THEN LOOP
  PVALS @ VERB-IN @ = 0= IF S" PLOT" 0 RK DPERR EXIT THEN
  ." PLOT-CALL" SPACE 0 ARG$ .NAME ."  source " #R N. ."  values " PVALS @ N. CR ;
: CALL-ROW? ( -- f ) VERB @ 0= IF 0 EXIT THEN 0 R$ VERB P@ PREFIX? 0= IF 0 EXIT THEN
  0 R$ VERB CELL+ @ CHOP $TO COUNT PREFIX? ;
: PLOT-ROW ( -- )
  0 R$ $MINT COUNT PREFIX? IF PLOT-MINT EXIT THEN
  #R 2 > IF 1 $LA R= IF PLOT-SET EXIT THEN THEN
  CALL-ROW? IF PLOT-CALL EXIT THEN
  VERB @ 0= #R 2 > AND IF 1 R$ $TO COUNT PREFIX? IF PLOT-SIG EXIT THEN THEN
  S" PLOT" 0 RK DPERR ;
\ PLOT-DEMO ( addr len -- ) the plot-splicing example.
: PLOT-DEMO ( addr len -- ) READ-SPANS 0 #TUP ! 0 0 VERB P! ['] PLOT-ROW ROWS
  DERR @ IF EXIT THEN #TUP @ 0 ?DO I T.STATE @ 2 < IF S" PLOT" I T.SPAN @ DPERR UNLOOP EXIT THEN LOOP ;
