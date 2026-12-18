#!/bin/sh
a=$(grep -c 'opp-1800000000' "$DTBS"); b=$(grep -c 'opp-1896000000' "$DTBS"); c=$(grep -c 'opp-1992000000' "$DTBS"); t=$(grep -c 'turbo-mode;' "$DTBS")
echo "OPP 1800/1896/1992: $a/$b/$c (oczekiwane po 1), turbo-mode razem: $t (oczekiwane 10)"
[ "$a" = 1 ] && [ "$b" = 1 ] && [ "$c" = 1 ] && [ "$t" = 10 ]
