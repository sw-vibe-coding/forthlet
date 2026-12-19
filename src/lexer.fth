\ lexer.fth -- source bytes to token records (src/tokens.fth). Shared with
\ sw-cor24-forth: ASCII only, and only words its kernel has. Source ends
\ at an end address; fixtures end theirs with a ~ byte (126) and call
\ LEX ( addr -- ) (src/traces.fth).

\ Scanner position: the end of the source, the row, the row's first byte.
VARIABLE SRC-END
VARIABLE ROW
VARIABLE LSTART
\ CHARS ( a1 a2 -- n ) UTF-8 characters in a1..a2.
: CHARS ( a1 a2 -- n ) 0 >R BEGIN OVER OVER < WHILE OVER C@ CONT? 0= IF R> 1 + >R THEN SWAP 1 + SWAP REPEAT DROP DROP R> ;
: COL ( a -- col ) LSTART @ SWAP CHARS 1 + ;
: NEWLINE ( a -- a+1 ) 1 + DUP LSTART ! ROW @ 1 + ROW ! ;
: SRC-START ( addr end -- addr ) SRC-END ! DUP LSTART ! 1 ROW ! ;
\ TOK+ ( kind start len -- ) append a record.
: TOK+ ( kind start len -- ) #TOK @ TOK >R R@ 2 CELLS + ! DUP R@ CELL+ ! COL R@ 4 CELLS + ! R@ ! ROW @ R@ 3 CELLS + ! R> DROP #TOK @ 1 + #TOK ! ;
: AT-END? ( a -- f ) SRC-END @ < 0= ;
\ MINT? ( a -- f ) is the source at a :mint (the ASCII mint anchor)?
: MINT? ( a -- f ) DUP 1 + C@ 109 = SWAP DUP 2 + C@ 105 = SWAP DUP 3 + C@ 110 = SWAP 4 + C@ 116 = AND AND AND ;
\ G3 ( a -- code ) bytes 2 and 3 of a three-byte glyph as one number.
: G3 ( a -- code ) DUP 1 + C@ 256 * SWAP 2 + C@ + ;
\ GLYPH= ( a code -- f ) a three-byte glyph (lead byte 226) with this code.
: GLYPH= ( a code -- f ) SWAP DUP C@ GLYPH-LEAD = IF G3 = ELSE DROP DROP 0 THEN ;
\ IDLEN ( a -- n ) bytes of identifier at a: 1 for a letter, digit, ?, ! or +
\ (V+, Fold! a macro); 2 for a middle dot (U+00B7: x.1, a hygiene rename),
\ or a dot before a letter (a.x, field x of tuple a); 3 for a subscript
\ digit (as in coord-subscript-2); 0 for anything else.
: IDLEN ( a -- n ) DUP C@ IDCH IF DROP 1 EXIT THEN DUP C@ 43 = IF DROP 1 EXIT THEN
  DUP C@ 46 = IF 1 + C@ ALP IF 1 ELSE 0 THEN EXIT THEN DUP C@ 194 = IF 1 + C@ 183 = IF 2 ELSE 0 THEN EXIT THEN
  DUP C@ GLYPH-LEAD = IF G3 DUP G-SUB0 < 0= SWAP G-SUB0 10 + < AND IF 3 ELSE 0 THEN ELSE DROP 0 THEN ;
: LID ( a -- a' ) DUP BEGIN DUP AT-END? IF 0 ELSE DUP IDLEN THEN DUP WHILE + REPEAT DROP OVER - >R K-ID OVER R@ TOK+ R> + ;
: LNUM ( a -- a' ) DUP BEGIN DUP AT-END? IF 0 ELSE DUP C@ DIG THEN WHILE 1 + REPEAT OVER - >R K-NUM OVER R@ TOK+ R> + ;
: LCOMMENT ( a -- a' ) BEGIN DUP AT-END? IF 0 ELSE DUP C@ 10 = 0= THEN WHILE 1 + REPEAT ;
\ ONE ( a kind len -- a' ) a token of len bytes at a.
: ONE ( a kind len -- a' ) >R OVER R@ TOK+ R> + ;
\ LMAP ( a -- a' ) the mapping arrow: a run of shaft glyphs (any length, even none), then the head.
: LMAP ( a -- a' ) DUP BEGIN DUP G-SHAFT GLYPH= WHILE 3 + REPEAT
  DUP G-HEAD GLYPH= IF 3 + OVER - >R K-MAP OVER R@ TOK+ R> + ELSE DROP K-ERR 1 ONE THEN ;
\ CLOSER ( a -- n ) bytes of the inline-Forth closer at a (0: none).
: CLOSER ( a -- n ) DUP G-FORTH-END GLYPH= IF DROP 3 EXIT THEN
  DUP C@ 93 = IF 1 + C@ 93 = IF 2 ELSE 0 THEN EXIT THEN DROP 0 ;
\ LFORTH ( a n -- a' ) inline Forth whose opener is n bytes, to its closer
\ on the same row.
: LFORTH ( a n -- a' ) OVER + BEGIN DUP AT-END? IF 0 ELSE DUP C@ 10 = IF 0 ELSE DUP CLOSER 0= THEN THEN WHILE 1 + REPEAT
  DUP AT-END? IF DROP 0 ELSE CLOSER THEN DUP 0= IF DROP K-ERR 1 ONE EXIT THEN
  >R DUP BEGIN DUP CLOSER 0= WHILE 1 + REPEAT R> + OVER - >R K-FORTH OVER R@ TOK+ R> + ;
\ LSTR ( a -- a' ) a quoted line, to its closing quote on the same row.
: QQ? ( p -- f ) DUP C@ 34 = SWAP 1 + C@ 34 = AND ;
: LSTR ( a -- a' ) DUP 1 +
  BEGIN DUP AT-END? IF 0 ELSE DUP C@ 10 = IF 0 ELSE DUP C@ 34 = IF DUP QQ? ELSE -1 THEN THEN THEN
  WHILE DUP C@ 34 = IF 2 + ELSE 1 + THEN REPEAT
  DUP AT-END? IF 0 ELSE DUP C@ 34 = THEN 0= IF DROP K-ERR 1 ONE EXIT THEN
  1 + OVER - >R K-STR OVER R@ TOK+ R> + ;
\ LGLYPH ( a -- a' ) a three-byte glyph (lead byte 226), by its code
\ (src/tokens.fth names them).
: LGLYPH ( a -- a' ) DUP G3
  DUP G-MINT = IF DROP K-MINT 3 ONE EXIT THEN    DUP G-INT = IF DROP K-INT 3 ONE EXIT THEN
  DUP G-OPEN = IF DROP K-OPEN 3 ONE EXIT THEN    DUP G-CLOSE = IF DROP K-CLOSE 3 ONE EXIT THEN
  DUP G-SHAFT = OVER G-HEAD = OR IF DROP LMAP EXIT THEN
  DUP G-RTOP = IF DROP K-RTOP 3 ONE EXIT THEN    DUP G-RAIL = IF DROP K-RAIL 3 ONE EXIT THEN
  DUP G-RBOT = IF DROP K-RBOT 3 ONE EXIT THEN    DUP G-OPL = IF DROP K-OPL 3 ONE EXIT THEN
  DUP G-OPR = IF DROP K-OPR 3 ONE EXIT THEN      DUP G-LA = IF DROP K-LA 3 ONE EXIT THEN
  DUP G-RA = IF DROP K-RA 3 ONE EXIT THEN
  DUP G-FORTH = IF DROP 3 LFORTH EXIT THEN
  DUP G-QL = IF DROP K-QL 3 ONE EXIT THEN        DUP G-QR = IF DROP K-QR 3 ONE EXIT THEN
  DUP G-QBR = IF DROP K-QBR 3 ONE EXIT THEN
  DUP G-ELL = IF DROP K-ELL 3 ONE EXIT THEN
  DUP G-MINUS = OVER G-LE = OR OVER G-GE = OR OVER G-NE = OR IF DROP K-OP 3 ONE EXIT THEN
  DUP G-RANGE = OVER G-TRUE = OR OVER G-FALSE = OR IF DROP K-OP 3 ONE EXIT THEN
  DROP K-ERR 1 ONE ;
\ LTOK ( a -- a' ) one token (or a blank, a newline, a comment) at a.
\ ASCII: * is the mint anchor, :mint too; <- and -> the arrows; [[ ]]
\ inline Forth; # a comment. Two-byte: U+02D0 the typed colon; U+00D7 and
\ U+00B7 operators (times, dot), with a subscript two after them (squared).
\ Four-byte (an emoji): one identifier.
: LTOK ( a -- a' )
  DUP C@ DUP 32 = OVER 13 = OR OVER 9 = OR IF DROP 1 + EXIT THEN
  DUP 10 = IF DROP NEWLINE EXIT THEN
  DUP ALP IF DROP LID EXIT THEN
  DUP DIG IF DROP LNUM EXIT THEN
  DUP 42 = IF DROP K-MINT 1 ONE EXIT THEN
  DUP 34 = IF DROP LSTR EXIT THEN
  DUP 91 = IF DROP DUP 1 + C@ 91 = IF 2 LFORTH ELSE K-ERR 1 ONE THEN EXIT THEN
  DUP 47 = IF DROP K-PUNCT 1 ONE EXIT THEN
  DUP 40 = OVER 41 = OR OVER 44 = OR OVER 62 = OR OVER 61 = OR OVER 124 = OR IF DROP K-PUNCT 1 ONE EXIT THEN
  DUP 58 = IF DROP DUP MINT? IF K-MINT 5 ONE ELSE K-PUNCT 1 ONE THEN EXIT THEN
  DUP 35 = IF DROP LCOMMENT EXIT THEN
  DUP 60 = IF DROP DUP 1 + C@ 45 = IF K-LA 2 ONE ELSE K-PUNCT 1 ONE THEN EXIT THEN
  DUP 45 = IF DROP DUP 1 + C@ 62 = IF K-RA 2 ONE ELSE K-ERR 1 ONE THEN EXIT THEN
  DUP GLYPH-LEAD = IF DROP LGLYPH EXIT THEN
  DUP 240 = IF DROP K-ID 4 ONE EXIT THEN
  DUP 203 = IF DROP DUP 1 + C@ 144 = IF K-COLON 2 ONE ELSE K-ERR 1 ONE THEN EXIT THEN
  DUP 195 = IF DROP DUP 1 + C@ DUP 151 = SWAP 183 = OR IF
    DUP 2 + G-SUB2 GLYPH= IF K-OP 5 ONE ELSE K-OP 2 ONE THEN ELSE K-ERR 1 ONE THEN EXIT THEN
  DROP K-ERR 1 ONE ;
\ TOKENIZE ( addr end -- ) fill the token buffer from addr..end.
: TOKENIZE ( addr end -- ) 0 #TOK ! SRC-START BEGIN DUP AT-END? 0= WHILE LTOK REPEAT DROP ;
\ END~ ( addr -- end ) the address of the ~ that ends a fixture's bytes.
: END~ ( addr -- end ) DUP BEGIN DUP C@ 126 = 0= WHILE 1 + REPEAT SWAP DROP ;
