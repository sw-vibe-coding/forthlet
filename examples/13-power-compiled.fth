\ Power, compiled from its 2D source by Forth itself. The Tuplet front
\ end (the lexer, registry, 2D parser and compiler, all Forth) loads
\ into this Forth; STAGES shows power.flt (above) as it goes from source
\ to the Forth it lowers to, to the compiled code in the dictionary.
INCLUDE tuplet.fth
FLT tuplet/power.flt STAGES

\ Calls go through the registry, which checks the arity:
S" Power(2, 10)" TUPLET
S" Power(3, 4)" TUPLET
S" Power(5, 0)" TUPLET
S" Power(2)" TUPLET
S" Powr(2, 8)" TUPLET
\ The compiled verb is an ordinary Forth word too:
2 16 Power .  CR
