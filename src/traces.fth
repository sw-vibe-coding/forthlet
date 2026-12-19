\ traces.fth -- views of the token buffer (a trace is a view, not the
\ product): the lexer trace, row:col positions, and source spans. Shared
\ with sw-cor24-forth: ASCII only; ." comes from host/cor24.fth there.

\ TYPE$ ( a n -- ) n bytes from a (TYPE, in the words both hosts have).
: TYPE$ ( a n -- ) 0 DO DUP I + C@ EMIT LOOP DROP ;
\ N. ( u -- ) a number with no trailing space.
VARIABLE NDIG
: N. ( u -- ) 0 NDIG ! BEGIN 10 /MOD SWAP 48 + SWAP NDIG @ 1 + NDIG ! DUP 0= UNTIL DROP NDIG @ 0 DO EMIT LOOP ;
: .TEXT ( rec -- ) DUP T.START SWAP T.LEN TYPE$ ;
\ .TOK ( rec -- ) one token in the lexer trace format.
: .TOK ( rec -- ) DUP T.KIND
  DUP K-ID = IF DROP ." I " .TEXT CR EXIT THEN
  DUP K-NUM = IF DROP ." N " .TEXT CR EXIT THEN
  DUP K-MINT = IF DROP DROP ." S" CR EXIT THEN
  DUP K-PUNCT = IF DROP .TEXT CR EXIT THEN
  DUP K-LA = IF DROP DROP ." LA" CR EXIT THEN
  DUP K-RA = IF DROP DROP ." RA" CR EXIT THEN
  DUP K-INT = IF DROP DROP ." I Z" CR EXIT THEN
  DUP K-OPEN = IF DROP DROP ." (" CR EXIT THEN
  DUP K-CLOSE = IF DROP DROP ." )" CR EXIT THEN
  DUP K-MAP = IF DROP DROP ." MAP" CR EXIT THEN
  DUP K-COLON = IF DROP DROP ." :" CR EXIT THEN
  DUP K-RTOP = IF DROP DROP ." RTOP" CR EXIT THEN
  DUP K-RAIL = IF DROP DROP ." RAIL" CR EXIT THEN
  DUP K-RBOT = IF DROP DROP ." RBOT" CR EXIT THEN
  DUP K-OPL = IF DROP DROP ." OP(" CR EXIT THEN
  DUP K-OPR = IF DROP DROP ." OP)" CR EXIT THEN
  DUP K-OP = IF DROP ." OP " .TEXT CR EXIT THEN
  DUP K-FORTH = IF DROP ." FTH " .TEXT CR EXIT THEN
  DUP K-STR = IF DROP ." STR " .TEXT CR EXIT THEN
  DUP K-QL = IF DROP DROP ." QL" CR EXIT THEN
  DUP K-QR = IF DROP DROP ." QR" CR EXIT THEN
  DUP K-QBR = IF DROP DROP ." QBR" CR EXIT THEN
  DUP K-ELL = IF DROP DROP ." ELL" CR EXIT THEN
  DROP ." E " T.START C@ . CR ;
: .TOKENS ( -- ) #TOK @ DUP IF 0 DO I TOK .TOK LOOP ELSE DROP THEN ;
\ .TOKPOS ( -- ) each token as row:col, then its trace.
: .TOKPOS ( -- ) #TOK @ DUP IF 0 DO I TOK DUP T.ROW N. ." :" DUP T.COL N. SPACE .TOK LOOP ELSE DROP THEN ;
\ LEX ( addr -- ) lex a fixture's bytes (ended by ~) and print the trace.
: LEX ( addr -- ) DUP END~ TOKENIZE .TOKENS ;

\ ---- Source spans: every run of non-blank characters, as row:col text ----
: BLANK? ( c -- f ) DUP 32 = OVER 9 = OR OVER 13 = OR SWAP 10 = OR ;
: SPAN ( a -- a' ) DUP BEGIN DUP AT-END? IF 0 ELSE DUP C@ BLANK? 0= THEN WHILE 1 + REPEAT
  OVER ROW @ N. ." :" COL N. SPACE OVER OVER SWAP - >R SWAP R> TYPE$ CR ;
\ SPANS ( addr len -- ) print the spans of addr..addr+len.
: SPANS ( addr len -- ) OVER + SRC-START BEGIN DUP AT-END? 0= WHILE
  DUP C@ 10 = IF NEWLINE ELSE DUP C@ BLANK? IF 1 + ELSE SPAN THEN THEN REPEAT DROP ;
