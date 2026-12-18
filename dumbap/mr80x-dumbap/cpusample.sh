#!/bin/bash
# cpusample.sh <sekundy> <plik>: obciążenie każdego rdzenia routera co 2 s (tylko odczyt /proc/stat przez SSH).
# Kolumny: czas, cpu0 busy%, cpu0 softirq%, cpu1 busy%, cpu1 softirq%.
T=${1:-300}; OUT=${2:-/dev/stdout}
SSHO="-o BatchMode=yes -o ConnectTimeout=4 -o ServerAliveInterval=3 -o ServerAliveCountMax=3 -o UserKnownHostsFile=/dev/null -o StrictHostKeyChecking=no -o LogLevel=ERROR"
timeout $((T+10)) ssh $SSHO root@192.168.1.120 "n=0; while [ \$n -lt $((T/2)) ]; do grep '^cpu[01] ' /proc/stat | tr '\n' ' '; echo; n=\$((n+1)); sleep 2; done" |
awk -v OFS='\t' 'BEGIN{print "czas","cpu0%","cpu0_sirq%","cpu1%","cpu1_sirq%"}
{ # cpuN user nice system idle iowait irq softirq steal
  for (c=0;c<2;c++){o=c*11; tot=0; for(i=2;i<=9;i++) tot+=$(o+i); idle=$(o+5)+$(o+6); si=$(o+8)
    if (pt[c]) { dt=tot-pt[c]; b[c]=dt?100*(dt-(idle-pi[c]))/dt:0; s[c]=dt?100*(si-ps[c])/dt:0 }
    pt[c]=tot; pi[c]=idle; ps[c]=si }
  if (NR>1) { cmd="date +%T"; cmd|getline t; close(cmd); printf "%s\t%.0f\t%.0f\t%.0f\t%.0f\n", t,b[0],s[0],b[1],s[1]; fflush() } }' > $OUT
