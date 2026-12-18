#!/usr/bin/env python3
"""Restart routera przez UART (mostek uart-bridge.py), zatrzymanie U-Boot i start obrazu z TFTP.

  uart-tftpboot.py <plik.itb> [--no-reboot] [--size BAJTY]
--no-reboot: router już stoi w U-Boot (prompt IPQ5018#) albo restartuje go ktoś inny.
Wymaga serwera TFTP na PC właściciela (192.168.1.100) z tym plikiem.
"""
import os, socket, sys, time

HOST = os.environ.get("UART_HOST", "192.168.1.100")
PORT = int(os.environ.get("UART_PORT", "7000"))
args = [a for a in sys.argv[1:] if not a.startswith("--")]
img = args[0]
size = None
if "--size" in sys.argv:
    size = sys.argv[sys.argv.index("--size") + 1]
    args = [a for a in args if a != size]
no_reboot = "--no-reboot" in sys.argv

s = socket.create_connection((HOST, PORT), timeout=5)
s.settimeout(0.05)
buf = bytearray()


def pump(sec, until=None, spam=None):
    end = time.time() + sec
    while time.time() < end:
        try:
            d = s.recv(4096)
            if d:
                buf.extend(d)
                sys.stdout.write(d.decode("utf-8", "replace"))
                sys.stdout.flush()
        except socket.timeout:
            pass
        if spam:
            s.sendall(spam)
        if until and until in buf[-4000:]:
            return True
    return False


def send(line):
    s.sendall(line.encode() + b"\r")


if not no_reboot:
    # Konsola OpenWrt bywa uspiona: kilka Enterow, az pojawi sie prompt "#".
    for _ in range(3):
        s.sendall(b"\r")
        if pump(1, until=b"#"):
            break
    send("reboot")
if no_reboot:
    s.sendall(b"\r")
    if not pump(10, until=b"IPQ5018#"):
        sys.exit("\n[tftpboot] brak promptu U-Boot (IPQ5018#)")
else:
    # Spacje tylko do napisu autoboot: dalsze zapychaja bufor linii U-Boot
    # (brak echa). Potem U-Boot inicjuje switch nawet ~2 min, zanim da prompt.
    print("\n[tftpboot] czekam na U-Boot i zatrzymuje autoboot...", flush=True)
    if not pump(90, until=b"stop autoboot", spam=b" "):
        sys.exit("\n[tftpboot] nie bylo napisu autoboot")
    pump(1.5, spam=b" ")
    s.sendall(b"\x03")
    if not pump(240, until=b"IPQ5018#"):
        sys.exit("\n[tftpboot] NIE zlapalem promptu U-Boot (IPQ5018#)")
    pump(1)
    s.sendall(b"\x03")
pump(1)
cmd = ("setenv ipaddr 192.168.1.111; setenv serverip 192.168.1.100; "
       f"tftpboot 0x44000000 {img}")
pump(5)  # porty switcha potrzebuja kilku sekund na link po inicjalizacji
for attempt in range(1, 4):
    if attempt > 1:
        pump(5)
    buf.clear()
    send(cmd)
    pump(120, until=b"IPQ5018#")
    ok = b"Bytes transferred" in buf and (size is None or f"= {size} ".encode() in buf)
    print(f"\n[tftpboot] proba {attempt}: {'OK' if ok else 'BLAD transferu'}", flush=True)
    if ok:
        break
else:
    sys.exit("[tftpboot] TFTP nie dziala (serwer TFTP na PC wlaczony? plik w katalogu TFTP?)")
buf.clear()
send("bootm 0x44000000")
if pump(30, until=b"Starting kernel"):
    pump(40, until=b"Please press Enter")
    print("\n[tftpboot] jadro wystartowalo", flush=True)
else:
    sys.exit("\n[tftpboot] bootm nie wystartowal jadra")
