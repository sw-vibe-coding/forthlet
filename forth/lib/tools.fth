\ tools.fth -- optional tools, loaded on demand: INCLUDE tools.fth
\ (embedded, so it works in the CLI, the browser and the desktop app).
\ Nothing loads it at boot, so the default dictionary stays as it is.
\ Loading it twice is harmless: the second copy shadows the first.

\ ---- Return stack pairs and ranges (standard Forth) --------------------
\ U< and /STRING are not in the base system (the 2D front end has its own
\ /STRING); these are the standard ones.
: U< ( a b -- f )  2DUP XOR 0< IF NIP 0< ELSE - 0< THEN ;
: /STRING ( addr u n -- addr+n u-n )  ROT OVER + -ROT - ;
\ Each is a colon word, so it first steps over its own return address.
: 2>R ( a b -- ) ( R: -- a b )  R> -ROT SWAP >R >R >R ;
: 2R> ( -- a b ) ( R: a b -- )  R> R> R> SWAP ROT >R ;
: 2R@ ( -- a b ) ( R: a b -- a b )  R> R> R> 2DUP >R >R SWAP ROT >R ;
\ WITHIN ( n lo hi -- f ) lo <= n < hi.
: WITHIN ( n lo hi -- f )  OVER - >R - R> U< ;

\ ---- Looking through the dictionary -------------------------------------
\ WORDS prints every name from the newest (LATEST) back. These walk the
\ same chain and print only some: like WORDS | grep, and WORDS | head.
\ A header is link (a cell), flags and length (a byte: bit 6 HIDDEN,
\ bits 0-5 the length), then the name.
VARIABLE PAT  VARIABLE #PAT  VARIABLE NTH  VARIABLE SKIP#  VARIABLE SHOW#
: NAME@ ( link -- addr u )  DUP CELL + C@ 63 AND SWAP CELL 1 + + SWAP ;
: VISIBLE? ( link -- f )  CELL + C@ 64 AND 0= ;
\ HAS? ( addr u -- f ) does the text contain PAT #PAT (case matters)?
: HAS? ( addr u -- f )
  BEGIN DUP #PAT @ < 0= WHILE
    OVER #PAT @ PAT @ #PAT @ S= IF 2DROP -1 EXIT THEN  1 /STRING
  REPEAT 2DROP 0 ;
\ WORDS-LIKE ( "text" -- ) the words whose names contain text:
\   WORDS-LIKE print
: WORDS-LIKE ( "text" -- )
  WORD COUNT #PAT ! PAT !
  LATEST @ BEGIN ?DUP WHILE
    DUP VISIBLE? IF DUP NAME@ 2DUP HAS? IF TYPE SPACE ELSE 2DROP THEN THEN @
  REPEAT CR ;
\ WORDS-FROM ( skip n -- ) n words, after skipping the skip newest:
\   0 10 WORDS-FROM  (the newest ten)   10 10 WORDS-FROM  (the next ten)
: WORDS-FROM ( skip n -- )
  SHOW# ! SKIP# !  0 NTH !
  LATEST @ BEGIN ?DUP WHILE
    DUP VISIBLE? IF
      NTH @ SKIP# @ - DUP 0< 0= SWAP SHOW# @ < AND IF DUP NAME@ TYPE SPACE THEN
      1 NTH +!
    THEN @
  REPEAT CR ;
