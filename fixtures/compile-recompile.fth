\ Recompiling a verb repoints its registry entry: calls through the
\ registry run the new code. (Run from the repository root.)
FLT examples/power.flt TUPLET
S" Power(2, 3)" TUPLET
FLT fixtures/power-twice.flt TUPLET
S" Power(2, 3)" TUPLET
DEPTH .
