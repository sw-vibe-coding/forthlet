\ Minted names are Forth words: a verb runs on the stack, a variable
\ pushes the address of its cells; REG' finds an entry (0: none).
2 10 Power .
6 7 * .
5 var ! var @ .
3 coord2 ! 4 coord2 CELL+ ! coord2 @ . coord2 CELL+ @ .
REG' nosuch .
REG' Power R.IN . REG' Power R.OUT .
DEPTH .
