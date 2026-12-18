#!/bin/sh
a=$(grep -c 'opp-1608000000' "$DTBS"); b=$(grep -c 'opp-1704000000' "$DTBS"); t=$(grep -c 'turbo-mode;' "$DTBS")
echo "OPP 1608: $a, OPP 1704: $b (oczekiwane po 1), turbo-mode razem: $t (oczekiwane >= 7)"
[ "$a" = 1 ] && [ "$b" = 1 ] && [ "$t" -ge 7 ]
