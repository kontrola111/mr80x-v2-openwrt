#!/bin/bash
# dplog.sh <sekundy> <plik>: co 10 s pamięć + liczniki ath11k (soc_dp_stats) + IRQ + vmstat (tylko odczyt).
# Wiersz: czas_VM klucz=wartość ... (surowe liczniki narastające; delty liczy analiza).
T=${1:-600}; OUT=${2:-/dev/stdout}
SSHO="-o BatchMode=yes -o ConnectTimeout=4 -o ServerAliveInterval=3 -o ServerAliveCountMax=3 -o UserKnownHostsFile=/dev/null -o StrictHostKeyChecking=no -o LogLevel=ERROR"
timeout $((T+10)) ssh $SSHO root@192.168.1.120 "D=\$(ls -d /sys/kernel/debug/ath11k/*/ | head -1); n=0; while [ \$n -lt $((T/10)) ]; do
 awk '/^MemFree/{printf \"free=%s \",\$2}' /proc/meminfo
 awk '/^pgalloc_dma |^pgfree |^nr_free_pages |^nr_slab_unreclaimable |^nr_dirtied /{printf \"%s=%s \",\$1,\$2}' /proc/vmstat
 awk 'NR>1 && \$NF ~ /^(eth1|ce[0-9]|wbm2host|rxdma2host|reo2host|ppdu-end)/{printf \"%s=%s \",\$NF,\$2+\$3}' /proc/interrupts
 awk -F: '/^(FCS|Decrypt|MPDU len|BA dup|Frame OOR|Desc addr zero|Overflow|Frame SN equal SSN|err ring pkts|Invalid RBM)/{k=\$1; gsub(/ /,\"_\",k); gsub(/ /,\"\",\$2); printf \"%s=%s \",k,\$2}' \$D/soc_dp_stats
 for i in phy0-ap0 eth1; do [ -d /sys/class/net/\$i ] && printf \"%s_rx=%s %s_tx=%s \" \$i \$(cat /sys/class/net/\$i/statistics/rx_packets) \$i \$(cat /sys/class/net/\$i/statistics/tx_packets); done
 printf 'sta=%s\n' \$(iw dev phy0-ap0 station dump 2>/dev/null | grep -c Station)
 n=\$((n+1)); sleep 10; done" | while IFS= read -r l; do echo "$(date +%T) $l"; done >> $OUT
