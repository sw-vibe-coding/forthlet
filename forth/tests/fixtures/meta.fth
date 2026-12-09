\ meta.fth words: EVALUATE, POSTPONE, LITERAL, CHAR, DEFER/IS, MOVE,
\ S" while interpreting, and the code-generation kit.
S" 1 2 + ." EVALUATE 99 . CR
: E  S" 3 4 * ." EVALUATE ;  E 7 . CR
: SQ DUP * ;  : SQ, POSTPONE SQ ; IMMEDIATE  : Q 5 SQ, ;  Q . CR
: K [ 6 7 * ] LITERAL ;  K .  CHAR A .  : CB [CHAR] B ;  CB . CR
DEFER D  D  ' SQ IS D  9 D . CR
CREATE B1 8 ALLOT  S" abcdef" B1 SWAP CMOVE  B1 B1 2 + 4 MOVE  B1 6 TYPE CR
S" ADD3" 0 ARG  S" 3" 1 ARG  GEN{ S" : {0} {1} + ;" +TEMPLATE GEN-EVAL  4 ADD3 . CR
GEN{ -305 +GEN-N +GEN-BL +GEN-Q S" x" +GEN +GEN-Q }GEN TYPE CR
1 SHOW-GEN !  GEN{ S" 5 SQ ." +GEN GEN-EVAL  0 SHOW-GEN ! CR
