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
  S"    ( " +GEN  OVER TOK DUP T.ROW +GEN-N 58 +GEN-C T.COL +GEN-N +GEN-BL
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
\ target of ⟶ name, or of name , … ⟵ …; it lives in the frame after the inputs.
CREATE LOCALS 16 CELLS ALLOT  VARIABLE #LOCALS
\ SLOT# ( rec -- i -1 | 0 ) is this name an input or a local? i: its slot.
: SLOT#
  #INS @ 0 ?DO
    I CELLS INS + @ TOK TEXT  2 PICK TEXT S= IF DROP I -1 UNLOOP EXIT THEN
  LOOP
  #LOCALS @ 0 ?DO
    I CELLS LOCALS + @ TOK TEXT  2 PICK TEXT S= IF DROP I #INS @ + -1 UNLOOP EXIT THEN
  LOOP DROP 0 ;
\ LOCAL+ ( i -- ) token i, if it is a name that is not a slot yet, is a local.
: LOCAL+
  DUP TKIND K-ID = 0= IF DROP EXIT THEN
  DUP S" iff" TOK= OVER S" otherwise" TOK= OR IF DROP EXIT THEN
  DUP TOK SLOT# IF 2DROP EXIT THEN
  #LOCALS @ 16 < IF #LOCALS @ CELLS LOCALS + !  1 #LOCALS +! ELSE DROP THEN ;
\ FIND-KIND ( first end kind -- at ) the first token of that kind (or end).
VARIABLE FK
: FIND-KIND  FK !  SWAP OVER SWAP ?DO I TKIND FK @ = IF DROP I UNLOOP EXIT THEN LOOP ;
\ SCAN-ROW ( first end -- ) the locals a row assigns.
: SCAN-ROW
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
: XNEXT  1 X +! ;
: XERR ( -- )  X @ XE @ < IF X @ ELSE XE @ 1- THEN BODY-ERR  XE @ X ! ;
: XEND ( -- )  X @ XE @ < IF XERR THEN ;     \ the span must be used up
\ OPR ( i -- j ) the ❫ that closes the ❪ at token i (or #TOK).
: OPR  BEGIN 1+ DUP #TOK @ < IF DUP TKIND K-OPR = 0= ELSE 0 THEN WHILE REPEAT ;
: OPTEXT ( addr u -- addr' u' )
  2DUP S" ×" S= IF 2DROP S" *" EXIT THEN
  2DUP S" −" S= IF 2DROP S" -" EXIT THEN
  2DUP S" ÷" S= IF 2DROP S" /" EXIT THEN
  2DUP S" mod" S= IF 2DROP S" MOD" EXIT THEN ;
\ BRACKET ( -- addr u ) at ❪: the operator inside, as Forth; X past ❫.
: BRACKET
  X @ OPR DUP XE @ < 0= IF DROP XERR S" " EXIT THEN
  X @ TOK T.START 3 +  OVER TOK T.START OVER -     ( j addr u )
  ROT 1+ X !  OPTEXT ;
\ FLOW-OP? ( -- f ) at ❪op❫ just before ⟶: the flow's operator.
: FLOW-OP?
  XK K-OPL = IF X @ OPR 1+ DUP XE @ < IF TKIND K-RA = ELSE DROP 0 THEN ELSE 0 THEN ;
\ BINOP ( -- addr u -1 | 0 ) an operator between terms.
: BINOP
  FLOW-OP? IF 0 EXIT THEN
  XK K-OPL = IF BRACKET -1 EXIT THEN
  S" −" X= S" ×" X= OR S" ÷" X= OR IF X @ TOK TEXT OPTEXT XNEXT -1 EXIT THEN
  0 ;
DEFER +EXPR
: +TERM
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
CREATE LOOPS 16 CELLS ALLOT  CREATE LKIND 16 CELLS ALLOT  VARIABLE #LOOPS
: INDENT ( -- )  #LOOPS @ 2* 2 + +SP ;
: OPEN-LOOP ( col kind -- )
  #LOOPS @ CELLS LKIND + !  #LOOPS @ CELLS LOOPS + !  1 #LOOPS +! ;
\ CLOSE-LOOPS ( col -- ) end the open loops a row at col is not inside.
: CLOSE-LOOPS
  BEGIN #LOOPS @ IF DUP #LOOPS @ 1- CELLS LOOPS + @ > 0= ELSE 0 THEN WHILE
    -1 #LOOPS +! INDENT
    #LOOPS @ CELLS LKIND + @ IF S" REPEAT" ELSE S" LOOP" THEN +GEN +NL
  REPEAT DROP ;
\ +LOOP-ROW ( first end -- )  loop E times | loop i over A ‥ B | loop while C
: +LOOP-ROW
  XE !  DUP 1+ X !                             ( first )
  S" while" X= IF
    XNEXT S" BEGIN " +GEN +COND XEND S"  WHILE" +GEN  TOK T.COL 1 OPEN-LOOP EXIT THEN
  XK K-ID = IF X @ 1+ S" over" TOK= IF
    X @ >R  2 X +!  +EXPR
    S" ‥" X= 0= IF XERR R> DROP DROP EXIT THEN XNEXT
    +GEN-BL +EXPR XEND  S"  1+ SWAP ?DO I " +GEN
    R> TOK SLOT# DROP +GEN-N S"  SLOT!" +GEN  TOK T.COL 0 OPEN-LOOP EXIT THEN THEN
  +EXPR S" times" X= 0= IF XERR DROP EXIT THEN XNEXT XEND
  S"  0 ?DO" +GEN  TOK T.COL 0 OPEN-LOOP ;
\ +ASSIGN ( first end la -- )  a , b ⟵ e , f: all values first, then stores.
: +ASSIGN
  >R XE !  R@ 1+ X !  0                        ( first n )
  BEGIN +EXPR 1+ S" ," X= WHILE XNEXT +GEN-BL REPEAT  XEND
  OVER R@ SWAP 0 -ROT ?DO I TKIND K-ID = IF 1+ THEN LOOP   ( first n m )
  = 0= IF R> DROP BODY-ERR EXIT THEN
  R> 1-                                        ( first i )
  BEGIN 2DUP > 0= WHILE
    DUP TKIND K-ID = IF +GEN-BL DUP TOK SLOT# DROP +GEN-N S"  SLOT!" +GEN THEN 1-
  REPEAT 2DROP ;
\ +VALUE-ROW ( first end -- )  E ⟶ (the output) | E ❪op❫⟶ (flow) | E ⟶ name
: +VALUE-ROW
  XE ! X !  +EXPR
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
  2DUP 2DUP K-LA FIND-KIND DUP 2 PICK < IF +ASSIGN ELSE DROP +VALUE-ROW THEN THEN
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

\ ---- A verb -------------------------------------------------------------------
\ +SIGNATURE ( -- ) ": name ( ins -- outs )"
: +SIGNATURE
  S" : " +GEN VNAME @ TOK +NAME S"  (" +GEN
  #INS @ 0 ?DO +GEN-BL I CELLS INS + @ TOK +NAME LOOP S"  --" +GEN
  #OUTS @ 0 ?DO +GEN-BL I CELLS OUTS + @ TOK +NAME LOOP S"  )" +GEN ;
\ LOWER ( -- ) the verb as Forth source, in GEN-BUF.
: LOWER
  GEN{ +SIGNATURE  VNAME @ 1- ANCHOR-END +NOTE +NL
  0 #LOCALS !  RBOT @ RTOP @ 1+ ?DO I ROW-SPAN 2DUP IFF NIP SCAN-ROW LOOP
  S"   " +GEN  #LOCALS @ 0 ?DO S" 0 " +GEN LOOP
  #INS @ #LOCALS @ + +GEN-N S"  FRAME" +GEN +NL
  0 #LOOPS !
  CHOICE? IF +CHOICE ELSE
    RBOT @ RTOP @ 1+ ?DO               \ guards first: checked on entry
      I ROW-SPAN 2DUP IFF 2DUP > IF ROT DROP SWAP +GUARD ELSE DROP 2DROP THEN
    LOOP
    RBOT @ RTOP @ 1+ ?DO  I ROW-SPAN 2DUP IFF NIP +STATEMENT  LOOP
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
  #INS @ 0 ?DO I CELLS INS + @ TOK TEXT $, LOOP
  #OUTS @ 0 ?DO I CELLS OUTS + @ TOK TEXT $, LOOP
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
\ .OUTS ( x0 .. xn-1 n -- ) print n results in order.
: .OUTS  DUP 0 ?DO DUP I - PICK . LOOP 0 ?DO DROP LOOP ;
\ CALL-ROW! ( -- ) at name, before "(": check the arity through the
\ registry, run the verb, print its outputs (none if a precondition failed).
: CALL-ROW!
  CUR TEXT REG-NAMED ?DUP 0= IF ." error: unknown word: " CUR .NAME CR EXIT THEN
  CBODY !  ADV ADV 0                   ( n )
  BEGIN ARG? WHILE
    OVER 16 < IF OVER CELLS ARGV + ! ELSE DROP THEN 1+ COMMA? IF ADV THEN
  REPEAT
  CLOSE? 0= IF DROP S" CALL" PERR EXIT THEN ADV
  DUP CBODY @ R.IN = 0= IF
    ." error: arity mismatch: " CBODY @ R.NAME $TYPE ."  expects " CBODY @ R.IN N.
    ."  inputs, got " N. CR EXIT THEN
  0 ?DO I CELLS ARGV + @ LOOP
  0 FAILED !  CBODY @ R.XT EXECUTE
  FAILED @ IF CBODY @ R.OUT 0 ?DO DROP LOOP ELSE CBODY @ R.OUT .OUTS CR THEN ;
' CALL-ROW! IS CALL-ROW

\ ---- Entry points ------------------------------------------------------------
\ TUPLET ( addr len -- ) compile the source's verbs; run its call rows.
: TUPLET  0 #VERBS !  1 PMODE !  PARSE-FLT  0 PMODE ! ;
\ LOWER-FLT ( addr len -- ) print the Forth each verb lowers to (stage 3).
: LOWER-FLT  2 PMODE !  PARSE-FLT  0 PMODE ! ;
\ COMPILE-SHOW ( addr len -- ) lower (stage 3, printed), then, if that
\ found no errors, compile and run the calls, and SEE each verb (stage 4).
: COMPILE-SHOW
  ." == 3. Lowered: the Forth each definition becomes" CR  2DUP LOWER-FLT
  PERRS @ IF 2DROP EXIT THEN
  ." == 4. Compiled: the threaded code in the dictionary" CR  TUPLET
  #VERBS @ 0 ?DO GEN{ S" SEE " +GEN I CELLS VERBS + @ TOK +NAME }GEN EVALUATE LOOP ;
\ STAGES ( addr len -- ) the stages of docs/macros.md for a source.
: STAGES
  ." == 1. Source" CR  2DUP TYPE CR
  ." == 2. Expanded: no macro calls, so the same as the source" CR CR
  COMPILE-SHOW ;
