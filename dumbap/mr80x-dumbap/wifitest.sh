#!/bin/bash
# Pomiar przepustowości mostu kabel <-> Wi-Fi na dumb AP (uruchamiany z VM buildu).
# Ścieżka: VM .44 (iperf3 -c) -> switch -> MR80X LAN -> Wi-Fi -> PC (iperf3 -s).
# Użycie: mr80x-dumbap/wifitest.sh <IP PC po Wi-Fi> "<tryby>" [MHz=1008]
#   tryby: irqb (irqbalance), steer (IRQ domyślnie + packet steering),
#          reczne (Wi-Fi IRQ -> CPU1, eth1 -> CPU0), reczne+steer
# Kierunki: "do PC" = AP nadaje po Wi-Fi (download klienta),
#           "z PC"  = AP odbiera po Wi-Fi (upload klienta, iperf3 -R).
# Zmienia tylko stan w RAM routera (initramfs). Logi: mr80x-dumbap/logs/wifi-*.
PC=${1:?IP PC}; MODES=${2:-"irqb steer reczne"}; MHZ=${3:-1008}
R=root@192.168.1.120
KH=/tmp/claude-1000/-home-claude-openwrt/a5561204-7f93-5b2a-b558-0ca8705a7570/scratchpad/kh-mr80x
S="ssh -o BatchMode=yes -o ConnectTimeout=5 -o UserKnownHostsFile=$KH -o LogLevel=ERROR $R"
B=/home/claude/mr80x-exp/tools/iperf3-vm/root
I=$B/usr/bin/iperf3; export LD_LIBRARY_PATH=$B/usr/lib/x86_64-linux-gnu
L=/home/claude/openwrt/mr80x-dumbap/logs/wifi-$(date +%m%d-%H%M); mkdir -p "$L"
T=${T:-10}

WIFI_IRQ='grep -E "ce[0-9]|wbm2host|reo2|rxdma2host|host2rxdma|ppdu-end" /proc/interrupts | cut -d: -f1'
setmode() {
	case "$1" in
	irqb)   $S "uci set network.globals.packet_steering=0; /etc/init.d/packet_steering restart >/dev/null 2>&1
	            for q in /sys/class/net/*/queues/rx-*/rps_cpus; do echo 0 > \$q; done
	            service irqbalance start; sleep 15" ;;
	steer)  $S "service irqbalance stop; for n in \$(grep -E 'eth1|ce[0-9]|wbm2host|reo2|rxdma2host|host2rxdma|ppdu-end' /proc/interrupts | cut -d: -f1); do echo 3 > /proc/irq/\$n/smp_affinity 2>/dev/null; done
	            uci set network.globals.packet_steering=1; /etc/init.d/packet_steering restart >/dev/null 2>&1; sleep 2" ;;
	reczne|reczne+steer)
	        $S "service irqbalance stop; for n in \$($WIFI_IRQ); do echo 2 > /proc/irq/\$n/smp_affinity 2>/dev/null; done
	            n=\$(grep eth1 /proc/interrupts | cut -d: -f1); echo 1 > /proc/irq/\$n/smp_affinity"
	        if [ "$1" = reczne+steer ]; then st=1; else st=0; fi
	        $S "uci set network.globals.packet_steering=$st; /etc/init.d/packet_steering restart >/dev/null 2>&1
	            [ $st = 0 ] && for q in /sys/class/net/*/queues/rx-*/rps_cpus; do echo 0 > \$q; done; sleep 2" ;;
	esac
	if [ "$MHZ" = 1008 ]; then $S "mr80x-oc off >/dev/null 2>&1"; else $S "mr80x-oc set $MHZ >/dev/null 2>&1"; fi
}
snap() { $S "awk '/^cpu[01] /{print \$1, \$2+\$3, \$4, \$6+\$7+\$8, \$5}' /proc/stat"; }
delta() { awk 'NR==FNR{u[$1]=$2; s[$1]=$3; q[$1]=$4; i[$1]=$5; next}
	{du=$2-u[$1]; ds=$3-s[$1]; dq=$4-q[$1]; di=$5-i[$1]; t=du+ds+dq+di; if(t<1)t=1;
	 printf " %s %3d%% (pakiety %2d%%) |", toupper($1), 100*(t-di)/t, 100*dq/t}' "$1" "$2"; }

{
echo "# wifitest $(date '+%F %T') PC=$PC MHz=$MHZ T=${T}s"
$S 'echo "frame_mode=$(cat /sys/module/ath11k/parameters/frame_mode)"; iw dev phy0-ap0 info | grep channel'
for m in $MODES; do
	setmode "$m"
	echo "== $m @ $($S 'cat /sys/devices/system/cpu/cpu0/cpufreq/scaling_cur_freq' | sed 's/000$//') MHz"
	$S 'for n in $(grep -E "eth1|ce2|reo2host-destination-ring1|wbm2host-tx-completions-ring1" /proc/interrupts | cut -d: -f1); do printf "irq%s=%s " $n $(cat /proc/irq/$n/smp_affinity); done; printf "rps_eth1=%s\n" $(cat /sys/class/net/eth1/queues/rx-0/rps_cpus)'
	for a in "-P1" "-P1 -R" "-P4" "-P4 -R"; do
		snap > "$L/a"; j=$($I -c "$PC" -t $T -O 2 -J --connect-timeout 3000 $a 2>&1); snap > "$L/b"
		echo "$j" > "$L/$m-${a// /}.json"
		r=$(echo "$j" | python3 -c 'import json,sys
try: print("%.0f" % (json.load(sys.stdin)["end"]["sum_received"]["bits_per_second"]/1e6))
except Exception: print("BLAD")')
		case "$a" in *-R*) k="z PC";; *) k="do PC";; esac
		printf "  %-6s %-3s %5s Mbit/s |" "$k" "${a%% *}" "$r"; delta "$L/a" "$L/b"; echo
	done
	$S 'iw dev phy0-ap0 station dump | grep -E "signal:|tx bitrate|rx bitrate" | sed "s/^\s*/  /"; echo "  MemAvailable $(awk "/MemAvailable/{print \$2}" /proc/meminfo) kB, temp $(($(cat /sys/class/thermal/thermal_zone0/temp)/1000)) C"'
done
} 2>&1 | tee "$L/wynik.txt"
