#!/bin/sh
a=$(grep -c 'phy-mode = "2500base-x"' "$DTBS"); b=$(grep -c 'speed = <0x9c4>' "$DTBS")
echo "trunk: 2500base-x $a, speed 2500 $b (oczekiwane >= 2 / 2)"
[ "$a" -ge 2 ] && [ "$b" = 2 ]
