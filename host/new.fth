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
