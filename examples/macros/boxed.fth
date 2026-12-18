\ BOXED" text" compiles the text in a border of asterisks: the macro counts
\ the text while compiling and writes the right number of stars.
\ == macro
: STARS ( n -- )  0 ?DO [CHAR] * +GEN-C LOOP ;
: BOXED" ( "text<quote>" -- )  (S"-NOW) 0 ARG
  GEN{ S" ." +GEN +GEN-Q +GEN-BL 0 ARG@ NIP 4 + STARS +GEN-Q S"  CR " +GEN
  S" ." +GEN +GEN-Q S"  * {0} *" +TEMPLATE +GEN-Q S"  CR " +GEN
  S" ." +GEN +GEN-Q +GEN-BL 0 ARG@ NIP 4 + STARS +GEN-Q S"  CR" +GEN GEN-EVAL ; IMMEDIATE
\ == uses
: GREET  BOXED" Hello, Forthlet" ;  GREET
