#!/bin/bash
# Stability soak run from the VM: router clocked to MHZ, iperf3 -P4 in both
# directions at once (router terminates the traffic), status every minute.
# Usage: tools/soak.sh [MHz=1392] [minutes=60]
# The router must have iperf3 and mr80x-oc (nssmax has both).
R=root@192.168.1.111
MHZ=${1:-1392}
MIN=${2:-60}
B=/home/claude/mr80x-exp/tools/iperf3-vm/root
I=$B/usr/bin/iperf3
export LD_LIBRARY_PATH=$B/usr/lib/x86_64-linux-gnu
S="ssh -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o ConnectTimeout=5 -o LogLevel=ERROR"
L=/home/claude/mr80x-exp/logs/soak-$MHZ-$(date +%m%d-%H%M)
mkdir -p "$L"
T=$((MIN * 60))

$S $R "killall iperf3 2>/dev/null; iperf3 -s -D -p 5301; iperf3 -s -D -p 5302; mr80x-oc set $MHZ" 2>&1 | tee "$L/start.txt"
grep -q "ustawione $MHZ" "$L/start.txt" || { echo "zegar nie ustawiony, koniec"; exit 1; }

$I -c 192.168.1.111 -p 5301 -P4 -t $T -i 60 > "$L/router-rx.txt" 2>&1 &
$I -c 192.168.1.111 -p 5302 -P4 -R -t $T -i 60 > "$L/router-tx.txt" 2>&1 &

end=$(( $(date +%s) + T ))
miss=0
while [ "$(date +%s)" -lt "$end" ]; do
	sleep 60
	o=$(timeout 15 $S $R 'set -- $(cat /proc/loadavg); echo "up=$(cut -d" " -f1 /proc/uptime)s f=$(cat /sys/devices/system/cpu/cpu0/cpufreq/scaling_cur_freq) temp=$(($(cat /sys/class/thermal/thermal_zone*/temp | sort -n | tail -1)/1000))C load=$1"' 2>/dev/null)
	if [ -n "$o" ]; then miss=0; else miss=$((miss + 1)); o="BRAK ODPOWIEDZI ($miss)"; fi
	echo "$(date +%T) $o" | tee -a "$L/mon.txt"
	[ $miss -ge 3 ] && { echo "router nie odpowiada 3 min: zawieszenie albo restart" | tee -a "$L/mon.txt"; break; }
done
wait
for f in router-rx router-tx; do echo "$f: $(grep -E 'SUM.*(sender|receiver)' "$L/$f.txt" | tail -1)"; done | tee "$L/wynik.txt"
timeout 20 $S $R 'mr80x-oc off; killall iperf3; dmesg | grep -i -E "oops|panic|bug|error|fail|watchdog|stall" | tail -20; uptime' 2>&1 | tee -a "$L/wynik.txt"
echo "logi: $L"
