\ Enum! -- code generation. One macro call writes a family of words.
\ The .flt sources above show the Tuplet macros (proposed syntax); here
\ each is lowered by hand to Forth: a word that builds source text and
\ EVALUATEs it. EXPAND prints what a call would generate without
\ defining anything; SHOW-GEN prints each expansion as it runs.

\ ---- The macro: Enum! type name ... -----------------------------------
\ For each name a constant (0, 1, 2 ...); then #type (how many),
\ .type (print a value by name) and type.next (the next one, wrapping).
: ENUM: ( "type" "name..." -- )
  WORD COUNT 0 ARG  0
  BEGIN WORD DUP C@ WHILE
    COUNT 1 ARG  DUP 2 + >R           \ names live in holes 2..9
    1 ARG@ R> ARG
    GEN{ DUP +GEN-N S"  CONSTANT {1}" +TEMPLATE GEN-EVAL
    1+
  REPEAT DROP                          ( count )
  GEN{ S" : .{0} ( n -- ) " +TEMPLATE
  DUP 0 ?DO
    S" DUP " +GEN I +GEN-N S"  = IF DROP ." +GEN +GEN-Q +GEN-BL
    I 2 + ARG@ +GEN +GEN-Q S"  EXIT THEN " +GEN
  LOOP
  S" DROP ." +GEN +GEN-Q S"  ?" +GEN +GEN-Q S"  ;" +GEN GEN-EVAL
  GEN{ DUP +GEN-N S"  CONSTANT #{0}" +TEMPLATE GEN-EVAL
  GEN{ S" : {0}.NEXT ( n -- n' ) 1+ DUP " +TEMPLATE +GEN-N S"  = IF DROP 0 THEN ;" +GEN GEN-EVAL ;

." What Enum! light red green yellow expands to:" CR
EXPAND ENUM: LIGHT RED GREEN YELLOW
ENUM: LIGHT RED GREEN YELLOW
CR

\ ---- App 1: a traffic light ------------------------------------------
\ A table indexed by the enum: how long each light stays on.
CREATE SECONDS  30 , 25 , 5 ,
: ON-FOR ( light -- s )  CELLS SECONDS + @ ;
: CYCLE ( light steps -- )
  0 ?DO DUP .LIGHT ."  for " DUP ON-FOR . ." s, then " LIGHT.NEXT LOOP .LIGHT CR ;
." Traffic light:" CR
RED 4 CYCLE
CR

\ ---- App 2: days of the week -----------------------------------------
ENUM: DAY MON TUE WED THU FRI SAT SUN
: WEEKEND? ( day -- f )  SAT < 0= ;
." Days:" CR
: DAYS ( -- )  #DAY 0 ?DO I .DAY I WEEKEND? IF ." (weekend)" THEN SPACE LOOP CR ;
DAYS
." The day after SUN is " SUN DAY.NEXT .DAY CR
CR

\ ---- App 3: rock, paper, scissors ------------------------------------
\ Enum! names the moves; Fields! (another macro) lays out a player record.
: FIELDS: ( "shape" "field..." -- )
  WORD COUNT 0 ARG  0
  BEGIN WORD DUP C@ WHILE
    COUNT 1 ARG
    GEN{ S" : {0}.{1} ( p -- addr ) " +TEMPLATE DUP CELLS +GEN-N S"  + ;" +GEN GEN-EVAL
    1+
  REPEAT DROP
  GEN{ S" : /{0} ( -- bytes ) " +TEMPLATE CELLS +GEN-N S"  ;" +GEN GEN-EVAL ;
1 SHOW-GEN !
ENUM: MOVE ROCK PAPER SCISSORS
FIELDS: PLAYER LAST WINS
0 SHOW-GEN !
\ Each move beats the one before it: PAPER beats ROCK, and so on, wrapping.
: BEATS? ( a b -- f )  MOVE.NEXT = ;
\ Bob plays the move that beats Ann's last one. Ann keeps a move that
\ won and otherwise steps back one (the move her last one beats).
CREATE ANN /PLAYER ALLOT  ROCK ANN PLAYER.LAST !  0 ANN PLAYER.WINS !
CREATE BOB /PLAYER ALLOT  SCISSORS BOB PLAYER.LAST !  0 BOB PLAYER.WINS !
VARIABLE ANN-WON  0 ANN-WON !
: BOB-MOVE ( -- m )  ANN PLAYER.LAST @ MOVE.NEXT DUP BOB PLAYER.LAST ! ;
: ANN-MOVE ( -- m )  ANN PLAYER.LAST @  ANN-WON @ 0= IF MOVE.NEXT MOVE.NEXT THEN  DUP ANN PLAYER.LAST ! ;
: SCORE ( a b -- )
  0 ANN-WON !
  OVER OVER BEATS? IF ." Ann wins" 1 ANN PLAYER.WINS +! -1 ANN-WON ! ELSE
  OVER OVER SWAP BEATS? IF ." Bob wins" 1 BOB PLAYER.WINS +! ELSE ." draw" THEN THEN
  DROP DROP CR ;
: ROUND ( -- )  BOB-MOVE ANN-MOVE SWAP  OVER .MOVE ."  vs " DUP .MOVE ."  : " SCORE ;
: GAME ( rounds -- )  0 ?DO ROUND LOOP
  ." Ann " ANN PLAYER.WINS @ . ." Bob " BOB PLAYER.WINS @ . CR ;
." Rock, paper, scissors:" CR
7 GAME

\ The same idea as a 2D macro: compile the Tuplet source that mints Enum!
\ (macro-enum.flt, above). After this, at the prompt, try
\   Enum! pet cat dog       pet.print(1)       pet.next(1)
\   MACROS                  .MACRO Enum!
INCLUDE tuplet.fth
FLT tuplet/macro-enum.flt TUPLET
MACROS
.MACRO Enum!
