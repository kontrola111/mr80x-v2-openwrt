#!/bin/sh
c=.config
p=$(grep -c '^CONFIG_PACKAGE_perf=y' $c); d=$(grep -c '^CONFIG_KERNEL_DEBUG_FS=y' $c); k=$(grep -c '^CONFIG_KERNEL_KALLSYMS=y' $c)
echo "perf=y: $p, DEBUG_FS=y: $d, KALLSYMS=y: $k (oczekiwane 0/0/0)"
[ -e "$R/usr/bin/perf" ] && { echo "FAIL perf w rootfs"; exit 1; }
[ "$p" = 0 ] && [ "$d" = 0 ] && [ "$k" = 0 ]
