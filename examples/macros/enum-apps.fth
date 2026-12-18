\ Apps on ENUM:: a traffic light (CYCLE) and rock, paper, scissors (BEATS).
\ One line defines the names and the words that go with them.
\ == macro
: ENUM: ( "type" "name..." -- )
  WORD COUNT 0 ARG  0
  BEGIN WORD DUP C@ WHILE                 \ until the line ends
    COUNT 1 ARG  DUP 2 + >R               \ names live in holes 2..9
    1 ARG@ R> ARG
    GEN{ DUP +GEN-N S"  CONSTANT {1}" +TEMPLATE GEN-EVAL
    1+
  REPEAT DROP                             ( count )
  GEN{ S" : .{0} ( n -- ) " +TEMPLATE
  DUP 0 ?DO
    S" DUP " +GEN I +GEN-N S"  = IF DROP ." +GEN +GEN-Q +GEN-BL
    I 2 + ARG@ +GEN +GEN-Q S"  EXIT THEN " +GEN
  LOOP
  S" DROP ." +GEN +GEN-Q S"  ?" +GEN +GEN-Q S"  ;" +GEN GEN-EVAL
  GEN{ DUP +GEN-N S"  CONSTANT #{0}" +TEMPLATE GEN-EVAL
  GEN{ S" : {0}.NEXT ( n -- n' ) 1+ DUP " +TEMPLATE +GEN-N S"  = IF DROP 0 THEN ;" +GEN GEN-EVAL ;
\ == uses
ENUM: LIGHT RED GREEN YELLOW
ENUM: MOVE ROCK PAPER SCISSORS
: CYCLE ( steps -- )  RED SWAP 0 ?DO DUP .LIGHT SPACE LIGHT.NEXT LOOP DROP CR ;
: BEATS ( a b -- f )  MOVE.NEXT = ;
5 CYCLE
PAPER ROCK BEATS . ROCK PAPER BEATS . CR
