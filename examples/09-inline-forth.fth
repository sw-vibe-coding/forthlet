\ The two hybrids above, lowered by hand the way steps 13-14 will lower
\ them: Tuplet's rows become Forth around your Forth, and each {slot}
\ becomes a fetch of that slot.
\
\ SumSquares: forth ⟦ {i} DUP * ⟧ sits in the loop; {i} is the loop index.
: SUMSQUARES ( n -- s )
  DUP 0< IF ." error: precondition failed: n is not negative" CR DROP 0 EXIT THEN
  0 SWAP 1+ 1 ?DO
    I DUP *              \ forth ⟦ {i} DUP * ⟧
  + LOOP ;               \ ❪+❫⟶ adds it into s
3 SUMSQUARES .  10 SUMSQUARES .  CR

\ Collatz: the gen block's two lines are one step; {n} is the slot n.
VARIABLE N
: COLLATZ ( n -- steps )
  N !  N @ 1 < IF ." error: precondition failed: n > 0" CR 0 EXIT THEN
  0 BEGIN N @ 1 <> WHILE
    N @ 2 MOD IF N @ 3 * 1+      \ "{n} 2 MOD IF {n} 3 * 1+"
    ELSE N @ 2/ THEN             \ "ELSE {n} 2/ THEN"
    N !                          \ n ⟵ gen do ... end
    1+                           \ 1 ❪+❫⟶ counts the step
  REPEAT ;
27 COLLATZ .  6 COLLATZ .  1 COLLATZ .  CR
0 COLLATZ .
