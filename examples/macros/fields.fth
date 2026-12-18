\ FIELDS: shape field ... defines an accessor per field: POINT.Y ( p -- a )
\ is the address of p's y cell. The index is counted while compiling.
\ == macro
: FIELDS: ( "shape" "field..." -- )  WORD COUNT 0 ARG  0
  BEGIN WORD DUP C@ WHILE  COUNT 1 ARG
    GEN{ S" : {0}.{1} ( p -- a ) " +TEMPLATE DUP +GEN-N S"  CELLS + ;" +GEN GEN-EVAL
    1+
  REPEAT DROP DROP ;
\ == uses
FIELDS: POINT X Y COLOR
1000 POINT.X . 1000 POINT.Y . 1000 POINT.COLOR . CR
