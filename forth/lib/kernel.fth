\ kernel.fth -- Forthlet's kernel, as target source for lib/xcomp.fth.
\ scripts/build-kernel.sh cross-compiles it into lib/kernel.img, which
\ the forthlet command boots from (then it loads lib/boot.fth).
\
\ The primitives are Rust (crates/forthlet-vm/src/prims.rs); PRIM: gives
\ each a header. INTERPRET and QUIT are Forth here; the stage-A kernel
\ that builds this image has them as hand-assembled threaded code.

\ ---- Primitives ----
PRIM: EXIT      PRIM: LIT       PRIM: BRANCH    PRIM: 0BRANCH
PRIM: EXECUTE
PRIM: +         PRIM: -         PRIM: *         PRIM: /MOD
PRIM: AND       PRIM: OR        PRIM: XOR       PRIM: NAND      PRIM: <
PRIM: DROP      PRIM: DUP       PRIM: SWAP      PRIM: OVER
PRIM: >R        PRIM: R>        PRIM: R@
PRIM: @         PRIM: !         PRIM: C@        PRIM: C!
PRIM: SP@       PRIM: SP!       PRIM: RP@       PRIM: RP!
PRIM: HERE      PRIM: LATEST    PRIM: STATE     PRIM: BASE
PRIM: ,         PRIM: C,        PRIM: ALLOT
PRIM: [ IMMEDIATE
PRIM: ]
PRIM: FIND      PRIM: WORD      PRIM: CREATE    PRIM: :
PRIM: ; IMMEDIATE
PRIM: ,DOCOL    PRIM: IMMEDIATE PRIM: NUMBER    PRIM: EOL!
PRIM: ['] IMMEDIATE
PRIM: (DO)      PRIM: (?DO)     PRIM: (LOOP)    PRIM: I         PRIM: UNLOOP
PRIM: EMIT      PRIM: KEY       PRIM: TYPE      PRIM: .         PRIM: BYE
PRIM: INCLUDE
PRIM: OPEN-FILE PRIM: CREATE-FILE PRIM: READ-FILE PRIM: WRITE-FILE
PRIM: CLOSE-FILE PRIM: SAVE-IMAGE
PRIM: (PRIM)    PRIM: (UNDEFINED) PRIM: (OK)
PRIM: LSHIFT    PRIM: RSHIFT    PRIM: (EVALUATE)
PRIM: (ABORT)
PRIM: HOST
PRIM: HALT

\ ---- The outer interpreter ----
\ INTERPRET ( -- ) interpret or compile each token of the line.
: INTERPRET
  BEGIN WORD DUP C@ WHILE
    FIND DUP IF                       ( xt flag )
      STATE @ IF
        1 - IF , ELSE EXECUTE THEN    \ compile unless IMMEDIATE (flag 1)
      ELSE
        DROP EXECUTE
      THEN
    ELSE
      DROP DUP NUMBER IF DROP (UNDEFINED) THEN   ( c-addr n )
      SWAP DROP
      STATE @ IF ['] LIT , , THEN
    THEN
  REPEAT
  DROP ;

\ QUIT ( -- ) interpret lines for ever. A fault resets the stacks and
\ comes back here (the VM does that).
: QUIT  BEGIN INTERPRET (OK) AGAIN ;
