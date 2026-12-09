\ host/cor24.fth -- what Forthlet's Forth sources need from sw-cor24-forth
\ (FORTHLET_HOST=cor24), loaded before forthlet.fth. COR24 cells are 3
\ bytes. The asm kernel (forth.s) has no S" or file words: keep
\ forthlet.fth to the words both hosts share, or add them here.
: CELL ( -- n )  3 ;
: CELLS ( n -- n*3 )  CELL * ;
: CELL+ ( a -- a+3 )  CELL + ;
