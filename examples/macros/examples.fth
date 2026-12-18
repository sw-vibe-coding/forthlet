\ EXAMPLES: verb in out in out ... defines verb.EXAMPLES, one check per
\ pair, and runs it: a table of examples becomes tests.
\ == macro
: EXAMPLES: ( "verb" "in" "out" ... -- )  WORD COUNT 0 ARG
  GEN{ S" : {0}.EXAMPLES " +TEMPLATE
  BEGIN WORD DUP C@ WHILE  COUNT 1 ARG  WORD COUNT 2 ARG
    S" {1} {0} {2} = IF ." +TEMPLATE +GEN-Q S"  ok: {0}({1}) = {2}" +TEMPLATE +GEN-Q
    S"  ELSE ." +GEN +GEN-Q S"  FAIL: {0}({1}) is not {2}" +TEMPLATE +GEN-Q S"  THEN CR " +GEN
  REPEAT DROP
  S" ;" +GEN GEN-EVAL
  GEN{ S" {0}.EXAMPLES" +TEMPLATE GEN-EVAL ;
\ == support
: SQUARE ( x -- y )  DUP * ;
\ == uses
EXAMPLES: SQUARE 3 9 4 16 -2 4 5 24
