\ highlevel.fth: stack diagnostics, dictionary tools, decompiler.

\ ---- DEPTH and .S (rely on the SP@ primitive) ----
\ S0 (the empty data stack) comes from the host file (lib/host.fth).
: DEPTH ( -- n )  SP@ S0 SWAP - CELL / ;

: .S ( -- )
  60 EMIT
  DEPTH DUP .
  62 EMIT
  DUP 0= IF DROP EXIT THEN
  SP@ OVER CELLS +
  BEGIN
    DUP @ .
    CELL -
    SWAP 1 - SWAP
    OVER 0=
  UNTIL
  DROP DROP
;

\ ---- ' (tick): runtime CFA lookup ----
: '  WORD FIND DROP ;

\ ---- PRINT-NAME: emit N chars from a name buffer + trailing space.
: PRINT-NAME ( name-addr namelen -- )
  BEGIN
    DUP 0= IF DROP DROP 32 EMIT EXIT THEN
    SWAP DUP C@ EMIT 1 + SWAP 1 -
    0
  UNTIL ;

\ ---- WORDS: walk LATEST chain, print each non-HIDDEN entry's name.
\ Dict header: link(CELL) flags_len(1) name(N). HIDDEN = bit 6 of flags_len.
: WORDS ( -- )
  LATEST @
  BEGIN
    DUP 0= IF DROP EXIT THEN
    DUP CELL + C@
    DUP 64 AND 0=
    IF
      OVER CELL 1 + + SWAP 63 AND
      PRINT-NAME
    ELSE
      DROP
    THEN
    @
    0
  UNTIL ;

\ (Forthlet: VER moved to strings.fth, where it can use .")

\ ---- >NAME: reverse CFA lookup. Returns name-addr+namelen or 0 0. ----
: >NAME ( cfa -- name-addr namelen )
  LATEST @
  BEGIN
    DUP 0= IF DROP DROP 0 0 EXIT THEN
    DUP CELL + C@ 63 AND >R
    OVER OVER CELL 1 + + R@ + =
    IF
      NIP CELL 1 + + R> EXIT
    THEN
    R> DROP
    @
    0
  UNTIL ;

\ ---- SEE-CFA: decompile the body of a colon def given its CFA. ----
\ Skips the code field (one cell; 6 bytes on COR24), then walks cells, printing each
\ recognised CFA's name and unrecognised cells (numeric literals,
\ BRANCH/0BRANCH offsets) as decimal numbers. Stops on a real
\ EXIT instruction and prints `;`.
\
\ Critical: when the current cell is LIT/BRANCH/0BRANCH, the NEXT
\ cell is data (a literal value or branch offset), not code. We
\ must print that following cell without re-checking it for EXIT,
\ otherwise `['] EXIT` (which compiles to `LIT <cfa-of-EXIT>`) is
\ misread as a real EXIT and truncates the decompile mid-body.
\ Issue #4.

\ Print one cell either as a known dict-entry name or as decimal.
: SEE-CELL ( cell -- )
  DUP >NAME DUP 0= IF
    DROP DROP .
  ELSE
    >R >R DROP R> R>
    PRINT-NAME
  THEN ;

\ SEE-STR: the xt of (S"), which strings.fth defines later and stores here.
\ An inline string is (S"), a length cell, then the bytes.
VARIABLE SEE-STR  0 SEE-STR !
\ SEE-STRING ( p -- p' ) at (S"): print S" text" and step over the bytes.
: SEE-STRING
  83 EMIT 34 EMIT SPACE
  CELL + DUP @ SWAP CELL + SWAP
  OVER OVER TYPE 34 EMIT SPACE
  + CELL - ;

\ SEE-FAR: the furthest forward branch target seen. An EXIT before it is
\ an early exit inside the word (IF ... EXIT THEN), not its end.
VARIABLE SEE-FAR
: SEE-CFA ( cfa -- )
  0 SEE-FAR !  CELL +
  BEGIN
    DUP @
    DUP ['] EXIT = IF OVER SEE-FAR @ < 0= IF DROP DROP 59 EMIT 10 EMIT EXIT THEN THEN
    DUP SEE-STR @ = IF DROP SEE-STRING ELSE
    DUP ['] LIT =
    OVER ['] BRANCH = OR
    OVER ['] 0BRANCH = OR
    OVER ['] (?DO) = OR
    OVER ['] (LOOP) = OR
    IF
      \ Data-following opcode. Print the opcode itself, advance,
      \ print the operand cell as data (no EXIT check on it).
      DUP ['] LIT = 0= IF OVER CELL + DUP @ + SEE-FAR @ MAX SEE-FAR ! THEN
      SEE-CELL
      CELL +
      DUP @ SEE-CELL
    ELSE
      SEE-CELL
    THEN
    THEN
    CELL +
    0
  UNTIL ;

\ ---- SEE: decompile a named word. ----
: SEE ( "name" -- ) \ Forthlet: prints ": NAME" first, as a definition reads
  WORD FIND 0= IF (UNDEFINED) THEN    \ an unknown name is an error
  58 EMIT SPACE DUP SEE-CELL SEE-CFA ;

\ ---- PRIM-MARKER: emit "[primitive] ;" then a newline. ----
: PRIM-MARKER
  91 EMIT 112 EMIT 114 EMIT 105 EMIT 109 EMIT
  105 EMIT 116 EMIT 105 EMIT 118 EMIT 101 EMIT
  93 EMIT 32 EMIT 59 EMIT 10 EMIT ;

\ ---- COLON? ( xt -- flag ): is xt a colon definition? Compares its code
\ field with CR's, which is one (Forthlet: replaces the COR24 opcode test).
: COLON?  @ ['] CR @ = ;

\ ---- DUMP-ALL: walk LATEST and decompile every non-HIDDEN entry. ----
\ For each entry prints `: NAME body ;` on its own line. Primitives
\ (whose code field is not DOCOL; Forthlet: COLON?, on COR24 it was
\ the 0x7D opcode of the far-CFA template) get `[primitive] ;` instead.
: DUMP-ALL ( -- )
  LATEST @
  BEGIN
    DUP 0= IF DROP EXIT THEN
    DUP CELL + C@
    DUP 64 AND 0=
    IF
      58 EMIT 32 EMIT                          \ ": "
      OVER CELL 1 + + OVER 63 AND PRINT-NAME   \ name + space
      63 AND >R                                \ stash namelen
      DUP CELL 1 + + R> +                      \ CFA = entry+CELL+1+namelen
      DUP COLON? IF
        SEE-CFA
      ELSE
        DROP PRIM-MARKER
      THEN
    ELSE
      DROP
    THEN
    @ 0
  UNTIL ;
