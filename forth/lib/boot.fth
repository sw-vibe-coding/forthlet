INCLUDE core/minimal.fth
\ boot.fth -- load Forthlet's Forth in layers. Comments work only after
\ core/minimal.fth, so the first line above has none.
\
\ core/*.fth come from sw-cor24-forth's forth-in-forth layers, with
\ cell-size assumptions moved into host.fth (see forth/PROVENANCE.md).
INCLUDE host.fth
INCLUDE core/lowlevel.fth
INCLUDE core/midlevel.fth
INCLUDE core/highlevel.fth
INCLUDE core/strings.fth
INCLUDE core/files.fth
INCLUDE core/defining.fth
INCLUDE core/meta.fth
INCLUDE core/tuples.fth
INCLUDE core/hostcalls.fth
