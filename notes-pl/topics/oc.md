# Temat: podkręcanie CPU, CoreMark, napięcie rdzenia, vmod

Szczegóły przeniesione dosłownie z `mr80x-exp/CLAUDE.md` (podział 2026-12-09, decyzja właściciela).
Czytaj, gdy pracujesz nad: OC (0999/1001, OPP, mr80x-oc), CoreMark, soak, publikacja OC na GitHubie, powtórka OC 2026-12-08/09, oględziny płytki i pomiary przetwornic, vmod 2 GHz.
Zasady, stan i wnioski: `/home/claude/mr80x-exp/CLAUDE.md (importuje główny)` (wczytywany zawsze).
Nowe ustalenia z tego tematu dopisuj TUTAJ, a jednozdaniowy wniosek także w głównym pliku
(sekcja "Najlepsze znane rozwiązania").

---

### Krok 12: podkręcanie CPU (research, pliki gotowe, NIE budowane)

Właściciel: Cudy WR3000P (MT7981) poszedł mu do 1.7 GHz, więc chce spróbować tu.
Jak IPQ5018 taktuje CPU (jądro 6.18.66, zweryfikowane w kodzie):
- PLL `qcom,ipq5018-a53pll` (apss-ipq-pll.c): Stromer, XO 24 MHz, L=0x2a
  daje 1008 MHz. `clk_alpha_pll_stromer_set_rate` umie zmienić L w locie
  (SUPPORTS_DYNAMIC_UPDATE) i NIE ma limitu VCO w kodzie.
- Mux APSS (apss-ipq6018.c) ma CLK_SET_RATE_PARENT, więc cpufreq-dt ->
  mux -> PLL. Notifier "zaparkuj na GPLL0 800 MHz podczas zmiany PLL" jest
  włączany tylko dla IPQ5332/5322/5300.
- Zasilanie CPU jest stałe 1.1 V: brak `cpu-supply`, a DTS producenta mówi
  "uV (fixed)". Podkręcanie to więc tylko częstotliwość, bez napięcia (małe
  ryzyko trwałego uszkodzenia; objaw niestabilności to błędy/zawieszenie).
- Producent (QSDK 4.4) ma OPP 800 i 1008 MHz, a clk ma F(800M) i F(1008M).
- Thermal w 6.18: cpu-thermal passive 100 C (cooling przez cpufreq, przy
  wielu OPP to realnie działa), critical 120 C.
- Governor domyślny schedutil. OPP z `turbo-mode` są wyłączone, dopóki boost
  = 0 (freq_table.c), więc start zawsze jest na 1008 MHz.

Przygotowane w `exp/oc/` (poza drzewem, normalne buildy bez zmian):
- `0999-clk-qcom-apss-ipq6018-park-ipq50xx-cpu-on-gpll0.patch` dodaje
  IPQ50xx (5010/5018/5028/5000/0509/0518/5016) do notifiera. Dry-run na
  6.18.66: OK (offset 1).
- `opp-turbo.dtsi-block`: OPP 1104/1200/1296/1392/1512/1608/1704 MHz
  (wielokrotności 24 MHz), wszystkie `turbo-mode`. dtc: OK (7 węzłów).
- `files/usr/sbin/mr80x-oc`: list/set/off/test/ramp. Test = gzip|md5sum
  na obu rdzeniach z porównaniem do wzorca + pętla awk mierząca realny zegar
  (wykrywa, czy PLL faktycznie przyjął częstotliwość) + temperatura.
  `sh -n` OK.
### ZAPLANOWANY BUILD EXP-1 "Overclock" (wykonać dopiero, gdy właściciel poprosi o buildy)

Polecenie właściciela (2026-12-04), dosłownie:
- Nazwa pliku: domyślna nazwa + `_Overclock`, czyli
  `openwrt-qualcommax-ipq50xx-mercusys_mr80x-v2-initramfs-uImage_Overclock.itb`
  w `dzisiajnoweexp/`.
- Czysty upstream OpenWrt dla tego routera "as is", bez żadnych naszych
  poprawek. Jedyna zmiana to OC (łatka 0999 + turbo OPP + `mr80x-oc`).
  To świadomy wyjątek od zasady "nasz DTS": tutaj jest DTS upstream.
- Obowiązkowo LuCI z HTTPS (luci, luci-ssl) i instalacja pakietów (apk +
  luci-app-package-manager). Router ma łączyć się z internetem: domyślna
  konfiguracja OpenWrt (wan DHCP, lan 192.168.1.1, firewall4, dnsmasq).
Wykonanie: `exp/build-exp.sh Overclock` (wspólny skrypt
eksperymentów, krok 13; stary build-exp1-overclock.sh usunięty). Osobny git
worktree `../openwrt-exp-upstream` na najnowszym upstream/main, dl
współdzielone symlinkiem, nice -n 10, na końcu weryfikacja (DTB w .itb,
7x turbo-mode, notifier w jądrze, mr80x-oc/apk/uhttpd/px5g/LuCI pkg manager
w rootfs, sha256).
Sprawdzone na sucho: upstream DTS + blok OC kompiluje się (7 turbo OPP).
Do powiedzenia właścicielowi przy oddaniu:
- upstream ma `q6v5_wcss` i `wifi` WYŁĄCZONE, więc ten build nie ma Wi-Fi
  (as is);
- link CPU sgmii 1G;
- LuCI z internetu jest domyślnie zablokowane firewallem po stronie WAN
  (dostęp z LAN albo przez VPN);
- OC startuje na 1008 MHz, dopiero `mr80x-oc` włącza boost.

Wcześniejszy plan (09-max + OC) zastąpiony tym poleceniem.
Usunąć `init.d/cpu-performance` (przy jednym OPP nic nie robił, a przy
turbo-OPP ustawiałby performance bez sensu).

### Krok 16: Overclock na sprzęcie, częstotliwość się nie zmienia (2026-12-05/06)

Test właściciela (UART + TFTP `_Overclock`):
- `mr80x-oc list`: boost 1104-1704 dostępny, 37-40°C, błędy 0.
- `ramp 60`: pętla awk 18.39 s przy 1008, 18.43 s przy 1104 (oczekiwane
  16.79), 18.38 s przy 1200 (oczekiwane 15.57). Czyli brak przyspieszenia.
- Po `set 1512`: scaling_cur_freq = cpuinfo_cur_freq = 1512000, clk_summary:
  a53pll, apcs_alias0_clk_src i apcs_alias0_core_clk = 1512 MHz, gpll0 800.
- dmesg: "Running at unlisted initial frequency: 799999 kHz, changing to
  1008000". Bootloader zostawia CPU na GPLL0.

Analiza kodu (apss-ipq6018.c, clk-alpha-pll.c, 6.18.66):
- Notifier jest na `apcs_alias0_clk_src`. PRE przełącza mux na GPLL0
  (src 4), a POST/ABORT z powrotem na APSS_PLL_EARLY (src 5) przez
  `clk_rcg2_mux_closest_ops.set_parent`, czyli BEZ wiedzy CCF. clk_summary
  pokazuje więc stan CCF, a nie rejestru. Liczby z Linuksa nic nie dowodzą.
- Stromer `set_rate`: zapis L/alpha, PLL_UPDATE, czekanie na update i lock.
  Brak clampu w determine_rate.
- Hipotezy: (1) CPU po każdej zmianie stoi na GPLL0 800 MHz (POST nie
  wraca), więc baza "1008" też jest fałszywa; (2) PLL nie przestraja się
  mimo nowego L; (3) blokada sprzętowa/fuse.
- Obraz NIE ma narzędzi do rozstrzygnięcia: `CONFIG_DEVMEM` off, busybox bez
  devmem, `CONFIG_PERF_EVENTS` off (PMU `arm,cortex-a53-pmu` jest w dtsi).

Test bez rebuildu (rozróżnia (1) od (2)): świeży boot i pomiar pętli PRZED
jakimkolwiek `mr80x-oc` (cpufreq już ustawił 1008 przez CCF, czyli
zmianą rodzica, a nie samym PLL), potem `set 1704` i `off`. Jeśli czas
po boot < czas po off, to (1). Jeśli wszystko równe, to (2) albo (3).

Proponowany build diagnostyczny `Overclock-diag` (czeka na "buduj"):
Overclock + `CONFIG_KERNEL_PERF_EVENTS=y` + pakiet perf (`perf stat -e
cycles` daje rzeczywiste MHz) + `CONFIG_KERNEL_DEVMEM=y` + busybox devmem
(odczyt CFG RCG 0x0b111054, src_sel bity 8-10; rejestry a53pll) + pr_info
w notifierze (index, err).

Wynik testu z kroku 16 (2026-12-06, świeży boot, pętla awk 20M):
`off` (przy 1008 to no-op, bez zmiany zegara) 93.89 s, `set 1704` 93.91 s.
- Hipoteza (1) odpada: gdyby po zmianie CPU spadał na GPLL0 800 MHz, przebieg
  przy 1704 byłby ok. 26% WOLNIEJSZY (ok. 118 s), a jest identyczny.
- Zostaje: (2) PLL się nie przestraja, (3) blokada, albo (4) mux NIGDY nie
  przełącza się na a53pll (indeks src 5 może być zły dla IPQ5018) i CPU
  przez cały czas chodzi na GPLL0 800 MHz, także w "1008" dumb AP.
  (4) dotyczyłoby też dumb AP (CPU 20% wolniejszy niż myślimy).
- Rozstrzygnie dopiero `Overclock-diag` (perf cycles + devmem). Czeka na "buduj".

Build `Overclock-diag` (2026-12-06, na "builduj" właściciela):
`exp/build-exp.sh Overclock-diag`, baza przypięta `REV=a396f385` (ta sama
co Overclock; `upstream_tree` przyjmuje teraz `REV`). Łatka
`exp/oc/1000-clk-qcom-ocdiag-logging.patch`: dmesg "ocdiag:" przy probe APSS
(soc_id, CMD/CFG RCG, src_sel), w notifierze (akcja, indeks, err, CFG po
zapisie) i w Stromer set_rate (L, alpha, enabled, MODE, USER_CTL, wynik
update/lock, L_VAL po). Uwaga z kodu: Stromer `set_rate` przy
`!clk_hw_is_enabled` wraca BEZ PLL_UPDATE, czyli nowe L nie zostaje
zatrzaśnięte. To mocny kandydat na hipotezę (2); log "enabled 0" to pokaże.
Test: `dmesg | grep ocdiag`, `perf stat -e cycles -a sleep 5` przy 1008 i
1704 (cykle/5 s/2 rdzenie = MHz), `devmem 0x0b111054` (CFG, bity 8-10 =
src: 4 GPLL0, 5 a53pll).
Wynik: `dzisiajnoweexp/openwrt-qualcommax-ipq50xx-mercusys_mr80x-v2-initramfs-uImage_Overclock-diag.itb`,
13 115 612 B, sha256 265eaaea98cdefb5d04a77cada427c59604434b83f28fea06bb87a8e0774d541.
Sprawdzone: 0999 + 1000 w jądrze, 7 turbo OPP, PERF_EVENTS/ARM_PMU/DEVMEM=y,
/usr/bin/perf, busybox z devmem, mr80x-oc. Na sprzęcie nietestowane.

Wynik Overclock-diag (2026-12-06, właściciel):
- **SoC to IPQ0509** (`soc_id 504`, nie IPQ5018 447). Niższa wersja chipu.
- Boot: bootloader zostawia mux na GPLL0 (CFG 0x401, src 4), a53pll już
  ustawiony na 1008 (przy boot brak set_rate, CCF tylko przełącza mux na
  src 5, CFG 0x501).
- `set 1704`: notifier OK (src 4 -> 5), a53pll `enabled 1`, MODE 0x80000007
  (lock), PLL_UPDATE ret 0, lock ret 0, L_VAL odczytany 71 (=1704 MHz).
  CFG po wszystkim 0x501. Hipoteza "enabled 0" i hipoteza "mux nie wraca"
  odpadają.
- perf (pętla awk, task-clock): **1.007 GHz przy 1008 i przy 1704**.
- Wniosek: rejestr L przyjmuje wartość, PLL raportuje lock, a rdzeń dalej
  ma 1008 MHz. Kandydaci: sprzętowy limiter częstotliwości dla IPQ0509
  (fuse), PLL ignorujący L powyżej limitu, albo CPU taktowany inną drogą niż
  ten mux. Następny test (devmem, bez rebuildu): ręcznie mux na GPLL0 (czy
  CPU spada do 0.8 GHz) i ręczne obniżenie L do 35 (840 MHz). Jeśli w dół
  działa, a w górę nie, to limit sprzętowy.
- Rejestry: APCS RCG CMD 0x0b111050 (bit0 UPDATE, bit1 ROOT_EN), CFG
  0x0b111054 (bity 8-10 src). a53pll Stromer 0x0b116000: MODE +0, L +8,
  USER_CTL +0x18, STATUS +0x28; PLL_UPDATE = bit 22 MODE.

Rewizja (2026-12-06): test devmem z dynamicznym L był bez sensu, bo `m()` bez
task-clock liczy tylko cykle, a te przy stałej pracy są stałe (~2.03e9).
Nowa główna hipoteza zamiast "fuse IPQ0509": **dynamiczna zmiana L
(PLL_UPDATE) na zwykłym Stromer IPQ5018 nie przestraja VCO**. Upstream
IPQ5018 ma jeden OPP, więc `clk_alpha_pll_stromer_set_rate` na tym PLL nigdy
nie był używany do zmiany częstotliwości. Objawy pasują: L czyta się 71, lock
nie spada ani na chwilę (lock ret 0 natychmiast), zegar dokładnie 42x24.
IPQ5332 (Stromer Plus) robi pełną sekwencję: MODE=0, L, BYPASSNL,
RESET_N, czekanie na lock, OUTCTRL. Test devmem tej sekwencji (CPU w tym
czasie na GPLL0, z warunkiem lock przed powrotem muxa): L35 (840), L46
(1104), L42. Jeśli działa, fix = łatka zamieniająca set_rate a53pll IPQ5018
na sekwencję jak stromer_plus (nowy build na "buduj").

**POTWIERDZONE (2026-12-06, devmem + perf):** mux GPLL0 = 0.800 GHz,
pełna sekwencja (MODE 0, L, MODE 2, MODE 6, lock 0x80000006, MODE 7):
L35 = 0.839 GHz, L46 = 1.103 GHz, L42 = 1.007 GHz. Przyczyną było to, że
dynamiczny PLL_UPDATE na Stromer IPQ50xx nie przestraja VCO, a nie fuse IPQ0509.
Fix: `exp/oc/1001-clk-qcom-apss-ipq-pll-ipq50xx-full-relock.patch`
(a53pll: `clk_alpha_pll_stromer_ops` -> `clk_alpha_pll_stromer_plus_ops`,
dokładnie przetestowana sekwencja; notifier 0999 parkuje CPU na GPLL0).
Dotyczy tylko a53pll IPQ5018 (gcc-ipq5018 bez zmian). Dry-run OK, nie
zbudowane. Następny build "Overclock2" = Overclock + 1001 (+ ewentualnie
OPP przycięte do maksimum z rampy devmem). Rampa devmem: przed nią
umount tp_data + ubidetach (niestabilny CPU nie może pisać do UBI).

Rampa devmem (2026-12-06, pełna sekwencja, 2 s stresu gzip|md5 na 2 rdzeniach
+ pomiar perf): 1200 OK 1.200 GHz 41C, 1296 OK, 1392 OK, 1512 OK 1.512 GHz
42C, **1608 = kernel Oops/panic w <1 s** (losowe "paging request", stack
corrupted; typowy objaw za wysokiego zegara przy stałym 1.1 V). Granica
leży między 1512 a 1608. 1512 przeszło tylko 2 s, więc to jeszcze nie jest
dowód stabilności. Rozsądny cel do pracy ciągłej to 1392 (jeden stopień
zapasu), do potwierdzenia `mr80x-oc test 1392 600`.

Przygotowany `Overclock2` (`exp/build-exp.sh Overclock2`, NIE zbudowany):
baza a396f385, 0999 + 1001, `exp/oc2/opp-turbo.dtsi-block` (5 OPP
1104-1512), `exp/oc2/files` = mr80x-oc z: `ghz()` (perf, realne GHz w
list/set/test), `ubi_off()` przed każdym zegarem >1008 (umount tp_data +
ubidetach, żeby niestabilny CPU nie pisał do flasha), test/ramp domyślnie
60 s. Config: KERNEL_PERF_EVENTS + perf (bez devmem i bez 1000 ocdiag).

OC bez rebuildu (2026-12-06): na obrazie Overclock-diag funkcja `oc <MHz>`
(devmem, pełna sekwencja, limit 1512, wielokrotności 24) + `st <s>` (stres
gzip|md5 na 2 rdzeniach, status co 30 s). Gotowy blok do wklejenia jest w
odpowiedzi z tej daty. Nie mieszać z `mr80x-oc` (ten idzie przez dynamiczny
PLL_UPDATE i rozjeżdża stan). cpufreq/CCF myślą, że jest 1008, i nic
tego nie zmienia (boost off, jeden OPP).

### Krok 17: CoreMark na routerze (2026-12-06)

`tools/coremark/coremark` (1 wątek) i `coremark2` (2 wątki, pthread):
eembc/coremark 1f483d5b (ta sama wersja co feed packages), statycznie,
toolchain upstream gcc 15.3 musl, `-O2 -mcpu=cortex-a53`, ITERATIONS=0
(sam dobiera ok. 10-20 s). sha256 coremark ad9ed4851e15adf1…, coremark2
85df679040182e66…. Pobieranie na router: wget z
http://192.168.1.44:8080/f/exp/tools/coremark/<plik>.
Uwaga: obraz Overclock-diag (stock upstream) ma lan 192.168.1.1 static,
czyli konflikt z Cudy (.1, MAC 80:af:ca:…). Przed wget: flush br-lan i adres .111.

Przy pobieraniu źródeł: resolver VM to 192.168.1.53 (`domain lan`),
port 53 odpowiadał "connection refused" (host żyje, MAC 08:8a:f1:xx:xx:xx).
Pobrane przez `--resolve` z 1.1.1.1. Do wyjaśnienia z właścicielem: czy
.53 to jego główny DNS? Jeśli tak, fallback dumb AP 192.168.1.53 z
kroku 7/8 KOLIDUJE z jego DNS-em.

Wynik CoreMark (2026-12-06, Claude przez SSH root@192.168.1.111 na prośbę
właściciela "podepnij się"; obraz Overclock-diag, zegar przez devmem,
coremark2 = 2 wątki, UBI odłączone):

| Zegar | perf | CoreMark (2 rdzenie) | Zysk | Czas | Temp |
|---|---|---|---|---|---|
| 1008 MHz | 1.008 GHz | 6 775 | - | 17.7 s | 42C |
| 1392 MHz | 1.392 GHz | 9 377 | +38.4% | 12.8 s | 44C |
| 1512 MHz | 1.510 GHz | 10 153 | +49.9% | 21.7 s | 43C |

Wszystkie "Correct operation validated". Skalowanie liniowe z zegarem
(3.36 CoreMark/MHz/rdzeń), więc pamięć nie ogranicza. 1512 przeszło ok. 22 s
pełnego obciążenia obu rdzeni bez błędu, ale to nadal nie test długi.

### Krok 24: soak 1392 MHz pod ruchem (2026-12-07, bez UART)

Router na nssmax (.111, tryb C: bez irqbalance, steering 1, 2.5G). Zgoda
właściciela na ryzyko zawieszenia. Watchdog -> NAND
(dumb AP z kroku 7, fallback .120), więc DNS bezpieczny.
`tools/soak.sh 1392 60`: mr80x-oc set 1392 (perf 1.392 GHz, 42 C), iperf3
VM -> router -P4 i -P4 -R jednocześnie (porty 5301/5302), stan co minutę,
logi `logs/soak-1392-<data>/`.
Przebieg 1 (soak-1392-1206-2135): 6 min pod obciążeniem (45-47 C, load ~9)
i wtedy padła VM buildu (crash hosta przy projekcie xeon-oc). Router przeżył:
potem ok. 3.5 h bezczynnie na 1392, uptime 7:26, dmesg czysty. Przebieg 2
(soak-1392-1207-0112, 01:12-02:12): **60 min OK**. Zegar cały czas 1392,
temp 46 -> 51 C (max), load ~9.5, dmesg bez błędów, router nie zwolnił.
Jednocześnie router RX 565 Mbit/s + TX 391 Mbit/s (średnio z 3600 s,
237 + 164 GB). Wniosek: **1392 stabilne pod pełnym ruchem**, to zegar do
pracy (klocek oc). 1512 tylko do benchmarków. Router wrócił na 1008.

### Krok 25: powtórka eksperymentów od zera, najpierw OC (decyzja właściciela 2026-12-08)
Właściciel: "Powtórzymy wszystkie eksperymenty", start od OC. **Soak 60 min (krok 24) NIE
jest uznawany i nie wracamy do niego.** Pierwszy test: surowy przegląd częstotliwości
(bez ruchu sieciowego, bez soaku): 1008 (baza) -> coremark2 -> 1104 -> coremark2 -> 1200
-> coremark2 -> 1296 -> coremark2 -> 1392 -> coremark2 -> 1512 -> coremark2. Każdy krok
osobnym poleceniem SSH (limit 60 s): `mr80x-oc set <MHz>` (realne GHz z perf, temp),
`coremark2` (wynik, "Correct operation validated", czas). Stop przy pierwszym błędzie,
zwisie albo braku walidacji. Obraz: dumbap-best (P1 + oc + narzedzia), Wi-Fi wyłączone.
Warunek: właściwy zasilacz (patrz "Zasilanie routera").
**Wynik przeglądu (2026-12-08 23:47-23:49, "tak do it", dumbap-best, Wi-Fi wyłączone,
`tools/ocstep.sh <MHz>`, log `logs/ocsweep-1208/`):**

| MHz | realnie (perf) | CoreMark 2 wątki | zysk | czas | walidacja | temp przed/po |
|---|---|---|---|---|---|---|
| 1008 | 1.008 GHz | 6 778 | - | 17.7 s | OK | 38/40 C |
| 1104 | 1.103 GHz | 7 426 | +9.6% | 16.2 s | OK | 39/40 C |
| 1200 | 1.200 GHz | 8 061 | +18.9% | 14.9 s | OK | 39/41 C |
| 1296 | 1.296 GHz | 8 715 | +28.6% | 13.8 s | OK | 40/42 C |
| 1392 | 1.390 GHz | 9 350 | +37.9% | 12.8 s | OK | 40/42 C |
| 1512 | 1.512 GHz | 10 169 | +50.0% | 21.6 s | OK | 40/43 C |

Skalowanie liniowe (ok. 3.36 CoreMark/MHz/rdzeń), wyniki zgodne z krokiem 17. Potem
`mr80x-oc off` (1008). Zasilacz w czasie testu: 12 V / 1.5 A (właściciel).
Właściciel: jeśli 1512 przejdzie, jeszcze jeden próg -> 1608 MHz (L=67) wymaga buildu
(dumbap-best nie ma devmem, OPP kończą się na 1512). W 2026-12-06 rampa devmem padła na
1608, ale być może przez zasilacz 5 V/0.6 A.
Właściciel: "dodajmy 2 progi" -> klocek `klocki/oc-1608-1704` (1608 i 1704 MHz, turbo OPP).
Build: dumbap-best + oc-1608-1704 ("Tak do it", make 23:51-00:04, 2026-12-09):
`/home/claude/openwrt/out/mr80x-v2-2g-dumbap-best-oc1704-6.18.66-initramfs.itb`, 14 185 508 B,
sha256 67a85b0dc827bf576e1091bd59e636ba230903a2c65e6c6c622a7860a51a326e. verify: OPP 1608/1704
po 1, turbo-mode 7, reszta jak dumbap-best. Nietestowany. Sweep 1512 -> 1608 -> 1704
(`tools/ocstep.sh`) wymaga nowej zgody; stop na pierwszym błędzie, potem `mr80x-oc off`.
**Próba sweepu na oc1704 (2026-12-09 00:52, "tak do it"):** obraz wstał (OPP 1008 + boost 1104-1704,
governor performance z init.d/cpu-performance, 49 C). Pierwszy krok `mr80x-oc set 1008` (pomiar
bazowy) -> SSH zerwane, cichy zwis, 00:53:09 U-Boot (watchdog), start z NAND (.53, potem trunk
martwy, DNS OK). **Przyczyna: błąd kolejności w `mr80x-oc` pin():** `echo 1 > boost` przy
governorze performance natychmiast podnosi policy max do NAJWYŻSZEGO turbo OPP (1704 MHz), zanim
skrypt obniży max. Na starym obrazie top = 1512 (stabilne), więc błąd był niewidoczny. Czyli
skok 1008 -> 1704 MHz przy 1.1 V zawiesza SoC w kilka sekund (dowód niestabilności 1704,
przynajmniej przy nagłym skoku). Poprawka w `klocki/oc/files/usr/sbin/mr80x-oc`: boost włączany
pod schedutil (idle -> najniższy OPP), od razu `scaling_max_freq=<cel>`, potem min/max i dopiero
performance. Jądro ma tylko governory performance i schedutil. Obrazy zbudowane przed 00:55
2026-12-09 (dumbap-best, oc1704, pagefrag) mają STARY skrypt: na oc1704 używać poprawionej kopii
(`OCCMD=/tmp/mr80x-oc tools/ocstep.sh`).
**Sweep na oc1704 z poprawionym skryptem (2026-12-09 00:58-00:59, "tak do it", 12 V/1.5 A, Wi-Fi off):**
| MHz | realnie | CoreMark | zysk | czas | walidacja | temp przed/po |
|---|---|---|---|---|---|---|
| 1008 | 1.008 | 6 752 | - | 17.8 s | OK | 49/50 C |
| 1512 | 1.512 | 10 163 | +50.5% | 21.6 s | OK | 49/51 C |
| 1608 | - | - | - | - | **oops** | - |
1608: kilka sekund po przełączeniu `Unable to handle kernel execute from non-executable memory at
virtual address dffbbbc0840a3194` (uptime 99.66 s), potem cisza i 00:59:42 U-Boot (watchdog), start
z NAND. **Wniosek: 1512 MHz to ostatni stabilny próg przy 1.1 V; 1608 i 1704 niestabilne** (1704
zawiesiło SoC już przy chwilowym skoku). Napięcie rdzenia (pytanie właściciela 2026-12-09): stałe, bez sterowania z softu. DTS producenta (GPL,
qcom-ipq5018.dtsi + mp03.1) nie ma ŻADNEGO regulatora ani cpu-supply, OPP "uV (fixed)" 1.1 V; brak CPR.
Podniesienie napięcia = tylko mod sprzętowy (rezystor sprzężenia przetwornicy na PCB, układ nieznany,
bez pomiaru multimetrem i chłodzenia odradzane). Klocek oc-1608-1704: odrzucony. Logi:
`logs/ocsweep-1209/`, UART `/home/claude/openwrt/mr80x-dumbap/logs/debug-1208/uart.txt`.
**Oględziny płytki (właściciel, 2026-12-09, router wyłączony; zdjęcia `foto/2026-12-09-plytka/01-09.jpg`):**
odczyt ze zdjęć, NIEpotwierdzony pomiarem. Przetwornice step-down (buck) w SOT-23-6 z dławikiem obok:
- U15 (zdj. 07/08): napis `JWM3L` / `5V0dG`; dławik ekranowany (srebrny), kondensatory wyjściowe C395-C397,
  obok R171/R176 (prawdopodobnie dzielnik sprzężenia FB) i C392/C393. Stoi tuż przy ramce ekranu SoC,
  nad śrubą radiatora HS7 (zdj. 01) = główny kandydat na szynę SoC (rdzeń albo DDR).
- Drugi układ z tym samym drugim wierszem (zdj. 06, lewy górny róg, ucięty; czarny dławik, R106-R112, C236).
- U43 (zdj. 09): napis `CS10M` (albo `CSIOM`), duże kondensatory i duży czarny dławik przy SW1 =
  najpewniej pierwsza przetwornica z 12 V wejścia.
- "JW" na początku napisu to prefiks JoulWatt (SOT-23-6: JW + kod części, drugi wiersz = data/partia),
  ale kodu "M3L" nie znaleziono w sieci (wyszukiwanie 2026-12-09), więc układ i jego Vref są nieznane.
Inne: SoC Qualcomm (IPQ5018) z kwarcem JWT 48 MHz; `2301` (Q12, Q13) = P-MOSFET (klucze zasilania,
prawdopodobnie FEM); `H1A` (Q10 i inne) = mały tranzystor SOT-23; `8239SD` i `8531HE` (QFN) = najpewniej
FEM-y Wi-Fi, nie regulatory. Plan identyfikacji: (1) wyłączony router, ciągłość od wyjścia dławika każdej
przetwornicy do dużych kondensatorów wokół SoC (C3, C9-C11, C48, C18/C19); (2) włączony, pomiar V na
wyjściu (masa na śrubie HS7); szyna ok. 0.9-1.1 V przy SoC = rdzeń; (3) dopiero wtedy datasheet i dzielnik.
Rekomendacja Claude: mod napięcia nie poprawia dumb AP (CPU nie jest wąskim gardłem Wi-Fi, max ~68% na
rdzeń przy HE40), a 1608 vs 1512 to tylko +6%; ryzyko uszkodzenia SoC. Identyfikacja = tylko wiedza.
**Właściciel 2026-12-09: "for fun" próbuje 2 GHz (vmod).** Ustalenia/plan Claude:
- PLL: 1704 = L 71 się zablokował; 2 GHz = L 83 (1992) albo 84 (2016), nieznane, czy VCO Stromer tyle da.
- Moc CPU ~ f*V^2: 2 GHz przy 1.3 V = ok. 1.85x mocy z 1512/1.1 V (radiator pasywny).
- Vmod bezpiecznie: rezystor stały + trymer wielo-obrotowy SZEREGOWO, razem RÓWNOLEGLE do dolnego rezystora
  dzielnika (FB->GND). Urwany przewód = powrót do napięcia fabrycznego; zwarty trymer = rezystor stały
  ogranicza maksimum. Nie ruszać górnego rezystora (rozwarcie = pełne napięcie wejściowe na rdzeniu).
  Vout = Vref*(1+Rg/Rd); Vref zmierzyć na węźle dzielnika przy pracy.
- Kroki +25 mV, pomiar multimetrem, CoreMark + walidacja na kolejnym OPP. Granica proponowana przez Claude
  1.20 V (ok. +9%), 1.25 V tylko krótko. 2 GHz przy bezpiecznym napięciu mało prawdopodobne.
- Soft: obraz best-oc1704 ma już OPP 1608/1704 (stary mr80x-oc z błędem pin(): wgrywać poprawiony z
  klocki/oc do /tmp). OPP 1800-2016 = nowy build (zgoda).
- Właściciel ma potencjometr wieloobrotowy. Podłączenie: suwak zwarty z jednym końcem (reostat; utrata
  styku suwaka = pełna oporność = najmniejsza zmiana), szeregowo rezystor stały, całość równolegle do
  dolnego rezystora; przewody krótkie i skręcone, z dala od dławika (węzeł FB łapie zakłócenia).
  Wzór: Rd' = Rg*Vref/(Vout-Vref), Rrównoległy = Rd*Rd'/(Rd-Rd'). Przykład (nie pomiar!): Vref 0.6 V,
  Rg 10k, Rd 12k (1.1 V): stały 40k = max ok. 1.25 V, z potem 100k zakres ok. 1.14-1.25 V.
- **Pomiary właściciela (U15 JWM3L, wyłączony, 2026-12-09):** śruba HS7 = masa (ramka piszczy). Kondensatory
  przy U15: końce od strony układu = masa; te końce do C41 (zdj. 02) 0.1 ohm (to masa-masa, NIE dowód
  szyny). R171 = 56.4k, R176 = 56.3k (w układzie). Dwa identyczne odczyty = typowy efekt pomiaru w układzie:
  gdy szyna ma do masy małą oporność (obciążenie SoC), oba odczyty = Rg||Rd. Wtedy bez znajomości Vref:
  **dV = Vout * 56.3k / Rrównoległy** (bo Vref*Rg = Vout*(Rg||Rd)). Gdyby szyna miała dużą oporność do masy,
  efekt jest 2x mniejszy, więc wzór jest bezpieczny (zawyża dV). Dla Vout 1.1 V: +0.1 V = 620k, +0.15 V = 413k,
  start +25 mV = ok. 2.5M. Potencjometr musi być rzędu 2M, żeby startować blisko fabrycznego napięcia.
  NIE mierzyć FB na żywo: ześlizgnięcie sondy zwierające dolny rezystor = FB do masy = maksymalne napięcie
  na SoC. Do zrobienia: oporność wyjścia (drugi koniec C39x) do masy, wyjście do C41 (koniec nie-masowy),
  który z R171/R176 jest dolny, wartość potencjometru, Vout na żywo (1.35 V = DDR3L, nie ruszać).
- Potencjometr właściciela: Baoter 3296 (seria 3296W, 25 obrotów; wartość = kod 3-cyfrowy, jeszcze nieznany).
  Zakres z rezystorem stałym 430k szeregowo, przy Vout 1.1 V: 205 (2M) +25..+144 mV, 105 (1M) +43..+144,
  504 (500k) +67..+144, 104 (100k) +117..+144 mV. Przy pocie <= 500k: zamiast tego kolejne rezystory stałe
  (2.2M ok. +28 mV, 1M +62, 620k +100, 430k +144 mV).
- Kod potencjometru: **W202 = 2 kOhm = NIE NADAJE SIĘ** (równolegle do dolnego 56k: dV = 1.1*56.3/2 = ok. +31 V,
  czyli przetwornica na maksimum = spalony SoC). W szeregu z górnym rezystorem tylko ok. +20 mV, a rozwarcie
  tam = maksymalne napięcie. Zalecenie: 3296W-205 (2M) + 430k stały albo same rezystory stałe po kolei.
- **Vout U15 (JWM3L) = 1.37 V (pomiar właściciela 2026-12-09) = zasilanie RAM DDR3L (1.35 V), NIE rdzeń.**
  Nie ruszać. Szukamy dalej: drugi układ JW (zdj. 06, lewy górny róg, czarny dławik), potem pozostałe
  dławiki na płytce (szeroki kadr całej płytki). Rdzeń SoC spodziewany ok. 0.9-1.1 V.
- **Drugi układ JW (zdj. 06, lewy górny róg, czarny dławik): Vout = 1.092 V (pomiar właściciela 2026-12-09).**
  Zgadza się z OPP 1.1 V = najpewniej rdzeń SoC. Niepotwierdzone: może też być 1.1 V rdzenia RTL8367S.
  Do zrobienia: ciągłość wyjścia do nie-masowych końców C41/C3/C48 (zdj. 02), oporność wyjścia do masy,
  zdjęcie z bliska okolicy układu (rezystory dzielnika, okolice R106-R112), pomiar dzielnika w układzie.
  Pomiar: wyjście 1.092 V do masy = 800 ohm; kondensator przy SoC 2 ohm (do masy? do wyjścia? niejasne).
  Jeśli oba "do masy", to RÓŻNE szyny (ta sama szyna = ta sama oporność do masy z każdego punktu): wtedy
  1.092 V może zasilać np. RTL8367S, a szyna 2 ohm przy SoC (bardzo mała oporność = typowa dla rdzenia CPU)
  ma inną przetwornicę (kandydat: U43 przy SW1 z dużym dławikiem). Rozstrzyga pomiar napięcia na tym kondensatorze.
  SPROSTOWANIE: ten koniec kondensatora przy SoC ma 0 ohm do masy = to po prostu jego koniec masowy.
  Wniosek o różnych szynach nieważny. Do zmierzenia drugi koniec (do masy i do punktu 1.092 V).
- **Pomysł właściciela 2026-12-09: zewnętrzna przetwornica buck ustawiona na 1.15 V wpięta w kondensator szyny,
  a na zasilaczu laboratoryjnym minimalny prąd jako bezpiecznik.** Ocena Claude: ODRADZANE. 1.15 V samo w sobie OK
  (+5%, poniżej granicy 1.20 V), ale sposób zły: (1) dwie przetwornice równolegle walczą (układ na płytce trzyma
  1.092 V, synchroniczny buck może pobierać prąd z wyjścia albo wejść w OVP; układ M3L nieznany); (2) kolejność
  włączania: zewnętrzne 1.15 V przy wyłączonym reszcie SoC = zasilanie wsteczne przez diody ESD, możliwe uszkodzenie
  bez dużego prądu; (3) tani moduł: utrata styku potencjometru = pełne Vin na wyjściu; LM2596/XL4015 nie zejdą
  poniżej ok. 1.23-1.25 V; (4) długie przewody, brak pomiaru napięcia przy SoC. Ograniczenie prądu nie chroni przed
  przepięciem (chip ginie od napięcia, zanim prąd wzrośnie; tryb CC obniża napięcie = brownout, nie odcięcie).
  Ma sens jako ochrona przed zwarciem przy pomiarach: limit ok. 20-30% ponad pobór routera pod CoreMarkiem.
  Zalecana droga bez zmian: potwierdzić szynę (napięcie na nie-masowym końcu kondensatora przy SoC na żywo, potem
  na wyłączonym 0 ohm do punktu 1.092 V), zmierzyć dzielnik przy drugim układzie JW (R106-R112), mod rezystorem
  równolegle do dolnego (awaria = powrót do fabrycznego), kroki +25 mV.
- **Research 2026-12-09 (prośba właściciela: jak ludzie zmieniali napięcie rdzenia IPQ5018):** brak jakiegokolwiek
  opisu vmod IPQ5018/IPQ5000 (EN, CN 恩山/CSDN, RU 4PDA). Brak publicznego datasheetu i schematu (NDA Qualcomm).
  Strona 101chips podaje VDD_CORE 1.0 V +-3% (niewiarygodna, sprzeczna z OPP 1.1 V i pomiarem 1.092 V).
  kuncy7 issue #78: IPQ5000 przy 1.1 V ma granicę 1248-1272 MHz (rozrzut egzemplarzy). Moduł AcSiP AI5018H
  (IPQ5018): tylko wejście 12 V (10.8-13.2), pin VDD1V95_PMU 1.95 V dla Ethernetu, ok. 5 W przy TX 2x2; o rdzeniu nic.
  Gdzie szukać (wiedza ogólna Claude): spód płytki pod SoC (kondensatory odsprzęgające pod BGA = wszystkie szyny SoC),
  szyna rdzenia = najmniejsza oporność do masy, najwięcej kondensatorów, największy dławik blisko SoC.
  Uwaga: 800 ohm do masy na szynie 1.092 V to dużo jak na rdzeń CPU; podejrzenie, że to nie rdzeń, rośnie.
- **Research 2026-12-09: inne płytki z IPQ5018 (szukanie toru zasilania rdzenia).**
  - Najbliższy krewny: TP-Link Archer AX55 v1 (IPQ5018 + QCN6122 + RTL8367S, grupa TP-Link jak Mercusys).
    Zdjęcia wewnętrzne FCC: FCC ID 2AXJ4AX55, dokument 5422587 (ok. 5 MB, fccid.io / fcc.report). Z VM i przez
    WebFetch: 403 (blokada botów) -> właściciel musi pobrać w przeglądarce i wrzucić na VM; obrazy z PDF wyciągnę
    pypdf (scratchpad/pylib). Inne FCC z IPQ5018: Archer AX72 Pro 2AXJ4AX72PRO, Linksys MX5500 2AYRA-03639.
    Wątek forum AX55 (158384, 309 postów, JSON ?print=true działa z VM): zdjęcia tylko okolic UART (JP1, Q5, R30/R105).
  - Xiaomi AX6000 i Redmi AX5400 (IPQ5018): osobny PMIC MPS **MP5496** (droższe konstrukcje). MR80X ma tańsze, osobne
    przetwornice JW. Zdjęcia AX6000 (xiangtaole.com, 600x450): każda przetwornica stoi tuż przy układzie, który zasila
    (QCN9024: dwa dławiki 1R0 przy ekranie; DDR: SOT-23-6 + dławik 2R2 przy RAM); spód płytki pod SoC gęsto obsadzony.
    Na MR80X zgodnie z tym: U15 (DDR 1.37 V) przy HS7 obok SoC/RAM. Rdzeń: szukać przetwornicy z dławikiem 0.47-2.2 uH
    przy ekranie SoC. Nasze zdjęcia 01-09 to zbliżenia; potrzebne szerokie zdjęcie obu stron płytki.
- **Zdjęcia właściciela 2026-12-10** (`foto/2026-12-10-zasilanie/10-17.jpg`, kolejność od 1000004151 do 1000004158):
  - U12 `JWN6J`/`5X32G` + L18 4R7; wejście C360-C362; dzielnik w okolicy R154/R155/R157/R159, C557; TVS8 (10, 17).
  - U11 `E6I0G` + L17 (największy dławik); wejście C350/C352/C353; wyjście rząd ok. C354-C359; FB R150/R153/R156/R158,
    C348/C351/C555; przy śrubie HS6 i układzie QFP z nóżkami (U6, najpewniej RTL8367S) (16).
  - `CSIOM` (U1x, nie U43 z SW1, druga sztuka) + dławik 4R7 pod nim; C371-C373, C376, C378-C382, R161-R167, C556;
    obok Q1/Q10 `H1A`, FB4, QFP U6 (11, 12, 15).
  - drugi `JWN6J` przy SPI-NAND ESMT + L20 4R7; wyjście C384-C389, TVS10; R160/R163/R166/R168, C370/C390 (13, 14).
  - Kody JWN6J, E6I0G, CS10M nie do znalezienia w sieci (2026-12-10). Wszystkie dławiki 4R7 (przy 12 V wejścia nie
    rozróżnia szyn). Razem znane przetwornice: U15 JWM3L 1.37 V (DDR), JW 1.092 V (zdj. 06), U12, U11, CSIOM, JWN6J
    przy NAND, U43 CS10M przy SW1. Następny krok: napięcie na końcu każdego dławika dalej od układu (na żywo, masa
    HS6/HS7, limit prądu), potem oporność do masy na wyłączonym. Rdzeń = ok. 0.9-1.1 V z najmniejszą opornością.
- **2026-12-10: właściciel "zjarał" U11 (napis `EG1OG`/`E6I0G`, nie do znalezienia w sieci)** przy pracach przy płytce
  (zdj. `foto/2026-12-10-zasilanie/18-u11-spalony.jpg`). Na zdjęciu: przypalone miejsce między U11 a C353 (prawy górny
  róg układu, w miejscu małego kondensatora 0603 widocznego na zdj. 16). Przebieg zdarzenia NIEZNANY (zapytano).
  Ryzyko: przetwornica z przebitym górnym tranzystorem podaje 12 V na swoje wyjście (co zasila L17, nieznane).
  Zalecenie Claude: nie włączać bez limitu prądu; najpierw pomiary oporności na wyłączonym (wejście C350/C353 do masy,
  wyjście L17 do masy, wejście do wyjścia), potem próba z limitem ok. 0.2-0.3 A. Naprawa: ustalić rozkład nóżek
  z płytki (VIN, SW, GND, FB, EN, BST) i napięcie szyny z dzielnika, dobrać zamiennik SOT-23-6 albo dawcę.
- **2026-12-10 pomiar właściciela: U11 `EGI0G` zwarty do masy (< 1 ohm)**, punkt pomiaru niedoprecyzowany (wejście,
  wyjście czy nóżka). Plan Claude: wyzerować sondy; sprawdzić gniazdo 12 V do masy (czy to ta sama szyna); zdjąć
  spalony mały kondensator przy C353 i zmierzyć; zdjąć U11 i zmierzyć (zwarcie znika = winny U11); jeśli zostaje:
  wstrzyknięcie napięcia (zasilacz 1.0 V, limit ok. 1 A, na zwartą szynę; grzeje się winny element). Po zdjęciu U11:
  zdjęcie padów i ścieżek -> rozkład nóżek -> zamiennik; dzielnik R150/R153/R156/R158 -> napięcie szyny.
- **Przyczyna (właściciel 2026-12-10): "próba zwarciowa"** = celowe zwarcie przy włączonym zasilaniu (sprawdzenie, czy
  limit prądu zasilacza ochroni). Wynik: U11 przebity (< 1 ohm do masy) + spalony mały element obok. Potwierdza ocenę
  z 2026-12-09: limit prądu zasilacza nie chroni układów na płytce (kondensatory na płytce rozładowują się od razu).
  Zbliżenie: `foto/2026-12-10-zasilanie/19-u11-zblizenie.webp` (kropka = nóżka 1, lewy dolny róg przy napisie poziomo).
