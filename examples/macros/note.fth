\ NOTE{ ... } reads up to } and makes nothing: a comment that is a macro.
\ == macro
: NOTE{ ( "text}" -- )  BEGIN KEY 125 = UNTIL ; IMMEDIATE
\ == uses
: FACTORIAL ( n -- n! )  NOTE{ multiply 1 by each i }  1 SWAP 1+ 1 ?DO I * LOOP ;
5 FACTORIAL . CR
