\ xcomp.fth -- Forthlet's cross-compiler: builds a boot image from Forth.
\
\ After sw-cor24-forth's forth-from-forth/compiler/xcomp.fth, which reads
\ target Forth and emits COR24 assembler text. This one writes the cells
\ of a target dictionary into a buffer and saves them as a Forthlet boot
\ image (format: crates/forthlet-vm/src/image.rs). Runs on the stage-A
\ Forth (Rust-built kernel plus lib/boot.fth layers):
\
\   forthlet --stage-a lib/xcomp.fth \
\     -e "XC-COMPILE INCLUDE lib/kernel.fth" -e "XC-SAVE lib/kernel.img" -e BYE
\
\ XC-COMPILE reads target source until XC-SAVE. Target source may use
\   PRIM: NAME          a header whose code field is primitive NAME's token
\   : NAME ... ;        a colon definition
\   IMMEDIATE           flag the newest target word
\   \ ...  ( ... )      comments
\   INCLUDE FILE        read FILE as more target source
\ Inside a definition: other target words, numbers, ['] NAME, RECURSE,
\ and IF ELSE THEN BEGIN UNTIL AGAIN WHILE REPEAT (resolved at compile
\ time, as forth-from-forth's xcomp does).

\ ---- The target dictionary --------------------------------------------
\ Target addresses start at the VM's DICT_START (forthlet-vm lib.rs).
1024 CONSTANT T-ORIGIN
65536 CONSTANT T-SIZE
VARIABLE T-BUF  T-SIZE ALLOT
VARIABLE T-DP      T-ORIGIN T-DP !
VARIABLE T-LATEST  0 T-LATEST !
VARIABLE T-CUR     0 T-CUR !        \ xt being compiled, for RECURSE
VARIABLE XC-ERRORS 0 XC-ERRORS !

\ DOCOL# ( -- token ) the code-field token of a colon definition.
: DOCOL#  ['] CR @ ;

: XC-ERROR ( addr u -- )  ." xcomp: " TYPE CR  1 XC-ERRORS +! ;

\ >T ( taddr -- haddr ) where target address taddr lives in the buffer.
: >T   T-ORIGIN - T-BUF + ;
: T@   >T @ ;
: T!   >T ! ;
: TC@  >T C@ ;
: TC!  >T C! ;
: T,   ( x -- )  T-DP @ T!  CELL T-DP +! ;
: TC,  ( c -- )  T-DP @ TC!  1 T-DP +! ;

\ T-HEADER ( addr u flags -- ) link, length+flags, name; as the VM's.
: T-HEADER
  T-DP @ >R
  T-LATEST @ T,
  OVER OR TC,
  0 ?DO DUP I + C@ TC, LOOP DROP
  R> T-LATEST ! ;

\ T>NAME ( entry -- addr u ) a target word's name, in the buffer.
: T>NAME  DUP CELL + TC@ 63 AND  SWAP CELL + 1+ >T  SWAP ;
\ T>XT ( entry -- xt ) its code-field address.
: T>XT    DUP CELL + TC@ 63 AND + CELL + 1+ ;

\ T-FIND ( addr u -- xt | 0 ) look a name up in the target dictionary.
: T-FIND
  T-LATEST @
  BEGIN DUP WHILE
    >R 2DUP R@ T>NAME S= IF 2DROP R> T>XT EXIT THEN
    R> T@
  REPEAT
  NIP NIP ;

\ T-XT ( addr u -- xt ) like T-FIND, but a missing word is an error.
: T-XT  2DUP T-FIND ?DUP IF NIP NIP EXIT THEN  XC-ERROR 0 ;

\ ---- Reading target source --------------------------------------------
\ XC-TOKEN ( -- addr u ) the next token, skipping ends of lines.
: XC-TOKEN  BEGIN WORD COUNT DUP 0= WHILE 2DROP REPEAT ;

\ ---- Compiling a definition's body -------------------------------------
: T-LIT,  ( n -- )  S" LIT" T-XT T,  T, ;

\ Control flow: as core/minimal.fth does at run time, with offsets
\ relative to the offset cell, but in target addresses.
: XC-IF      S" 0BRANCH" T-XT T,  T-DP @  0 T, ;
: XC-THEN    ( slot -- )  T-DP @ OVER - SWAP T! ;
: XC-ELSE    ( slot -- slot' )  S" BRANCH" T-XT T,  T-DP @ 0 T,  SWAP XC-THEN ;
: XC-BEGIN   ( -- dest )  T-DP @ ;
: XC-UNTIL   ( dest -- )  S" 0BRANCH" T-XT T,  T-DP @ - T, ;
: XC-AGAIN   ( dest -- )  S" BRANCH" T-XT T,  T-DP @ - T, ;
: XC-WHILE   ( dest -- slot dest )  XC-IF SWAP ;
: XC-REPEAT  ( slot dest -- )  XC-AGAIN XC-THEN ;

\ XC-SPECIAL ( addr u -- addr u 0 | -1 ) compile a body token that is
\ not a plain word reference; false if it is one.
: XC-SPECIAL
  2DUP S" IF"      S= IF 2DROP XC-IF      -1 EXIT THEN
  2DUP S" ELSE"    S= IF 2DROP XC-ELSE    -1 EXIT THEN
  2DUP S" THEN"    S= IF 2DROP XC-THEN    -1 EXIT THEN
  2DUP S" BEGIN"   S= IF 2DROP XC-BEGIN   -1 EXIT THEN
  2DUP S" UNTIL"   S= IF 2DROP XC-UNTIL   -1 EXIT THEN
  2DUP S" AGAIN"   S= IF 2DROP XC-AGAIN   -1 EXIT THEN
  2DUP S" WHILE"   S= IF 2DROP XC-WHILE   -1 EXIT THEN
  2DUP S" REPEAT"  S= IF 2DROP XC-REPEAT  -1 EXIT THEN
  2DUP S" RECURSE" S= IF 2DROP T-CUR @ T, -1 EXIT THEN
  2DUP S" [']"     S= IF 2DROP XC-TOKEN T-XT T-LIT, -1 EXIT THEN
  2DUP S" \"       S= IF 2DROP ['] \ EXECUTE -1 EXIT THEN
  2DUP S" ("       S= IF 2DROP ['] ( EXECUTE -1 EXIT THEN
  0 ;

\ XC-WORD ( addr u -- ) compile a target word or a number. The token is
\ still WORD's counted string, so NUMBER can read it at addr - 1.
: XC-WORD
  2DUP T-FIND ?DUP IF NIP NIP T, EXIT THEN
  OVER 1- NUMBER 0= IF NIP NIP T-LIT, EXIT THEN
  DROP XC-ERROR ;

\ XC-BODY ( -- ) compile tokens up to `;`.
: XC-BODY
  BEGIN
    XC-TOKEN
    2DUP S" ;" S= IF 2DROP S" EXIT" T-XT T, EXIT THEN
    XC-SPECIAL 0= IF XC-WORD THEN
  AGAIN ;

\ ---- Top-level target words --------------------------------------------
: XC-COLON  ( "name ... ;" -- )
  XC-TOKEN 0 T-HEADER
  T-DP @ T-CUR !  DOCOL# T,
  XC-BODY ;

: XC-PRIM:  ( "name" -- )
  XC-TOKEN 2DUP (PRIM) DUP -1 = IF DROP XC-ERROR EXIT THEN
  >R 0 T-HEADER R> T, ;

: XC-IMMEDIATE  T-LATEST @ CELL + DUP TC@ 128 OR SWAP TC! ;

\ ---- Saving the image ------------------------------------------------------
\ Header: "FLTIMG01", origin, entry (QUIT), here, latest; then the bytes.
VARIABLE XC-HDR  5 CELLS ALLOT

: XC-MAGIC  ( -- )  S" FLTIMG01" 0 DO DUP I + C@ XC-HDR I + C! LOOP DROP ;

: XC-SAVE  ( "file" -- )
  XC-TOKEN
  XC-ERRORS @ IF 2DROP ." xcomp: errors; no image written" CR EXIT THEN
  T-DP @ T-ORIGIN T-SIZE + > IF 2DROP ." xcomp: target buffer overflow" CR EXIT THEN
  XC-MAGIC
  T-ORIGIN       XC-HDR 8 + !
  S" QUIT" T-XT  XC-HDR 12 + !
  T-DP @         XC-HDR 16 + !
  T-LATEST @     XC-HDR 20 + !
  W/O CREATE-FILE DROP >R
  XC-HDR 24 R@ WRITE-FILE DROP
  T-BUF T-DP @ T-ORIGIN - R@ WRITE-FILE DROP
  R> CLOSE-FILE DROP
  ." xcomp: " T-DP @ T-ORIGIN - . ." bytes" CR ;

\ XC-COMPILE ( -- ) read target source up to XC-SAVE FILE.
: XC-COMPILE
  BEGIN
    XC-TOKEN
    2DUP S" XC-SAVE" S= IF 2DROP XC-SAVE EXIT THEN
    2DUP S" PRIM:" S= IF 2DROP XC-PRIM: ELSE
    2DUP S" :" S= IF 2DROP XC-COLON ELSE
    2DUP S" IMMEDIATE" S= IF 2DROP XC-IMMEDIATE ELSE
    2DUP S" INCLUDE" S= IF 2DROP ['] INCLUDE EXECUTE ELSE
    2DUP S" \" S= IF 2DROP ['] \ EXECUTE ELSE
    2DUP S" (" S= IF 2DROP ['] ( EXECUTE ELSE
    XC-ERROR
    THEN THEN THEN THEN THEN THEN
  AGAIN ;
