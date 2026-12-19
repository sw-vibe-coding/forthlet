\ apl360.fth -- a historical APL (an APL\360 subset) inside Forthlet's Forth.
\
\ The design is docs/apl-from-xetal.md section 9. In short:
\   * every value is an array with a header: rank, then the dimensions,
\     then the elements (a scalar is rank 0), so a number and an array
\     no longer look alike;
\   * a glyph is minted once with up to two meanings,
\         GLYPH ⍴  Shape  Reshape  -
\     and the parser, not the stack, decides which one a use means;
\   * APL text is lowered, right to left, to postfix Forth, compiled into
\     an anonymous word and run.  )LOWER shows the Forth.
\
\ Use:   INCLUDE examples/apl360.fth
\        APL +/⍳10                  one line of APL
\        APL-SESSION                APL lines until )OFF
\
\ Integers only (Forthlet cells), rank 0 to 2, no character data.

DECIMAL

\ ---- Errors -----------------------------------------------------------------
\ An APL error is THROW 1 with the error's name and a detail kept here.
CREATE ERR-K 2 CELLS ALLOT
CREATE ERR-D 2 CELLS ALLOT
: SET2 ( a u addr -- )  TUCK CELL+ ! ! ;
: GET2 ( addr -- a u )  DUP @ SWAP CELL+ @ ;
: APL-THROW ( ka ku da du -- )  ERR-D SET2 ERR-K SET2 1 THROW ;
: SYNTAX-ERROR ( da du -- )  S" SYNTAX ERROR" 2SWAP APL-THROW ;
: NONCE-ERROR ( da du -- )   S" NONCE ERROR" 2SWAP APL-THROW ;
: LENGTH-ERROR  S" LENGTH ERROR" 0 0 APL-THROW ;
: RANK-ERROR    S" RANK ERROR" 0 0 APL-THROW ;
: DOMAIN-ERROR  S" DOMAIN ERROR" 0 0 APL-THROW ;
: VALUE-ERROR ( da du -- )  S" VALUE ERROR" 2SWAP APL-THROW ;
: WS-FULL       S" WS FULL" 0 0 APL-THROW ;

\ ---- Memory: a scratch arena per line, and the workspace ----------------------
\ Every primitive makes a new array and never changes its arguments, so
\ the scratch arena is emptied after each line.  Assignment copies the
\ value into the workspace, which keeps it.
60000 CONSTANT TMP-CELLS
CREATE TMP TMP-CELLS CELLS ALLOT
VARIABLE TMP-HERE
: TMP-RESET  TMP TMP-HERE ! ;  TMP-RESET
40000 CONSTANT WS-CELLS
CREATE WS WS-CELLS CELLS ALLOT
VARIABLE WS-HERE  WS WS-HERE !
: (ALLOC) ( n here limit -- addr )
  >R >R CELLS R@ @ TUCK + DUP R> R> SWAP >R > IF WS-FULL THEN R> ! ;
: TALLOC ( ncells -- addr )  TMP-HERE TMP TMP-CELLS CELLS + (ALLOC) ;
: WALLOC ( ncells -- addr )  WS-HERE WS WS-CELLS CELLS + (ALLOC) ;

\ ---- Arrays ----------------------------------------------------------------
\ [rank][d1]..[dr][x0][x1]..  row-major.
: RANK ( a -- r )  @ ;
: DIM ( a i -- d )  1+ CELLS + @ ;          \ i counts from 0
: DATA ( a -- addr )  DUP @ 1+ CELLS + ;
: NUM ( a -- n )  1 SWAP DUP RANK 0 ?DO DUP I DIM ROT * SWAP LOOP DROP ;
: SIZE ( a -- cells )  DUP RANK 1+ SWAP NUM + ;
: EL ( a i -- x )  CELLS SWAP DATA + @ ;
: EL! ( x a i -- )  CELLS SWAP DATA + ! ;
: LASTDIM ( a -- n )  DUP RANK ?DUP IF 1- DIM ELSE DROP 1 THEN ;
: FIRSTDIM ( a -- n )  DUP RANK IF 0 DIM ELSE DROP 1 THEN ;

VARIABLE NR
: NEW ( d1 .. dr r -- a )
  DUP NR !  1 OVER 0 ?DO I 2 + PICK * LOOP     ( d1..dr r n )
  OVER + 1+ TALLOC  2DUP !  SWAP               ( d1..dr a r )
  0 ?DO SWAP OVER NR @ I - CELLS + ! LOOP ;
: SCALAR ( x -- a )  0 NEW TUCK 0 EL! ;
: VEC ( x1 .. xn n -- a )
  1 NEW DUP 0 DIM 0 ?DO TUCK DUP 0 DIM I - 1- EL! LOOP ;
\ LIKE ( a -- b ) a new array with a's shape.
: LIKE ( a -- b )
  DUP RANK 1+ >R DUP NUM R@ + TALLOC R> CELLS >R SWAP OVER R> CMOVE ;
\ KEEP ( a -- a' ) a copy in the workspace (assignment).
: KEEP ( a -- a' )  DUP SIZE DUP WALLOC SWAP CELLS >R TUCK R> CMOVE ;
\ ONE ( a -- x ) the value of a scalar or a one-element array.
: ONE ( a -- x )  DUP NUM 1 = 0= IF LENGTH-ERROR THEN 0 EL ;

\ ---- Display, as APL prints: ¯ for negatives, a matrix by rows --------------
: (.U) ( u -- )  10 /MOD ?DUP IF RECURSE THEN 48 + EMIT ;
: #DIGITS ( n -- w )  DUP 0< IF NEGATE 1 ELSE 0 THEN SWAP BEGIN 10 / SWAP 1+ SWAP DUP 0= UNTIL DROP ;
: .N ( n -- )  DUP 0< IF S" ¯" TYPE NEGATE THEN (.U) ;
VARIABLE WIDTH  VARIABLE NCOL
: .W ( n -- )  DUP #DIGITS WIDTH @ SWAP - 0 MAX 0 ?DO SPACE LOOP .N ;
: .ROW ( addr n -- )  0 ?DO DUP I CELLS + @ I IF SPACE THEN .W LOOP DROP CR ;
: DISPLAY ( a -- )
  1 WIDTH !  DUP NUM 0 ?DO DUP I EL #DIGITS WIDTH @ MAX WIDTH ! LOOP
  DUP RANK 2 > IF DROP RANK-ERROR THEN
  DUP RANK 2 < IF DUP DATA SWAP NUM .ROW EXIT THEN
  DUP 1 DIM NCOL !  DUP DATA SWAP 0 DIM 0 ?DO DUP NCOL @ .ROW NCOL @ CELLS + LOOP DROP ;

\ ---- Scalar functions, with scalar extension --------------------------------
\ A scalar function is written once, on cells; SCALAR1 and SCALAR2 mint
\ the array-level word from it.
VARIABLE FXT  VARIABLE ZL  VARIABLE ZR  VARIABLE ZZ  VARIABLE SL  VARIABLE SR
: SAME-SHAPE? ( a b -- f )
  OVER RANK OVER RANK <> IF 2DROP 0 EXIT THEN
  DUP RANK 0 ?DO OVER I DIM OVER I DIM <> IF 2DROP UNLOOP 0 EXIT THEN LOOP 2DROP -1 ;
: ZIP2 ( l r xt -- z )
  FXT ! ZR ! ZL !  ZL @ RANK 0= SL !  ZR @ RANK 0= SR !
  SL @ 0= SR @ 0= AND IF ZL @ ZR @ SAME-SHAPE? 0= IF
    ZL @ RANK ZR @ RANK <> IF RANK-ERROR ELSE LENGTH-ERROR THEN THEN THEN
  SL @ IF ZR @ ELSE ZL @ THEN LIKE ZZ !
  ZZ @ NUM 0 ?DO
    ZL @ SL @ IF 0 ELSE I THEN EL  ZR @ SR @ IF 0 ELSE I THEN EL
    FXT @ EXECUTE ZZ @ I EL!
  LOOP ZZ @ ;
: MAP1 ( a xt -- z )
  FXT ! DUP LIKE  OVER NUM 0 ?DO OVER I EL FXT @ EXECUTE OVER I EL! LOOP NIP ;
: SCALAR2 ( xt "name" -- )  CREATE , DOES> @ ZIP2 ;
: SCALAR1 ( xt "name" -- )  CREATE , DOES> @ MAP1 ;

\ Cell-level words: APL truth is 1 and 0, not Forth's -1 and 0.
: B ( f -- 0|1 )  IF 1 ELSE 0 THEN ;
: BOOL ( x -- x )  DUP 0< OVER 1 > OR IF DOMAIN-ERROR THEN ;
: EQ = B ;  : NE <> B ;  : LT < B ;  : GT > B ;  : LE > 0= B ;  : GE < 0= B ;
: ANDB BOOL SWAP BOOL AND ;  : ORB BOOL SWAP BOOL OR ;  : NOTB BOOL 1 XOR ;
: SIGNUM DUP 0< IF DROP -1 ELSE 0 > B THEN ;
: IDENT ;
: DIVX ( a b -- q )  DUP 0= IF DOMAIN-ERROR THEN 2DUP MOD IF DOMAIN-ERROR THEN / ;
: RESID ( r a -- m )  SWAP DUP 0= IF DROP EXIT THEN TUCK MOD OVER + SWAP MOD ;

' +      SCALAR2 Plus      ' IDENT  SCALAR1 Conjugate
' -      SCALAR2 Minus     ' NEGATE SCALAR1 Negate
' *      SCALAR2 Times     ' SIGNUM SCALAR1 Signum
' DIVX   SCALAR2 Divide
' MAX    SCALAR2 Max       ' IDENT  SCALAR1 Ceiling
' MIN    SCALAR2 Min       ' IDENT  SCALAR1 Floor
' RESID  SCALAR2 Residue   ' ABS    SCALAR1 Magnitude
' EQ SCALAR2 Equal  ' NE SCALAR2 NotEqual  ' LT SCALAR2 Less  ' GT SCALAR2 Greater
' LE SCALAR2 LessEq ' GE SCALAR2 GreaterEq
' ANDB SCALAR2 And  ' ORB SCALAR2 Or  ' NOTB SCALAR1 Not

\ ---- Structural functions ----------------------------------------------------
: Shape ( a -- z )  DUP RANK 0 ?DO DUP I DIM SWAP LOOP RANK VEC ;
: Iota ( a -- z )  ONE DUP 0< IF DOMAIN-ERROR THEN
  DUP 1 NEW  SWAP 0 ?DO I 1+ OVER I EL! LOOP ;
VARIABLE RS  VARIABLE RN  VARIABLE RIN  VARIABLE RK  VARIABLE RZ
: Reshape ( l r -- z )
  RS !  DUP RANK 1 > IF RANK-ERROR THEN
  DUP NUM >R  DUP NUM 0 ?DO DUP I EL SWAP LOOP DROP R> NEW RZ !
  RZ @ NUM IF RS @ NUM 0= IF LENGTH-ERROR THEN THEN
  RZ @ NUM 0 ?DO RS @ I RS @ NUM MOD EL RZ @ I EL! LOOP RZ @ ;
: Ravel ( a -- z )  DUP NUM 1 NEW  OVER NUM 0 ?DO OVER I EL OVER I EL! LOOP NIP ;
: Catenate ( l r -- z )
  OVER RANK 1 > OVER RANK 1 > OR IF S" , on a matrix" NONCE-ERROR THEN
  ZR ! ZL !  ZL @ NUM ZR @ NUM + 1 NEW ZZ !
  ZL @ NUM 0 ?DO ZL @ I EL ZZ @ I EL! LOOP
  ZR @ NUM 0 ?DO ZR @ I EL ZZ @ I ZL @ NUM + EL! LOOP ZZ @ ;
: WRAP ( i n -- i' )  TUCK MOD OVER + SWAP MOD ;
\ ROT-AXIS: rotate a by k along an axis that has n items, each `inner`
\ cells apart.  The last axis is (n = last dim, inner = 1); the first
\ is (n = first dim, inner = everything after it).
: ROT-AXIS ( k a n inner -- z )
  RIN ! RN ! RS ! RK !  RS @ LIKE RZ !
  RS @ NUM 0 ?DO
    I RIN @ / RN @ MOD                    ( j )
    DUP RK @ + RN @ WRAP SWAP - RIN @ * I +
    RS @ SWAP EL RZ @ I EL!
  LOOP RZ @ ;
: REV-AXIS ( a n inner -- z )
  RIN ! RN ! RS !  RS @ LIKE RZ !
  RS @ NUM 0 ?DO
    I RIN @ / RN @ MOD  RN @ 1- OVER - SWAP - RIN @ * I +
    RS @ SWAP EL RZ @ I EL!
  LOOP RZ @ ;
: INNER1 ( a -- inner )  DUP NUM SWAP FIRSTDIM ?DUP IF / ELSE DROP 1 THEN ;
: Rotate ( l r -- z )  SWAP ONE SWAP DUP LASTDIM 1 ROT-AXIS ;
: RotateFirst ( l r -- z )  SWAP ONE SWAP DUP FIRSTDIM OVER INNER1 ROT-AXIS ;
: Reverse ( a -- z )  DUP LASTDIM 1 REV-AXIS ;
: ReverseFirst ( a -- z )  DUP FIRSTDIM OVER INNER1 REV-AXIS ;
: Compress ( l r -- z )
  OVER RANK 1 > OVER RANK 1 > OR IF S" / on a matrix" NONCE-ERROR THEN
  ZR ! ZL !  ZL @ NUM ZR @ NUM <> IF ZL @ RANK ZR @ RANK AND IF LENGTH-ERROR THEN THEN
  0  ZL @ NUM ZR @ NUM MAX 0 ?DO ZL @ ZL @ RANK IF I ELSE 0 THEN EL BOOL + LOOP
  1 NEW ZZ !  0
  ZL @ NUM ZR @ NUM MAX 0 ?DO
    ZL @ ZL @ RANK IF I ELSE 0 THEN EL IF
      ZR @ ZR @ RANK IF I ELSE 0 THEN EL OVER ZZ @ SWAP EL! 1+ THEN
  LOOP DROP ZZ @ ;
: Take ( l r -- z )
  DUP RANK 1 > IF S" ↑ on a matrix" NONCE-ERROR THEN
  SWAP ONE SWAP ZR !  DUP ABS 1 NEW ZZ !            ( k )
  ZZ @ NUM 0 ?DO
    DUP 0< IF ZR @ NUM ZZ @ NUM - I + ELSE I THEN     ( k src )
    DUP 0< OVER ZR @ NUM < 0= OR IF DROP 0 ELSE ZR @ SWAP EL THEN ZZ @ I EL!
  LOOP DROP ZZ @ ;
: Drop ( l r -- z )
  DUP RANK 1 > IF S" ↓ on a matrix" NONCE-ERROR THEN
  SWAP ONE OVER NUM OVER ABS - 0 MAX               ( r k m )
  SWAP 0 > IF NEGATE THEN SCALAR SWAP Take ;

\ ---- Operators: reduce, scan, outer product ---------------------------------
\ They take the cell-level word of a scalar function.  Reduce and scan fold
\ from the right, as APL does: -/1 2 3 is 1-(2-3).
VARIABLE RA  VARIABLE RR  VARIABLE FB  VARIABLE FL
: FOLD-FROM ( a base last -- x )   \ right fold of a[base] .. a[base+last]
  FL ! FB !  DUP FB @ FL @ + EL                      ( a acc )
  FL @ 0 ?DO OVER FB @ FL @ 1- I - + EL SWAP FXT @ EXECUTE LOOP NIP ;
: REDUCE ( a xt -- z )
  FXT ! DUP RANK 0= IF EXIT THEN  RA !
  RA @ LASTDIM 0= IF S" reduce of an empty array" NONCE-ERROR THEN
  RA @ RANK 1- RR !  RR @ 0 ?DO RA @ I DIM LOOP RR @ NEW RZ !
  RA @ LASTDIM RN !
  RZ @ NUM 0 ?DO RA @ I RN @ * RN @ 1- FOLD-FROM RZ @ I EL! LOOP RZ @ ;
: SCAN ( a xt -- z )
  FXT ! DUP RANK 0= IF EXIT THEN  RA !  RA @ LIKE RZ !  RA @ LASTDIM RN !
  RA @ NUM 0 ?DO RA @ I DUP RN @ MOD - I RN @ MOD FOLD-FROM RZ @ I EL! LOOP RZ @ ;
: OUTER ( l r xt -- z )
  FXT ! ZR ! ZL !
  ZL @ RANK 0 ?DO ZL @ I DIM LOOP ZR @ RANK 0 ?DO ZR @ I DIM LOOP
  ZL @ RANK ZR @ RANK + NEW ZZ !
  ZL @ NUM 0 ?DO ZR @ NUM 0 ?DO
    ZL @ J EL ZR @ I EL FXT @ EXECUTE ZZ @ J ZR @ NUM * I + EL!
  LOOP LOOP ZZ @ ;

\ ---- Variables ---------------------------------------------------------------
\ An APL name X is the Forth word $X.  Its body is the value (an array in
\ the workspace, 0 for none) and a link to the previous variable.
VARIABLE VARS  0 VARS !
: NEWVAR ( -- )  HERE @ 0 , VARS @ , VARS ! ;
: GET ( addr -- a )  @ DUP 0= IF S" a name with no value" VALUE-ERROR THEN ;
: SET ( a addr -- a )  >R KEEP DUP R> ! ;
\ COMPACT: reassigning leaves old values behind in the workspace.  Between
\ lines, when it is half full, copy the live values out to the (empty)
\ scratch arena and back: a two-space collector with no pointers to fix
\ except the variables themselves, because arrays never point at arrays.
: (EACH-VAR) ( xt -- )  >R VARS @ BEGIN ?DUP WHILE
    DUP @ IF DUP R@ EXECUTE THEN CELL+ @ REPEAT R> DROP ;
: >TMP ( var -- )  DUP @ DUP SIZE DUP TALLOC SWAP CELLS >R TUCK R> CMOVE SWAP ! ;
: >WS ( var -- )  DUP @ KEEP SWAP ! ;
: COMPACT ( -- )
  TMP-RESET ['] >TMP (EACH-VAR)  WS WS-HERE !  ['] >WS (EACH-VAR)  TMP-RESET ;
: MAYBE-COMPACT ( -- )  WS-HERE @ WS - WS-CELLS 2 * > IF COMPACT THEN ;

\ ---- The glyph table: one glyph, up to two meanings ----------------------------
\ GLYPH g monadic dyadic cell   ( "_" for none )
\ The monadic and dyadic names are array-level Forth words; cell names the
\ cell-level word that operators (/ \ ∘.) take.  An entry is a link, then
\ four 16-byte counted strings.
VARIABLE GLYPHS  0 GLYPHS !
: STR16, ( "name" -- )  WORD DUP C@ 1+ 16 MIN HERE @ SWAP CMOVE 16 ALLOT ;
: GLYPH ( "g" "mon" "dy" "cell" -- )
  HERE @ GLYPHS @ , GLYPHS !  STR16, STR16, STR16, STR16, ;
: G-TEXT ( e -- c )  CELL+ ;
: G-MON ( e -- c )  20 + ;
: G-DY ( e -- c )  36 + ;
: G-CELL ( e -- c )  52 + ;
: NONE? ( c -- f )  COUNT 1 = SWAP C@ 95 = AND ;
: FIND-GLYPH ( addr u -- e | 0 )
  GLYPHS @ BEGIN DUP WHILE
    >R 2DUP R@ G-TEXT COUNT S= IF 2DROP R> EXIT THEN R> @
  REPEAT NIP NIP ;

\     glyph  monadic       dyadic      cell
GLYPH +      Conjugate     Plus        +
GLYPH -      Negate        Minus       -
GLYPH ×      Signum        Times       *
GLYPH ÷      _             Divide      DIVX
GLYPH ⌈      Ceiling       Max         MAX
GLYPH ⌊      Floor         Min         MIN
GLYPH |      Magnitude     Residue     RESID
GLYPH =      _             Equal       EQ
GLYPH ≠      _             NotEqual    NE
GLYPH <      _             Less        LT
GLYPH >      _             Greater     GT
GLYPH ≤      _             LessEq      LE
GLYPH ≥      _             GreaterEq   GE
GLYPH ∧      _             And         ANDB
GLYPH ∨      _             Or          ORB
GLYPH ~      Not           _           _
GLYPH ⍴      Shape         Reshape     _
GLYPH ⍳      Iota          _           _
GLYPH ,      Ravel         Catenate    _
GLYPH ⌽      Reverse       Rotate      _
GLYPH ⊖      ReverseFirst  RotateFirst _
GLYPH ↑      _             Take        _
GLYPH ↓      _             Drop        _
GLYPH /      _             Compress    _

\ Glyphs of later APLs, refused with the reason.
: LATER? ( addr u -- )
  2DUP S" ⊂" S= >R 2DUP S" ⊃" S= R> OR IF 2DROP
    S" ⊂ and ⊃ need nested arrays (APL2, 1984)" SYNTAX-ERROR THEN
  2DUP S" {" S= >R 2DUP S" ⍵" S= >R 2DUP S" ⍺" S= R> OR R> OR IF 2DROP
    S" {⍵} is a dfn (Dyalog APL, 1990s); APL\360 defines functions with ∇" SYNTAX-ERROR THEN
  2DUP S" ⍨" S= >R 2DUP S" ¨" S= R> OR IF 2DROP
    S" ⍨ and ¨ are APL2 operators" SYNTAX-ERROR THEN
  2DROP ;

\ ---- Tokens ------------------------------------------------------------------
CREATE LINE 256 ALLOT  VARIABLE #LINE
1 CONSTANT T-NUM  2 CONSTANT T-NAME  3 CONSTANT T-GLYPH
4 CONSTANT T-LP   5 CONSTANT T-RP    6 CONSTANT T-ASSIGN
CREATE TOKS 128 3 * CELLS ALLOT  VARIABLE #TOKS
: TOK ( i -- addr )  3 * CELLS TOKS + ;
: TYPE@ ( i -- t )  TOK @ ;
: TEXT@ ( i -- addr u )  TOK CELL+ DUP @ LINE + SWAP CELL+ @ ;
: +TOK ( t start len -- )
  #TOKS @ 127 > IF S" line too long" SYNTAX-ERROR THEN
  #TOKS @ TOK >R  R@ 2 CELLS + !  R@ CELL+ !  R> !  1 #TOKS +! ;
: U8LEN ( c -- n )
  DUP 128 < IF DROP 1 EXIT THEN  DUP 224 < IF DROP 2 EXIT THEN  240 < IF 3 ELSE 4 THEN ;
: DIGIT? ( c -- f )  DUP 48 < 0= SWAP 58 < AND ;
: ALPHA? ( c -- f )  DUP 32 OR DUP 97 < 0= SWAP 123 < AND SWAP 95 = OR ;
VARIABLE P
: C@P ( -- c )  LINE P @ + C@ ;
: MORE? ( -- f )  P @ #LINE @ < ;
: STARTS? ( addr u -- f )   \ does the line at P start with the text?
  DUP P @ + #LINE @ > IF 2DROP 0 EXIT THEN  >R LINE P @ + R@ ROT R> S= ;
: SCAN-WHILE ( xt -- )  >R BEGIN MORE? IF C@P R@ EXECUTE ELSE 0 THEN WHILE 1 P +! REPEAT R> DROP ;
: ALNUM? ( c -- f )  DUP ALPHA? SWAP DIGIT? OR ;
: TOKENIZE ( -- )
  0 #TOKS !  0 P !
  BEGIN MORE? WHILE
    C@P 32 = IF 1 P +!
    ELSE S" ⍝" STARTS? IF #LINE @ P !
    ELSE C@P DIGIT? S" ¯" STARTS? OR IF
      P @ >R  S" ¯" STARTS? IF 2 P +! THEN  ['] DIGIT? SCAN-WHILE
      T-NUM R@ P @ R> - +TOK
    ELSE C@P ALPHA? IF
      P @ >R ['] ALNUM? SCAN-WHILE T-NAME R@ P @ R> - +TOK
    ELSE C@P 40 = IF T-LP P @ 1 +TOK 1 P +!
    ELSE C@P 41 = IF T-RP P @ 1 +TOK 1 P +!
    ELSE S" ←" STARTS? IF T-ASSIGN P @ 3 +TOK 3 P +!
    ELSE C@P 39 = IF S" character data ('...')" NONCE-ERROR
    ELSE C@P 91 = IF S" [ ] indexing and axes" NONCE-ERROR
    ELSE LINE P @ + C@P U8LEN LATER?
         T-GLYPH P @ C@P U8LEN +TOK  C@P U8LEN P +!
    THEN THEN THEN THEN THEN THEN THEN THEN THEN
  REPEAT ;

\ ---- Lowering: APL, right to left, to postfix Forth ----------------------------
\ The parser reads the tokens from the right.  The code it writes runs in
\ the order it is read, which is APL's order: the right argument is
\ computed before the left one, so `A f B` lowers to  B A SWAP f.
\ Whether a glyph is used monadically or dyadically is decided here, from
\ the token on its left: a value (a number, a name, or `)`) makes it
\ dyadic; anything else (`(`, `←`, another function, the start) monadic.
CREATE OUT 2048 ALLOT  VARIABLE #OUT
: +OUT-C ( c -- )  OUT #OUT @ + C!  1 #OUT +! ;
: +OUT ( addr u -- )  >R OUT #OUT @ + R@ CMOVE R> #OUT +!  32 +OUT-C ;
: (+OD) ( u -- )  10 /MOD ?DUP IF RECURSE THEN 48 + +OUT-C ;
: +OUT-N ( n -- )  DUP 0< IF 45 +OUT-C NEGATE THEN (+OD) 32 +OUT-C ;
: +OUT-VAR ( addr u -- )  36 +OUT-C +OUT ;
CREATE NBUF 34 ALLOT
: VARNAME ( addr u -- c-addr )
  31 MIN DUP 1+ NBUF C!  36 NBUF 1+ C!  NBUF 2 + SWAP CMOVE NBUF ;
CREATE EBUF 64 ALLOT
: ENSURE-VAR ( addr u -- )   \ the Forth word $NAME exists after this
  31 MIN 2DUP VARNAME FIND NIP IF 2DROP EXIT THEN
  S" CREATE $" EBUF SWAP CMOVE  DUP >R EBUF 8 + SWAP CMOVE
  S"  NEWVAR" EBUF 8 + R@ + SWAP CMOVE  EBUF R> 15 + EVALUATE ;
CREATE MBUF 80 ALLOT  VARIABLE #M
: +M ( addr u -- )  >R MBUF #M @ + R@ CMOVE R> #M +! ;
: GLYPH-ERR ( e addr u -- )  0 #M !  ROT G-TEXT COUNT +M +M  MBUF #M @ SYNTAX-ERROR ;

: TOK-VALUE ( i -- n )
  TEXT@ OVER C@ 194 = IF 2 - SWAP 2 + SWAP -1 ELSE 1 THEN >R
  0 -ROT 0 ?DO DUP I + C@ 48 - ROT 10 * + SWAP LOOP DROP R> * ;
: NOUN? ( i -- f )  TYPE@ DUP T-NUM = OVER T-NAME = OR SWAP T-RP = OR ;
: TEXT= ( i addr u -- f )  ROT TEXT@ S= ;
: BELOW? ( lo i -- lo i f )  2DUP SWAP < ;          \ i < lo: off the left end
: MATCH-LP ( i -- j )  \ the ( that matches the ) at i
  1 SWAP BEGIN 1-
    DUP TYPE@ T-RP = IF SWAP 1+ SWAP THEN
    DUP TYPE@ T-LP = IF SWAP 1- SWAP THEN
  OVER 0= UNTIL NIP ;
: BALANCED ( -- )
  0 #TOKS @ 0 ?DO I TYPE@ T-LP = IF 1+ THEN I TYPE@ T-RP = IF 1- DUP 0< IF
    S" a ) with no (" SYNTAX-ERROR THEN THEN LOOP
  IF S" a ( with no )" SYNTAX-ERROR THEN ;

VARIABLE NS
: STRAND ( lo i -- lo s )   \ numbers side by side are one vector
  DUP NS !
  BEGIN NS @ 1- 2 PICK < 0= IF NS @ 1- TYPE@ T-NUM = ELSE 0 THEN WHILE -1 NS +! REPEAT
  1+ DUP NS @ ?DO I TOK-VALUE +OUT-N LOOP
  NS @ - DUP 1 = IF DROP S" SCALAR" +OUT ELSE +OUT-N S" VEC" +OUT THEN NS @ ;

DEFER EXPR ( lo hi -- )
VARIABLE DEPTH  VARIABLE QUIET
: NOUN ( lo p -- lo p' )   \ lower the value that ends at token p-1
  2DUP < 0= IF S" a function needs a right argument" SYNTAX-ERROR THEN
  1-
  DUP TYPE@ T-NUM = IF STRAND EXIT THEN
  DUP TYPE@ T-NAME = IF
    DUP TEXT@ 2DUP VARNAME FIND NIP 0= IF VALUE-ERROR THEN +OUT-VAR S" GET" +OUT EXIT THEN
  DUP TYPE@ T-RP = IF
    DUP MATCH-LP  ( lo i j )  ROT 2DUP < IF S" unbalanced ( )" SYNTAX-ERROR THEN -ROT
    TUCK 1+ SWAP  1 DEPTH +! EXPR  -1 DEPTH +! EXIT THEN
  DUP TYPE@ T-GLYPH = IF TEXT@ 0 #M ! +M S"  needs a right argument" +M MBUF #M @ SYNTAX-ERROR THEN
  TEXT@ 0 #M ! S" expected a value at " +M +M MBUF #M @ SYNTAX-ERROR ;

0 CONSTANT K-PLAIN  1 CONSTANT K-REDUCE  2 CONSTANT K-SCAN  3 CONSTANT K-OUTER
: GLYPH-AT ( i -- e | 0 )
  DUP TYPE@ T-GLYPH = 0= IF DROP 0 EXIT THEN TEXT@ 2DUP LATER? FIND-GLYPH ;
: NEED-GLYPH ( i -- e )
  DUP GLYPH-AT ?DUP IF NIP EXIT THEN
  TEXT@ 0 #M ! S" not a function: " +M +M MBUF #M @ SYNTAX-ERROR ;
: LEFT-FN ( lo i -- lo i e | lo i 0 )   \ a scalar function just left of i?
  BELOW? IF 0 EXIT THEN  2DUP 1- SWAP < IF 0 EXIT THEN
  DUP 1- GLYPH-AT DUP IF DUP G-CELL NONE? IF DROP 0 THEN THEN ;
\ FUNCTION: what the function ending at token i is: a glyph, or an
\ operator applied to one.  `/` after a function is reduce; `/` after a
\ value is the function compress (the same token-to-the-left rule).
: FUNCTION ( lo i -- lo i' kind e )
  DUP S" /" TEXT= IF LEFT-FN ?DUP IF >R 1- K-REDUCE R> EXIT THEN
    DUP NEED-GLYPH K-PLAIN SWAP EXIT THEN
  DUP S" \" TEXT= IF LEFT-FN ?DUP IF >R 1- K-SCAN R> EXIT THEN
    S" \ (expand)" NONCE-ERROR THEN
  DUP S" ⌿" TEXT= OVER S" ⍀" TEXT= OR IF S" ⌿ and ⍀" NONCE-ERROR THEN
  DUP NEED-GLYPH >R
  2DUP 1- SWAP < 0= IF DUP 1- S" ." TEXT= IF
    2DUP 2 - SWAP < 0= IF DUP 2 - S" ∘" TEXT= IF 2 - K-OUTER R> EXIT THEN THEN
    S" f.g (inner product)" NONCE-ERROR THEN THEN
  K-PLAIN R> ;
: VALUE-LEFT? ( lo i -- lo i f )  2DUP 1- SWAP < IF 0 ELSE DUP 1- NOUN? THEN ;
: +CELL ( e -- )  DUP G-CELL NONE? IF S"  is not a scalar function" GLYPH-ERR THEN
  S" [']" +OUT G-CELL COUNT +OUT ;
: APPLY ( lo i kind e -- lo p )
  >R >R VALUE-LEFT? R> R> ROT
  IF  \ dyadic: lower the left value, then the function
    OVER K-REDUCE = OVER K-SCAN = OR IF NIP S"  with a left argument" GLYPH-ERR THEN
    OVER K-PLAIN = IF DUP G-DY NONE? IF NIP S"  has no dyadic meaning" GLYPH-ERR THEN THEN
    >R >R NOUN R> R> S" SWAP" +OUT
    SWAP K-OUTER = IF +CELL S" OUTER" +OUT ELSE G-DY COUNT +OUT THEN
  ELSE \ monadic
    OVER K-OUTER = IF NIP S" ∘. needs a left argument" SYNTAX-ERROR THEN
    OVER K-PLAIN = IF NIP DUP G-MON NONE? IF S"  has no monadic meaning" GLYPH-ERR THEN
      G-MON COUNT +OUT EXIT THEN
    SWAP K-REDUCE = IF +CELL S" REDUCE" +OUT ELSE +CELL S" SCAN" +OUT THEN
  THEN ;
: (EXPR) ( lo hi -- )
  NOUN
  BEGIN 2DUP < WHILE
    1- DUP TYPE@ T-ASSIGN = IF
      1- BELOW? IF S" ← needs a name on its left" SYNTAX-ERROR THEN
      DUP TYPE@ T-NAME = 0= IF S" ← needs a name on its left" SYNTAX-ERROR THEN
      DUP TEXT@ 2DUP ENSURE-VAR +OUT-VAR S" SET" +OUT
      DEPTH @ 0= IF -1 QUIET ! THEN
    ELSE DUP TYPE@ T-GLYPH = IF
      FUNCTION APPLY  DEPTH @ 0= IF 0 QUIET ! THEN
    ELSE
      TEXT@ 0 #M ! S" two values side by side: " +M +M MBUF #M @ SYNTAX-ERROR
    THEN THEN
  REPEAT 2DROP ;
' (EXPR) IS EXPR

\ ---- Running a line ----------------------------------------------------------
VARIABLE LOWER  0 LOWER !     \ )LOWER on: print the Forth before running it
VARIABLE ECHO   0 ECHO !      \ print each session line (for transcripts)
VARIABLE MARK   0 MARK !
: LOWER-LINE ( -- )   \ LINE -> OUT, as :NONAME ... ;
  MAYBE-COMPACT TMP-RESET TOKENIZE BALANCED  0 #OUT ! 0 DEPTH ! 0 QUIET !
  S" :NONAME" +OUT  0 #TOKS @ EXPR  S" ;" +OUT ;
: (APL) ( -- )
  LOWER-LINE  LOWER @ IF ." | " OUT #OUT @ TYPE CR THEN
  HERE @ MARK !  OUT #OUT @ EVALUATE EXECUTE
  QUIET @ IF DROP ELSE DISPLAY THEN ;
: .ERROR ( n -- )
  1 = IF ERR-K GET2 TYPE ERR-D GET2 ?DUP IF ." : " TYPE ELSE DROP THEN CR
  ELSE ." error (Forth)" CR THEN ;
: APL-RUN ( -- )
  #LINE @ 0= IF EXIT THEN
  ['] (APL) CATCH  MARK @ ?DUP IF HERE ! 0 MARK ! THEN  ?DUP IF .ERROR THEN ;
: READ-LINE ( -- )   \ the rest of this input line into LINE
  0 #LINE ! BEGIN KEY DUP 10 = OVER 13 = OR OVER 0< OR 0= WHILE
    #LINE @ 255 < IF LINE #LINE @ + C! 1 #LINE +! ELSE DROP THEN REPEAT DROP ;
: LINE= ( addr u -- f )  LINE #LINE @ S= ;
\ APL text: run the rest of the line as APL.
: APL ( "text" -- )  READ-LINE APL-RUN EOL! ;
\ APL-SESSION: APL lines until )OFF.  )LOWER turns the lowering view on or off.
: APL-SESSION ( -- )
  BEGIN READ-LINE
    ECHO @ #LINE @ AND IF ."       " LINE #LINE @ TYPE CR THEN
    S" )OFF" LINE= IF EXIT THEN
    S" )LOWER" LINE= IF LOWER @ 0= LOWER ! ELSE APL-RUN THEN
  AGAIN ;
