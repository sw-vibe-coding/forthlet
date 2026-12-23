\ tuplet.fth -- load the Tuplet front end (Forthlet's 2D language) into
\ Forthlet's Forth: the lexer (forthlet.fth), the registry, the 2D parser,
\ the compiler, the macros and the checker. The files live at the
\ repository root and are embedded as lib/tuplet/ (crates/forthlet-embedded/build.rs).
INCLUDE tuplet/host.fth
INCLUDE tuplet/forthlet.fth
INCLUDE tuplet/registry.fth
INCLUDE tuplet/parser.fth
INCLUDE tuplet/compiler.fth
INCLUDE tuplet/macros.fth
INCLUDE tuplet/checker.fth
