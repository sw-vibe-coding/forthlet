\ stack words from lowlevel.fth and .S / DEPTH from highlevel.fth
1 2 3 .S CR
ROT .S CR
-ROT .S CR
DROP DROP DROP DEPTH . CR
10 20 30 2 PICK . 1 PICK . 0 PICK . CR
DROP DROP DROP
1 2 3 4 3 ROLL .S CR
DROP DROP DROP DROP
5 6 NIP . 7 8 TUCK .S CR
