\ Counted loops (DO ... LOOP, with I) and BEGIN ... UNTIL.
: STARS ( n -- )  0 ?DO 42 EMIT LOOP ;
: TRIANGLE ( n -- )  1+ 1 ?DO I STARS CR LOOP ;
5 TRIANGLE
: COUNTDOWN ( n -- )  BEGIN DUP . 1 - DUP 0= UNTIL DROP ." liftoff!" CR ;
5 COUNTDOWN
