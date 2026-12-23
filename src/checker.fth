\ checker.fth -- the arity and call-site splicing checks, driven by the
\ registry. CHECK-FLT reads a .flt source row by row:
\
\ (in the ASCII aliases of input/glyphs.tsv; the source uses the glyphs):
\   :mint name : Z                    mints a variable: one cell
\   :mint name ---> (f g ...)           mints a tuple type: one cell per field
\   verb (a b ...) ---> (r ...)      declares a verb: its inputs and outputs
\   name <- v , w ...               sets a tuple: as many values as cells
\   a , b ... <- name               takes it apart: as many targets as cells
\   verb(x tuple ...)              calls a verb: a tuple splices its cells
\
\ Each name goes into the registry (src/registry.fth) as an entry whose
\ shape (kind, in, out, slot names) is data, and every check reads those
\ shapes back: the diagnostics are built from the entries, not written
\ out for each case. A row that takes a tuple apart prints
\   OK ARITY expected <targets> actual <cells>
\ or  error: arity mismatch: expected <targets> actual <cells>
\ and a call prints
\   CALL <verb> source <arguments> values <cells> inputs <verb's inputs>
\ or  error: arity mismatch: <verb> expects <n> inputs, got <cells>
\ Unknown names are  error: unknown word: <name>.
\
\ New Forth only; after src/registry.fth, src/parser.fth and
\ src/compiler.fth (lib/tuplet.fth loads it). ASCII only.

\ ---- The current row: tokens C0 up to (not including) C1 ----------------
VARIABLE C0  VARIABLE C1
: CROW-AT ( i -- ) DUP C0 ! DUP TOK T.ROW >R
  BEGIN DUP #TOK @ < IF DUP TOK T.ROW R@ = ELSE 0 THEN WHILE 1+ REPEAT R> DROP C1 ! ;
\ CK ( k -- rec ) token k of the row; CK? ( k kind -- f ) is it that kind?
: CK ( k -- rec ) C0 @ + TOK ;
: CK? ( k kind -- f ) OVER C0 @ + C1 @ < IF SWAP CK T.KIND = ELSE 2DROP 0 THEN ;
: #C ( -- n ) C1 @ C0 @ - ;
\ CFIND ( kind -- k | -1 ) the first token of this kind in the row.
: CFIND ( kind -- k ) #C 0 ?DO I OVER CK? IF DROP I UNLOOP EXIT THEN LOOP DROP -1 ;
: COMMA-AT? ( k -- f ) DUP K-PUNCT CK? IF CK T.START C@ 44 = ELSE DROP 0 THEN ;

\ ---- Registry entries, newest first ----------------------------------------
\ CREG ( addr u -- body | 0 ) the newest entry minted with this name, so a
\ name minted again (with another shape) is checked against the new one.
: CREG ( addr u -- body ) #REG @ BEGIN DUP WHILE 1-
  >R 2DUP R@ REG R.NAME COUNT S= IF 2DROP R> REG EXIT THEN R> REPEAT DROP 2DROP 0 ;
\ .RNAME ( body -- ) an entry's name, as the parser prints names.
: .RNAME ( body -- ) R.NAME COUNT OVER + SWAP BEGIN 2DUP > WHILE
  DUP C@ 226 = IF DUP G3 33408 - 48 + EMIT 3 + ELSE DUP C@ EMIT 1+ THEN REPEAT 2DROP ;
\ CMINT ( name-k kind in out -- ) mint an entry for the row's token
\ name-k, then lay down its strings: name, host, type; slot names follow.
VARIABLE CM-K  VARIABLE CM-KIND  VARIABLE CM-IN  VARIABLE CM-OUT
: CMINT ( k kind in out -- ) CM-OUT ! CM-IN ! CM-KIND ! CM-K !
  GEN{ S" 0 " +GEN CM-KIND @ +GEN-N +GEN-BL CM-IN @ +GEN-N +GEN-BL CM-OUT @ +GEN-N S"  MINT " +GEN
  CM-K @ CK +NAME }GEN EVALUATE  CM-K @ CK TEXT $, ;

\ ---- Mint rows ----------------------------------------------------------------------
\ :mint name : type: a variable, one cell.
: CK-VAR ( -- ) 3 CK Z? 0= IF ." error: unknown type: " 3 CK .TEXT CR EXIT THEN
  1 R-VAR 0 1 CMINT S" CELL" $, S" Z" $, 1 CK TEXT $, ;
\ IDS ( k -- n k' ) the names from token k (after a tuple open) to the
\ close: how many, and the index after the close (or -1: no close).
: IDS ( k -- n k' ) 0 SWAP BEGIN DUP #C < WHILE
    DUP K-CLOSE CK? IF 1+ EXIT THEN
    DUP K-ID CK? IF SWAP 1+ SWAP THEN 1+ REPEAT DROP -1 ;
\ +IDS ( k -- ) lay down the names from token k to the close as strings.
: +IDS ( k -- ) BEGIN DUP #C < IF DUP K-CLOSE CK? 0= ELSE 0 THEN WHILE
    DUP K-ID CK? IF DUP CK TEXT $, THEN 1+ REPEAT DROP ;
\ :mint name ---> (f g ...): a tuple type, one cell per field.
: CK-TVAR ( -- ) 3 K-OPEN CK? 0= IF ." error: a tuple needs its fields: " 1 CK .TEXT CR EXIT THEN
  4 IDS NIP 0< IF ." error: a tuple needs its fields: " 1 CK .TEXT CR EXIT THEN
  4 IDS DROP >R 1 R-TVAR 0 R> CMINT S" TUPLE" $, S" " $, 4 +IDS ;
: CK-MINT ( -- ) 1 K-ID CK? 0= IF EXIT THEN
  2 K-COLON CK? IF CK-VAR EXIT THEN
  2 K-MAP CK? IF CK-TVAR EXIT THEN ;   \ a verb's mint is the compiler's

\ ---- A verb's declaration: verb (a b ...) ---> (r ...) --------------------------
VARIABLE S-IN  VARIABLE S-OUTK
: CK-SIG ( -- ) 2 IDS DUP 0< IF 2DROP ." error: unclosed inputs: " 0 CK .TEXT CR EXIT THEN
  DUP K-MAP CK? 0= IF 2DROP ." error: no outputs: " 0 CK .TEXT CR EXIT THEN
  1+ DUP K-OPEN CK? 0= IF 2DROP ." error: no outputs: " 0 CK .TEXT CR EXIT THEN
  1+ S-OUTK ! S-IN !
  S-OUTK @ IDS DROP >R 0 R-VERB S-IN @ R> CMINT S" -" $, S" Z" $, 2 +IDS S-OUTK @ +IDS ;

\ ---- Assignment rows ------------------------------------------------------------
\ TARGETS ( la -- n | 0 ) names before the arrow at la: name , name ...
: CTARGETS ( la -- n ) DUP 1 AND 0= IF DROP 0 EXIT THEN
  DUP 1 ?DO I 1 AND IF I COMMA-AT? 0= IF DROP 0 UNLOOP EXIT THEN THEN LOOP 1+ 2/ ;
\ CVALUES ( k -- n | 0 ) values v , w ... from token k to the row's end:
\ one more than the commas (a value such as 50% may be several tokens),
\ or 0 when the list starts or ends with a comma or has two in a row.
VARIABLE CV-PREV
: CVALUES ( k -- n ) DUP #C < 0= IF DROP 0 EXIT THEN -1 CV-PREV ! 1 SWAP #C SWAP ?DO
    I COMMA-AT? IF CV-PREV @ IF DROP 0 UNLOOP EXIT THEN 1+ -1 ELSE 0 THEN CV-PREV ! LOOP
  CV-PREV @ IF DROP 0 THEN ;
: .ARITY ( expected actual -- ) 2DUP = IF ." OK ARITY" ELSE ." error: arity mismatch:" THEN
  ."  expected " SWAP N. ."  actual " N. CR ;
: UNKNOWN ( k -- ) ." error: unknown word: " CK .TEXT CR ;
\ a , b ... <- name: the targets must match the source's cells.
: CK-GET ( la -- ) DUP 1+ CK TEXT CREG ?DUP 0= IF 1+ UNKNOWN EXIT THEN
  R.OUT SWAP CTARGETS DUP 0= IF 2DROP ." error: bad targets: " 0 CK .TEXT CR EXIT THEN SWAP .ARITY ;
\ name <- v , w ...: as many values as the name has cells (silent when right).
: CK-SET ( la -- ) 0 CK TEXT CREG ?DUP 0= IF DROP 0 UNKNOWN EXIT THEN
  R.OUT SWAP 1+ CVALUES 2DUP = IF 2DROP EXIT THEN .ARITY ;
\ One name on the right takes it apart; anything else sets the left name.
: CK-ASSIGN ( la -- ) #C OVER - 2 = OVER 1+ K-ID CK? AND IF CK-GET EXIT THEN
  DUP 1 = IF CK-SET EXIT THEN CK-GET ;

\ ---- Calls: verb(x tuple ...) --------------------------------------------------------
VARIABLE #ARGS  VARIABLE #CELLS
\ CELLS-OF ( k -- n ) what argument token k puts on the stack: a tuple
\ or variable its cells, any other name or a number one.
: CELLS-OF ( k -- n ) DUP K-ID CK? IF CK TEXT CREG ?DUP IF DUP R.KIND DUP R-TVAR = SWAP R-VAR = OR
    IF R.OUT EXIT THEN DROP THEN 1 EXIT THEN DROP 1 ;
: CK-CALL ( -- ) 0 CK TEXT CREG ?DUP 0= IF 0 UNKNOWN EXIT THEN
  0 #ARGS ! 0 #CELLS ! #C 2 ?DO I K-ID CK? I K-NUM CK? OR IF 1 #ARGS +! I CELLS-OF #CELLS +! THEN LOOP
  DUP R.IN #CELLS @ = IF ." CALL " DUP .RNAME ."  source " #ARGS @ N. ."  values " #CELLS @ N.
    ."  inputs " R.IN N. CR
  ELSE ." error: arity mismatch: " DUP .RNAME ."  expects " R.IN N. ."  inputs, got " #CELLS @ N. CR THEN ;

\ ---- Rows ----------------------------------------------------------------------------
: CK-ROW ( -- ) 0 K-MINT CK? IF CK-MINT EXIT THEN
  0 K-ID CK? 0= IF EXIT THEN
  1 K-OPEN CK? IF K-MAP CFIND 0< IF CK-CALL ELSE CK-SIG THEN EXIT THEN
  K-LA CFIND DUP 0< IF DROP EXIT THEN CK-ASSIGN ;
\ CHECK-FLT ( addr len -- ) check a .flt source.
: CHECK-FLT ( addr len -- ) OVER + TOKENIZE 0 BEGIN DUP #TOK @ < WHILE
    DUP CROW-AT CK-ROW DROP C1 @ REPEAT DROP ;
