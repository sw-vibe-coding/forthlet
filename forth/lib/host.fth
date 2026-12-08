\ host.fth -- what Forthlet's Forth differs in from COR24 Forth.
\ Loaded after core/minimal.fth (which defines comments) and before
\ core/lowlevel.fth. sw-cor24-forth would use CELL = 3 and its own S0.

\ Bytes per cell.
: CELL   4 ;
: CELLS  CELL * ;
: CELL+  CELL + ;

\ S0 ( -- addr ) the empty data stack: SP@ when nothing is on it.
\ Captured while this file loads, when the stack is empty.
: S0  [ SP@ ] LIT [ , ] ;
