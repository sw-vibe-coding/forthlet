\ registry.fth -- Forthlet's registry: every minted name is a real Forth
\ word, made by CREATE ... DOES>, whose body records its shape.
\
\ Loaded after forthlet.fth on the new Forth (it needs CREATE/DOES>,
\ ." and TYPE; sw-cor24-forth gets it with the COR24 retrofit).
\
\ An entry's body:
\   +0c  kind      R-PRIM R-VERB R-VAR R-TVAR
\   +1c  in        how many inputs (the mapping's left tuple)
\   +2c  out       how many outputs (its right tuple, or a variable's cells)
\   +3c  xt        what a verb or primitive runs (0 for variables)
\   +4c  strings   address of the strings below
\   +5c  value     `out` cells: a variable's or tuple variable's contents
\   then counted strings: name, host word, type, then the in slot names
\   and the out slot names, in order.
\
\ Executing the entry runs it: a verb or primitive executes its xt on the
\ stack, so `2 10 Power .` works from plain Forth; a variable pushes the
\ address of its value cells.

: R-PRIM 1 ;  : R-VERB 2 ;  : R-VAR 3 ;  : R-TVAR 4 ;

\ Every entry's body, in minting order (for .REGISTRY).
VARIABLE #REG  0 #REG !
VARIABLE REGTAB  255 CELLS ALLOT
: REG ( i -- body )  CELLS REGTAB + @ ;

: R.KIND ( body -- kind ) @ ;
: R.IN ( body -- n ) CELL+ @ ;
: R.OUT ( body -- n ) 2 CELLS + @ ;
: R.XT ( body -- xt ) 3 CELLS + @ ;
: R.STRINGS ( body -- a ) 4 CELLS + @ ;
: R.VALUE ( body -- a ) 5 CELLS + ;

\ $NEXT ( a -- a' ) skip one counted string.
: $NEXT  DUP C@ + 1+ ;
\ $TYPE ( a -- ) print a counted string.
: $TYPE  DUP 1+ SWAP C@ TYPE ;
\ The strings of an entry.
: R.NAME ( body -- a ) R.STRINGS ;
: R.HOST ( body -- a ) R.NAME $NEXT ;
: R.TYPE ( body -- a ) R.HOST $NEXT ;
: R.SLOTS ( body -- a ) R.TYPE $NEXT ;

\ $, ( addr u -- ) lay down a counted string (from source text: step 11).
: $,  DUP C, 0 ?DO DUP I + C@ C, LOOP DROP ;
\ $" ( "text<quote>" -- ) lay down a counted string from the input.
: $"  HERE @ 0 C,
  BEGIN KEY DUP 34 = 0= IF C, 0 ELSE DROP -1 THEN UNTIL
  HERE @ OVER - 1- SWAP C! ;

\ REG-RUN ( body -- ... ) what executing an entry does.
: REG-RUN
  DUP R.KIND DUP R-PRIM = SWAP R-VERB = OR IF R.XT EXECUTE ELSE R.VALUE THEN ;

\ MINT ( xt kind in out "name" -- ) make an entry. Its strings follow:
\ the name again, host word, type, slot names ($" ... or $,).
: MINT
  CREATE
  HERE @ #REG @ CELLS REGTAB + !  #REG @ 1+ #REG !
  >R SWAP , , R@ , ,          \ kind in out xt
  HERE @ CELL+ R@ CELLS + ,   \ strings start after the value cells
  R> 0 ?DO 0 , LOOP
  DOES> REG-RUN ;

\ REG' ( "name" -- body | 0 ) find an entry by its minted name.
: REG'
  WORD COUNT                  ( a u )
  #REG @ 0 ?DO
    I REG R.NAME COUNT 2OVER S= IF 2DROP I REG UNLOOP EXIT THEN
  LOOP
  2DROP 0 ;

\ ---- Views -----------------------------------------------------------
: .RKIND ( kind -- )
  DUP R-PRIM = IF DROP ." PRIM" EXIT THEN
  DUP R-VERB = IF DROP ." VERB" EXIT THEN
  DUP R-VAR = IF DROP ." VAR" EXIT THEN
  DROP ." TVAR" ;

\ .ENTRY ( body -- ) one line of the registry table:
\   PREG name KIND in out HOST host
: .ENTRY
  ." PREG " DUP R.NAME $TYPE SPACE DUP R.KIND .RKIND SPACE
  DUP R.IN . DUP R.OUT . ." HOST " R.HOST $TYPE CR ;

\ .REGISTRY ( -- ) every entry, in minting order.
: .REGISTRY  #REG @ 0 ?DO I REG .ENTRY LOOP ;

\ .PRIMREG ( body -- ) a primitive's bridge: PREG name in out PRIM host
: .PRIMREG
  ." PREG " DUP R.NAME $TYPE SPACE DUP R.IN . DUP R.OUT .
  DUP R.KIND .RKIND SPACE R.HOST $TYPE CR ;

\ Power as a verb: ( n e -- p ). PWR prints; this returns, with PWR's
\ precondition (e must be positive): otherwise its error, and 0.
: POWER-VERB ( n e -- p )  DUP 1 < IF DROP DROP PE 0 ELSE POW THEN ;

\ ---- The core table ------------------------------------------------------
\ Until the mint parser (step 11) mints from .flt source, the core names
\ are minted here, from data.
' PMUL R-PRIM 2 1 MINT *       $" *" $" *" $" Z" $" a" $" b" $" c"
' POWER-VERB R-VERB 2 1 MINT Power   $" Power" $" PWR" $" Z" $" n" $" e" $" p"
0      R-VAR  0 1 MINT var     $" var" $" CELL" $" Z" $" var"
0      R-TVAR 0 2 MINT coord2  $" coord2" $" TUPLE" $" " $" x" $" y"
