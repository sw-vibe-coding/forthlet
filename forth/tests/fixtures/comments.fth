\ a backslash comment
1 ( a paren comment ) 2 + . CR
: T ( n -- n ) \ a comment inside a definition
  1+ ;
4 T . CR
