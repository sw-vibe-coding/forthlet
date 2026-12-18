\ x AWHILE is WHILE that keeps x in IT. It writes no text: it compiles code
\ directly, with POSTPONE.
\ == macro
VARIABLE (IT)
: IT ( -- x )  (IT) @ ;
: AWHILE ( x -- )  POSTPONE DUP POSTPONE (IT) POSTPONE ! POSTPONE WHILE ; IMMEDIATE
\ == uses
: HALVES ( n -- c )  0 SWAP  BEGIN 2/ DUP AWHILE  IT .  SWAP 1+ SWAP  REPEAT DROP ;
100 HALVES . CR
SEE HALVES
