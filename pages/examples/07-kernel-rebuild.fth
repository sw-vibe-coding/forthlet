\ The kernel image this page booted was built by Forth from Forth source.
\ Rebuild it here: the cross-compiler (lib/xcomp.fth) compiles
\ lib/kernel.fth into new.img; then compare it with lib/kernel.img.
INCLUDE xcomp.fth
XC-COMPILE INCLUDE kernel.fth
XC-SAVE new.img
VARIABLE A 4096 ALLOT
VARIABLE B 4096 ALLOT
: SLURP ( buf c-addr u -- n )
  R/O OPEN-FILE DROP >R  4096 R@ READ-FILE DROP  R> CLOSE-FILE DROP ;
: SAME? ( n -- flag )  -1 SWAP 0 ?DO A I + C@ B I + C@ = AND LOOP ;
: CHECK ( -- )
  A S" kernel.img" SLURP  B S" new.img" SLURP
  2DUP = IF
    DROP DUP . ." bytes, "
    SAME? IF ." identical to lib/kernel.img" ELSE ." DIFFERENT" THEN
  ELSE DROP DROP ." sizes differ" THEN CR ;
CHECK
