\ COMPOSE: name f g defines name, which runs f and then g.
\ == macro
: COMPOSE: ( "name" "f" "g" -- )
  WORD COUNT 0 ARG  WORD COUNT 1 ARG  WORD COUNT 2 ARG
  GEN{ S" : {0} {1} {2} ;" +TEMPLATE GEN-EVAL ;
\ == support
: SQUARE ( x -- y )  DUP * ;
\ == uses
COMPOSE: FOURTH SQUARE SQUARE
COMPOSE: EIGHTH FOURTH SQUARE
3 FOURTH . 2 EIGHTH . CR
