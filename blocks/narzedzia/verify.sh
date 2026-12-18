#!/bin/sh
for f in usr/bin/coremark2 usr/sbin/coretest; do [ -x "$R/$f" ] && echo "jest: /$f" || { echo "brak: /$f"; exit 1; }; done
echo "baner: $(strings "$K/vmlinux" | grep -m1 '^Linux version' | cut -c1-70)"
