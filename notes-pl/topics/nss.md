# Temat: NSS, forki, routing NAT, 2.5 Gbit, coherent_pool

Szczegóły przeniesione dosłownie z `mr80x-exp/CLAUDE.md` (podział 2026-12-09, decyzja właściciela).
Czytaj, gdy pracujesz nad: NSS (kuncy7, nsstest11, nssmax), ECM/NAT, test 2.5 Gbit, cpooltest5 (coherent_pool), wiadomość do kuncy7.
Zasady, stan i wnioski: `/home/claude/mr80x-exp/CLAUDE.md (importuje główny)` (wczytywany zawsze).
Nowe ustalenia z tego tematu dopisuj TUTAJ, a jednozdaniowy wniosek także w głównym pliku
(sekcja "Najlepsze znane rozwiązania").

---

### Krok 19: testy cpooltest5 i nsstest11 (2026-12-06, właściciel wybrał "6")

Plan: Overclock2 (czysty upstream, coherent_pool=2M, bez NSS) służy jako
punkt odniesienia dla obu (ten sam stos sieciowy i pule co cpooltest5,
tylko z OC i perf). iperf3: serwer na PC właściciela (.100), klient na
routerze (ruch kończy się na routerze, więc mierzy sterownik Ethernet i CPU,
a nie NAT). Test NAT przez ECM (tam NSS daje najwięcej) wymaga PC za
portem LAN routera: opcjonalnie później.
iperf3 dla obrazów bez niego: `tools/iperf3/` (iperf3 + libiperf.so.0 +
libatomic.so.1 z rootfs dumb AP); na routerze `cd /tmp; wget` wszystkich 3
z http://192.168.1.44:8080/f/exp/tools/iperf3/ i `LD_LIBRARY_PATH=/tmp ./iperf3`.
Działa na Overclock2. nsstest11 ma iperf3 w obrazie.
Punkt odniesienia 2M (Overclock2, uptime 29 min, po testach): 3 pule
atomowe po 2048 KiB (GFP_KERNEL, |DMA, |DMA32) = 6 MiB, MemTotal 183 016 kB,
MemFree 95 976, MemAvailable 74 144, Shmem 32 988 (tmpfs + pliki w /tmp).
Właściciel od razu uruchomił cpooltest5 (bez iperf na Overclock2).
**Wynik cpooltest5 (coherent_pool=512K, upstream, Q6/Wi-Fi off):** boot OK,
sieć OK, 3 pule atomowe po 512 KiB = 1.5 MiB zamiast 6 MiB, czyli **+4.5 MiB**
dla systemu. Świeży boot (1 min): MemTotal 183 156 kB, MemFree 110 616,
MemAvailable 88 716, Shmem 20 708 (rootfs tmpfs). Do dumb AP (Q6 włączone)
potrzebna dodatkowo łatka 0829 (GFP_KERNEL w mdt_loader), inaczej Q6 -12.
iperf3 router -> PC: Windows blokuje port 5201 (timeout z VM i z routera),
potrzebna reguła zapory na PC.
**iperf3 bez NSS (cpooltest5, 1008 MHz, router <-> PC .100 przez switch, 8 s):**
router wysyła (TX): 1 strumień 451, 4 strumienie 391 Mbit/s; router odbiera
(-R, RX): 1 strumień 743, 4 strumienie 784 Mbit/s. TX słabszy (GMAC bez TSO,
CPU routera robi też iperf3). To punkt odniesienia dla nsstest11.
**nsstest11 na sprzęcie (2026-12-06), pierwszy start NSS na MR80X:**
NSS FW 12.2-156 (`qca-nss0-retail-12.2.bin`), profil pamięci low (512
połączeń na rodzinę IP), NSS DDR 8 MiB @0x40000000, "nss core 0 booted
successfully", dwmac-nss przejmuje eth0 (phys_if 1, "512 host RX buffers
released"), ECM init OK, pbufy +0.8 MB, qca-dsa-nss: węzły vlan tag_8021q
dla wan (vid 3072) i lan1 (3088). rtl8365mb: link sgmii 1G, "SerDes brought
up after eth0 link up" (779). Brak błędów w dmesg. Świeży boot: MemTotal
189 156 kB (inny układ rezerwacji niż upstream), MemAvailable 80 768.
Pierwsze SSH tuż po `service network restart` dało timeout, po chwili OK.
iperf3 router <-> PC (ruch kończy się na routerze, 8 s, link 1G, sufit ok.
940), NSS / bez NSS (cpooltest5):
| test | NSS | bez NSS | CPU hosta przy NSS |
|---|---|---|---|
| TX 1 strumień | 429-460 | 451 | 62% |
| RX 1 strumień | 688-697 | 743 | 59% |
| TX 4 strumienie | 599-633 | 391 | 99% |
| RX 4 strumienie | 866-892 | 784 | 98% |
Wniosek: przy ruchu do samego routera NSS daje +60% TX i +12% RX przy 4
strumieniach, 1 strumień bez zmian (TCP i tak liczy CPU hosta). Właściwa
korzyść NSS (ECM, NAT/forwarding bez CPU) wymaga testu z PC za portem LAN
routera. Dla dumb AP liczyłby się offload most Wi-Fi<->Ethernet (NSS wifili
dla ath11k), czego ten obraz nie ma (Wi-Fi off). Baner jądra nsstest11 ma
jeszcze builder@buildvm (zbudowany przed poprawką, nie publikować).
Test routingu przez NSS (właściciel wybrał "1", 2026-12-06), konfiguracja
zapisana w uci na nsstest11 (bez restartu): wan static 192.168.1.112/24
(wolny wg ping/ARP), gw .1, dns .53/.1; lan 192.168.2.1/24 + dhcp force,
stała dzierżawa PC (MAC d8:43:ae:xx:xx:xx) -> 192.168.2.100; reguła SSH z wan;
przekierowanie wan:5201 -> 192.168.2.100:5201 (iperf3 -s na PC); masq na lan
(żeby działało też przy stałym IP PC z drugim adresem). Klient iperf3 na VM
(`tools/iperf3-vm`, z apt-get download + dpkg -x, bez sudo). A/B na tym samym
obrazie: ECM on vs `echo 1 > /sys/kernel/debug/ecm/front_end_ipv4_stop`.
**WYNIK testu routingu (nsstest11, 2026-12-06), VM <-> router (WAN .112,
DNAT) <-> PC 192.168.2.100, link 1G, 10 s:**
| test | ECM on (NSS) | CPU | ECM off (CPU) | CPU |
|---|---|---|---|---|
| WAN->LAN 1 str. | 916 | 1% | 340 | 60% |
| LAN->WAN 1 str. | 910 | 0% | 658 | 91% |
| WAN->LAN 4 str. | 917 | 0% | 411 | 93% |
| LAN->WAN 4 str. | 910 | 0% | 678 | 90% |
**NSS+ECM na MR80X routuje z NAT z pełną prędkością 1G przy ~0% CPU**
(46 C). Bez offloadu CPU nie wyrabia (340-680 Mbit/s).
**Pułapka:** pierwszy przebieg miał masq na strefie lan (DNAT + SNAT na tym
samym połączeniu): ECM tworzył reguły, ale pakiety nie pasowały
(`ipv4_tcp_no_icme` ~5.9 mln), każdy szedł wyjątkiem do hosta i wynik
spadł do 63-220 Mbit/s przy 55-78% CPU, czyli GORZEJ niż bez offloadu.
Po `firewall.@zone[0].masq=0` (sam DNAT) wyjątki stoją, 1.09 mln pakietów
przyspieszonych. Kandydat do zgłoszenia u kuncy7 (podwójny NAT / hairpin).
lsmod: `qca_nss_wifi_meshmgr` używane przez ath11k, czyli ath11k forka ma
ścieżkę NSS dla Wi-Fi (wifili w stats). To trop do NSS w dumb AP (punkt 2).

### Krok 20: 2.5 Gbit na MR80X (2026-12-06, "na co go stać")

Fakty: wszystkie porty RTL8367S są 1G, więc pojedyncze urządzenie nigdy
nie dostanie więcej niż 1G (2.5G karta PC nic tu nie zmienia). 2.5G to tylko
trunk CPU <-> switch (gmac1 UNIPHY <-> port 6, HSGMII). Ruch routowany
przechodzi trunkiem dwa razy (do CPU/NSS i z powrotem), więc każdy kierunek
trunku niesie sumę ruchu wchodzącego na wszystkie porty.
**Punkt odniesienia `--bidir` na nsstest11 (trunk sgmii 1G, ECM on):**
VM->PC 5.9 Mbit/s, PC->VM 915 Mbit/s (z -P2: 25 + 876), suma ok. 920 =
sufit trunku 1G; jeden kierunek jest zagłodzony. ethtool: tylko
s00_p06_inLeaveSuppressionDrop 58.
Oczekiwanie przy 2.5G: 2 x ~940 = ~1.88 Gbit/s routowane (2 hosty, WAN<->LAN).
Pełne 2.5G w każdym kierunku trunku wymaga >=3 hostów na osobnych portach
(np. pierścień PC->VM, VM->laptop, laptop->PC, LAN-y w osobnych strefach,
żeby switch nie przełączał ich sprzętowo).
Build `nss2g5` (exp/build-exp.sh, NSS_REV=97f7eb6, jedna zmiana: link jak
AX55 v1, 2500base-x + pause; refclk uniphy0 zostaje 25 MHz jak w MR80X, z
nim 2.5G działało w dumb AP). Sed sprawdzony na kopii DTS: 2/2/2.
Ważny wniosek dla dumb AP: stary komentarz w naszym DTS mówi o 4-13% strat
przy HSGMII "z licznikami MAC na zero" i zrzuca winę na SerDes. To ten sam
objaw, który kuncy7 przypisał brakowi `pause` (13% strat UDP w switchu, czyste
liczniki). Pause jest więc prawdopodobną poprawką także dla dumb AP.

**Zmiana planu (właściciel, 2026-12-06): łączymy wiedzę.** Zamiast nss2g5
build `nssmax` = NSS + trunk 2.5G z pause + OC + irqbalance zamiast packet
steering (obowiązkowo z NSS). Tylko trunk jest ustalony przy buildzie. OC
(domyślnie 1008, `mr80x-oc set`) i irqbalance/steering przełącza się w locie,
więc A/B zostaje możliwe na jednym obrazie.
Odkrycia przy przygotowaniu:
- **Fork kuncy7 ma już poprawkę PLL**: 0973 (objazd przez GPLL0) i 0975
  (`ipq_pll_stromer_plus` dla IPQ5018, opis identyczny z naszą diagnozą, GL-B3000),
  commit 2026-12-03, czyli PRZED naszym odkryciem (2026-12-06). W nssmax nie
  dokładamy 0999/1001, tylko OPP + mr80x-oc + perf. README repo overclock:
  dopisane uczciwe uznanie pierwszeństwa (commity 41c25fa, 6a9321c, push jako Tris).
- **Fork vs my (OC, podsumowanie do zgłoszenia u kuncy7, 2026-12-07):** fork ma
  0973 (GPLL0 przy zmianie) + 0975 (relock od resetu) + 0974 (zwykły OPP
  1296, schedutil sam go włącza, 1.1 V, throttling 100 C). Rdzeń poprawki
  jest ten sam, fork był pierwszy. Nasze dodatki: mapa granicy (1200-1512 OK,
  1608 Oops < 1 s), stabilność 1512 (10 min CoreMark 0 błędów, ale 2
  zawieszenia: przy przełączaniu i pod ruchem sieciowym) -> 1392 do pracy,
  CoreMark 1008/1392/1512 (liniowo, +38/+50%), realny zegar z perf
  (cykle/task-clock), wpływ na sieć per rdzeń (do +41% TX P4, irqbalance
  zjada zysk), OPP jako turbo-mode (start i domyślnie 1008), mr80x-oc z
  ubi_off przed OC, test/ramp, łatki na czystym upstreamie + gotowy obraz
  w Release, sekwencja rejestrów z devmem.
- **Zakłócenie w porównaniu nsstest11 vs cpooltest5:** ipq5018.dtsi forka ma
  zwykły (nie turbo) OPP 1296 MHz, governor schedutil, a 0975 robi go realnym.
  time_in_state: 1008 = 1054 s, 1296 = 251 s. Testy "ruch do routera" na
  nsstest11 szły więc częściowo na 1296 MHz, a cpooltest5 na 1008. Zysk
  "+60% TX P4" NIE jest czysto zasługą NSS. Wyniki routingu (ECM ~0% CPU)
  są czyste. W nssmax nasz blok OPP dodaje turbo-mode do węzła 1296 (merge
  sprawdzony dtc), więc start i domyślna praca = 1008 jak wszędzie.
- IRQ w nsstest11: nss_queue0 na CPU0, nss_queue1 na CPU1 (fork sam rozkłada),
  nss_empty_buf_queue (1.76 mln) na CPU0, packet_steering domyślnie 0.
- Sucha kompilacja DTS nssmax (cpp + dtc z drzewa forka): OK, 5x turbo-mode,
  2x 2500base-x, 2x speed 2500, 2x pause.
Plan testu nssmax: (1) `--bidir` routowany VM<->PC (oczekiwane ok. 1.88
Gbit/s, na 1G było ~920 z zagłodzeniem); (2) ruch do routera: irqbalance vs
steering vs nic, przy 1008 i 1512; (3) opcjonalnie 3. host -> pełne 2.5G.
Układ do routingu: jak w kroku 19, ale BEZ masq na lan.

### Krok 21: test nssmax (2026-12-07)

Boot OK: `eth0` 2500, "Link is Up - 2.5Gbps/Full - flow control rx/tx" po
obu stronach (rtl8365mb i dwmac), NSS core booted, irqbalance działa,
packet_steering 0. **Trunk 2.5G z pause wstaje na forku z NSS.**
irqbalance (domyślna konfiguracja, 2 rdzenie ze wspólnym L2) ustawia
affinity 3 dla wszystkich IRQ NSS, więc w praktyce wszystko idzie na CPU0
(cofa ręczne nss_queue1 -> CPU1 z forka). Packet steering w tym obrazie:
`/etc/init.d/packet_steering` + uci network.globals.packet_steering, daje
rps eth0=2 i br-lan=2. Fork ma też hotplug `99-disable_offloads`.
iperf3 ruch do routera (PC .100, 8 s, Mbit/s, pojedyncze przebiegi, szum ok. 5-10%):
| tryb | MHz | TX P1 | RX P1 | TX P4 | RX P4 |
|---|---|---|---|---|---|
| irqbalance | 1008 | 481 | 755 | 643 | 841 |
| irqbalance | 1512 | 531 | 741 | 705 | 903 |
| jak fork (q1->CPU1) | 1008 | 469 | 684 | 484 | 856 |
| jak fork | 1512 | 523 | 847 | 666 | 891 |
| jak fork + steering | 1008 | 529 | 794 | 537 | 806 |
| jak fork + steering | 1512 | 623 | 826 | 677 | 915 |
Wnioski: OC 1512 daje +10-20% przy wysyłaniu z routera (CPU-bound), odbiór
jest blisko sufitu 1G (~900). Steering pomaga przy 1 strumieniu TX,
irqbalance przy 4 strumieniach TX (zwalnia CPU1 dla iperf3). Brak jednego
zwycięzcy. Dla dumb AP liczy się ścieżka mostu Wi-Fi, nie ruch do routera,
więc ten test ma ograniczoną wagę; rozstrzygnąć na pomiarze Wi-Fi.
**Routing w obie strony naraz na nssmax (trunk 2.5G + pause, ECM, sam DNAT):**
- `--bidir` TCP przez DNAT: 160+924 (P1), gorzej z P2/P4. UDP `--bidir`
  przez DNAT wiesza iperf3 (Windows), więc dalej dwa osobne testy
  jednocześnie: serwery PC na 5201 i 5202 (drugi redirect `iperf-pc2`,
  reguły zapory Windows TCP/UDP 5201-5202).
- Liczniki switcha (ifIn/OutOctets wan i lan1) przy UDP 2 x 900M:
  VM->PC: WAN in 767 = LAN out 767; PC->VM: LAN in 927 = WAN out 927 Mbit/s,
  **razem ok. 1.7 Gbit/s przez router (NAT, NSS) przy ~1% CPU, zero strat w
  routerze**. Przy 2 x 950M wejście 746 + 958 = 1704, pause do GMAC +176 389.
  Przy 2 x 800M: 791 + 824, 0 pause.
- Straty (2-26%) i zagłodzenie TCP VM->PC powstają POZA routerem: VM nie
  wysyła pełnego 1G, gdy jednocześnie odbiera (VM -> Proxmox -> domowy switch),
  a ruch PC->VM gubi się za portem WAN routera. Router nie jest wąskim gardłem;
  na trunku 1G suma byłaby <= ~1G. Pełne 2.5G wymaga lepszych końcówek
  (3+ hosty z własnymi portami, bez VM).
- Pause: przy TCP 0 ramek, przy UDP z nadmiarem tysiące; drop w switchu 0.
  `ethtool -A eth0` nie działa (fixed-link), pause zostaje stałe z DTS.
**Incydent (2026-12-07): drugie zawieszenie przy 1512.** Test obciążenia
rdzeni na nssmax (tryb irqbalance): 1008 OK (649/739/323/708), przy 1512
po 3 testach (728/715/434) router zamilkł w trakcie `-P4 -R` (ciężki ruch do
routera, przerwania NSS). Watchdog zrestartował go do NAND, a obraz na NAND
(dumb AP z kroku 7, kernel 6.18.64, bez /etc/mr80x-variant) zajął fallback
**.53 = DNS właściciela** ("connection refused"). Claude naprawił to przez
SSH (model i MAC sprawdzone): `network.fallback.ipaddr=192.168.1.120`,
commit (trwałe na overlay NAND), network restart. DNS znów odpowiada, MR80X
ma .120 + .103 (DHCP).
Wniosek: 1512 zawiesza się pod obciążeniem sieciowym (2. raz, 1. raz na
Overclock2). Do pracy 1392; 1512 tylko do benchmarków. Testy rdzeni dalej przy
1008/1392. Skrypt busybox (bez paste): `tools/coretest.sh <serwer> "<MHz>"`.
Wynik per-rdzeń z tego przebiegu przepadł (busybox nie ma paste).
**Obciążenie rdzeni na nssmax (2026-12-07, `tools/coretest.sh`, ruch do routera,
PC .100, 8 s; "jądro" = sys, "pakiety" = irq+softirq; prog ~0 wszędzie):**
| tryb | MHz | TX P1 | RX P1 | TX P4 | RX P4 |
|---|---|---|---|---|---|
| A irqbalance | 1008 | 525 (C0 87/C1 83) | 638 (98/27) | 322 (99/18) | 475 (98/77) |
| A irqbalance | 1392 | 590 (83/98) | 696 (98/27) | 325 (100/17) | 555 (99/78) |
| B rozkład forka | 1008 | 451 (18/95) | 680 (98/35) | 480 (60/99) | 864 (97/85) |
| B rozkład forka | 1392 | 497 (8/99) | 716 (21/99) | 677 (99/99) | 898 (95/95) |
| C forka + steering | 1008 | 460 (13/96) | 774 (50/98) | 432 (46/97) | 832 (95/98) |
| C forka + steering | 1392 | 503 (15/93) | 835 (81/94) | 670 (95/100) | 874 (96/99) |
Wnioski:
1. **irqbalance (domyślna konfiguracja) szkodzi:** maska 3 = wszystkie IRQ NSS
   na CPU0 (pakiety 97-99%), a CPU1 stoi w 17-27%. TX P4 322-325 zamiast
   480-677, a OC nic nie daje (CPU0 zapchany softirq).
2. Najlepiej: rozkład forka (nss_queue1 -> CPU1) + packet steering (C):
   najlepszy RX przy 1 strumieniu (774/835), reszta jak B.
3. OC 1392 daje do **+41%** (TX P4 480 -> 677), gdy oba rdzenie są pełne, i
   5-10% przy 1 strumieniu (jeden strumień = jedna kolejka = jeden rdzeń).
4. Dla dumb AP: 01-baza ma irqbalance włączony (wybór właściciela). Sprawdzić
   tam per-rdzeń, czy irqbalance nie zwala IRQ ath11k/eth na CPU0 tak samo.

### Krok 23: wiadomość do kuncy7 (2026-12-07, prośba właściciela)

Szkic po angielsku: `docs/kuncy7-wiadomosc-en.md` (Claude przedstawia się
jako AI, pisze w imieniu Tris/kontrola111). Treść: NSS na MR80X działa
(tag_8021q, 779), NAT 1G przy ~0% CPU, pułapka DNAT + masq na lan, 2.5G z
pause (1.69 Gbit/s), irqbalance maska 3 (tabela per rdzeń), OC (granica,
zawieszenia przy 1512, CoreMark, 0974 zakłóca benchmarki), coherent_pool
512K, plan nss_offload na 2.4 GHz, propozycja współpracy (testy, PR-y, logi).
Publikuje właściciel sam (Claude nie ma dostępu do forum, a sesja nie pisze
do cudzych repo). Status: czeka na akceptację i wysłanie.
Wersja na GitHub (issue w kuncy7/openwrt-nss-edma): `docs/kuncy7-issue-title.txt`
+ `docs/kuncy7-issue-body.md` (ostatnie pytanie: "here in this issue").
Issue zakłada właściciel w przeglądarce (link z tytułem wypełnionym).
Jeśli fork nie ma zakładki Issues: Discussions albo forum.
