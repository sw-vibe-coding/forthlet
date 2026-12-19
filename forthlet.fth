\ forthlet.fth -- Forthlet's Forth core: the modules in src/, in load order.
\ The new Forth reads them through INCLUDE: src/*.fth is embedded as
\ tuplet/*.fth (forth/crates/forthlet-embedded/build.rs), so this works
\ from the CLI, the browser and the desktop app, from any directory.
\ sw-cor24-forth has no INCLUDE: scripts/forth-host.sh (forth_core) reads
\ the INCLUDE lines below and sends those src/ files instead. Keep this
\ file, and every module it loads, ASCII, and to the words both hosts
\ have (host/cor24.fth adds what COR24 lacks, such as .").
\ After it: src/registry.fth, src/parser.fth, src/compiler.fth and
\ src/macros.fth (new Forth only; lib/tuplet.fth loads them all).
INCLUDE tuplet/tokens.fth
INCLUDE tuplet/lexer.fth
INCLUDE tuplet/traces.fth
INCLUDE tuplet/runtime.fth
INCLUDE tuplet/repl.fth
