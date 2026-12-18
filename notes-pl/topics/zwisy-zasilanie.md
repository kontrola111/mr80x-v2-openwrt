# Temat: zwisy, zasilanie, UART, NAND i adres .53

Szczegóły przeniesione dosłownie z `openwrt/CLAUDE.md` (podział 2026-12-09, decyzja właściciela).
Czytaj, gdy pracujesz nad: zwis/reset routera, watchdog, obraz debug, zasilacz, martwy trunk, sloty NAND, strażnik .53.
Zasady, stan i wnioski: `/home/claude/openwrt/CLAUDE.md` (wczytywany zawsze).
Nowe ustalenia z tego tematu dopisuj TUTAJ, a jednozdaniowy wniosek także w głównym pliku
(sekcja "Najlepsze znane rozwiązania").

---

**2026-12-08: właściciel wraca do testu dumbap-best** (TFTP, bez kabla-triku,
bo nakładka ma .120). Router w tej chwili na obrazie Gameplayera z NAND
(widoczny tylko IPv6 link-local, MAC 08:8a:f1:xx:xx:xx). Pomiar Wi-Fi: PC
wyłącza kabel (inaczej Windows odsyła ruch przez Ethernet), łączy się z AP
testowym, iperf3.exe -s; klient iperf3 na VM .44
(`mr80x-exp/tools/iperf3-vm/root`).
**Test dumbap-best na sprzęcie, boot (2026-12-08, odczyt):** /etc/mr80x-klocki =
q6-48m pause oc cpool512 narzedzia. Q6 (cd00000) i pd-1 up, ath11k FW
2.7.0.1 mode 1, phy0, frame_mode 2; DMA atomic pools 3x 512 KiB; QCN6122 m3
"failed" (oczekiwane). Trunk: rtl8365mb i eth1 "2.5Gbps/Full - flow control
rx/tx". **RAM przed włączeniem Wi-Fi: total 183 520 kB, free 81 840, MemAvailable
59 904 kB, Shmem 31 752 (rootfs initramfs z perf)**; obraz z kroku 7 miał
MemAvailable 0 kB (z aktywnym AP). CPU 1008 MHz, irqbalance działa, steering 0.
Radio domyślnie disabled (brak otwartego AP). Adresy: .120 (fallback) + .103 (DHCP).
Seria Wi-Fi: zgoda "Tak do it" 2026-12-08. AP MR80X-test kanał 11 (skan: ch1 x4
do -50, ch5 -50, ch8 -25 dBm, ch11 x4 -70..-82), HE40 -> hostapd "Fallback to
20 MHz" (overlapping BSS). MemAvailable z AP: 58 564 kB. Skrypt
`mr80x-dumbap/wifitest.sh`. **Ok. 1 min po włączeniu AP (gdy właściciel łączył
PC) router zniknął i wrócił z NAND = zawieszenie/restart dumbap-best,
przyczyna nieznana (initramfs, brak pstore; sprawdzić log UART).**
**NAND to NADAL obraz z kroku 7** (r0-e2c87fb5, 6.18.64, fallback .53, root
tmpfs), NIE obraz Gameplayera: po restarcie znów zajął .53 (DNS).
Konflikt .53 usunął właściciel z UART (uci fallback .120 + network restart),
sprawdzone: .53 = MAC DNS, DNS odpowiada; router .120 + .103 (tylko w RAM).
**Sloty NAND (odczyt mtd 2026-12-08):** slot A `rootfs` (mtd11) = nasz initramfs
z kroku 7 ("ARM64 OpenWrt Linux-6.18.64", root tmpfs), U-Boot bootuje go, bo
"Find no boot alter flag!". Slot B `rootfs_1` (mtd12) = UBI z woluminami
kernel + rootfs_data, napisy "MR80X-V2", "OpenWrt FIT" = najpewniej obraz
Gameplayera wgrany przez właściciela, ale NIEuruchamiany. Trwała naprawa .53 =
decyzja właściciela (flagi bootu albo wgranie slotu A).
**Log UART awarii dumbap-best (MobaXterm, 2026-12-08):** po `[299.31] br-lan: port
5(phy0-ap0) entered forwarding state` od razu `U-Boot 2016.01`: ZERO komunikatów
(bez panic/oops/ath11k/q6), czyli cichy reset SoC: twardy zwis i watchdog
(OpenWrt nie ma soft/hardlockup detectora) albo reset przez TZ po błędzie Q6/NoC.
Reset ok. 1-2 min po włączeniu AP. Wcześniej (krok 8) obraz z kroku 7 (2M pool,
6.18.64, TX_COMP 32768, bez 779) działał z klientem WPA2.
**Wniosek LEGO:** sama płytka P1 w obecnej postaci (22c74e20/6.18.66, 779,
TX_COMP 24576, bez IPv6) NIGDY nie była testowana z Wi-Fi; best = P1 + 4 klocki
naraz. Bisekcja bez buildu: `dzisiajto/mr80x-v2-02-q6-48M-initramfs.itb` = P1 +
q6-48m, bez pause/oc/cpool512 (fallback .53 -> trik z kablem). Przeżyje klienta
-> winny klocek (dalej P1 + po jednym). Padnie -> winna baza (najpierw TX_COMP
24576 vs 32768).
**Próba kontrolna 2026-12-08 ("tak do it"):** Wi-Fi na obrazie z NAND (krok 7,
.120 w RAM): AP MR80X-test kanał 11, 20 MHz, AP-ENABLED 14:37:57 czasu routera
(uptime ~1717 s), MemAvailable 54 160 kB. Śledzenie `mr80x-dumbap/wifiwatch.sh`
(logread -f + UART przez mostek + heartbeat + strażnik .53), logi w
`mr80x-dumbap/logs/wifiwatch-1208-1537/`.
**WYNIK próby kontrolnej: obraz z NAND (krok 7) też pada po podłączeniu klienta.**
15:41:39 telefon (MAC losowy 4a:63:44:xx:xx:xx) AP-STA-CONNECTED +
EAPOL-4WAY-HS-COMPLETED; ~15:41:44 brak ping; UART cisza od 15:41:01; 15:42:04
U-Boot (twardy zwis ~20 s, potem watchdog). Czyli to NIE klocki dumbap-best:
zwis wywołuje ruch danych klienta. Pierwszy podejrzany: **frame_mode=2**
(ethernet encap/decap w firmware, nigdy nie sprawdzony z ruchem). Test: frame_mode=1
w locie (`echo 1 > /sys/module/ath11k/parameters/frame_mode; wifi`).
Po resecie NAND znów zajął .53. Strażnik SSH zawiódł (obraz z RAM generuje nowy
klucz dropbear przy każdym starcie, a strażnik ma StrictHostKeyChecking=yes).
Naprawione przez UART (mostek): uci fallback .120 + network restart; .53 = DNS,
DNS odpowiada. Po `service network restart` **martwy trunk** (eth1 TX rośnie,
RX stoi na 278, lan1 forwarding): wyścig SerDes, obraz z kroku 7 nie ma łatki 779.
Strażnik ma używać UART, nie SSH.
Restart sieci x3 przez UART nie ożywił trunku (bez 779 potrzebny reboot). Za zgodą
("tak do it"): reboot przez UART + `mr80x-exp/tools/uart-tftpboot.py` (spam spacji
na "Hit any key to stop autoboot: 1"). Autoboot się zatrzymał (zamiast "Find no
boot alter flag" poszło "Net: ... Set RTL8367S SGMII 2.5Gbps"), ale potem cisza:
brak promptu IPQ5018#, brak echa, brak reakcji na Ctrl+C/Enter (15:51:12).
Do sprawdzenia u właściciela: okno mostka i ręczne wejście do U-Boot.
Przyczyna: Mercusys U-Boot po przerwaniu autobootu inicjuje RTL8367S ok. 2 min,
zanim pokaże `IPQ5018#`, a spam spacji zapycha bufor linii. Poprawione w
`uart-tftpboot.py` (krótki spam, Ctrl+C, czekanie do 240 s); trzecia próba OK.
**Test frame_mode=1 na dumbap-best (2026-12-08, "tak do it"):** TFTP przez UART
OK (14 183 628 B), Q6/pd-1 up, trunk 2.5G flow control, `frame_mode=1` ustawione
przed utworzeniem vif, AP MR80X-test kanał 11 (HE40 -> fallback 20 MHz),
AP-ENABLED 15:56:36. Ostatnia linia UART 15:56:36 (`phy0-ap0 entered blocking
state`, bez "forwarding"), U-Boot 15:56:56. procd watchdog: timeout 30 s, co 5 s,
więc zwis nastąpił mniej więcej w chwili AP-ENABLED albo pierwszej asocjacji
(telefon ma zapisaną sieć i łączy się sam). AP-STA-CONNECTED nie dotarło do logu
(hostapd nie pisze na konsolę, a logread -f przez SSH zginął razem z routerem).
**Wniosek: frame_mode=1 NIE pomaga, frame_mode=2 nie jest przyczyną.** Wszystkie 3
zwisy: cichy, bez oops, reset z watchdoga, wkrótce po podłączeniu klienta. Sam AP
bez klienta przeżył na NAND ok. 1 h. Na 2026-12-04 obraz z kroku 7 działał z
klientem WPA2 (krótko, klient nieznany). Po resecie NAND zajął .53, strażnik
przez UART przeniósł go na .120 (DNS OK, trunk żywy, radio wyłączone).
Hipotezy (kolejność testów): (1) funkcje 802.11ax klienta (TWT/OFDMA/HE) ->
test AP w HT20 bez HE; (2) konkretny klient (telefon) -> test PC; (3) zwis
magistrali (NoC) przy dostępie ath11k do rejestrów albo błąd FW Q6 -> obraz
debug: pstore/ramoops, buddy hardlockup + softlockup detector z panic, ath11k
debug_mask; (4) porównanie ze starym portem Gameplayera (slot B).
Ok. 16:05 właściciel zatrzymał wifiwatch i monitor: strażnik .53 NIE działa
(router na NAND, .120 w RAM; po kolejnym restarcie znów weźmie .53).
Test HT20 (zgoda "Tak do it" 16:07): przerwany na starcie, bo mostek UART na PC
(.100:7000) nie odpowiada (timeout, PC nie odpowiada też na ping). Router nietknięty
(NAND, .120). wifiwatch-1208-1607 działa, ale strażnik bez UART nic nie zrobi.
**Test HT20 (po wybudzeniu PC, 16:09-16:14):** TFTP OK (U-Boot dał prompt po kilku s:
wcześniejsze "2 min na switch" robił spam spacji; tftpboot od razu po prompcie
pada na "port not link", w narzędziu jest teraz 5 s czekania). dumbap-best,
frame_mode=1, AP MR80X-test HT20 (hostapd: ieee80211n=1, bez ax), kanał 11,
AP-ENABLED 16:11:11, port mostu forwarding. 16:12:12 telefon AP-STA-CONNECTED,
16:12:13 EAPOL-4WAY-HS-COMPLETED, od ok. 16:12:14 brak ping, restart z watchdoga
(uptime NAND 107 s o 16:14:20), NAND wstał na .53 z martwym trunkiem (eth1 RX
203), więc DNS nie ucierpiał; przeniesiony przez UART `ip addr` + uci na .120.
**Wniosek: HT20 (bez 802.11ax) też wisi.** Zwis 1-2 s po zakończeniu 4-way
handshake (instalacja kluczy + pierwsze ramki danych), niezależnie od frame_mode,
HE/HT i obrazu (NAND krok 7 i dumbap-best).
Log UART wifiwatch nic nie złapał: klient `log` wisiał na martwym połączeniu po
uśpieniu PC. `uart-client.py` ma teraz TCP keepalive (błąd po ok. 25 s i
ponowne połączenie).
**Martwy trunk na dumbap-best (z łatką 779!), 16:17:** boot TFTP OK, eth1 Down/Up
2.5G flow control, lan1 1G, ale ping VM<->router i router->.1 nie przechodzi; ARP
tylko w cache, Icmp InEchos 0, eth1 RX/TX rośnie powoli (same rozgłoszenia),
brak DHCP .103. Pierwszy taki przypadek z 779 (1 na ok. 5 bootów dumbap-best dziś).
Naprawa: ponowny restart + TFTP.
16:20-16:22: drugi restart; log urwał się na `rtk_switch_init ret = 0`, ale
przyczyną był PC: mostek UART rozłączył się 16:20:31, a PC .100 przestał odpowiadać
na ping (znów uśpiony). U-Boot najpewniej nie wisiał. Narzędzie przerwane wg zasady
60 s; router stoi w U-Boot albo z NAND (bez TFTP), test 1 nie wykonany.
Uśpienie PC zabija i mostek UART, i serwer TFTP: przed testami wyłączyć usypianie.
18:07: wifiwatch-1208-1607 zatrzymany po limicie 2 h (strażnik .53 wyłączony).
Wtedy: .53 = MAC DNS, DNS odpowiada; PC .100 i router .120 nie odpowiadają.
**Test 1, sieć otwarta (22:36-22:44, zgoda "Tak do it", UART ręcznie przez
właściciela):** dumbap-best z TFTP (779: "SerDes brought up after eth1 link up",
trunk OK, .120 + .103), AP MR80X-open: encryption none (wpa=0), HT20, kanał 11,
frame_mode=1, MemAvailable 47 MB. 22:44:16 telefon (46:47:75:xx:xx:xx)
authenticated/associated/AP-STA-CONNECTED, ok. 22:44:20 brak ping. Bez szyfrowania
nie ma instalacji kluczy, więc **szyfrowanie/klucze NIE są przyczyną**. Zwis
przychodzi 1-4 s po asocjacji klienta (peer create/assoc w FW, REO/rx tid setup
albo pierwsze ramki danych, np. DHCP), niezależnie od frame_mode, HE/HT, szyfrowania
i obrazu. Log: `mr80x-dumbap/logs/open-1208/logread.txt`.
22:45:12 NAND po resecie zajął .53 (DNS nie odpowiadał). Strażnik przez SSH na
.53 (warunek hostname MR80X-AP): uci fallback .120 + ip addr add .120/del .53;
22:46:05 .53 znów = MAC DNS, DNS odpowiada. Router potem nieosiągalny na .120
(do sprawdzenia przez UART).
22:46:32 router znów na .120 (chwilowy brak po zmianie adresu). RCU_CPU_STALL_TIMEOUT
w jądrze = 60 s, a watchdog procd resetuje po 30 s, więc RCU stall nigdy nie mógł się
wypisać; jądro nie ma soft/hardlockup detectora. Stąd klocek debug-zwis.
Mostek UART: Ctrl+C i strzałki idą do routera, Ctrl+] kończy mostek (wspólny UART:
właściciel pisze w oknie mostka zamiast MobaXterm, Claude widzi to samo przez TCP).
**Build dumbap-best-debug (2026-12-08, "tak do it", make 23:03-23:15):**
`out/mr80x-v2-2g-dumbap-best-debug-6.18.66-initramfs.itb`, 14 212 904 B, sha256
03bf942b25e44cf4372b792e206b2e0960bea8cce3ca6991f04adec35f3244be (obok .verify,
.config, .dts, .manifest). Klocki: q6-48m pause oc cpool512 narzedzia debug-zwis.
Sprawdzone: ECC 4, boot-args bez zmian, q6 48 MiB, 2x 2500base-x + 2x pause,
SOFTLOCKUP/HARDLOCKUP(BUDDY)/HUNG_TASK/WQ_WATCHDOG=y, ath11k z ATH11K_DEBUG,
nakładka mr80x-debug + sysctl. Drzewo P1 przywrócone (DTS 27M, bez łatek klocków).
**Test best-debug (23:19-23:21, "tak do it", właściciel bootował z TFTP przez mostek):**
`mr80x-debug on` (debug_mask 0x11a, RCU stall 10 s, watchdog_thresh 5, panic przy
soft/hardlockup i RCU stall), frame_mode=1, AP MR80X-test WPA2 HT20 kanał 11
(ath11k i tak startuje vdev jako phymode 11ax-he20-2g). Ostatnie linie UART
(138.35 s): vdev start/up, bcn tmpl, twt disable, CTS prot, `vdev set param 7`,
`wmi event diag` (co 100 ms, normalne). Tylko 2 ramki mgmt rx (beacony obcych AP),
auth telefonu niewidoczne (mógł nie zdążyć na konsolę). Potem CISZA 21 s i U-Boot.
**Żaden detektor nic nie wypisał** (hard/softlockup, RCU stall): stanęły OBA rdzenie
albo cała magistrala/DDR, czyli zwis na poziomie SoC, a nie pętla w jądrze.
Hipotezy: (a) WCSS/Q6 (FW 2.7.0.1-01744 albo DMA) blokuje NoC; (b) zasilanie: PA
przy nadawaniu do klienta (ath11k ustawia txpower 30 dBm, `txpower from firmware
52`) -> spadek napięcia i zamrożenie SoC; sam AP (beacony) przeżywał do 1 h, zwis
zawsze przy pierwszym ruchu z klientem. Test bez buildu: txpower 5 dBm. Potem inny
FW (linux-firmware IPQ5018) albo FW producenta. Log: `mr80x-dumbap/logs/debug-1208/`.
Autoboot nie zatrzymany: NAND wstał (zajmie .53).
**PRZYCZYNA ZWISÓW (właściciel 2026-12-08 23:2x): router był zasilany zasilaczem
5 V / 600 mA (ok. 3 W).** Wszystkie zwisy Wi-Fi z 2026-12-08 (NAND krok 7,
dumbap-best, HT20, sieć otwarta, best-debug) to najpewniej spadek napięcia przy
nadawaniu do klienta: cały SoC staje bez komunikatu, sam AP z beaconami żyje.
**Wyniki Wi-Fi z 2026-12-08 są NIEWAŻNE** (frame_mode=2 nadal niesprawdzony, nie
wykluczony). Martwe trunki i zmienny czas inicjalizacji switcha w U-Boot też mogły
być od zasilania. Przed każdym testem: zasilacz zgodny z naklejką routera.
Od 2026-12-08 ok. 23:40 router na zasilaczu **12 V / 1.5 A** (właściciel). Przegląd OC
1008-1512 (krok 25 eksperymentów) był już na nim.
**Po zwisie OC 1608 (2026-12-09 01:00):** NAND wstał na .53 z martwym trunkiem (ping .103/.120 brak),
ale okresowo odpowiada na ARP dla .53 (MAC 08:8a:f1:xx:xx:xx przeplata się z MAC DNS). Strażnik
SSH nie mógł się połączyć z MR80X; raz trafił SSH-em w prawdziwy DNS .53 (ARP się przełączył,
odmowa klucza, nic nie wykonano). **Strażnik po IP .53 jest zły: nie łączyć się z .53, tylko
UART** (właściciel) albo adres MR80X inny niż .53. Naprawa: UART `uci set
network.fallback.ipaddr=...120; uci commit network; service network restart` albo restart do TFTP.