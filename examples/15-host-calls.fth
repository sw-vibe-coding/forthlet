\ Host calls: the web, directories, commands and files from Tuplet
\ (docs/host-calls.md). The four sources are listed above; pick them in
\ the 2D editor to read them. Text in Tuplet is a tuple of two cells, the
\ Forth ( addr u ) pair, and a string in a call row splices in as both.
\ The forthlet CLI answers the host words (HTTP-GET, DIR, RUN) when you
\ grant them: forthlet --allow net,fs,exec. This page has no host calls
\ yet, so each one says so and the verbs give -1 (refused):
INCLUDE tuplet.fth
FLT tuplet/host-run.flt TUPLET
FLT tuplet/host-fetch.flt TUPLET
\ Files work here: they stay in the page's session.
FLT tuplet/host-files.flt TUPLET
