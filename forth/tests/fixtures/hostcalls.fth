\ Host calls (lib/core/hostcalls.fth): with no --allow, each is refused
\ with ior 2 and a message naming the flag; RUN gives status -1.
S" https://example.com" HTTP-GET . TYPE CR
S" ." DIR . TYPE CR
S" HOME" GETENV . TYPE CR
S" ls" RUN . TYPE CR
\ LINES counts newlines; (STATUS) reads RUN's status line.
S" a" LINES .
120 HOST-BUF C! 10 HOST-BUF 1+ C! 121 HOST-BUF 2 + C! 10 HOST-BUF 3 + C!
HOST-BUF 4 LINES . HOST-BUF 3 LINES . CR
\ A reply "-12<newline>out" gives -12 and the text after the line.
45 HOST-BUF C! 49 HOST-BUF 1+ C! 50 HOST-BUF 2 + C! 10 HOST-BUF 3 + C!
111 HOST-BUF 4 + C! 117 HOST-BUF 5 + C! 116 HOST-BUF 6 + C!
HOST-BUF 7 (STATUS) . TYPE CR
\ No such service.
S" x" S" frob" (HOST) . TYPE CR
