#!/bin/bash
# memlog.sh <sekundy> <plik>: pamięć routera co 5 s (tylko odczyt przez SSH).
# Kolumny: czas VM, MemFree kB, MemAvailable kB, Anon kB, Slab kB, VmallocUsed kB, pcp kB (strony na listach per-CPU, NIE wliczane do MemFree), stacje, wlan rx, wlan tx, eth1 rx, eth1 tx.
T=${1:-600}; OUT=${2:-/dev/stdout}
SSHO="-o BatchMode=yes -o ConnectTimeout=4 -o ServerAliveInterval=3 -o ServerAliveCountMax=3 -o UserKnownHostsFile=/dev/null -o StrictHostKeyChecking=no -o LogLevel=ERROR"
echo -e "czas\tfree\tavail\tanon\tslab\tvmalloc\tpcp\tsta\twlrx\twltx\tethrx\tethtx" > $OUT
timeout $((T+10)) ssh $SSHO root@192.168.1.120 "n=0; while [ \$n -lt $((T/5)) ]; do
 m=\$(awk '/^MemFree|^MemAvailable|^Slab|^AnonPages|^VmallocUsed/{printf \"%s \", \$2}' /proc/meminfo; awk '/^ +count:/{c+=\$2} END{printf \"%d \", c*4}' /proc/zoneinfo)
 s=\$(iw dev phy0-ap0 station dump 2>/dev/null | grep -c Station)
 w=\$(cat /sys/class/net/phy0-ap0/statistics/rx_packets /sys/class/net/phy0-ap0/statistics/tx_packets 2>/dev/null | tr '\n' ' ')
 [ -z \"\$w\" ] && w='- - '
 e=\$(cat /sys/class/net/eth1/statistics/rx_packets /sys/class/net/eth1/statistics/tx_packets | tr '\n' ' ')
 echo \"\$m \$s \$w \$e\"; n=\$((n+1)); sleep 5; done" | while read a b c d e f k g h i j; do
  printf "%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n" "$(date +%T)" $a $b $c $d $e $f $k $g $h $i $j; done >> $OUT
