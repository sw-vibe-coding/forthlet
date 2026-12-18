\ ASSERT name n checks a VARIABLE, like assert_eq!(name, n), but reports and carries on.
\ == macro
: ASSERT ( "name" "n" -- )  WORD COUNT 0 ARG  WORD COUNT 1 ARG
  GEN{ S" {0} @ {1} <> IF ." +TEMPLATE +GEN-Q S"  assert failed: {0} is not {1}" +TEMPLATE
  +GEN-Q S"  CR THEN" +GEN GEN-EVAL ; IMMEDIATE
\ == uses
VARIABLE A
: TWICE ( a -- b )  DUP + A !  ASSERT A 6  A @ ;
3 TWICE . CR
4 TWICE . CR
