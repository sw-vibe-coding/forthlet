\ host/new.fth -- what Forthlet's Forth sources need from the new Forth
\ (forth/, the default host), loaded before forthlet.fth by
\ scripts/forth-host.sh. The new Forth already has 32-bit CELL, CELLS
\ and CELL+ (forth/lib/host.fth), S" and the file words; this adds
\ reading a .flt file (sw-cor24-forth has no files: its fixtures inline
\ source bytes instead).

\ FLT ( "path" -- addr len ) read a whole .flt file into FLT-BUF. The
\ path is one blank-free token; relative paths are from the current
\ directory. Prints a message and leaves an empty source if it is absent.
VARIABLE FLT-BUF 65536 ALLOT
: FLT
  WORD COUNT R/O OPEN-FILE IF DROP ." FLT: cannot open the file" CR FLT-BUF 0 EXIT THEN
  >R FLT-BUF 65536 R@ READ-FILE DROP  R> CLOSE-FILE DROP
  FLT-BUF SWAP ;

\ FLT{ ( -- ) the lines after this one, up to a line that is just }FLT,
\ become the source that FLT-SRC gives (the live demo's 2D editor sends
\ its text this way: Forth reads it raw, glyphs and columns intact).
VARIABLE #FLT  0 #FLT !
: FLT-SRC ( -- addr len )  FLT-BUF #FLT @ ;
: FLT{
  0 #FLT !
  BEGIN KEY 10 = UNTIL                         \ the rest of this line
  BEGIN
    #FLT @                                     ( line-start )
    BEGIN KEY DUP 10 = 0= WHILE
      DUP 13 = IF DROP ELSE FLT-BUF #FLT @ + C! 1 #FLT +! THEN
    REPEAT DROP
    DUP FLT-BUF + #FLT @ 2 PICK - S" }FLT" S= IF #FLT ! EXIT THEN
    DROP 10 FLT-BUF #FLT @ + C! 1 #FLT +!
  AGAIN ;
\ HOST-NAME ( -- addr u ) which gen host blocks apply here: gen new do ... end.
: HOST-NAME S" new" ;
