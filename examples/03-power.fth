\ Power, as Forth. Its signature ⎛nːℤ eːℤ⎠ ───‣ ⎛pːℤ⎠ is a Forth stack effect:
\ ( n e -- p ). The 2D source above is shown, not yet compiled: Forthlet
\ compiling it to this word is the next part of the plan.
: POWER ( n e -- p )  1 SWAP 0 ?DO OVER * LOOP NIP ;
2 10 POWER .
3 4 POWER .
7 0 POWER .
