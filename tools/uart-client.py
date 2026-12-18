#!/usr/bin/env python3
"""VM side of uart-bridge.py (konsola UART routera przez PC właściciela).

  uart-client.py log <plik>              ciągły zapis konsoli (z czasem), auto-reconnect
  uart-client.py send "<komenda>" [s=3]  wyślij linię, pokaż odpowiedź przez s sekund
  uart-client.py peek [s=3]              tylko czytaj przez s sekund
Host/port: zmienne UART_HOST (192.168.1.100) i UART_PORT (7000).
"""
import datetime, os, socket, sys, time

HOST = os.environ.get("UART_HOST", "192.168.1.100")
PORT = int(os.environ.get("UART_PORT", "7000"))


def connect():
    s = socket.create_connection((HOST, PORT), timeout=5)
    s.settimeout(0.5)
    # Keepalive: martwe polaczenie (np. PC uspiony, mostek uruchomiony od nowa)
    # zglasza blad po ok. 25 s, a "log" laczy sie wtedy ponownie.
    s.setsockopt(socket.SOL_SOCKET, socket.SO_KEEPALIVE, 1)
    s.setsockopt(socket.IPPROTO_TCP, socket.TCP_KEEPIDLE, 10)
    s.setsockopt(socket.IPPROTO_TCP, socket.TCP_KEEPINTVL, 5)
    s.setsockopt(socket.IPPROTO_TCP, socket.TCP_KEEPCNT, 3)
    return s


def read_for(s, sec):
    end, buf = time.time() + sec, bytearray()
    while time.time() < end:
        try:
            d = s.recv(4096)
            if not d:
                break
            buf += d
        except socket.timeout:
            pass
    return buf.decode("utf-8", "replace")


cmd = sys.argv[1] if len(sys.argv) > 1 else "peek"
if cmd == "log":
    path = sys.argv[2]
    start = True
    while True:
        try:
            s = connect()
            with open(path, "a") as f:
                f.write(f"\n[{datetime.datetime.now():%H:%M:%S}] [client] polaczono\n")
            while True:
                try:
                    d = s.recv(4096)
                except socket.timeout:
                    continue
                if not d:
                    raise OSError("rozlaczono")
                out = []
                for ch in d.decode("utf-8", "replace"):
                    if start:
                        out.append(f"[{datetime.datetime.now():%H:%M:%S}] ")
                        start = False
                    out.append(ch)
                    if ch == "\n":
                        start = True
                with open(path, "a") as f:
                    f.write("".join(out))
        except OSError as e:
            with open(path, "a") as f:
                f.write(f"\n[{datetime.datetime.now():%H:%M:%S}] [client] {e}, ponawiam za 5 s\n")
            time.sleep(5)
elif cmd == "send":
    text, sec = sys.argv[2], float(sys.argv[3]) if len(sys.argv) > 3 else 3
    s = connect()
    # Konsola OpenWrt po starcie czeka na Enter ("Please press Enter to activate
    # this console"), a bywa, że trzeba kilku: budzimy ją, zanim wyślemy komendę.
    for _ in range(3):
        s.sendall(b"\r")
        if "#" in read_for(s, 0.7):
            break
    s.sendall(text.encode() + b"\r")
    print(read_for(s, sec))
else:
    s = connect()
    print(read_for(s, float(sys.argv[2]) if len(sys.argv) > 2 else 3))
