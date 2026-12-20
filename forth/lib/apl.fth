\ apl.fth -- arrays of any rank for the APL in examples/apl.flt.
\ Loaded on demand: INCLUDE apl.fth (embedded: CLI, browser, desktop).
\ The design is docs/implement-apl.md, as amended by docs/apl-from-xetal.md:
\ arrays carry a tag, a rank and a shape; every axis-taking word works on
\ the leading axis, and AXIS / AXIS2 apply it along any other; axes count
\ from 1 (a negative axis counts from the end); errors use APL's names.
\
\ An array is an address:
\   a -> [ ATAG ][ r ][ d1 ] ... [ dr ][ e0 ][ e1 ] ... [ e(N-1) ]
\ N = d1 * ... * dr; elements in row-major order (the last axis fastest).
\ A scalar array has rank 0 and one element (S boxes a number as one).
\ Arrays come from a ring of SLOTS slots: the newest SLOTS arrays are
\ valid. KEEP copies one to dictionary space, where it stays.

\ ---- Errors: APL's names, then abort ---------------------------------
: APL-ERROR ( addr u -- )  (ABORT) ;
: RANK-ERROR    S" RANK ERROR" APL-ERROR ;
: LENGTH-ERROR  S" LENGTH ERROR" APL-ERROR ;
: DOMAIN-ERROR  S" DOMAIN ERROR" APL-ERROR ;
: AXIS-ERROR    S" AXIS ERROR" APL-ERROR ;
: INDEX-ERROR   S" INDEX ERROR" APL-ERROR ;
: LIMIT-ERROR   S" LIMIT ERROR: array larger than a ring slot" APL-ERROR ;

: AU< ( a b -- f )  2DUP XOR 0< IF NIP 0< ELSE - 0< THEN ;

\ ---- Storage ----------------------------------------------------------
1095782400 CONSTANT ATAG          \ marks an array header
16 CONSTANT SLOTS   3072 CONSTANT CAP   \ cells per slot, header included
CREATE RING0  SLOTS CAP * CELLS CELL+ ALLOT
RING0 3 + -4 AND CONSTANT RING     \ cell-aligned
: ALIGN-HERE ( -- )  HERE @ 3 + -4 AND HERE @ - ALLOT ;
VARIABLE NEXT#  0 NEXT# !

\ Is x an array? Never guesses from the value: it must point into memory
\ above the ring's start, be cell-aligned, and hold the tag.
: ARR? ( x -- f )
  DUP RING AU< IF DROP 0 EXIT THEN
  DUP SP@ AU< 0= IF DROP 0 EXIT THEN
  DUP 3 AND IF DROP 0 EXIT THEN
  @ ATAG = ;
: ARR ( x -- x )  DUP ARR? 0= IF DOMAIN-ERROR THEN ;

: R# ( a -- r )  CELL+ @ ;               \ rank, unchecked
: RANK ( a -- r )  ARR R# ;
: SHP ( a -- addr )  2 CELLS + ;          \ address of d1
: DIM ( a k -- d )  1- CELLS SWAP SHP + @ ;   \ axis k, from 1
: DATA ( a -- addr )  DUP R# 2 + CELLS + ;
: EL ( a i -- addr )  CELLS SWAP DATA + ;     \ element i, from 0
: N* ( addr r -- n )  1 SWAP 0 ?DO OVER I CELLS + @ * LOOP NIP ;
: COUNT# ( a -- n )  DUP SHP SWAP R# N* ;

\ ALLOC ( r n -- a ): an array of rank r and n elements, shape unset.
: ALLOC ( r n -- a )
  OVER + 2 + CAP > IF LIMIT-ERROR THEN
  NEXT# @ CAP * CELLS RING +   NEXT# @ 1+ SLOTS MOD NEXT# !
  ATAG OVER !  TUCK CELL+ ! ;
\ NEWSHAPE ( addr r -- a ): an array whose shape is the r cells at addr.
: NEWSHAPE ( addr r -- a )
  2DUP N* OVER SWAP ALLOC >R  CELLS R@ SHP SWAP CMOVE  R> ;
: NEWLIKE ( a -- b )  DUP SHP SWAP R# NEWSHAPE ;
: NEWV ( n -- a )  DUP 0< IF DOMAIN-ERROR THEN  1 OVER ALLOC TUCK SHP ! ;
: S ( n -- a )  0 1 ALLOC TUCK DATA ! ;   \ a number as a rank-0 array
: COPY-DATA ( src dst n -- )  >R SWAP DATA SWAP DATA R> CELLS CMOVE ;

\ KEEP ( a -- a' ): a copy in dictionary space, outside the ring.
: KEEP ( a -- a' )
  ARR ALIGN-HERE HERE @ >R  DUP R# 2 + OVER COUNT# + CELLS  DUP ALLOT
  R@ SWAP CMOVE  R> ;
: Keep: ( a "name" -- )  KEEP CONSTANT ;
\ SET ( src dst -- ): copy src's elements into dst (same count).
: SET ( src dst -- )
  ARR SWAP ARR SWAP  OVER COUNT# OVER COUNT# <> IF LENGTH-ERROR THEN
  OVER COUNT# COPY-DATA ;

\ ---- Vector literals: V[ 2 3 ] ----------------------------------------
VARIABLE VK
: V-FILL ( n1 .. nk k -- a )
  DUP VK !  NEWV  VK @ 0 ?DO SWAP OVER VK @ 1- I - EL ! LOOP ;
: V-READ ( "n ... ]" -- n1 .. nk k )
  0 BEGIN
    WORD DUP C@ 0= IF S" V[ needs a closing ]" APL-ERROR THEN
    DUP COUNT S" ]" S= IF DROP EXIT THEN
    DUP NUMBER IF DROP COUNT TYPE SPACE DOMAIN-ERROR THEN
    NIP SWAP 1+
  AGAIN ;
\ Compiled literals live in a pool of their own: ALLOT while compiling
\ would put the array in the middle of the definition.
2048 CONSTANT POOL-CELLS
CREATE POOL0  POOL-CELLS CELLS CELL+ ALLOT
POOL0 3 + -4 AND CONSTANT POOL
VARIABLE POOL#  0 POOL# !
: POOL-KEEP ( a -- a' )
  DUP R# 2 + OVER COUNT# +                 ( a n )
  DUP POOL# @ + POOL-CELLS > IF LIMIT-ERROR THEN
  POOL POOL# @ CELLS + >R                  ( a n ) ( R: dst )
  DUP POOL# +!  CELLS R@ SWAP CMOVE  R> ;
\ Interpreting, V[ leaves a ring array; compiling, it compiles a pooled one.
: V[ ( "n ... ]" -- a )
  V-READ V-FILL  STATE @ IF POOL-KEEP POSTPONE LITERAL THEN ; IMMEDIATE

\ ---- Printing ---------------------------------------------------------
: (U.) ( u -- )  10 /MOD ?DUP IF RECURSE THEN 48 + EMIT ;
: .HI-MINUS ( -- )  194 EMIT 175 EMIT ;   \ APL's high minus, U+00AF
: .N ( n -- )  DUP 0< IF .HI-MINUS NEGATE THEN (U.) ;
: N-WIDTH ( n -- w )
  DUP 0< IF NEGATE 1 ELSE 0 THEN SWAP
  BEGIN SWAP 1+ SWAP 10 / DUP 0= UNTIL DROP ;
: SPACES ( n -- )  0 ?DO SPACE LOOP ;
: MAX-WIDTH ( a -- w )
  1 SWAP DUP COUNT# 0 ?DO DUP I EL @ N-WIDTH ROT MAX SWAP LOOP DROP ;
VARIABLE SHW  VARIABLE SHA  VARIABLE SHC
\ how many blank lines go before row ri (one per axis boundary crossed)
: BLANKS ( ri -- n )
  ?DUP 0= IF 0 EXIT THEN
  0 SWAP 1                                  ( n ri m )
  SHA @ R# 1- 1 ?DO
    SHA @ SHP SHA @ R# 1- I - CELLS + @ *     ( n ri m' )
    2DUP MOD 0= IF ROT 1+ -ROT THEN
  LOOP 2DROP ;
: SHOW ( a -- )
  ARR DUP SHA !  DUP R# 0= IF 0 EL @ .N CR EXIT THEN
  DUP R# 1 = IF DUP COUNT# 0 ?DO DUP I EL @ .N SPACE LOOP DROP CR EXIT THEN
  DUP MAX-WIDTH SHW !
  DUP SHP OVER R# 1- CELLS + @ SHC !
  DUP COUNT# 0 ?DO
    I SHC @ MOD 0= IF I SHC @ / BLANKS 0 ?DO CR LOOP THEN
    DUP I EL @ DUP N-WIDTH SHW @ SWAP - SPACES .N
    I 1+ SHC @ MOD IF SPACE ELSE CR THEN
  LOOP DROP ;
\ A board of 0 and 1, drawn with . and #.
: .BOARD ( a -- )
  ARR DUP R# 2 <> IF RANK-ERROR THEN
  DUP 2 DIM SHC !  DUP COUNT# 0 ?DO
    DUP I EL @ IF 35 ELSE 46 THEN EMIT  I 1+ SHC @ MOD 0= IF CR THEN
  LOOP DROP ;

\ ---- Shape words -------------------------------------------------------
: IOTA ( n -- a )  DUP NEWV SWAP 0 ?DO I 1+ OVER I EL ! LOOP ;
: OFFSETS ( n -- a )  DUP NEWV SWAP 0 ?DO I OVER I EL ! LOOP ;
: SHAPE ( a -- s )
  ARR DUP R# DUP NEWV SWAP 0 ?DO OVER SHP I CELLS + @ OVER I EL ! LOOP NIP ;
: TALLY ( a -- n )  ARR DUP R# IF 1 DIM ELSE DROP 1 THEN ;
: RAVEL ( a -- v )  ARR DUP COUNT# NEWV TUCK OVER COUNT# COPY-DATA ;
\ RESHAPE ( s a -- b ): shape s (a vector), filled from a's elements in
\ order, cycling; an empty a fills with 0.
: RESHAPE ( s a -- b )
  ARR SWAP ARR DUP R# 1 <> IF RANK-ERROR THEN
  DUP COUNT# 0 ?DO DUP I EL @ 0< IF DOMAIN-ERROR THEN LOOP
  DUP DATA SWAP COUNT# NEWSHAPE            ( a b )
  OVER COUNT# 0= IF NIP DUP COUNT# 0 ?DO 0 OVER I EL ! LOOP EXIT THEN
  DUP COUNT# 0 ?DO OVER I 3 PICK COUNT# MOD EL @ OVER I EL ! LOOP NIP ;

\ ---- Axes: strides, permutations, the leading axis --------------------
\ STRIDE ( a k -- s ): product of the dimensions after axis k (from 0).
: STRIDE ( a k -- s )
  1 -ROT OVER R# SWAP 1+ ?DO DUP SHP I CELLS + @ ROT * SWAP LOOP DROP ;
CREATE PERM 16 CELLS ALLOT   CREATE PDIM 16 CELLS ALLOT
CREATE PSTR 16 CELLS ALLOT   VARIABLE PA  VARIABLE PB  VARIABLE PR
\ PERMUTE ( a -- b ): new axis i is a's axis PERM[i] (all from 0).
: PERMUTE ( a -- b )
  DUP PA !  R# PR !
  PR @ 0 ?DO
    PA @ PERM I CELLS + @  2DUP SWAP SHP SWAP CELLS + @ PDIM I CELLS + !
    STRIDE PSTR I CELLS + !
  LOOP
  PDIM PR @ NEWSHAPE PB !
  PB @ COUNT# 0 ?DO
    0 I  PR @ 0 ?DO
      PR @ 1- I - >R  R@ CELLS PDIM + @ /MOD SWAP R> CELLS PSTR + @ * ROT + SWAP
    LOOP DROP
    PA @ SWAP EL @  PB @ I EL !
  LOOP PB @ ;
: TRANSPOSE ( a -- b )
  ARR DUP R# DUP 0 ?DO DUP 1- I - PERM I CELLS + ! LOOP DROP PERMUTE ;
\ TO-FRONT ( a k0 -- b ): axis k0 (from 0) becomes the first.
: TO-FRONT ( a k0 -- b )
  DUP PERM !  OVER R# 1 ?DO I 1- OVER < IF I 1- ELSE I THEN PERM I CELLS + ! LOOP
  DROP PERMUTE ;
\ FROM-FRONT ( b k0 -- c ): the first axis goes back to place k0.
: FROM-FRONT ( b k0 -- c )
  OVER R# 0 ?DO
    I OVER < IF I 1+ ELSE I OVER = IF 0 ELSE I THEN THEN PERM I CELLS + !
  LOOP DROP PERMUTE ;
\ AXIS-NORM ( k r -- k0 ): axis k from 1 (negative from the end) to 0-based.
: AXIS-NORM ( k r -- k0 )
  >R DUP 0< IF R@ + ELSE 1- THEN
  DUP 0< OVER R> < 0= OR IF AXIS-ERROR THEN ;
\ AXIS ( a k xt -- r ): apply a leading-axis word along axis k of a.
: AXIS ( a k xt -- r )
  >R OVER RANK >R  R@ AXIS-NORM TUCK TO-FRONT     ( k0 a' ) ( R: xt r )
  R> R> SWAP >R EXECUTE                           ( k0 res ) ( R: r )
  DUP ARR? IF DUP R# R@ = IF R> DROP SWAP FROM-FRONT EXIT THEN THEN
  R> DROP NIP ;
\ AXIS2 ( x a k xt -- r ): the same for a dyadic word; the axis is the data's.
: AXIS2 ( x a k xt -- r )
  >R OVER RANK >R  R@ AXIS-NORM TUCK TO-FRONT     ( x k0 a' )
  ROT SWAP  R> R> SWAP >R EXECUTE                 ( k0 res )
  DUP ARR? IF DUP R# R@ = IF R> DROP SWAP FROM-FRONT EXIT THEN THEN
  R> DROP NIP ;

\ The leading axis: LN major cells of LC elements each.
VARIABLE LN  VARIABLE LC
: LEAD ( a -- a )
  ARR DUP R# 0= IF RANK-ERROR THEN  DUP 1 DIM LN !  DUP 0 STRIDE LC ! ;
: CELL-COPY ( src i dst j -- )   \ major cell i of src to cell j of dst
  LC @ * EL >R  LC @ * EL  R> LC @ CELLS CMOVE ;
: ZERO-CELL ( b j -- )  LC @ * EL  LC @ 0 ?DO 0 OVER I CELLS + ! LOOP DROP ;
CREATE TSH 16 CELLS ALLOT
\ SHAPE-WITH-D1 ( a d1 -- b ): a new array shaped like a, but d1 long.
: SHAPE-WITH-D1 ( a d1 -- b )
  OVER SHP TSH 3 PICK R# CELLS CMOVE  TSH !  R# TSH SWAP NEWSHAPE ;
: MOD-POS ( x n -- m )  TUCK MOD OVER + SWAP MOD ;
VARIABLE TOFF

: REVERSE ( a -- b )
  LEAD DUP NEWLIKE  LN @ 0 ?DO OVER LN @ 1- I - 2 PICK I CELL-COPY LOOP NIP ;
\ ROTATE ( k a -- b ): cell i of the result is cell i+k (APL's left rotate).
: ROTATE ( k a -- b )
  LEAD DUP NEWLIKE
  LN @ 0 ?DO OVER I 4 PICK + LN @ MOD-POS 2 PICK I CELL-COPY LOOP NIP NIP ;
\ TAKE ( n a -- b ): the first n cells (the last -n if negative), padded with 0.
: TAKE ( n a -- b )
  LEAD DUP 2 PICK ABS SHAPE-WITH-D1
  ROT DUP 0< IF LN @ + ELSE DROP 0 THEN TOFF !        ( a b )
  DUP 1 DIM 0 ?DO
    I TOFF @ + DUP 0< OVER LN @ < 0= OR
    IF DROP DUP I ZERO-CELL ELSE >R OVER R> 2 PICK I CELL-COPY THEN
  LOOP NIP ;
\ DROPN ( n a -- b ): without the first n cells (the last -n if negative).
: DROPN ( n a -- b )
  LEAD DUP LN @ 3 PICK ABS - 0 MAX SHAPE-WITH-D1  ROT 0 MAX TOFF !
  DUP 1 DIM 0 ?DO OVER I TOFF @ + 2 PICK I CELL-COPY LOOP NIP ;
\ FIRST ( a -- x ): the first major cell; a number for a vector or scalar.
: FIRST ( a -- x )
  ARR DUP R# 0= IF 0 EL @ EXIT THEN
  LEAD DUP R# 1 = IF LN @ IF 0 EL @ ELSE DROP 0 THEN EXIT THEN
  DUP SHP CELL+ OVER R# 1- NEWSHAPE
  LN @ IF OVER 0 2 PICK 0 CELL-COPY ELSE DUP 0 ZERO-CELL THEN NIP ;
\ COMPRESS ( m a -- b ): cell i repeated m[i] times (0 drops it).
: COMPRESS ( m a -- b )
  LEAD SWAP ARR DUP R# 1 <> IF RANK-ERROR THEN
  DUP COUNT# LN @ <> IF LENGTH-ERROR THEN
  0 OVER COUNT# 0 ?DO OVER I EL @ DUP 0< IF DOMAIN-ERROR THEN + LOOP
  2 PICK SWAP SHAPE-WITH-D1                           ( a m b )
  0 TOFF !
  LN @ 0 ?DO OVER I EL @ 0 ?DO 2 PICK J 2 PICK TOFF @ CELL-COPY 1 TOFF +! LOOP LOOP
  NIP NIP ;
\ CATENATE ( a b -- c ): b's cells after a's (a scalar is a 1-vector).
: AS-VEC ( a -- v )  DUP R# 0= IF 0 EL @ 1 NEWV TUCK 0 EL ! THEN ;
: CATENATE ( a b -- c )
  ARR AS-VEC SWAP ARR AS-VEC SWAP
  OVER R# OVER R# <> IF RANK-ERROR THEN
  OVER R# 1 ?DO OVER I 1+ DIM OVER I 1+ DIM <> IF LENGTH-ERROR THEN LOOP
  OVER DUP 1 DIM 2 PICK 1 DIM + SHAPE-WITH-D1         ( a b c )
  2 PICK DATA OVER DATA 4 PICK COUNT# CELLS CMOVE
  OVER DATA OVER DATA 4 PICK COUNT# CELLS + 3 PICK COUNT# CELLS CMOVE
  NIP NIP ;

\ ---- Search and order --------------------------------------------------
: FIND-IN ( x a -- pos )   \ 1-based position of x in a, or count+1
  DUP COUNT# DUP 1+ >R 0 ?DO
    2DUP I EL @ = IF 2DROP I 1+ UNLOOP R> DROP EXIT THEN
  LOOP 2DROP R> ;
: INDEX-OF ( a b -- c )   \ where each element of b is in the vector a
  ARR SWAP ARR DUP R# 1 <> IF RANK-ERROR THEN SWAP DUP NEWLIKE
  OVER COUNT# 0 ?DO OVER I EL @ 3 PICK FIND-IN OVER I EL ! LOOP NIP NIP ;
: MEMBER ( a b -- c )     \ 1 where an element of a is in b
  ARR SWAP ARR SWAP OVER NEWLIKE
  2 PICK COUNT# 0 ?DO
    2 PICK I EL @ 2 PICK FIND-IN 2 PICK COUNT# 1+ <> 1 AND OVER I EL !
  LOOP NIP NIP ;
\ INDEX ( iv a -- x ): the element at the indices iv (from 1), one per axis.
: INDEX ( iv a -- x )
  ARR SWAP ARR DUP R# 1 <> IF RANK-ERROR THEN
  DUP COUNT# 2 PICK R# <> IF LENGTH-ERROR THEN
  0 OVER COUNT# 0 ?DO
    OVER I EL @ DUP 1 < IF INDEX-ERROR THEN
    DUP 4 PICK I 1+ DIM > IF INDEX-ERROR THEN
    1- 3 PICK I STRIDE * +
  LOOP NIP EL @ ;
VARIABLE GV  VARIABLE GP  VARIABLE GDIR
: GV@ ( k -- x )  1- GV @ SWAP EL @ ;
: AFTER? ( k1 k2 -- f )  GV@ SWAP GV@ SWAP GDIR @ IF < ELSE > THEN ;
\ GRADE ( v -- p ): the permutation (from 1) that sorts v; stable.
: GRADE ( v -- p )
  ARR DUP R# 1 <> IF RANK-ERROR THEN GV !  GV @ COUNT# IOTA GP !
  GV @ COUNT# 1 ?DO
    GP @ I EL @  I 1-
    BEGIN DUP 0< 0= IF GP @ OVER EL @ 2 PICK AFTER? ELSE 0 THEN WHILE
      GP @ OVER EL @  GP @ 2 PICK 1+ EL !  1-
    REPEAT
    1+ GP @ SWAP EL !
  LOOP GP @ ;
: GRADE-UP ( v -- p )  0 GDIR ! GRADE ;
: GRADE-DOWN ( v -- p )  1 GDIR ! GRADE ;
: SAME-SHAPE? ( a b -- f )
  OVER R# OVER R# <> IF 2DROP 0 EXIT THEN
  DUP R# 0 ?DO OVER I 1+ DIM OVER I 1+ DIM <> IF 2DROP 0 UNLOOP EXIT THEN LOOP
  2DROP -1 ;
: MATCH ( a b -- f )   \ 1 if same shape and elements
  ARR SWAP ARR  2DUP SAME-SHAPE? 0= IF 2DROP 0 EXIT THEN
  DUP COUNT# 0 ?DO OVER I EL @ OVER I EL @ <> IF 2DROP 0 UNLOOP EXIT THEN LOOP
  2DROP 1 ;

\ ---- Every combination of amounts, rotated on both axes (Life) ---------
\ ROTATIONS ( amt b -- r ): r[p;q;;] is b rotated by amt[p] on axis 1 and
\ amt[q] on axis 2; shape (n n d1 d2). APL: amt (rotate on axes 1 and 2) b.
VARIABLE RBB  VARIABLE RAMT  VARIABLE RNA  VARIABLE RD1  VARIABLE RD2
CREATE RSH 4 CELLS ALLOT
: ROTATIONS ( amt b -- r )
  ARR DUP R# 2 <> IF RANK-ERROR THEN RBB !
  ARR DUP R# 1 <> IF RANK-ERROR THEN RAMT !
  RAMT @ COUNT# DUP RNA ! DUP RSH ! RSH CELL+ !
  RBB @ 1 DIM DUP RD1 ! RSH 2 CELLS + !  RBB @ 2 DIM DUP RD2 ! RSH 3 CELLS + !
  RSH 4 NEWSHAPE
  DUP COUNT# 0 ?DO
    I RD2 @ /MOD SWAP >R   RD1 @ /MOD SWAP >R   RNA @ /MOD
    RAMT @ SWAP EL @ R> + RD1 @ MOD-POS
    SWAP RAMT @ SWAP EL @ R> + RD2 @ MOD-POS
    SWAP RD2 @ * + RBB @ SWAP EL @  OVER I EL !
  LOOP ;

\ ---- Support for the macros in apl.flt ---------------------------------
\ Reduce! and Scan! (leading axis, folding from the right, as APL does):
VARIABLE RA  VARIABLE RN  VARIABLE RC  VARIABLE RR  VARIABLE R1  VARIABLE SI
: RED@ ( k j -- x )  SWAP RC @ * + RA @ SWAP EL @ ;
: RED-SETUP ( a -- )
  LEAD DUP RA !  LN @ RN !  LC @ RC !  RN @ 0= IF DOMAIN-ERROR THEN
  DUP R# 1 = R1 !  DUP SHP CELL+ SWAP R# 1- NEWSHAPE RR ! ;
: RED-RESULT ( -- r )  RR @ R1 @ IF 0 EL @ THEN ;
: SCAN-SETUP ( a -- )  LEAD DUP RA !  LN @ RN !  LC @ RC !  NEWLIKE RR ! ;
\ Zip! (element by element; a rank-0 array is extended):
VARIABLE ZA  VARIABLE ZB  VARIABLE ZSA  VARIABLE ZSB  VARIABLE ZR
: ZIP-SETUP ( a b -- n )
  ARR SWAP ARR SWAP  2DUP ZB ! ZA !  1 ZSA !  1 ZSB !
  2DUP SAME-SHAPE? IF DROP NEWLIKE ELSE
  OVER R# 0= IF 0 ZSA ! NIP NEWLIKE ELSE
  DUP R# 0= IF 0 ZSB ! DROP NEWLIKE ELSE
  R# SWAP R# <> IF RANK-ERROR THEN LENGTH-ERROR
  THEN THEN THEN  DUP ZR ! COUNT# ;
: ZA@ ( i -- x )  ZSA @ * ZA @ SWAP EL @ ;
: ZB@ ( i -- x )  ZSB @ * ZB @ SWAP EL @ ;
\ Outer! (every pair; shape is a's shape then b's):
VARIABLE OA  VARIABLE OB  VARIABLE OUTR  VARIABLE ONB  CREATE OSH 16 CELLS ALLOT
: OUT-SETUP ( a b -- na )
  ARR SWAP ARR SWAP  2DUP OB ! OA !
  OVER R# OVER R# + 16 > IF RANK-ERROR THEN
  OVER SHP OSH 3 PICK R# CELLS CMOVE
  DUP SHP OSH 3 PICK R# CELLS + 2 PICK R# CELLS CMOVE
  R# SWAP R# + OSH SWAP NEWSHAPE OUTR !  OB @ COUNT# ONB !  OA @ COUNT# ;
\ Inner! (a's last axis against b's first; f folds from the right):
VARIABLE IA  VARIABLE IB  VARIABLE IN  VARIABLE IP  VARIABLE IQ
VARIABLE IR  VARIABLE II  VARIABLE IRANK
: INN-SETUP ( a b -- )
  ARR SWAP ARR SWAP  2DUP IB ! IA !
  OVER R# 0= OVER R# 0= OR IF RANK-ERROR THEN
  OVER SHP 2 PICK R# 1- CELLS + @  OVER 1 DIM <> IF LENGTH-ERROR THEN
  OVER SHP 2 PICK R# 1- CELLS + @ IN !  IN @ 0= IF DOMAIN-ERROR THEN
  OVER COUNT# IN @ / IP !  DUP COUNT# IN @ / IQ !
  OVER SHP OSH 3 PICK R# 1- CELLS CMOVE
  DUP SHP CELL+ OSH 3 PICK R# 1- CELLS + 2 PICK R# 1- CELLS CMOVE
  R# 1- SWAP R# 1- + DUP IRANK !  OSH SWAP NEWSHAPE IR ! ;
: INA@ ( i k -- x )  SWAP IN @ * + IA @ SWAP EL @ ;
: INB@ ( k j -- x )  SWAP IQ @ * + IB @ SWAP EL @ ;
: INN-RESULT ( -- r )  IR @ IRANK @ 0= IF 0 EL @ THEN ;
