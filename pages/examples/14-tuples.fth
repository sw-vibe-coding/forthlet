\ Tuples (examples/vectors.flt): aːcoord₂ is the slots a.x and a.y, so a
\ signature is a stack effect with names. V+ by field, and V+forth with
\ the hand-written body ROT + >R + R>, give the same results.
INCLUDE tuplet.fth
FLT tuplet/vectors.flt TUPLET
: V+F ( x1 y1 x2 y2 -- x3 y3 )  ROT + >R + R> ;
1 2 10 20 V+F . .
S" V+(1, 2, 10, 20)" TUPLET
\ ÷₂ is /MOD: q , r ⟵ a ÷₂ b names its two outputs.
S" DivMod₂(100, 7)" TUPLET
\ The Forth they lower to.
FLT tuplet/vectors.flt LOWER-FLT
\ The checks name the verb: a tuple variable is two cells where V+ needs
\ four, and a body leaves three cells where its signature says two.
FLT tuplet/vectors-wrong.flt TUPLET
