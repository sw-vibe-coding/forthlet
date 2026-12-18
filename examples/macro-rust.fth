\ Rust's macros as Forth macros (docs/macro-examples.md): the same ones as
\ macro-rust.flt, written with lib/core/meta.fth. A Forth macro is a word
\ that reads the words after it, builds Forth text, and evaluates it.
\ IMMEDIATE makes it run inside a colon definition, where the code it
\ makes is compiled.

\ NOTE{ ... } -- a comment macro: read up to } and make nothing.
: NOTE{ ( "text}" -- )  BEGIN KEY 125 = UNTIL ; IMMEDIATE

\ DBG name -- like dbg!(name), for a VARIABLE: ." name = " name @ . CR
: DBG ( "name" -- )  WORD COUNT 0 ARG
  GEN{ S" ." +GEN +GEN-Q S"  {0} = " +TEMPLATE +GEN-Q S"  {0} @ . CR" +TEMPLATE GEN-EVAL ; IMMEDIATE

\ SAY" text" -- like println!("text"): ." text" CR
: SAY" ( "text<quote>" -- )  (S"-NOW) 0 ARG
  GEN{ S" ." +GEN +GEN-Q S"  {0}" +TEMPLATE +GEN-Q S"  CR" +GEN GEN-EVAL ; IMMEDIATE

\ ASSERT name n -- like assert_eq!(name, n), but it reports and carries on.
: ASSERT ( "name" "n" -- )  WORD COUNT 0 ARG  WORD COUNT 1 ARG
  GEN{ S" {0} @ {1} <> IF ." +TEMPLATE +GEN-Q S"  assert failed: {0} is not {1}" +TEMPLATE
  +GEN-Q S"  CR THEN" +GEN GEN-EVAL ; IMMEDIATE

\ TABLE: name verb n ... -- one word per n whose value is computed now.
: TABLE: ( "name" "verb" "n..." -- )  WORD COUNT 0 ARG  WORD COUNT 1 ARG
  BEGIN WORD DUP C@ WHILE  COUNT 2 ARG
    GEN{ S" : {0}{2} [ {2} {1} ] LITERAL ;" +TEMPLATE GEN-EVAL
  REPEAT DROP ;

\ INCLUDE-STR: name path -- like include_str!: read the file now, while
\ compiling; name ( -- addr u ) gives its text. Not read again at run time.
: INCLUDE-STR: ( "name" "path" -- )
  CREATE  WORD COUNT R/O OPEN-FILE IF DROP 0 , ." cannot open the file" CR EXIT THEN >R
  HOST-BUF HOST-MAX R@ READ-FILE  R> CLOSE-FILE DROP
  IF DROP 0 , ." cannot read the file" CR EXIT THEN
  DUP ,  HOST-BUF HERE @ ROT DUP ALLOT CMOVE
  DOES> ( -- addr u )  DUP CELL+ SWAP @ ;

\ BOXED" text" -- a border of asterisks, worked out while compiling: the
\ three lines are compiled as strings, with the right number of stars.
: STARS ( n -- )  0 ?DO [CHAR] * +GEN-C LOOP ;
: BOXED" ( "text<quote>" -- )  (S"-NOW) 0 ARG
  GEN{ S" ." +GEN +GEN-Q +GEN-BL 0 ARG@ NIP 4 + STARS +GEN-Q S"  CR " +GEN
  S" ." +GEN +GEN-Q S"  * {0} *" +TEMPLATE +GEN-Q S"  CR " +GEN
  S" ." +GEN +GEN-Q +GEN-BL 0 ARG@ NIP 4 + STARS +GEN-Q S"  CR" +GEN GEN-EVAL ; IMMEDIATE

\ 3 PANIC" text" -- like panic!("text"): print it, stop with exit status 3.
\ (The status comes from the stack when it runs: Forth's way.)
: PANIC" ( "text<quote>" -- )  (S"-NOW) 0 ARG
  GEN{ S" ." +GEN +GEN-Q S"  panic: {0}" +TEMPLATE +GEN-Q S"  CR HALT" +GEN GEN-EVAL ; IMMEDIATE

\ THROW needs no macro: n THROW is standard Forth (lib/core/meta.fth).

\ TRY: name try catch finally -- define name: run try; if it throws n, run
\ catch with n; then run finally, either way.
: TRY: ( "name" "try" "catch" "finally" -- )
  WORD COUNT 0 ARG  WORD COUNT 1 ARG  WORD COUNT 2 ARG  WORD COUNT 3 ARG
  GEN{ S" : {0} ['] {1} CATCH ?DUP IF {2} THEN {3} ;" +TEMPLATE GEN-EVAL ;

\ ---- The functions, and the macros in use ----------------------------------
: FACTORIAL ( n -- n! )  1 SWAP 1+ 1 ?DO I * LOOP ;
: FIB ( n -- fib )  0 1 ROT 0 ?DO SWAP OVER + LOOP DROP ;

VARIABLE A  VARIABLE B
: GCD ( a b -- g )  B ! A !
  BEGIN B @ WHILE
    DBG A DBG B
    NOTE{ a , b <- b , a mod b }
    A @ B @ MOD  B @ A !  B !
  REPEAT
  SAY" done"
  ASSERT A 6
  A @ ;

: CHECK ( n -- n*n )  SAY" checking"  DUP 0= IF 42 THROW THEN  DUP * ;
: RISKY  SAY" trying"  5 CHECK . CR  0 CHECK . CR  SAY" not reached" ;
: REPORT ( err -- )  ." caught error " . CR ;
: CLEANUP  SAY" cleanup runs either way" ;
: FAIL  3 PANIC" out of cheese" ;
TRY: ATTEMPT RISKY REPORT CLEANUP

TABLE: FACT FACTORIAL 5 10
TABLE: FIB FIB 10 30

48 18 GCD . CR
35 14 GCD . CR
FACT10 . FIB30 . CR
: GREET  BOXED" Hello, Forthlet" ;  GREET

\ See what a macro makes: EXPAND runs it dry.
EXPAND DBG A
EXPAND SAY" done"
EXPAND ASSERT A 6
EXPAND TABLE: FACT FACTORIAL 5 10
EXPAND BOXED" Hello"
EXPAND NOTE{ this makes nothing }
EXPAND TRY: ATTEMPT RISKY REPORT CLEANUP
EXPAND PANIC" out of cheese"

ATTEMPT
7 CHECK . CR
FAIL
8 CHECK . CR
