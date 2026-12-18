#!/bin/sh
c=$K/.config; ok=0
for o in SOFTLOCKUP_DETECTOR HARDLOCKUP_DETECTOR HARDLOCKUP_DETECTOR_BUDDY DETECT_HUNG_TASK WQ_WATCHDOG; do
	grep -q "^CONFIG_$o=y" $c && echo "jadro $o=y" || { echo "brak CONFIG_$o"; ok=1; }
done
m=$(find $R/lib/modules -name ath11k.ko | head -1)
grep -aq __ath11k_dbg "$m" && echo "ath11k z ATH11K_DEBUG" || { echo "ath11k bez ATH11K_DEBUG"; ok=1; }
[ -x $R/usr/sbin/mr80x-debug ] && [ -f $R/etc/sysctl.d/95-debug-zwis.conf ] && echo "nakladka OK" || { echo "brak nakladki"; ok=1; }
[ $ok = 0 ]
