\ compiler.fth -- compile 2D verbs to Forth, and run calls (new Forth only).
\
\ The parser (src/parser.fth) checks a verb's signature and rail, then
\ calls VERB-BODY. This file lowers the rail rows to Forth source text,
\ then either compiles it (PMODE 1: EVALUATE; the registry entry for the
\ name points at the new word) or prints it (PMODE 2: stage 3 of
\ docs/macros.md, "lowered"). Rows understood so far:
\   seed    value ⟶               the output starts as value
\   loop    loop count times      repeat the rows indented below it
\   flow    value ❪op❫⟶           output = output op value
\   guard   … iff x is positive   a precondition, checked on entry; also
\                                 is negative, is not negative, is zero,
\                                 x > y
\ Inline Forth (forth ⟦ ⟧, prim/forth "…", gen … end) is copied in with its
\ {slots} filled and its stack effect checked (docs/new-forth-design.md 23).
\ A value is a number or one of the verb's inputs. Inputs live in a
\ frame (FRAME, SLOT, UNFRAME), so verbs may call verbs. Each generated
\ line ends with a ( row:col … ) comment naming the source it came from.
\
\ Entry points: TUPLET ( addr len -- ) compiles definitions and runs call
\ rows such as Power(2, 10); LOWER-FLT ( addr len -- ) prints the Forth;
\ STAGES ( addr len -- ) prints source, lowered and compiled.

\ ---- Run time ---------------------------------------------------------------
CREATE FSTACK 1024 CELLS ALLOT
VARIABLE FTOP  FSTACK FTOP !
VARIABLE FP  0 FP !
\ FRAME ( x0 .. xn-1 n -- ) a new frame: slot i holds xi.
: FRAME
  FP @ FTOP @ !  FTOP @ CELL+ FP !
  DUP CELLS FP @ + FTOP !
  BEGIN DUP WHILE 1- SWAP OVER CELLS FP @ + ! REPEAT DROP ;
: UNFRAME ( -- )  FP @ CELL - DUP FTOP ! @ FP ! ;
: SLOT ( i -- x )  CELLS FP @ + @ ;
: SLOT! ( x i -- )  CELLS FP @ + ! ;
\ A THROW goes back to the frames CATCH saw (lib/core/meta.fth).
:NONAME ( -- fp ftop ) FP @ FTOP @ ; IS CATCH-SAVE
:NONAME ( fp ftop -- ) FTOP ! FP ! ; IS CATCH-RESTORE
\ FAILED is set when a precondition fails: a call then shows no outputs.
VARIABLE FAILED  0 FAILED !
: PRECONDITION ( -- )  -1 FAILED ! ;

\ ---- Generating text --------------------------------------------------------
: +NL  10 +GEN-C ;
: +SP ( n -- )  0 ?DO +GEN-BL LOOP ;
\ +NAME ( rec -- ) a name, subscripts as digits (coord₂ as coord2).
: +NAME
  TEXT OVER + SWAP
  BEGIN OVER OVER > WHILE
    DUP C@ 226 = IF DUP G3 33408 - 48 + +GEN-C 3 + ELSE DUP C@ +GEN-C 1+ THEN
  REPEAT DROP DROP ;
\ +NOTE ( first end -- ) "   ( row:col text )": the source of tokens
\ first..end-1 as written (one row).
: +NOTE
  1- BEGIN 2DUP < IF DUP TOK T.ROW 2 PICK TOK T.ROW = 0= ELSE 0 THEN WHILE 1- REPEAT 1+
  S"    ( " +GEN  OVER TOK DUP T.ROW SWAP T.COL 0 POS$ +GEN +GEN-BL
  1- TOK DUP T.START SWAP T.LEN +  SWAP TOK T.START
  ?DO I C@ DUP 41 = IF DROP 93 THEN +GEN-C LOOP  S"  )" +GEN ;

\ ---- Tokens -----------------------------------------------------------------
VARIABLE BAD                           \ an error was reported for this verb
: BODY-ERR ( i -- )  TOK >R S" BODY" R@ T.ROW R> T.COL PERR-AT  -1 BAD ! ;
: TKIND ( i -- k )  TOK T.KIND ;
: TOK= ( i addr u -- f )  ROT TOK -ROT TEXT= ;
\ ROW-SPAN ( row -- first end ) the row's tokens right of the rail.
: (FIRST) ( row -- i )
  #TOK @ 0 ?DO
    I TOK T.ROW OVER = I TOK T.COL RCOL @ > AND IF DROP I UNLOOP EXIT THEN
  LOOP DROP #TOK @ ;
: ROW-SPAN
  DUP (FIRST) DUP                      ( row first i )
  BEGIN DUP #TOK @ < IF DUP TOK T.ROW 3 PICK = ELSE 0 THEN WHILE 1+ REPEAT
  ROT DROP ;
\ IFF ( first end -- at ) where iff is in the span (end if it is absent).
: IFF  SWAP OVER SWAP ?DO I S" iff" TOK= IF DROP I UNLOOP EXIT THEN LOOP ;
\ ANCHOR-END ( -- end ) just past the ⟵ of the verb's anchor row.
VARIABLE VNAME
: ANCHOR-END  VNAME @ BEGIN DUP TKIND K-LA = 0= WHILE 1+ REPEAT 1+ ;

\ ---- Slots: the inputs, then locals --------------------------------------------
\ A local is a name the rail assigns: a loop counter (loop i over …), the
\ target of ⟶ name, of name , … ⟵ …, or of {name!} in inline Forth; it
\ lives in the frame after the inputs. Locals are kept as (addr, len).
CREATE LOCALS 32 CELLS ALLOT  VARIABLE #LOCALS
: LOCAL@ ( i -- addr u )  2* CELLS LOCALS + DUP @ SWAP CELL+ @ ;
\ SLOT-TEXT ( arr i -- addr u ) a slot's name: n, or a.x for field x of a
\ tuple-typed slot a (the buffer is reused by the next call).
CREATE SNB 64 ALLOT  VARIABLE #SNB
: SNB+ ( addr u -- )  63 #SNB @ - MIN DUP >R SNB #SNB @ + SWAP CMOVE R> #SNB +! ;
: SLOT-TEXT
  0 #SNB !  2DUP CELLS + @ TOK TEXT SNB+
  16 + CELLS + @ ?DUP IF DUP 0< IF DROP S" .n" SNB+ ELSE S" ." SNB+ 1- TOK TEXT SNB+ THEN THEN
  SNB #SNB @ ;
\ +SLOT ( arr i -- ) a slot's name in generated Forth (a.x, coord₂ as coord2;
\ xs.n, the count of a sequence xsːℤ…).
: +SLOT
  2DUP CELLS + @ TOK +NAME  16 + CELLS + @ ?DUP IF
    DUP 0< IF DROP S" .n" +GEN ELSE S" ." +GEN 1- TOK +NAME THEN THEN ;
\ NAME-SLOT ( addr u -- i -1 | 0 ) is this name an input or a local?
: NAME-SLOT
  #INS @ 0 ?DO
    INS I SLOT-TEXT 2OVER S= IF 2DROP I -1 UNLOOP EXIT THEN
  LOOP
  #LOCALS @ 0 ?DO
    I LOCAL@ 2OVER S= IF 2DROP I #INS @ + -1 UNLOOP EXIT THEN
  LOOP 2DROP 0 ;
\ SLOT# ( rec -- i -1 | 0 ) the same for a name token.
: SLOT#  TEXT NAME-SLOT ;
\ NAME+ ( addr u -- ) a local, unless the name is a slot already.
: NAME+
  2DUP NAME-SLOT IF DROP 2DROP EXIT THEN
  #LOCALS @ 16 < IF #LOCALS @ 2* CELLS LOCALS + TUCK CELL+ ! !  1 #LOCALS +!
  ELSE 2DROP THEN ;
\ LOCAL+ ( i -- ) token i, if it is a name, as a local.
: LOCAL+
  DUP TKIND K-ID = 0= IF DROP EXIT THEN
  DUP S" iff" TOK= OVER S" otherwise" TOK= OR IF DROP EXIT THEN
  TOK TEXT NAME+ ;

\ ---- Inline Forth text: {x} {x!} {{ and "" ----------------------------------------
: /STRING ( addr u n -- addr+n u-n )  TUCK - >R + R> ;
\ RAW ( i -- addr u ) the text inside a K-FORTH token's brackets or a
\ K-STR token's quotes.
: RAW
  TOK DUP T.START SWAP T.LEN  OVER C@ DUP 226 = IF DROP 3 ELSE 34 = IF 1 ELSE 2 THEN THEN
  TUCK 2* - >R + R> ;
VARIABLE RI        \ the token being copied (for error positions)
VARIABLE COLLECT   \ -1: only collect the {x!} locals; 0: copy the text
: SLOT-ERR ( -- )  RI @ TOK >R S" SLOT" R@ T.ROW R> T.COL PERR-AT  -1 BAD ! ;
\ CLOSE-AT ( addr u -- j | -1 ) the offset of the first }.
: CLOSE-AT  0 ?DO DUP I + C@ 125 = IF DROP I UNLOOP EXIT THEN LOOP DROP -1 ;
\ BRACE ( addr u -- addr' u' ) at {: {{ is {, {x} pushes slot x (k SLOT),
\ {x!} pops into it (k SLOT!).
: BRACE
  DUP 1 > IF OVER 1+ C@ 123 = IF COLLECT @ 0= IF 123 +GEN-C THEN 2 /STRING EXIT THEN THEN
  2DUP CLOSE-AT DUP 0< IF DROP COLLECT @ 0= IF SLOT-ERR THEN 2DROP 0 0 EXIT THEN
  >R OVER 1+ R@ 1-                               ( addr u na nu )
  DUP IF 2DUP + 1- C@ 33 = ELSE 0 THEN DUP >R IF 1- THEN
  COLLECT @ IF R> IF NAME+ ELSE 2DROP THEN
  ELSE NAME-SLOT IF +GEN-N R> IF S"  SLOT!" ELSE S"  SLOT" THEN +GEN
       ELSE R> DROP SLOT-ERR THEN THEN
  R> 1+ /STRING ;
\ +RAW ( i -- ) copy token i's text into the Forth, filling in the slots;
\ in a quoted line "" is one ".
: +RAW
  DUP RI !  DUP TKIND K-STR = >R  RAW
  BEGIN DUP 0 > WHILE
    OVER C@ 123 = IF BRACE ELSE
    R@ IF OVER C@ 34 = ELSE 0 THEN IF COLLECT @ 0= IF 34 +GEN-C THEN 2 /STRING ELSE
    COLLECT @ 0= IF OVER C@ +GEN-C THEN 1 /STRING THEN THEN
  REPEAT 2DROP R> DROP ;
: SCAN-RAW ( i -- )  -1 COLLECT !  +RAW  0 COLLECT ! ;
: RAW? ( i -- f )  TKIND DUP K-FORTH = SWAP K-STR = OR ;
\ SCAN-RAWS ( first end -- ) the {x!} locals of the inline Forth in a span.
: SCAN-RAWS  SWAP ?DO I RAW? IF I SCAN-RAW THEN LOOP ;

\ ---- Inline Forth at run time --------------------------------------------------
\ DEPTH GEN( … k )GEN: the fragment must leave k cells. If not, GEN-ABORT
\ names the verb and the place, and stops (the stacks are reset).
CREATE GENS 16 CELLS ALLOT  VARIABLE #GENS  0 #GENS !
VARIABLE GEN-LEFT  VARIABLE GEN-WANT
: GEN( ( d -- )  #GENS @ CELLS GENS + !  1 #GENS +! ;
: )GEN ( k -- f )
  DUP GEN-WANT !  -1 #GENS +!  #GENS @ CELLS GENS + @
  DEPTH 2 - SWAP - GEN-LEFT !  DROP  GEN-LEFT @ GEN-WANT @ = 0= ;
CREATE ABUF 160 ALLOT  VARIABLE #ABUF
: A+ ( addr u -- )  160 #ABUF @ - MIN >R ABUF #ABUF @ + R@ CMOVE R> #ABUF +! ;
: (A#) ( u -- )  10 /MOD ?DUP IF RECURSE THEN 48 + ABUF #ABUF @ + C! 1 #ABUF +! ;
: A# ( n -- )  DUP 0< IF S" -" A+ NEGATE THEN (A#) ;
: GEN-ABORT ( addr u -- )
  0 #ABUF !  S" error: stack effect: " A+  A+  S"  left " A+  GEN-LEFT @ A#
  S" , expected " A+  GEN-WANT @ A#
  0 #GENS !  0 PMODE !  FSTACK FTOP !  0 FP !
  ABUF #ABUF @ (ABORT) ;
\ FIND-KIND ( first end kind -- at ) the first token of that kind (or end).
VARIABLE FK
: FIND-KIND  FK !  SWAP OVER SWAP ?DO I TKIND FK @ = IF DROP I UNLOOP EXIT THEN LOOP ;
\ SCAN-ROW ( first end -- ) the locals a row assigns.
: SCAN-ROW
  2DUP SCAN-RAWS
  OVER S" loop" TOK= IF OVER 2 + S" over" TOK= IF OVER 1+ LOCAL+ THEN THEN
  2DUP K-LA FIND-KIND                          ( first end la )
  DUP 2 PICK < IF 2 PICK ?DO I LOCAL+ LOOP ELSE DROP THEN
  SWAP ?DO
    I TKIND K-RA = IF I 1+ #TOK @ < IF
      I 1+ TOK T.ROW I TOK T.ROW = IF I 1+ LOCAL+ THEN THEN THEN
  LOOP ;

\ ---- Expressions ---------------------------------------------------------------
\ A cursor X over tokens up to XE. term: number, name, ⊤ ⊥, |expr|.
\ expr: term (op term)*, left to right, where op is ❪op❫ or − × ÷ (×
\ is *, − is -, ÷ is /, mod is MOD; other operators are Forth words).
\ cond: expr is positive | negative | zero | not negative, or
\ expr cmp expr with cmp one of < > = ≤ ≥ ≠.
VARIABLE X  VARIABLE XE
: XK ( -- k )  X @ XE @ < IF X @ TKIND ELSE 0 THEN ;
: X= ( addr u -- f )  X @ XE @ < IF X @ -ROT TOK= ELSE 2DROP 0 THEN ;
: XERR ( -- )  X @ XE @ < IF X @ ELSE XE @ 1- THEN BODY-ERR  XE @ X ! ;
: XEND ( -- )  X @ XE @ < IF XERR THEN ;     \ the span must be used up
\ ---- Inline Forth: forth ⟦ ⟧, prim/forth "…", gen … end ------------------------
CREATE LOOPS 16 CELLS ALLOT  CREATE LKIND 16 CELLS ALLOT  VARIABLE #LOOPS
: INDENT ( -- )  #LOOPS @ 2* 2 + +SP ;
VARIABLE FRAG-AT                       \ where the fragment starts (a token)
\ +OPEN ( n -- ) mark the depth (less n inputs already on the stack).
: +OPEN  S" DEPTH " +GEN ?DUP IF +GEN-N S"  - " +GEN THEN S" GEN( " +GEN ;
\ +CLOSE ( k addr u -- ) check that the fragment left k cells.
: +CLOSE
  ROT +GEN-BL +GEN-N S"  )GEN IF S" +GEN +GEN-Q +GEN-BL
  VNAME @ TOK +NAME +GEN-BL FRAG-AT @ TOK DUP T.ROW SWAP T.COL -1 POS$ +GEN
  +GEN-BL +GEN +GEN-Q S"  GEN-ABORT THEN" +GEN ;
: ON-RAIL? ( i -- f )  TOK T.COL RCOL @ > ;
\ NEXT-ON ( i -- j ) the next token right of the rail (a block's rows
\ share their row with tokens left of it, such as an anchor).
: NEXT-ON  BEGIN 1+ DUP #TOK @ < IF DUP ON-RAIL? 0= ELSE 0 THEN WHILE REPEAT ;
: XNEXT  X @ NEXT-ON XE @ MIN X ! ;
\ LAST-END ( i -- e ) the last end of the gen group that starts at token i.
\ The group stays on its rail: a gen past the rail's ╰ (RBOT) is the next
\ verb's, though it may sit in the same column.
: IN-RAIL? ( i -- f )  RCOL @ 0= IF DROP -1 ELSE TOK T.ROW RBOT @ < THEN ;
\ As in +GENGROUP, a second plain block (gen do) is the next statement.
VARIABLE LE-PLAIN
: PLAIN-AT? ( i -- f )  1+ DUP #TOK @ < IF S" do" TOK= ELSE DROP 0 THEN ;
: JOINS? ( j -- f )
  DUP #TOK @ < 0= IF DROP 0 EXIT THEN  DUP IN-RAIL? 0= IF DROP 0 EXIT THEN
  DUP S" gen" TOK= 0= IF DROP 0 EXIT THEN  PLAIN-AT? LE-PLAIN @ AND 0= ;
: LAST-END
  DUP PLAIN-AT? LE-PLAIN !
  BEGIN
    BEGIN DUP #TOK @ < IF DUP S" end" TOK= 0= ELSE 0 THEN WHILE 1+ REPEAT
    DUP #TOK @ < IF DUP NEXT-ON JOINS? ELSE 0 THEN
  WHILE NEXT-ON DUP PLAIN-AT? LE-PLAIN @ OR LE-PLAIN ! REPEAT ;
VARIABLE G-HOST  VARIABLE G-PLAIN  VARIABLE LINE1
: HOST-ERR ( -- )  FRAG-AT @ TOK >R S" HOST" R@ T.ROW R> T.COL PERR-AT  -1 BAD ! ;
\ +GENLINES ( s -- ) the chosen block's quoted lines, from token s.
: +GENLINES
  -1 LINE1 !
  BEGIN DUP #TOK @ < IF DUP TKIND K-STR = ELSE 0 THEN WHILE
    LINE1 @ 0= IF +NL INDENT S"   " +GEN THEN  0 LINE1 !
    DUP +RAW NEXT-ON
  REPEAT DROP ;
\ +GENGROUP ( k n -- ) gen [host] do "…" … end, maybe more: adjacent blocks
\ are one choice, the block for this host (HOST-NAME) or else the plain one.
\ A second plain block is not part of the choice: it is the next statement.
: PLAIN-AGAIN? ( -- f )  G-PLAIN @ IF X @ 1+ #TOK @ < IF X @ 1+ TOK TEXT S" do" S= EXIT THEN THEN 0 ;
: +GENGROUP
  X @ FRAG-AT !  0 G-HOST !  0 G-PLAIN !
  BEGIN S" gen" X= IF PLAIN-AGAIN? 0= ELSE 0 THEN WHILE
    XNEXT
    S" do" X= IF XNEXT G-PLAIN @ 0= IF X @ G-PLAIN ! THEN ELSE
      XK K-ID = 0= IF XERR 2DROP EXIT THEN
      X @ TOK TEXT HOST-NAME S= XNEXT
      S" do" X= 0= IF DROP XERR 2DROP EXIT THEN XNEXT
      IF G-HOST @ 0= IF X @ G-HOST ! THEN THEN
    THEN
    BEGIN XK K-STR = WHILE XNEXT REPEAT
    S" end" X= 0= IF XERR 2DROP EXIT THEN XNEXT
  REPEAT
  G-HOST @ ?DUP 0= IF G-PLAIN @ THEN
  ?DUP 0= IF HOST-ERR 2DROP EXIT THEN            ( k n s )
  SWAP +OPEN +GENLINES S" gen" +CLOSE ;
\ +FRAG ( k n -- ) the inline Forth at X; it must leave k cells (n: inputs
\ already on the stack, for a whole body).
: +FRAG
  S" forth" X= IF X @ 1+ TKIND K-FORTH = IF
    X @ FRAG-AT !  +OPEN  X @ 1+ +RAW  XNEXT XNEXT  S" forth" +CLOSE EXIT THEN THEN
  S" prim" X= IF X @ 3 + TKIND K-STR = IF
    X @ FRAG-AT !  +OPEN  X @ 3 + +RAW  XNEXT XNEXT XNEXT XNEXT  S" prim/forth" +CLOSE EXIT THEN THEN
  S" gen" X= IF +GENGROUP EXIT THEN
  2DROP XERR ;
: INLINE-AT? ( -- f )  S" forth" X= S" gen" X= OR S" prim" X= OR ;

\ OPR ( i -- j ) the ❫ that closes the ❪ at token i (or #TOK).
: OPR  BEGIN 1+ DUP #TOK @ < IF DUP TKIND K-OPR = 0= ELSE 0 THEN WHILE REPEAT ;
\ XWIDE: cells beyond one that an expression's operators added (÷₂ gives two).
VARIABLE XWIDE  0 XWIDE !
: OPTEXT ( addr u -- addr' u' )
  2DUP S" ×" S= IF 2DROP S" *" EXIT THEN
  2DUP S" −" S= IF 2DROP S" -" EXIT THEN
  2DUP S" ÷₂" S= IF 2DROP S" /MOD SWAP" EXIT THEN
  2DUP S" ÷" S= IF 2DROP S" /" EXIT THEN
  2DUP S" mod" S= IF 2DROP S" MOD" EXIT THEN ;
\ UNFORTH ( addr u -- addr' u' ) inline Forth as an operator, ❪⟦ DUP * + ⟧❫
\ (or [[ ]]): the Forth inside.
: UNFORTH
  DUP 6 < 0= IF OVER C@ 226 = IF OVER 1+ C@ 159 = IF 6 - SWAP 3 + SWAP EXIT THEN THEN THEN
  DUP 4 < 0= IF OVER C@ 91 = IF OVER 1+ C@ 91 = IF 4 - SWAP 2 + SWAP THEN THEN THEN ;
CREATE OPB 32 ALLOT  VARIABLE #OPB
: OPB+ ( addr u -- )  >R OPB #OPB @ + R@ CMOVE R> #OPB +! ;
: (OPB#) ( u -- )  10 /MOD ?DUP IF RECURSE THEN 48 + OPB #OPB @ + C! 1 #OPB +! ;
\ OPSLOT ( addr u -- addr' u' ) an operator that is a slot (opːverb: a verb
\ passed in as an xt) runs it: k SLOT EXECUTE.
: OPSLOT  2DUP NAME-SLOT IF >R 2DROP 0 #OPB ! R> (OPB#) S"  SLOT EXECUTE" OPB+ OPB #OPB @ THEN ;
\ BRACKET ( -- addr u ) at ❪: the operator inside, as Forth; X past ❫.
: BRACKET
  X @ OPR DUP XE @ < 0= IF DROP XERR S" " EXIT THEN
  X @ TOK T.START 3 +  OVER TOK T.START OVER -     ( j addr u )
  ROT 1+ X !  UNFORTH OPTEXT OPSLOT ;
\ FLOW-OP? ( -- f ) at ❪op❫ just before ⟶: the flow's operator.
: FLOW-OP?
  XK K-OPL = IF X @ OPR 1+ DUP XE @ < IF TKIND K-RA = ELSE DROP 0 THEN ELSE 0 THEN ;
\ BINOP ( -- addr u -1 | 0 ) an operator between terms.
: BINOP
  FLOW-OP? IF 0 EXIT THEN
  XK K-OPL = IF BRACKET -1 EXIT THEN
  S" ÷₂" X= IF 1 XWIDE +! THEN                 \ two cells: quotient, remainder
  S" −" X= S" ×" X= OR S" ÷" X= OR S" ÷₂" X= OR IF X @ TOK TEXT OPTEXT XNEXT -1 EXIT THEN
  0 ;
DEFER +EXPR
: +TERM
  INLINE-AT? IF 1 0 +FRAG EXIT THEN
  XK K-NUM = IF X @ TOK TEXT +GEN XNEXT EXIT THEN
  S" ⊤" X= IF S" -1" +GEN XNEXT EXIT THEN
  S" ⊥" X= IF S" 0" +GEN XNEXT EXIT THEN
  S" |" X= IF XNEXT +EXPR S" |" X= IF XNEXT S"  ABS" +GEN ELSE XERR THEN EXIT THEN
  XK K-ID = IF X @ TOK SLOT# IF +GEN-N S"  SLOT" +GEN XNEXT EXIT THEN THEN
  XERR ;
: (+EXPR)
  +TERM BEGIN BAD @ 0= IF BINOP ELSE 0 THEN WHILE
    >R >R +GEN-BL +TERM +GEN-BL R> R> +GEN
  REPEAT ;
' (+EXPR) IS +EXPR
\ CMP ( -- addr u -1 | 0 ) a comparison, as Forth.
: CMP
  S" <" X= IF S" <" ELSE  S" >" X= IF S" >" ELSE  S" =" X= IF S" =" ELSE
  S" ≤" X= IF S" > 0=" ELSE  S" ≥" X= IF S" < 0=" ELSE  S" ≠" X= IF S" = 0=" ELSE
  0 EXIT THEN THEN THEN THEN THEN THEN  XNEXT -1 ;
: +COND
  +EXPR
  S" is" X= IF XNEXT
    S" positive" X= IF S"  0 >" +GEN XNEXT EXIT THEN
    S" negative" X= IF S"  0<" +GEN XNEXT EXIT THEN
    S" zero" X= IF S"  0=" +GEN XNEXT EXIT THEN
    S" not" X= IF XNEXT S" negative" X= IF S"  0< 0=" +GEN XNEXT EXIT THEN THEN
    XERR EXIT THEN
  CMP IF >R >R +GEN-BL +EXPR +GEN-BL R> R> +GEN EXIT THEN
  XERR ;
\ +SPAN-EXPR ( first end -- ) +SPAN-COND ( first end -- ) a whole span.
: +SPAN-EXPR  XE ! X ! +EXPR XEND ;
: +SPAN-COND  XE ! X ! +COND XEND ;

\ ---- Guards: iff … on a rail without otherwise, checked on entry -----------------
CREATE MSG 80 ALLOT  VARIABLE #MSG
: MSG+ ( addr u -- )  80 #MSG @ - MIN 0 MAX >R MSG #MSG @ + R@ CMOVE R> #MSG +! ;
\ +FAIL ( -- ) if the test failed: report MSG, leave zeros as the outputs.
: +FAIL
  S"  0= IF ." +GEN +GEN-Q S"  error: precondition failed: " +GEN MSG #MSG @ +GEN +GEN-Q
  S"  CR PRECONDITION UNFRAME" +GEN  #OUTS @ 0 ?DO S"  0" +GEN LOOP  S"  EXIT THEN" +GEN ;
\ MSG-OF ( first end -- ) the condition as the error says it: "x is
\ positive" as x > 0 (likewise negative, zero, not negative), else as written.
: MSG-OF
  0 #MSG !
  OVER 1+ S" is" TOK= IF
    OVER TOK TEXT MSG+  OVER 2 +
    DUP S" positive" TOK= IF S"  > 0" MSG+ ELSE
    DUP S" negative" TOK= IF S"  < 0" MSG+ ELSE
    DUP S" zero" TOK= IF S"  = 0" MSG+ ELSE S"  >= 0" MSG+ THEN THEN THEN
    DROP 2DROP EXIT THEN
  1- TOK DUP T.START SWAP T.LEN +  SWAP TOK T.START TUCK - MSG+ ;
\ +GUARD ( iff end -- ) the check for "iff …", made on entry.
: +GUARD
  OVER 1+ OVER MSG-OF
  S"   " +GEN  OVER 1+ OVER +SPAN-COND  +FAIL  +NOTE +NL ;

\ ---- Statements --------------------------------------------------------------
\ Open loops: the column of each, and how it ends (0 LOOP, 1 REPEAT).
: OPEN-LOOP ( col kind -- )
  #LOOPS @ CELLS LKIND + !  #LOOPS @ CELLS LOOPS + !  1 #LOOPS +! ;
\ CLOSE-LOOPS ( col -- ) end the open loops a row at col is not inside.
: CLOSE-LOOPS
  BEGIN #LOOPS @ IF DUP #LOOPS @ 1- CELLS LOOPS + @ > 0= ELSE 0 THEN WHILE
    -1 #LOOPS +! INDENT
    #LOOPS @ CELLS LKIND + @ IF S" REPEAT" ELSE S" LOOP" THEN +GEN +NL
  REPEAT DROP ;
\ VSLOT? ( i -- k -1 | 0 ) token i names a sequence (xsːℤ…): k is the slot
\ of its address; k+1 holds its count (xs.n).
CREATE VSB 64 ALLOT
: VSLOT?
  TOK TEXT 60 MIN >R VSB R@ CMOVE  S" .n" VSB R@ + SWAP CMOVE
  VSB R> 2 + NAME-SLOT IF 1- -1 ELSE 0 THEN ;
\ +LOOP-ROW ( first end -- )  loop E times | loop i over A ‥ B |
\ loop x over xs (each element of a sequence) | loop while C
: +LOOP-ROW
  XE !  DUP 1+ X !                             ( first )
  S" while" X= IF
    XNEXT S" BEGIN " +GEN +COND XEND S"  WHILE" +GEN  TOK T.COL 1 OPEN-LOOP EXIT THEN
  XK K-ID = IF X @ 1+ S" over" TOK= IF
    X @ >R  2 X +!  
    XK K-ID = IF X @ VSLOT? IF                 ( first k )
      R> TOK SLOT# DROP >R  XNEXT XEND
      DUP 1+ +GEN-N S"  SLOT 0 ?DO " +GEN +GEN-N S"  SLOT I CELLS + @ " +GEN
      R> +GEN-N S"  SLOT!" +GEN  TOK T.COL 0 OPEN-LOOP EXIT THEN THEN
    +EXPR
    S" ‥" X= 0= IF XERR R> DROP DROP EXIT THEN XNEXT
    +GEN-BL +EXPR XEND  S"  1+ SWAP ?DO I " +GEN
    R> TOK SLOT# DROP +GEN-N S"  SLOT!" +GEN  TOK T.COL 0 OPEN-LOOP EXIT THEN THEN
  +EXPR S" times" X= 0= IF XERR DROP EXIT THEN XNEXT XEND
  S"  0 ?DO" +GEN  TOK T.COL 0 OPEN-LOOP ;
\ +ASSIGN ( first end la -- )  a , b ⟵ e , f: all values first, then stores.
: +ASSIGN
  >R XE !  R@ 1+ X !
  0 XWIDE !
  DUP R@ SWAP 0 -ROT ?DO I TKIND K-ID = IF 1+ THEN LOOP    ( first m )
  S" gen" X= IF DUP 0 +GENGROUP XEND DUP ELSE              \ a block: one cell each
  0 BEGIN +EXPR 1+ S" ," X= WHILE XNEXT +GEN-BL REPEAT  XEND XWIDE @ + THEN   ( first m n )
  = 0= IF R> DROP BODY-ERR EXIT THEN
  R> 1-                                        ( first i )
  BEGIN 2DUP > 0= WHILE
    DUP TKIND K-ID = IF +GEN-BL DUP TOK SLOT# DROP +GEN-N S"  SLOT!" +GEN THEN 1-
  REPEAT 2DROP ;
\ +VALUE-ROW ( first end -- )  E ⟶ or E , F ⟶ (the outputs) | E ❪op❫⟶ (flow) | E ⟶ name
: +VALUE-ROW
  XE ! X !  +EXPR  BEGIN S" ," X= WHILE XNEXT +GEN-BL +EXPR REPEAT   \ a , b ⟶: several outputs
  FLOW-OP? IF BRACKET +GEN-BL +GEN THEN
  XK K-RA = 0= IF XERR EXIT THEN XNEXT
  X @ XE @ < IF XK K-ID = IF X @ TOK SLOT# IF
    +GEN-BL +GEN-N S"  SLOT!" +GEN XNEXT THEN THEN THEN
  XEND ;
\ +STATEMENT ( first end -- ) one row, its guard already cut off.
: +STATEMENT
  2DUP = IF 2DROP EXIT THEN
  OVER TOK T.COL CLOSE-LOOPS  INDENT
  OVER S" loop" TOK= IF 2DUP +LOOP-ROW ELSE
  OVER S" gen" TOK= OVER 1- S" end" TOK= AND IF            \ a block alone: ( -- )
    2DUP XE ! X !
    BEGIN 0 0 +GENGROUP  X @ XE @ < IF S" gen" X= ELSE 0 THEN WHILE +NL INDENT REPEAT  XEND ELSE
  2DUP 2DUP K-LA FIND-KIND DUP 2 PICK < IF +ASSIGN ELSE DROP +VALUE-ROW THEN THEN
  THEN
  +NOTE +NL ;

\ ---- Choices: E ⟶ iff C … E ⟶ otherwise (a rail with an otherwise row) ------------
\ Tried top to bottom; the first whose condition holds gives the output.
VARIABLE ARMS
: OTHERWISE? ( first end -- f )  2DUP = IF 2DROP 0 EXIT THEN NIP 1- S" otherwise" TOK= ;
: CHOICE? ( -- f )
  RBOT @ RTOP @ 1+ ?DO I ROW-SPAN OTHERWISE? IF -1 UNLOOP EXIT THEN LOOP 0 ;
\ +ARM ( first end -- )
: +ARM
  2DUP = IF 2DROP EXIT THEN
  S"   " +GEN  ARMS @ IF S" ELSE " +GEN THEN
  2DUP K-RA FIND-KIND                          ( first end ra )
  DUP 2 PICK 1- < 0= IF DROP OVER BODY-ERR +NOTE +NL EXIT THEN
  DUP 1+ S" otherwise" TOK= IF
    2 PICK SWAP +SPAN-EXPR  -1 ARMS +!  \ the last arm: no IF of its own
  ELSE DUP 1+ S" iff" TOK= IF
    DUP 2 + 2 PICK +SPAN-COND  S"  IF " +GEN  2 PICK SWAP +SPAN-EXPR
  ELSE 1+ BODY-ERR THEN THEN
  1 ARMS +!  +NOTE +NL ;
: +CHOICE ( -- )
  0 ARMS !
  RBOT @ RTOP @ 1+ ?DO I ROW-SPAN +ARM LOOP
  ARMS @ IF S"  " +GEN ARMS @ 0 ?DO S"  THEN" +GEN LOOP +NL THEN ;

\ ---- Rows that hold a gen block, and whole inline bodies -------------------------
VARIABLE SKIP-ROW                      \ rows up to here belong to a gen block
\ EXTEND ( first end -- first end' ) a row that opens a gen block runs to
\ the row of the block's (or group's) last end.
: EXTEND
  2DUP SWAP ?DO I S" gen" TOK= IF
    DROP I LAST-END DUP #TOK @ < IF TOK T.ROW DUP SKIP-ROW ! ROW-SPAN NIP ELSE DROP #TOK @ THEN
    UNLOOP EXIT THEN LOOP ;
\ BODY-END ( -- j ) just past the inline body that starts at TAIL.
: BODY-END
  TAIL @ S" forth" TOK= IF TAIL @ 2 + EXIT THEN
  TAIL @ S" prim" TOK= IF TAIL @ 4 + EXIT THEN
  TAIL @ LAST-END 1+ #TOK @ MIN ;
\ BRACES? ( first end -- f ) does the body's Forth name a slot?
: BRACES?
  SWAP ?DO I RAW? IF I RAW 0 ?DO DUP I + C@ 123 = IF DROP -1 UNLOOP UNLOOP EXIT THEN LOOP DROP THEN
  LOOP 0 ;
\ +INLINE-BODY ( -- ) a whole body of inline Forth: ( ins -- outs ). If it
\ names slots, the inputs are framed and pushed again.
: +INLINE-BODY
  TAIL @ BODY-END  0 #LOCALS !  2DUP SCAN-RAWS     ( first end )
  2DUP BRACES? >R  S"   " +GEN
  R@ IF #LOCALS @ 0 ?DO S" 0 " +GEN LOOP  #INS @ #LOCALS @ + +GEN-N S"  FRAME " +GEN
    #INS @ 0 ?DO I +GEN-N S"  SLOT " +GEN LOOP THEN
  2DUP XE ! X !  #OUTS @ #INS @ +FRAG  XEND
  R> IF S"  UNFRAME" +GEN THEN  S"  ;" +GEN  +NOTE ;

\ ---- A verb -------------------------------------------------------------------
\ +SIGNATURE ( -- ) ": name ( ins -- outs )"
: +SIGNATURE
  S" : " +GEN VNAME @ TOK +NAME S"  (" +GEN
  #INS @ 0 ?DO +GEN-BL INS I +SLOT LOOP S"  --" +GEN
  #OUTS @ 0 ?DO +GEN-BL OUTS I +SLOT LOOP S"  )" +GEN ;
\ LOWER ( -- ) the verb as Forth source, in GEN-BUF.
: LOWER
  GEN{ +SIGNATURE  VNAME @ 1- ANCHOR-END +NOTE +NL
  0 SKIP-ROW !  0 #LOOPS !
  TAIL @ IF +INLINE-BODY EXIT THEN
  0 #LOCALS !  RBOT @ RTOP @ 1+ ?DO I ROW-SPAN 2DUP IFF NIP SCAN-ROW LOOP
  S"   " +GEN  #LOCALS @ 0 ?DO S" 0 " +GEN LOOP
  #INS @ #LOCALS @ + +GEN-N S"  FRAME" +GEN +NL
  0 #LOOPS !
  CHOICE? IF +CHOICE ELSE
    RBOT @ RTOP @ 1+ ?DO               \ guards first: checked on entry
      I ROW-SPAN 2DUP IFF 2DUP > IF ROT DROP SWAP +GUARD ELSE DROP 2DROP THEN
    LOOP
    RBOT @ RTOP @ 1+ ?DO
      I SKIP-ROW @ > IF I ROW-SPAN EXTEND 2DUP IFF NIP +STATEMENT THEN
    LOOP
    0 CLOSE-LOOPS
  THEN
  S"   UNFRAME ;" +GEN ;

\ REG-NAMED ( addr u -- body | 0 ) the registry entry with this name.
: REG-NAMED
  #REG @ 0 ?DO
    I REG R.NAME COUNT 2OVER S= IF 2DROP I REG UNLOOP EXIT THEN
  LOOP 2DROP 0 ;
\ ENTRY ( -- body ) the verb's registry entry, minted if there is none.
: ENTRY
  VNAME @ TOK TEXT REG-NAMED ?DUP IF EXIT THEN
  GEN{ S" 0 2 " +GEN #INS @ +GEN-N +GEN-BL #OUTS @ +GEN-N S"  MINT " +GEN
  VNAME @ TOK +NAME }GEN EVALUATE
  VNAME @ TOK TEXT $,  VNAME @ TOK TEXT $,  S" Z" $,
  #INS @ 0 ?DO INS I SLOT-TEXT $, LOOP
  #OUTS @ 0 ?DO OUTS I SLOT-TEXT $, LOOP
  VNAME @ TOK TEXT REG-NAMED ;

\ The verbs compiled by the last TUPLET (token indices of their names).
CREATE VERBS 32 CELLS ALLOT  VARIABLE #VERBS  0 #VERBS !
\ VERB-BODY! ( name -- ) lower the verb; print it, or compile it and point
\ its registry entry at the new word. Recompiling repoints the entry, so
\ callers that go through the registry run the new code.
: VERB-BODY!
  VNAME !  0 BAD !  LOWER  BAD @ IF EXIT THEN
  PMODE @ 2 = IF GEN-BUF #GEN @ TYPE CR CR EXIT THEN
  ENTRY >R                             \ minted first, so the word is newer
  LOWER GEN-BUF #GEN @ EVALUATE
  #INS @ R@ CELL+ !  #OUTS @ R@ 2 CELLS + !  LATEST-XT R> 3 CELLS + !
  #VERBS @ 32 < IF VNAME @ #VERBS @ CELLS VERBS + !  1 #VERBS +! THEN ;
' VERB-BODY! IS VERB-BODY

\ ---- Calls: name(a, b, …) -----------------------------------------------------
\ TNUM ( rec -- n ) a number token's value.
: TNUM  TEXT 0 -ROT 0 ?DO DUP I + C@ 48 - ROT 10 * + SWAP LOOP DROP ;
CREATE ARGV 16 CELLS ALLOT  VARIABLE CBODY
\ ARG? ( -- n -1 | 0 ) a number argument, maybe with a sign (− or -).
: ARG?
  K-NUM K? IF CUR TNUM ADV -1 EXIT THEN
  HERE-ROW? IF CUR S" −" TEXT= CUR S" -" TEXT= OR IF
    P @ 1+ DUP #TOK @ < IF TKIND K-NUM = ELSE DROP 0 THEN IF
      ADV CUR TNUM NEGATE ADV -1 EXIT THEN THEN THEN
  0 ;
\ TVAL ( rec -- idx | 0 ) for a tuple variable's name: the first value
\ token of the last row  name ⟵ v , w …  before this call row.
VARIABLE TV-REC
: TVAL
  TV-REC !  0  P @ 1- 0 ?DO
    I TOK TV-REC @ TEXT TEXT= IF
      I 1+ TOK DUP T.KIND K-LA = SWAP T.ROW I TOK T.ROW = AND IF DROP I 2 + THEN THEN
  LOOP ;
\ ARG+ ( n v -- n+1 ) argument n of the call.
: ARG+  OVER 16 < IF OVER CELLS ARGV + ! ELSE DROP THEN 1+ ;
\ ARGS? ( n -- n' -1 | n 0 ) one argument: a number; a tuple variable,
\ spliced in as its cells (plot⎛coord₂ …⎠: docs/language-reference.md); or
\ a string, spliced in as text ( addr len ) in the source buffer ("" stays
\ two quotes).
: ARGS?
  K-STR K? IF CUR T.START 1+ ARG+  CUR T.LEN 2 - ARG+  ADV -1 EXIT THEN
  K-ID K? IF CUR TVAR# ELSE 0 THEN IF                ( n j )
    CUR TVAL ?DUP 0= IF DROP ." error: " CUR .NAME ."  has no values" CR 0 EXIT THEN
    SWAP TVN 0 ?DO SWAP OVER I 2* + TOK TNUM ARG+ SWAP LOOP DROP ADV -1 EXIT THEN
  ARG? IF ARG+ -1 ELSE 0 THEN ;
\ VPOS ( body -- j | -1 ) the input slot that counts a sequence (xs.n), if any.
: VPOS
  DUP R.SLOTS SWAP R.IN 0 ?DO
    DUP COUNT DUP 2 > IF + 2 - 2 S" .n" S= ELSE 2DROP 0 THEN IF DROP I UNLOOP EXIT THEN
    $NEXT LOOP DROP -1 ;
CREATE VARGV 16 CELLS ALLOT  VARIABLE VS  VARIABLE VK  VARIABLE VN
: ARITY-ERR ( n -- )
  ." error: arity mismatch: " CBODY @ R.NAME $TYPE ."  expects " CBODY @ R.IN N.
  ."  inputs, got " N. CR ;
\ PUSH-ARGS ( n -- ok ) the n arguments onto the stack; a sequence's
\ elements (the arguments in its place) go as an address and a count.
: PUSH-ARGS
  CBODY @ VPOS DUP 0< IF DROP
    DUP CBODY @ R.IN = 0= IF ARITY-ERR 0 EXIT THEN
    0 ?DO I CELLS ARGV + @ LOOP -1 EXIT THEN
  1- VS !  DUP VN !  CBODY @ R.IN 2 - - DUP 0< IF DROP
    ." error: arity mismatch: " CBODY @ R.NAME $TYPE ."  expects at least "
    CBODY @ R.IN 2 - N. ."  inputs, got " VN @ N. CR 0 EXIT THEN
  VK !
  VK @ 0 ?DO VS @ I + CELLS ARGV + @  I CELLS VARGV + ! LOOP
  VS @ 0 ?DO I CELLS ARGV + @ LOOP
  VARGV VK @
  VN @ VS @ VK @ + ?DO I CELLS ARGV + @ LOOP  -1 ;
\ .OUTS ( x0 .. xn-1 n -- ) print n results in order.
: .OUTS  DUP 0 ?DO DUP I - PICK . LOOP 0 ?DO DROP LOOP ;
\ CALL-ROW! ( -- ) at name, before "(": check the arity through the
\ registry, run the verb, print its outputs (none if a precondition failed).
: CALL-ROW!
  CUR TEXT REG-NAMED ?DUP 0= IF ." error: unknown word: " CUR .NAME CR EXIT THEN
  CBODY !  ADV ADV 0                   ( n )
  BEGIN ARGS? WHILE COMMA? IF ADV THEN REPEAT
  CLOSE? 0= IF DROP S" CALL" PERR EXIT THEN ADV
  PUSH-ARGS 0= IF EXIT THEN
  0 FAILED !  CBODY @ R.XT EXECUTE
  FAILED @ IF CBODY @ R.OUT 0 ?DO DROP LOOP ELSE CBODY @ R.OUT .OUTS CR THEN ;
' CALL-ROW! IS CALL-ROW

\ TOP-GEN! ( -- ) at gen, first on a row outside any verb: gen do "…" … end
\ is Forth that runs as the file compiles, a line at a time, in order with
\ the definitions: storage (CREATE, VARIABLE), helper words. Lowering
\ (stage 3) prints it instead. "" in a line is one ".
: +UNQUOTED ( i -- )
  TOK TEXT 2 - SWAP 1+ SWAP
  BEGIN DUP 0 > WHILE OVER C@ 34 = IF 34 +GEN-C 2 /STRING ELSE OVER C@ +GEN-C 1 /STRING THEN REPEAT 2DROP ;
: TOP-GEN!
  P @ 1+ DUP #TOK @ < IF S" do" TOK= ELSE DROP 0 THEN 0= IF S" GEN" PERR EXIT THEN
  ADV ADV
  BEGIN P @ #TOK @ < IF P @ TKIND K-STR = ELSE 0 THEN WHILE
    GEN{ P @ +UNQUOTED
    PMODE @ 1 = IF }GEN EVALUATE THEN
    PMODE @ 2 = IF }GEN TYPE CR THEN
    ADV
  REPEAT
  P @ #TOK @ < IF CUR S" end" TEXT= ELSE 0 THEN IF ADV ELSE S" GEN" PERR THEN ;
' TOP-GEN! IS TOP-GEN

\ ---- Entry points ------------------------------------------------------------
\ EXPAND-SRC ( addr len -- addr' len' ) expand macro calls first (src/macros.fth
\ sets it; without it the source is used as it is).
DEFER EXPAND-SRC  :NONAME ; IS EXPAND-SRC
\ TUPLET ( addr len -- ) compile the source's verbs; run its call rows.
: TUPLET  0 #VERBS !  1 PMODE !  EXPAND-SRC PARSE-FLT  0 PMODE ! ;
\ LOWER-FLT ( addr len -- ) print the Forth each verb lowers to (stage 3).
: LOWER-FLT  2 PMODE !  EXPAND-SRC PARSE-FLT  0 PMODE ! ;
\ COMPILE-SHOW ( addr len -- ) lower (stage 3, printed), then, if that
\ found no errors, compile and run the calls, and SEE each verb (stage 4).
: COMPILE-SHOW
  ." == 3. Lowered: the Forth each definition becomes" CR  2DUP LOWER-FLT
  PERRS @ IF 2DROP EXIT THEN
  ." == 4. Compiled: the threaded code in the dictionary" CR  TUPLET
  #VERBS @ 0 ?DO GEN{ S" SEE " +GEN I CELLS VERBS + @ TOK +NAME }GEN EVALUATE LOOP ;
\ TUPLET-ROWS ( addr len -- ) TUPLET, then name the verbs it compiled (2D rows
\ typed or pasted at the CLI prompt: forthlet-cli's rows.rs).
: TUPLET-ROWS
  TUPLET  #VERBS @ IF
    ." compiled" #VERBS @ 0 ?DO SPACE I CELLS VERBS + @ TOK .NAME LOOP CR THEN ;
\ STAGES ( addr len -- ) the stages of docs/macros.md for a source.
: STAGES
  ." == 1. Source" CR  2DUP TYPE CR
  ." == 2. Expanded: no macro calls, so the same as the source" CR CR
  COMPILE-SHOW ;
