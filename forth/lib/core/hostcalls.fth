\ hostcalls.fth -- the web, directories, commands and the environment,
\ answered by the host (docs/host-calls.md). One primitive,
\   HOST ( req u buf max -- n ior )
\ sends a request line (service, a blank, the argument); the host copies
\ its reply into buf and gives an ior: 0 worked, 1 failed (the reply is
\ the message), 2 not allowed (forthlet --allow net,fs,exec,env), 3 no
\ such service on this host, 4 the reply was cut to the buffer.
\ Each word's reply sits in HOST-BUF until the next host call.
65536 CONSTANT HOST-MAX
CREATE HOST-BUF HOST-MAX ALLOT
CREATE HREQ 1024 ALLOT  VARIABLE #HREQ
: HREQ+ ( addr u -- )  1024 #HREQ @ - MIN DUP >R HREQ #HREQ @ + SWAP CMOVE R> #HREQ +! ;
\ (HOST) ( arg u service u -- addr u ior ) ask the host: "service arg".
: (HOST)
  0 #HREQ !  HREQ+ S"  " HREQ+ HREQ+
  HREQ #HREQ @ HOST-BUF HOST-MAX HOST  HOST-BUF -ROT ;

\ HTTP-GET ( url u -- addr u ior ) the body of a web page.
: HTTP-GET  S" net.get" (HOST) ;
\ DIR ( path u -- addr u ior ) the names, sorted, one per line;
\ directories end in /.
: DIR  S" fs.dir" (HOST) ;
\ GETENV ( name u -- addr u ior ) an environment variable.
: GETENV  S" env.get" (HOST) ;

\ RUN ( cmd u -- addr u status ) run a command line through the shell:
\ its output (stdout, then stderr) and exit status; -1 and the message
\ if the host refused or has no processes. The host's reply starts with
\ the status on a line of its own.
: (SKIP) ( addr u -- addr+1 u-1 )  1- SWAP 1+ SWAP ;
: (DIGIT?) ( addr u -- addr u f )  DUP IF OVER C@ DUP 47 > SWAP 58 < AND ELSE 0 THEN ;
: (STATUS) ( addr u -- addr' u' status )
  DUP IF OVER C@ 45 = ELSE 0 THEN DUP >R IF (SKIP) THEN
  0 >R BEGIN (DIGIT?) WHILE OVER C@ 48 - R> 10 * + >R (SKIP) REPEAT
  DUP IF (SKIP) THEN  R> R> IF NEGATE THEN ;
: RUN  S" proc.run" (HOST) IF -1 ELSE (STATUS) THEN ;

\ LINES ( addr u -- n ) how many newlines a text holds.
: LINES  0 -ROT 0 ?DO DUP I + C@ 10 = IF SWAP 1+ SWAP THEN LOOP DROP ;
