\ DBG name prints a VARIABLE's name and value, like Rust's dbg!(name).
\ == macro
: DBG ( "name" -- )  WORD COUNT 0 ARG
  GEN{ S" ." +GEN +GEN-Q S"  {0} = " +TEMPLATE +GEN-Q S"  {0} @ . CR" +TEMPLATE GEN-EVAL ; IMMEDIATE
\ == uses
VARIABLE A  VARIABLE B
: GCD ( a b -- g )  B ! A !
  BEGIN B @ WHILE
    DBG A DBG B
    A @ B @ MOD  B @ A !  B !
  REPEAT  A @ ;
48 18 GCD . CR
