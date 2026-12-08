\ DO / LOOP, ?DO, nested loops with J
: STARS ( n -- ) 0 ?DO 42 EMIT LOOP ;
5 STARS CR 0 STARS .( none) CR
: TABLE 4 1 DO 4 1 DO I J * . LOOP CR LOOP ;
TABLE
: SUM ( n -- s ) 0 SWAP 0 DO I + LOOP ;
100 SUM . CR
