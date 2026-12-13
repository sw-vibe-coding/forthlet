\ The two hybrids above, compiled from their 2D sources in this page.
\ Tuplet owns the rows; the Forth between ⟦ ⟧ or in a gen block is
\ copied in, each {slot} filled with that slot, and checked: a term must
\ leave one cell, a block on the right of ⟵ one per target.
INCLUDE tuplet.fth
FLT tuplet/sum-squares.flt TUPLET
FLT tuplet/collatz.flt TUPLET
S" SumSquares(3)" TUPLET
S" SumSquares(10)" TUPLET
S" Collatz(27)" TUPLET
S" Collatz(6)" TUPLET
S" Collatz(0)" TUPLET
\ More forms (examples/inline-forth.flt): a whole body in Forth, with
\ the stack ( ins -- outs ); prim/forth "*" is the one-word case; a gen
\ block alone on a row writes slots with {x!}; host blocks pick one.
FLT tuplet/inline-forth.flt TUPLET
S" Square(12)" TUPLET
S" DivMod(17, 5)" TUPLET
S" Mul(6, 7)" TUPLET
S" Order(9, 4)" TUPLET
\ The Forth that Collatz becomes: the gen block in its loop.
FLT tuplet/collatz.flt LOWER-FLT
\ A fragment that leaves the wrong stack stops, naming the verb and the place:
FLT tuplet/inline-forth-wrong.flt TUPLET
S" Twice(5)" TUPLET
