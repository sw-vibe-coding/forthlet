\ Ten million additions. The VM runs in a Web Worker in short slices,
\ so the page stays responsive; press Stop to interrupt it.
: COUNT-UP ( n -- n )  0 SWAP 0 ?DO 1+ LOOP ;
10000000 COUNT-UP .
