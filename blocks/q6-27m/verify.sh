#!/bin/sh
q=$(grep -A3 'wcss@4b000000' "$DTBS" | grep -o 'reg = <[^>]*>' | head -1); echo "q6_region: $q (oczekiwane 0x1b00000)"
echo "$q" | grep -q 0x1b00000
