#!/bin/sh
# Per-core load during router-terminated iperf3 (busybox: no paste).
# Usage on the router: sh coretest.sh <iperf server IP> "<MHz list>"   e.g. 192.168.1.100 "1008 1392"
SRV=${1:-192.168.1.100}; FREQS=${2:-"1008 1392"}
snap(){ awk '/^cpu[01] /{print $1, $2+$3, $4, $6+$7+$8, $5}' /proc/stat; }   # cpu usr sys irq+soft idle
delta(){ awk 'NR==FNR{u[$1]=$2; s[$1]=$3; q[$1]=$4; i[$1]=$5; next}
  {du=$2-u[$1]; ds=$3-s[$1]; dq=$4-q[$1]; di=$5-i[$1]; t=du+ds+dq+di; if(t<1)t=1;
   printf " %s %3d%% (prog %2d, jadro %2d, pakiety %2d) |", toupper($1), 100*(t-di)/t, 100*du/t, 100*ds/t, 100*dq/t}' /tmp/s.a /tmp/s.b; }
run(){ for a in "-P1" "-P1 -R" "-P4" "-P4 -R"; do
  snap > /tmp/s.a
  r=$(iperf3 -c $SRV -t 8 -O 1 --connect-timeout 3000 $a 2>&1 | grep receiver | tail -1 | awk '{for(i=1;i<=NF;i++) if($i ~ /bits\/sec/) print $(i-1)}')
  snap > /tmp/s.b
  case "$a" in *-R*) k="PC->router";; *) k="router->PC";; esac
  printf "  %-10s %-3s %5s Mbit/s |" "$k" "${a%% *}" "${r:-BLAD}"; delta; echo; done; }
fork_irq(){ for n in $(grep -E 'nss|eth0' /proc/interrupts | cut -d: -f1); do echo 1 > /proc/irq/$n/smp_affinity 2>/dev/null; done
  n=$(grep nss_queue1 /proc/interrupts | cut -d: -f1 | tr -d ' '); [ -n "$n" ] && echo 2 > /proc/irq/$n/smp_affinity; }
steer(){ uci set network.globals.packet_steering=$1; uci commit network; /etc/init.d/packet_steering restart >/dev/null 2>&1
  [ "$1" = 0 ] && for q in /sys/class/net/*/queues/rx-*/rps_cpus; do echo 0 > $q 2>/dev/null; done; }
clk(){ if [ "$1" = 1008 ]; then mr80x-oc off >/dev/null 2>&1; else mr80x-oc set $1 >/dev/null 2>&1; fi; echo " -- $1 MHz"; }
steer 0; service irqbalance start; sleep 20
echo "== A: irqbalance, bez steering"; for f in $FREQS; do clk $f; run; done
service irqbalance stop; sleep 1; fork_irq
echo "== B: bez irqbalance (rozklad z forka), bez steering"; for f in $FREQS; do clk $f; run; done
steer 1; sleep 2
echo "== C: rozklad z forka + packet steering"; for f in $FREQS; do clk $f; run; done
mr80x-oc off >/dev/null 2>&1; echo "koniec, temp $(($(cat /sys/class/thermal/thermal_zone0/temp)/1000)) C"
