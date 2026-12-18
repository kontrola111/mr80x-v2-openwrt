#!/usr/bin/env python3
"""MR80X UART bridge (Windows PC <-> router console <-> VM buildu).

Opens the router's serial port and:
  * prints everything from the router in this window (you still see the console),
  * lets you type in this window (keystrokes go to the router),
  * appends everything to a log file with timestamps,
  * serves the same console over TCP to ONE allowed IP (the build VM),
    so Claude can read it and type commands.

Usage (PowerShell, after closing the MobaXterm serial session):
  python -m pip install pyserial
  python uart-bridge.py COM3                # defaults: 115200, TCP 7000, VM 192.168.1.44
  python uart-bridge.py COM3 --port 7000 --allow 192.168.1.44
Stop: Ctrl+] in this window (or close it). Ctrl+C and arrow keys go to the router.
"""
import argparse, datetime, os, socket, sys, threading, time

try:
    import serial  # pyserial
except ImportError:
    sys.exit("Brak pyserial: python -m pip install pyserial")

ap = argparse.ArgumentParser()
ap.add_argument("com", help="port szeregowy, np. COM3")
ap.add_argument("--baud", type=int, default=115200)
ap.add_argument("--port", type=int, default=7000, help="port TCP dla VM")
ap.add_argument("--allow", default="192.168.1.44", help="jedyny adres IP, ktory moze sie polaczyc")
ap.add_argument("--log", default=None, help="plik logu (domyslnie obok skryptu)")
a = ap.parse_args()

logname = a.log or os.path.join(os.path.dirname(os.path.abspath(__file__)),
                                "uart-" + datetime.datetime.now().strftime("%Y%m%d-%H%M%S") + ".log")
ser = serial.Serial(a.com, a.baud, timeout=0.1)
lock = threading.Lock()
clients = []
logf = open(logname, "ab", buffering=0)
at_line_start = [True]


def log(data: bytes):
    out = bytearray()
    for b in data:
        if at_line_start[0]:
            out += datetime.datetime.now().strftime("[%H:%M:%S] ").encode()
            at_line_start[0] = False
        out.append(b)
        if b == 0x0A:
            at_line_start[0] = True
    logf.write(bytes(out))


def from_router():
    while True:
        try:
            data = ser.read(4096)
        except Exception as e:
            print(f"\n[bridge] blad portu szeregowego: {e}", flush=True)
            time.sleep(1)
            continue
        if not data:
            continue
        sys.stdout.write(data.decode("utf-8", "replace"))
        sys.stdout.flush()
        log(data)
        with lock:
            for c in list(clients):
                try:
                    c.sendall(data)
                except OSError:
                    clients.remove(c)


def client_loop(c, addr):
    print(f"\n[bridge] polaczono: {addr[0]}", flush=True)
    try:
        while True:
            d = c.recv(4096)
            if not d:
                break
            ser.write(d)
    except OSError:
        pass
    with lock:
        if c in clients:
            clients.remove(c)
    c.close()
    print(f"\n[bridge] rozlaczono: {addr[0]}", flush=True)


def server():
    s = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
    s.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    s.bind(("0.0.0.0", a.port))
    s.listen(2)
    while True:
        c, addr = s.accept()
        if addr[0] != a.allow:
            print(f"\n[bridge] ODRZUCONO polaczenie z {addr[0]}", flush=True)
            c.close()
            continue
        c.setsockopt(socket.IPPROTO_TCP, socket.TCP_NODELAY, 1)
        with lock:
            clients.append(c)
        threading.Thread(target=client_loop, args=(c, addr), daemon=True).start()


threading.Thread(target=from_router, daemon=True).start()
threading.Thread(target=server, daemon=True).start()
print(f"[bridge] {a.com} @ {a.baud}, TCP {a.port} tylko dla {a.allow}, log: {logname}", flush=True)
print("[bridge] pisz normalnie; Ctrl+C idzie do routera, Ctrl+] konczy mostek", flush=True)

import signal
# W konsoli Windows Ctrl+C przychodzi jako SIGINT, a nie jako znak: przekazujemy go do routera.
signal.signal(signal.SIGINT, lambda *_: ser.write(b"\x03"))

try:
    import msvcrt  # Windows: forward local keystrokes
    while True:
        if msvcrt.kbhit():
            ch = msvcrt.getwch()
            if ch == "\x1d":  # Ctrl+] konczy mostek (jak w telnecie)
                raise KeyboardInterrupt
            if ch in ("\x00", "\xe0"):  # strzalki: historia i edycja w powloce routera
                k = msvcrt.getwch()
                seq = {"H": "\x1b[A", "P": "\x1b[B", "M": "\x1b[C", "K": "\x1b[D",
                       "G": "\x1b[H", "O": "\x1b[F", "S": "\x1b[3~"}.get(k)
                if seq:
                    ser.write(seq.encode())
                continue
            # Ctrl+C idzie do routera (np. przerwanie logread -f)
            ser.write(("\r" if ch == "\r" else ch).encode("utf-8", "replace"))
        else:
            time.sleep(0.01)
except ImportError:  # not Windows: read lines from stdin
    try:
        for line in sys.stdin:
            ser.write(line.replace("\n", "\r").encode())
    except KeyboardInterrupt:
        pass
except KeyboardInterrupt:
    pass
print("\n[bridge] koniec", flush=True)
