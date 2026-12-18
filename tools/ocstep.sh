#!/bin/sh
# ocstep.sh <MHz> : jeden krok surowego przeglądu OC (krok 25), wynik w jednej linii + log.
# Ustawia zegar przez mr80x-oc, puszcza coremark2 (2 wątki), wypisuje wynik. Limit 58 s.
M=$1; LD=${OCLOG:-/home/claude/mr80x-exp/logs/ocsweep-1208}; mkdir -p $LD; L=$LD/sweep.txt
SSHO="-o BatchMode=yes -o ConnectTimeout=4 -o ServerAliveInterval=3 -o ServerAliveCountMax=3 -o UserKnownHostsFile=/dev/null -o StrictHostKeyChecking=no -o LogLevel=ERROR"
out=$(timeout 58 ssh $SSHO root@192.168.1.120 "${OCCMD:-mr80x-oc} set $M; coremark2 2>&1; echo temp_po=\$(cat /sys/class/thermal/thermal_zone*/temp | sort -n | tail -1)" 2>&1); rc=$?
echo "$out" > $LD/raw-$M.txt
set_line=$(echo "$out" | grep -m1 -E "ustawione|nie udalo")
ips=$(echo "$out" | awk -F: '/Iterations\/Sec/{gsub(/ /,"",$2); print $2}')
tt=$(echo "$out" | awk -F: '/Total time \(secs\)/{gsub(/ /,"",$2); print $2}')
val=$(echo "$out" | grep -q "Correct operation validated" && echo validated || echo BRAK_WALIDACJI)
tp=$(echo "$out" | sed -n 's/^temp_po=//p'); tp=$(( ${tp:-0} / 1000 ))
line="$(date +%T) $M MHz | $set_line | CoreMark $ips | ${tt}s | $val | temp po ${tp}C | rc=$rc"
echo "$line" | tee -a $L
