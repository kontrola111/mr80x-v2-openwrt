#!/bin/bash
# Śledzenie routera podczas testu Wi-Fi (z VM): logread -f przez SSH, konsola UART
# przez mostek (mr80x-exp/tools/uart-client.py), heartbeat co 3 s i strażnik .53
# (zgoda właściciela 2026-12-08: przy resecie do NAND przenieść .53 -> .120, w RAM).
# Wynik: $D/events.txt (ważne zdarzenia), $D/logread.txt, $D/uart.txt, $D/hb.txt.
D=${1:-/home/claude/openwrt/mr80x-dumbap/logs/wifiwatch-$(date +%m%d-%H%M)}
mkdir -p "$D"; echo "$D" > /tmp/claude-1000/-home-claude-openwrt/a5561204-7f93-5b2a-b558-0ca8705a7570/scratchpad/wifiwatch.dir
MAC=08:8a:f1:xx:xx:xx
# Obraz w RAM generuje nowy klucz dropbear przy każdym starcie: SSH tylko na .120
# bez sprawdzania klucza; strażnik .53 działa przez UART (pewność, że to router).
SSHO="-o BatchMode=yes -o ConnectTimeout=4 -o ServerAliveInterval=2 -o ServerAliveCountMax=3 -o UserKnownHostsFile=/dev/null -o StrictHostKeyChecking=no -o LogLevel=ERROR"
U=/home/claude/mr80x-exp/tools/uart-client.py
ev() { echo "[$(date +%T)] $*" >> "$D/events.txt"; }
PAT='AP-STA-|AP-ENABLED|AP-DISABLED|ath11k|q6|remoteproc|wcss|WARN|[Ee]rror|[Ff]ail|[Oo]ops|panic|Unable to|Call trace|watchdog|stall|lockup|oom|Out of memory|U-Boot|Starting kernel|Linux version'

# 1) logread -f (reconnect)
( while true; do
	ssh $SSHO root@192.168.1.120 'logread -f' 2>&1 | while IFS= read -r l; do
		echo "[$(date +%T)] $l" >> "$D/logread.txt"
		echo "$l" | grep -qE "$PAT" && ev "LOG: $l"
	done
	sleep 3
  done ) &
# 2) konsola UART (mostek na PC)
( python3 /home/claude/mr80x-exp/tools/uart-client.py log "$D/uart.txt" ) &
( tail -n0 -F "$D/uart.txt" 2>/dev/null | while IFS= read -r l; do
	echo "$l" | grep -qE "$PAT" && ev "UART: $l"
  done ) &
# 3) heartbeat + strażnik .53
down=0; last_up=0; n=0
while true; do
	if ping -c1 -W1 192.168.1.120 >/dev/null 2>&1; then
		if [ $down -ge 3 ]; then
			up=$(ssh $SSHO root@192.168.1.120 'cut -d. -f1 /proc/uptime' 2>/dev/null)
			ev "ROUTER WROCIL na .120 (uptime ${up:-?} s) po ~$((down*3)) s"
		fi
		down=0
	else
		down=$((down+1))
		[ $down -eq 3 ] && ev "ROUTER NIE ODPOWIADA na .120 (od ~9 s)"
		if [ $down -ge 3 ]; then
			ping -c1 -W1 192.168.1.53 >/dev/null 2>&1
			if ip neigh show 192.168.1.53 | grep -qi "$MAC"; then
				ev "STRAZNIK: router zajal .53 (DNS)! przenosze na .120"
				python3 $U send "" 2 >/dev/null 2>&1
				if python3 $U send "uci set network.fallback.ipaddr='192.168.1.120'; uci commit network; service network restart" 3 >/dev/null 2>&1; then
					ev "STRAZNIK: komenda wyslana przez UART"
				else
					ev "STRAZNIK: UART niedostepny!"
				fi
				sleep 20
			fi
		fi
	fi
	n=$((n+1))
	if [ $((n % 20)) -eq 0 ] && [ $down -eq 0 ]; then
		s=$(ssh $SSHO root@192.168.1.120 'echo "up=$(cut -d. -f1 /proc/uptime)s mem=$(awk "/MemAvailable/{print \$2}" /proc/meminfo)kB load=$(cut -d" " -f1 /proc/loadavg) sta=$(iw dev 2>/dev/null | grep -c "type AP" ) klienci=$(for i in $(iw dev | awk "/Interface/{print \$2}"); do iw dev $i station dump; done 2>/dev/null | grep -c ^Station)"' 2>/dev/null)
		echo "[$(date +%T)] ${s:-brak odpowiedzi ssh}" >> "$D/hb.txt"
		[ $((n % 100)) -eq 0 ] && ev "STAN: ${s:-brak odpowiedzi ssh}"
	fi
	sleep 3
done
