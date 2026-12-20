\ APL of any rank. apl.fth (Forth) adds rank-n arrays and the structural
\ verbs; apl.flt (above) adds the operators as Tuplet macros: Reduce!,
\ Scan!, Each!, Zip!, Outer!, Inner!, Axis! and the trains, plus the
\ APL glyph aliases. After this, at the prompt, try
\   V[ 2 3 4 ] 24 ⍳ ⍴ ⎕       3 ⍳ 3 ⍳ ∘.= ⎕       Glider 8 Life
INCLUDE tuplet.fth
INCLUDE apl.fth
FLT tuplet/apl.flt TUPLET
CR ." iota and reshape:" CR
V[ 2 3 ] 6 ⍳ ⍴ DUP ⎕ ⍉ ⎕
." reduce along each axis:" CR
V[ 2 3 ] 6 ⍳ ⍴ DUP +⌿ ⎕ +/ ⎕
." minus reduce and plus scan:" CR
3 ⍳ -/ .  CR  5 ⍳ +\ ⎕
." outer and inner products:" CR
4 ⍳ 4 ⍳ ∘.× ⎕
V[ 2 3 ] 6 ⍳ ⍴ V[ 3 2 ] 6 ⍳ ⍴ +.× ⎕
." rotate the last axis, then the first:" CR
V[ 3 3 ] 9 ⍳ ⍴ DUP 1 SWAP ⌽ ⎕ 1 SWAP ⊖ ⎕
." grade, compress, membership:" CR
V[ 3 1 4 1 5 9 2 6 ] ⍋ ⎕
V[ 1 0 1 1 0 ] 5 ⍳ Compress ⎕
V[ 1 2 3 4 5 ] V[ 2 4 ] ∊ ⎕
." trains: Mean is a fork of Sum, divide and Tally:" CR
10 ⍳ Mean .  CR
." Life, as rotations and sums of a boolean board:" CR
Glider 2 Life
