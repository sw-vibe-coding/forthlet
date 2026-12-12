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

\ ---- Values and operators ---------------------------------------------------
\ SLOT# ( rec -- i -1 | 0 ) is this name one of the verb's inputs?
: SLOT#
  #INS @ 0 ?DO
    I CELLS INS + @ TOK TEXT  2 PICK TEXT S= IF DROP I -1 UNLOOP EXIT THEN
  LOOP DROP 0 ;
\ +VALUE ( i -- ) token i as a value: a number, or an input's SLOT.
: +VALUE
  DUP TKIND K-NUM = IF TOK TEXT +GEN EXIT THEN
  DUP TKIND K-ID = IF DUP TOK SLOT# IF +GEN-N S"  SLOT" +GEN DROP EXIT THEN THEN
  BODY-ERR ;
\ OPR ( i -- j ) the ❫ that closes the ❪ at token i (or #TOK).
: OPR  BEGIN 1+ DUP #TOK @ < IF DUP TKIND K-OPR = 0= ELSE 0 THEN WHILE REPEAT ;
\ +OP ( i -- ) the operator between ❪ (token i) and its ❫: × is *, the
\ rest (+, -, max …) is Forth already.
: +OP
  DUP OPR DUP #TOK @ < 0= IF DROP BODY-ERR EXIT THEN
  TOK T.START SWAP TOK T.START 3 + TUCK -      ( a u )
  2DUP S" ×" S= IF 2DROP S" *" THEN  +GEN ;

\ ---- Guards ----------------------------------------------------------------
CREATE MSG 80 ALLOT  VARIABLE #MSG
: MSG+ ( addr u -- )  >R MSG #MSG @ + R@ CMOVE R> #MSG +! ;
VARIABLE GI
: G ( k -- i )  GI @ + ;
\ +FAIL ( -- ) if the test failed: report MSG, leave zeros as the outputs.
: +FAIL
  S"  0= IF ." +GEN +GEN-Q S"  error: precondition failed: " +GEN MSG #MSG @ +GEN +GEN-Q
  S"  CR PRECONDITION UNFRAME" +GEN  #OUTS @ 0 ?DO S"  0" +GEN LOOP  S"  EXIT THEN" +GEN ;
\ +IS ( -- ) after "x is": positive, negative, zero, not negative.
: +IS
  3 G S" positive" TOK= IF S"  0 >" +GEN S"  > 0" MSG+ EXIT THEN
  3 G S" negative" TOK= IF S"  0<" +GEN S"  < 0" MSG+ EXIT THEN
  3 G S" zero" TOK= IF S"  0=" +GEN S"  = 0" MSG+ EXIT THEN
  3 G S" not" TOK= 4 G S" negative" TOK= AND IF S"  0< 0=" +GEN S"  >= 0" MSG+ EXIT THEN
  3 G BODY-ERR ;
\ +GUARD ( iff end -- ) the check for "iff …", made on entry.
: +GUARD
  SWAP GI !  0 #MSG !  S"   " +GEN  1 G TOK TEXT MSG+
  2 G S" is" TOK= IF 1 G +VALUE +IS ELSE
  2 G S" >" TOK= IF 1 G +VALUE +GEN-BL 3 G +VALUE S"  >" +GEN
    S"  > " MSG+ 3 G TOK TEXT MSG+ ELSE
  2 G BODY-ERR THEN THEN
  +FAIL  GI @ SWAP +NOTE +NL ;

\ ---- Statements --------------------------------------------------------------
CREATE LOOPS 16 CELLS ALLOT  VARIABLE #LOOPS   \ the column of each open loop
: INDENT ( -- )  #LOOPS @ 2* 2 + +SP ;
\ CLOSE-LOOPS ( col -- ) end the open loops a row at col is not inside.
: CLOSE-LOOPS
  BEGIN #LOOPS @ IF DUP #LOOPS @ 1- CELLS LOOPS + @ > 0= ELSE 0 THEN WHILE
    -1 #LOOPS +! INDENT S" LOOP" +GEN +NL
  REPEAT DROP ;
: +LOOP-ROW ( first end -- first end )   \ loop count times
  OVER 3 + OVER = 0= IF OVER BODY-ERR EXIT THEN
  OVER 2 + S" times" TOK= 0= IF OVER 2 + BODY-ERR EXIT THEN
  OVER 1+ +VALUE S"  0 ?DO" +GEN
  OVER TOK T.COL #LOOPS @ CELLS LOOPS + !  1 #LOOPS +! ;
: +FLOW-ROW ( first end -- first end )   \ value ❪op❫⟶
  OVER +VALUE +GEN-BL OVER 1+ +OP
  OVER 1+ OPR 1+ OVER 1- = 0= IF DUP 1- BODY-ERR EXIT THEN
  DUP 1- TKIND K-RA = 0= IF DUP 1- BODY-ERR THEN ;
\ +STATEMENT ( first end -- ) one row, its guard already cut off.
: +STATEMENT
  OVER OVER = IF 2DROP EXIT THEN
  OVER TOK T.COL CLOSE-LOOPS  INDENT
  OVER S" loop" TOK= IF +LOOP-ROW ELSE
  OVER 2 + OVER = OVER 1- TKIND K-RA = AND IF OVER +VALUE ELSE   \ seed: value ⟶
  OVER 1+ TKIND K-OPL = IF +FLOW-ROW ELSE
  OVER BODY-ERR THEN THEN THEN
  +NOTE +NL ;

\ ---- A verb -------------------------------------------------------------------
\ +SIGNATURE ( -- ) ": name ( ins -- outs )"
: +SIGNATURE
  S" : " +GEN VNAME @ TOK +NAME S"  (" +GEN
  #INS @ 0 ?DO +GEN-BL I CELLS INS + @ TOK +NAME LOOP S"  --" +GEN
  #OUTS @ 0 ?DO +GEN-BL I CELLS OUTS + @ TOK +NAME LOOP S"  )" +GEN ;
\ LOWER ( -- ) the verb as Forth source, in GEN-BUF.
: LOWER
  GEN{ +SIGNATURE  VNAME @ 1- ANCHOR-END +NOTE +NL
  S"   " +GEN #INS @ +GEN-N S"  FRAME" +GEN +NL
  0 #LOOPS !
  RBOT @ RTOP @ 1+ ?DO                 \ guards first: checked on entry
    I ROW-SPAN 2DUP IFF 2DUP > IF ROT DROP SWAP +GUARD ELSE DROP 2DROP THEN
  LOOP
  RBOT @ RTOP @ 1+ ?DO  I ROW-SPAN 2DUP IFF NIP +STATEMENT  LOOP
  0 CLOSE-LOOPS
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
\ .OUTS ( x0 .. xn-1 n -- ) print n results in order.
: .OUTS  DUP 0 ?DO DUP I - PICK . LOOP 0 ?DO DROP LOOP ;
\ CALL-ROW! ( -- ) at name, before "(": check the arity through the
\ registry, run the verb, print its outputs (none if a precondition failed).
: CALL-ROW!
  CUR TEXT REG-NAMED ?DUP 0= IF ." error: unknown word: " CUR .NAME CR EXIT THEN
  CBODY !  ADV ADV 0                   ( n )
  BEGIN K-NUM K? WHILE
    DUP 16 < IF CUR TNUM OVER CELLS ARGV + ! THEN 1+ ADV COMMA? IF ADV THEN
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
