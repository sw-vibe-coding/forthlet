\ x AIF is IF that keeps x in IT (On Lisp's aif). It compiles code directly,
\ with POSTPONE.
\ == macro
VARIABLE (IT)
: IT ( -- x )  (IT) @ ;
: AIF ( x -- )  POSTPONE DUP POSTPONE (IT) POSTPONE ! POSTPONE IF ; IMMEDIATE
\ == uses
: LEFTOVER ( n d -- )  MOD AIF ." leftover " IT . CR ELSE ." none" CR THEN ;
17 5 LEFTOVER
15 5 LEFTOVER
SEE LEFTOVER
