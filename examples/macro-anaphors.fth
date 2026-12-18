\ Anaphoric macros in Forth (docs/macro-examples.md, section 10): AIF and
\ AWHILE store the value they test in IT. They don't write text: they
\ compile code directly, with POSTPONE (lib/core/meta.fth).
VARIABLE (IT)
: IT ( -- x )  (IT) @ ;
\ x AIF ... ELSE ... THEN -- like IF, and IT is x inside.
: AIF ( x -- )  POSTPONE DUP POSTPONE (IT) POSTPONE ! POSTPONE IF ; IMMEDIATE
\ BEGIN x AWHILE ... REPEAT -- like WHILE, and IT is x inside.
: AWHILE ( x -- )  POSTPONE DUP POSTPONE (IT) POSTPONE ! POSTPONE WHILE ; IMMEDIATE

: HALVES ( n -- c )  0 SWAP  BEGIN 2/ DUP AWHILE  IT .  SWAP 1+ SWAP  REPEAT DROP ;
: LEFTOVER ( n d -- )  MOD AIF ." leftover " IT . CR ELSE ." none" CR THEN ;

100 HALVES . CR
17 5 LEFTOVER
15 5 LEFTOVER
SEE LEFTOVER
