\ SAY" text" prints a line, like Rust's println!("text").
\ == macro
: SAY" ( "text<quote>" -- )  (S"-NOW) 0 ARG
  GEN{ S" ." +GEN +GEN-Q S"  {0}" +TEMPLATE +GEN-Q S"  CR" +GEN GEN-EVAL ; IMMEDIATE
\ == uses
: HELLO  SAY" Hello"  SAY" from a macro" ;
HELLO
