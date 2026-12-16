\ examples/vectors.flt next to the hand-written Forth: the same results.
INCLUDE tuplet.fth
FLT examples/vectors.flt TUPLET
: V+F ( x1 y1 x2 y2 -- x3 y3 )  ROT + >R + R> ;
1 2 10 20 V+F . .  1 2 10 20 V+ . .  1 2 10 20 V+forth . .
-5 7 3 -2 V+F . .  -5 7 3 -2 V+ . .
10 20 1 2 Vsub . .
17 5 DivMod2 . .  17 5 /MOD SWAP . .
DEPTH .
BYE
