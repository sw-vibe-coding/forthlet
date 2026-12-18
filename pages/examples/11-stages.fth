\ One macro call, stage by stage (docs/macros.md, "Stages"):
\   (1) Source     the Fold! calls you write              .flt block above
\   (2) Expanded   each call replaced by 2D Forthlet      .flt block above
\   (3) Lowered    the Forth that 2D code becomes         EXPAND, below
\   (4) Compiled   the threaded code in the dictionary    SEE, below
\ (1) is in the editor: Ctrl-Enter mints Fold! and expands its calls,
\ and (2) is what the expander makes (at the prompt, Expand! Fold! Cube
\ ⟦ DUP DUP * * + ⟧ 0 shows one call). (3) and (4) come from the Forth below.

\ How Fold! lowers: name, an operator or inline Forth between the
\ bracket glyphs, then the starting value. The element pushed for each
\ step, x, becomes the fetch OVER I CELLS + @; inline Forth is copied
\ as it is.
: FOLD: ( "name" "op | [[ forth ... ]]" "init" -- )
  WORD COUNT 0 ARG
  WORD COUNT 2DUP S" ⟦" S= IF
    2DROP GEN{ BEGIN WORD COUNT 2DUP S" ⟧" S= 0= WHILE #GEN @ IF +GEN-BL THEN +GEN REPEAT 2DROP
    }GEN 1 ARG
  ELSE 1 ARG THEN
  WORD COUNT 2 ARG
  GEN{ S" : {0} ( a n -- r ) {2} SWAP 0 ?DO OVER I CELLS + @ {1} LOOP SWAP DROP ;" +TEMPLATE
  GEN-EVAL ;

." (3) Lowered: the Forth each expanded definition becomes" CR
EXPAND FOLD: TOTAL + 0
EXPAND FOLD: SQUARES ⟦ DUP * + ⟧ 0
FOLD: TOTAL + 0
FOLD: SQUARES ⟦ DUP * + ⟧ 0
CR ." (4) Compiled: the threaded code in the dictionary" CR
SEE TOTAL
SEE SQUARES
CR ." Run:" CR
CREATE XS 3 , 1 , 4 , 1 , 5 ,
XS 5 TOTAL .  XS 5 SQUARES .  CR
