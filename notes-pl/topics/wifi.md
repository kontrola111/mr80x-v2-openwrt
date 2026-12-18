# Temat: Wi-Fi: pomiary i ustawienia

Szczegóły przeniesione dosłownie z `openwrt/CLAUDE.md` (podział 2026-12-09, decyzja właściciela).
Czytaj, gdy pracujesz nad: iperf3 przez AP, kanały, HE20/HE40, noscan, skan sąsiadów, frame_mode 1/2, CPU per rdzeń przy ruchu Wi-Fi.
Zasady, stan i wnioski: `/home/claude/openwrt/CLAUDE.md` (wczytywany zawsze).
Nowe ustalenia z tego tematu dopisuj TUTAJ, a jednozdaniowy wniosek także w głównym pliku
(sekcja "Najlepsze znane rozwiązania").

---

**Pierwszy test Wi-Fi na 12 V (2026-12-08 23:55, "tak do it"):** dumbap-best, frame_mode=2
(domyślny), governor nieruszany (schedutil po mr80x-oc off, zegar 1008 i tak stały),
irqbalance on, steering 0, AP MR80X-test WPA2 HE20 kanał 11. Telefon 4a:63:44:xx:xx:xx
połączony 23:55:51, iperf3 z Termuxa do VM .44: **upload 30.0 Mbit/s (42 retr), download
32.1 Mbit/s**. Router PRZEŻYŁ (uptime 785 s, ruch ok. 130/146 MB). Potwierdza zasilacz
jako przyczynę zwisów. Stacja: sygnał -19 dBm (telefon przy routerze), tx do telefonu HT
MCS7 72.2 Mbit/s SGI (nie HE!), rx od telefonu VHT-MCS8 NSS1 78 Mbit/s. Telefon w Termuxie
ma adres 192.168.4.2 (VPN?). Kanał 11 ma sąsiada na kanale 8 z -25 dBm. Log:
`mr80x-dumbap/logs/wifi12v-1209/`. Następnie: telefon 2-3 m, pomiar per-rdzeń, kanał 1,
frame_mode 2 vs 1.
**Test Wi-Fi z PC Wi-Fi 6 (2026-12-09 00:07-00:08, 12 V, "tak do it"):** dumbap-best,
frame_mode=2, schedutil (1008 MHz), irqbalance on, steering 0, AP MR80X-test WPA2 HE20
kanał 11, txpower 20 dBm. PC 4c:82:a9:xx:xx:xx (192.168.1.105), -33..-35 dBm, tx/rx
HE-MCS 11 HE-NSS 2 = 286.7 Mbit/s (max HE20 2x2), expected throughput 244.8 Mbit/s.
Telefon nadal podłączony (bez ruchu). iperf3 PC <-> VM .44, 10 s, CPU = średnia busy (prawie
całość to softirq):
| Test | Mbit/s | CPU0 | CPU1 |
|---|---|---|---|
| PC -> VM (Wi-Fi RX), 1 strumień | 171 | ~38% | ~17% |
| VM -> PC (Wi-Fi TX), 1 strumień, 75 retr | 160 | ~15% | ~23% |
| PC -> VM, 4 strumienie | 155 (149 odebrane) | ~33% | ~17% |
| VM -> PC, 4 strumienie, 894 retr | 187 (183) | ~19% | ~30% |
Wnioski: CPU NIE jest wąskim gardłem przy HE20 (max ~42% na rdzeń), limit to kanał/PHY
(~65% PHY 286.7). Odbiór z Wi-Fi obciąża CPU0 (IRQ ath11k), nadawanie do Wi-Fi CPU1 (IRQ
eth1). We wszystkich 4 testach spadek do ~130-140 Mbit/s w 4-6 s (zakłócenia albo skan
klienta, nieustalone). Kanał 11: busy 21% czasu aktywnego (sąsiedzi). Przy HE40 (~2x)
CPU0 przy uploadzie doszedłby do ~80-90%: wtedy rozkład IRQ/steering będzie miał
znaczenie. Log CPU: `mr80x-dumbap/logs/wifi12v-1209/cpu-pc.tsv`.
**HE40 na siłę (2026-12-09 00:10-00:12, "tak do it"):** `uci set wireless.radio0.htmode=HE40;
uci set wireless.radio0.noscan=1; uci commit wireless; wifi` (initramfs, w RAM). Kanał 11
HT40- (drugi kanał 7, center 2452). PC: 573.5 Mbit/s HE-MCS 11 NSS 2 40 MHz, -37..-39 dBm,
expected 491 Mbit/s. Reszta jak wyżej (frame_mode 2, irqbalance, steering 0, 1008 MHz).
| Test | Mbit/s | CPU0 | CPU1 |
|---|---|---|---|
| PC -> VM, 1 strumień | 309 (305) | ~60% | ~36% |
| VM -> PC, 1 strumień, 210 retr | 229 (227), wahania 150-291 | ~23% | ~37% |
| PC -> VM, 4 strumienie | 280 (276) | ~57% | ~29% |
| VM -> PC, 4 strumienie, 1347 retr | 285 (282) | ~29% | ~54% |
HE40 daje +60..+80% względem HE20. Max chwilowo 68% na rdzeń, CPU nadal NIE jest wąskim
gardłem (upload ~0.2% CPU0 na Mbit/s, czyli limit CPU0 ok. 500 Mbit/s). Wykorzystanie PHY
ok. 50-55%: zakłócenia (sąsiad kanał 8 -25 dBm nachodzi na oba kanały 40 MHz), kanał busy
35% z czego obcy ok. 11%. **frame_mode=2 działa z ruchem** (brak ostrzeżeń ath11k w dmesg,
parametr 2). MemAvailable po testach 38.9 MB (przed AP 59.9 MB, z AP bez ruchu 58.6 MB).
**Skan sąsiadów (2026-12-09 00:15, `iw dev phy0-ap0 scan ap-force`, Cudy Wi-Fi wyłączone):**
sąsiad z kanału 8 -24 dBm = **ISP-4347_2.4G** (BSSID fc:40:09:xx:xx:xx, 802.11n HT20, TSF 69 dni,
czyli stale włączony; stoi tuż obok, najpewniej modem/router dostawcy internetu). Reszta: kanał 1
neighbour-AP-9 -54, neighbour-AP-3 -58, neighbour-AP-10 -71, neighbour-AP-1 -83; kanał 5 T-Mobile -74;
kanał 11 neighbour-AP-8 -77, ZyXEL -79, ISP-3631 -80, ISP-5999 -85 (40 MHz). Nasz HE40 na 11
(HT40-, 2432-2472 MHz) nachodzi na ISP-4347 (2437-2457) prawie w całości. Kanał 1 HT40+
(2402-2442) dotyka go tylko krawędzią, ale dzieli kanał 1 z neighbour-AP-9/Orange (-54/-58).
Pełny skan: `mr80x-dumbap/logs/wifi12v-1209/scan-0015.txt`.
**Kanał 1 HE40 (HT40+, 2402-2442; 2026-12-09 00:17-00:18, "tak do it"):** PC 573.5 Mbit/s tx,
rx 458.8 (HE-MCS 9), -36 dBm. Wyniki (kanał 11 HE40 w nawiasie): PC -> VM 198 (309), przez
7 s ok. 250, potem spadek do ~70 (zakłócenie); VM -> PC 223 (229); PC -> VM x4 273 (280);
VM -> PC x4 291 (285), 1570 retr. CPU podobnie (max ~57% CPU0). Kanał busy 49%, w tym obcy
ok. 20% (na 11: ok. 11%). **Wniosek: kanał 11 HE40 jest lepszy albo równy** (mniej obcego
czasu antenowego mimo nachodzącej ISP-4347). MemAvailable 37.0 MB.
**frame_mode 1 vs 2, kanał 11 HE40 (2026-12-09 00:21-00:22, "tak do it"):** `echo 1 >
/sys/module/ath11k/parameters/frame_mode; wifi`, potem z powrotem `echo 2; wifi` (działa w
locie w obie strony, gdy obraz wstał z 2). CPU = średnia w stanie ustalonym, suma = CPU0+CPU1:
| Test | fm2 Mbit/s | fm2 CPU0/CPU1 | fm2 %/Mbit | fm1 Mbit/s | fm1 CPU0/CPU1 | fm1 %/Mbit |
|---|---|---|---|---|---|---|
| PC -> VM | 309 | 62/37 | 0.32 | 320 | 67/37 | 0.33 |
| VM -> PC | 229 | 24/37 | 0.27 | 236 | 26/40 | 0.28 |
| PC -> VM x4 | 280 | 60/31 | 0.33 | 333 | 69/37 | 0.32 |
| VM -> PC x4 | 285 | 31/54 | 0.30 | 306 | 33/60 | 0.30 |
**Wniosek: frame_mode 2 nie daje mierzalnej oszczędności CPU** (koszt ok. 0.3% CPU na Mbit/s
w obu trybach, różnice w szumie); przepustowość zależy od powietrza. frame_mode 2 zostaje
(działa, nie szkodzi). Limit CPU dla uploadu: CPU0 ok. 0.21%/Mbit, czyli ok. 470 Mbit/s;
w czystym eterze HE40 2x2 (~400-450 TCP) CPU0 byłby na granicy, wtedy pomoże steering/RPS.
RAM: MemFree 81.8 MB przed AP -> 54.9 MB po testach (Wi-Fi ok. 27 MB), MemAvailable 33 MB
(SUnreclaim 16 MB). MemAvailable spada po każdym `wifi` (38.9 -> 37.0 -> 32.9 MB): do
sprawdzenia, czy to wyciek przy przeładowaniu, czy stan buforów RX.