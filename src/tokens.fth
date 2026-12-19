\ tokens.fth -- character classes, token kinds, glyph codes and the token
\ buffer: what the lexer (src/lexer.fth) writes and the parser reads.
\ Shared with sw-cor24-forth (FORTHLET_HOST=cor24), so ASCII only and only
\ words its kernel has (no ROT, RECURSE, 2DUP, S"). Its \ comment ends at
\ any byte whose low 7 bits are a newline, so glyphs are named here, never
\ written.

\ ---- Character classes ---------------------------------------------------
: ALP ( c -- f ) DUP 65 < IF DROP 0 ELSE DUP 91 < IF DROP -1 ELSE DUP 97 < IF DROP 0 ELSE 123 < THEN THEN THEN ;
: DIG ( c -- f ) DUP 48 < IF DROP 0 ELSE 58 < THEN ;
: QM ( c -- f ) 63 = ;
\ IDCH ( c -- f ) a letter, digit, ? or ! (an identifier's ASCII bytes).
: IDCH ( c -- f ) DUP ALP OVER DIG OR OVER QM OR SWAP 33 = OR ;
\ CONT? ( c -- f ) a UTF-8 continuation byte (10xxxxxx).
: CONT? ( c -- f ) 192 AND 128 = ;

\ ---- Token kinds ----------------------------------------------------------
: K-ID ( -- k ) 1 ;  : K-NUM ( -- k ) 2 ;  : K-MINT ( -- k ) 3 ;  : K-PUNCT ( -- k ) 4 ;
: K-LA ( -- k ) 5 ;  : K-RA ( -- k ) 6 ;  : K-ERR ( -- k ) 7 ;  : K-INT ( -- k ) 8 ;
\ Glyph kinds: tuple brackets, the mapping arrow, the typed colon, the
\ rail (top, middle, bottom), operator brackets, and operator glyphs.
: K-OPEN ( -- k ) 9 ;  : K-CLOSE ( -- k ) 10 ;  : K-MAP ( -- k ) 11 ;  : K-COLON ( -- k ) 12 ;
: K-RTOP ( -- k ) 13 ;  : K-RAIL ( -- k ) 14 ;  : K-RBOT ( -- k ) 15 ;
: K-OPL ( -- k ) 16 ;  : K-OPR ( -- k ) 17 ;  : K-OP ( -- k ) 18 ;
\ Raw text: inline Forth between U+27E6 and U+27E7 (or [[ and ]]), and a
\ quoted line ("" is one quote). The token covers the brackets or quotes.
: K-FORTH ( -- k ) 19 ;  : K-STR ( -- k ) 20 ;
\ Macros (docs/macros.md): the quote corners, K-QL U+231C (top-left,
\ opens a quote), K-QBR U+231F (bottom-right, closes it) and K-QR U+231D
\ (top-right, lexed only to report it); and K-ELL, the ellipsis U+2026
\ after a slot type (a sequence: xs:Z...).
: K-QL ( -- k ) 21 ;  : K-QR ( -- k ) 22 ;  : K-ELL ( -- k ) 23 ;  : K-QBR ( -- k ) 24 ;

\ ---- Glyph codes ----------------------------------------------------------
\ A three-byte glyph (lead byte 226, E2) is known by its last two bytes as
\ one number, 256 * byte2 + byte3 (G3 in src/lexer.fth).
226 CONSTANT GLYPH-LEAD
38570 CONSTANT G-MINT        \ U+25AA black small square: the mint anchor
33956 CONSTANT G-INT         \ U+2124 double-struck Z: the integer type
36507 CONSTANT G-OPEN        \ U+239B left paren upper hook: tuple open
36512 CONSTANT G-CLOSE       \ U+23A0 right paren lower hook: tuple close
38016 CONSTANT G-SHAFT       \ U+2500 box light horizontal: arrow shaft
32931 CONSTANT G-HEAD        \ U+2023 triangular bullet: arrow head
38317 CONSTANT G-RTOP        \ U+256D arc down and right: rail top
38026 CONSTANT G-RAIL        \ U+250A light quadruple dash vertical: rail
38320 CONSTANT G-RBOT        \ U+2570 arc up and right: rail bottom
40362 CONSTANT G-OPL         \ U+276A medium flattened left paren: op open
40363 CONSTANT G-OPR         \ U+276B medium flattened right paren: op close
40885 CONSTANT G-LA          \ U+27F5 long leftwards arrow
40886 CONSTANT G-RA          \ U+27F6 long rightwards arrow
40870 CONSTANT G-FORTH       \ U+27E6 white square bracket left: inline Forth
40871 CONSTANT G-FORTH-END   \ U+27E7 white square bracket right
35996 CONSTANT G-QL          \ U+231C top left corner: quote open
35997 CONSTANT G-QR          \ U+231D top right corner: reported only
35999 CONSTANT G-QBR         \ U+231F bottom right corner: quote close
32934 CONSTANT G-ELL         \ U+2026 horizontal ellipsis: a sequence slot
34962 CONSTANT G-MINUS       \ U+2212 minus sign
35236 CONSTANT G-LE          \ U+2264 less-than or equal to
35237 CONSTANT G-GE          \ U+2265 greater-than or equal to
35232 CONSTANT G-NE          \ U+2260 not equal to
32933 CONSTANT G-RANGE       \ U+2025 two dot leader: a range
35492 CONSTANT G-TRUE        \ U+22A4 down tack: true
35493 CONSTANT G-FALSE       \ U+22A5 up tack: false
33408 CONSTANT G-SUB0        \ U+2080 subscript zero (to U+2089, nine)
33410 CONSTANT G-SUB2        \ U+2082 subscript two (squared, after a times sign)

\ ---- Token records -------------------------------------------------------
\ kind, start, len, row, col (row and col from 1; col in characters, not
\ bytes, so 2D layout lines up).
: TREC ( -- n ) 5 CELLS ;
VARIABLE TOKS 2000 TREC * ALLOT
VARIABLE #TOK
: TOK ( i -- rec ) TREC * TOKS + ;
: T.KIND ( rec -- kind ) @ ;
: T.START ( rec -- a ) CELL+ @ ;
: T.LEN ( rec -- n ) 2 CELLS + @ ;
: T.ROW ( rec -- row ) 3 CELLS + @ ;
: T.COL ( rec -- col ) 4 CELLS + @ ;
