\ Power, from examples/power.flt:
\   ▪ Power ⎛nːℤ  eːℤ⎠ ───‣ ⎛pːℤ⎠   loop e times, iff e is positive
\ The signature is a Forth stack effect: ( n e -- p ).
: POWER ( n e -- p )  1 SWAP 0 ?DO OVER * LOOP NIP ;
2 10 POWER .
3 4 POWER .
7 0 POWER .
