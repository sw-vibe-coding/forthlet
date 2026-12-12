\ More definitions in Power's 2D style (shown above), compiled from their
\ 2D sources by the Forth front end, in this page: loop counters
\ (loop i over 1‥n), choices (iff … otherwise), loop while, parallel
\ assignment (a , b ⟵ b , a ❪mod❫ b), absolute value |…| and ⊤ ⊥.
INCLUDE tuplet.fth
FLT tuplet/factorial.flt TUPLET
FLT tuplet/triangle.flt TUPLET
FLT tuplet/clamp.flt TUPLET
FLT tuplet/abs.flt TUPLET
FLT tuplet/gcd.flt TUPLET
FLT tuplet/near.flt TUPLET
S" Factorial(5)" TUPLET
S" Factorial(0)" TUPLET
S" Triangle(10)" TUPLET
S" Clamp(15, 0, 10)" TUPLET
S" Clamp(-3, 0, 10)" TUPLET
S" Clamp(7, 0, 10)" TUPLET
S" Abs(-9)" TUPLET
S" Abs(9)" TUPLET
S" Gcd(48, 36)" TUPLET
S" Gcd(17, 5)" TUPLET
S" Near(100, 102, 5)" TUPLET
S" Near(100, 120, 5)" TUPLET
S" Factorial(-1)" TUPLET
\ The Forth that Gcd's rail lowers to: a while loop and a parallel assignment.
FLT tuplet/gcd.flt LOWER-FLT
