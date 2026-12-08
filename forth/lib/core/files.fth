\ files.fth -- strings and files (Forthlet; not in forth-in-forth).

\ COUNT ( c-addr -- addr u ) a counted string's characters.
: COUNT  DUP 1+ SWAP C@ ;

\ +! ( n addr -- ) add n to the cell at addr.
: +!  DUP @ ROT + SWAP ! ;

\ S= ( a1 u1 a2 u2 -- flag ) are two strings the same?
: S=
  ROT OVER = 0= IF DROP DROP DROP 0 EXIT THEN   ( a1 a2 u )
  0 ?DO
    OVER I + C@ OVER I + C@ = 0= IF DROP DROP UNLOOP 0 EXIT THEN
  LOOP
  DROP DROP -1 ;

\ File access methods for OPEN-FILE and CREATE-FILE.
: R/O  0 ;
: W/O  1 ;
: R/W  2 ;
