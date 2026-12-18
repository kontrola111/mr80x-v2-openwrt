#!/bin/sh
n=$(grep -c 'pause;' "$DTBS"); echo "pause: $n (oczekiwane 2)"; [ "$n" = 2 ]
