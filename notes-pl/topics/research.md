# Temat: research (offload, GPL producenta, pomysły)

Szczegóły przeniesione dosłownie z `mr80x-exp/CLAUDE.md` (podział 2026-12-09, decyzja właściciela).
Czytaj, gdy pracujesz nad: research sprzętowego offloadu, GPL MR80X v2.30, pomysły eksperymentalne.
Zasady, stan i wnioski: `/home/claude/mr80x-exp/CLAUDE.md (importuje główny)` (wczytywany zawsze).
Nowe ustalenia z tego tematu dopisuj TUTAJ, a jednozdaniowy wniosek także w głównym pliku
(sekcja "Najlepsze znane rozwiązania").

---

### Krok 9: research sprzętowego offloadu (2026-12-04), folder `dzisiajnoweexp/`

Właściciel: nowe buildy do `dzisiajnoweexp/`, budować dopiero po pozwoleniu.
Pytanie: łatka na natywny sprzętowy offload pakietów.
- IPQ5018 **nie ma bloku PPE** (kuncy7, forum 253014 #8). Upstreamowy PPE
  (PR #24806, zmergowany 2026-10-26) dotyczy tylko IPQ807x/IPQ60xx.
- GMAC IPQ5018 = stmmac `snps,dwmac` (rdzeń 3.x, nie GMAC4), więc stmmac nie
  ma tu TSO. Sterownik dwmac-ipq5018 nie ustawia multi-queue ani TSO. Checksum
  offload (COE) zależy od dma_cap. Sprawdzić `ethtool -k eth1`.
- Jedyny realny offload Wi-Fi bez NSS to ath11k `frame_mode=2` (już w buildach).
- Jedyna droga sprzętowa to **NSS kuncy7** (github.com/kuncy7/openwrt-nss-edma,
  gałąź c3po-tag-8021q, feed nss-packages ipq50xx-rebase). Daje NSS FW
  (zamknięty), ECM, wifili (oba radia na ścieżce NSS), rtl8365mb z tag_8021q
  (RTL8367S na AX55 v1). Grupa `256m`: NSS FW 12.2-156, profil "low", ath11k
  256M, ok. 8 MiB rezerwacji, coherent_pool=512K. **MR80X nie jest
  wspierany ani wspomniany.** Brak liczb RAM/stabilności z płyt 256 MB, a
  jeden tester na 256 MB miał 30-35 Mbit/s. Wymaga
  `ath11k-firmware-ipq5018-qcn6122`, include `ipq5018-nss.dtsi`, pakietu
  nss-tools-dwmac. Autor: "not upstreamable". qosmio: IPQ50xx bez sukcesu.
- Wniosek: dla dumb AP 2.4 GHz to port na inną bazę (fork + feed), a nie
  łatka. Ma duże ryzyko na 256 MB, a zysk jest niepewny (CPU i tak nie jest
  pewnym wąskim gardłem przy 2x2 2.4 GHz). Najpierw zmierzyć 01/09 (iperf3 +
  top).

### Krok 10: jak robi to soft producenta (GPL MR80X v2.30, 2026-12-04)

Źródło: https://static.mercusys.com/gpl/GPL_MR80Xv220260611065620.tar.gz
(364 MB, pobrane do scratchpada sesji, czytane, nic nie uruchamiane).
Konfiguracja produktu: `Iplatform/build/product_configs/MR80Xv2/`.
- Baza: QSDK SPF 11.4 (`ilq-11-4_cs_qca`), **jądro 4.4**, target
  `ipq_ipq50xx_QSDK_256`, `CONFIG_KERNEL_IPQ_MEM_PROFILE=256`
  (`ARCH_IPQ256M`, build ID LM256).
- Wi-Fi: **zamknięty sterownik qca-wifi** (WIFI_TARGET_WIFI_3_0 + cnss2),
  NIE ath11k. Układ pamięci Q6 jest więc inny (q6_ipq5018_data
  0x4c000000/13 MiB, m3_dump, etr, q6_qcn6122_data1), a rezerwacja 48 MiB
  też jest przy 256M. Nie porównywać 1:1 z naszymi 27 MiB dla ath11k.
- Offload: NSS w pełnym zestawie. kmod-qca-nss-dp (GMAC przez NSS
  data-plane), qca-nss-drv, **ECM premium**, shortcut-fe (SFE), nss-crypto,
  qdisc, pppoe, gre, vxlan itd. ssdk w wersji `nohnat`.
  **bridge-mgr NIE jest wybrany** (jest tylko w DEFAULT). Nie da się
  potwierdzić z GPL, czy most Wi-Fi<->Ethernet jest akcelerowany: skrypty
  Wi-Fi są zamknięte (`wireless-script_MEM_SIZE=256M`).
- Pamięć 256M (qcom-ipq5018-memory.dtsi, mp03.3): **NSS 8 MiB** pod adresem 0x40000000,
  u-boot 2 MiB, SBL 1 MiB, smem 1 MiB, TZ 4 MiB. bootargs przy 256M:
  `swiotlb=1` **bez `coherent_pool=2M`** (512M+ ma 2M). My mamy
  `coherent_pool=2M`. Kandydat do eksperymentu: 512K (jak kuncy7) albo
  brak, czyli ok. 1.5 MiB odzysku. To `bootargs-append`, nie Q6 `boot-args`.
- Switch: w jądrze 4.4 stare sterowniki swconfig rtl8367/rtl8367b +
  `include/linux/rtl8367.h`. Switch nie jest na ścieżce NSS.
- Wniosek: producent = NSS FW + ECM/SFE + zamknięte Wi-Fi na 4.4. Ich
  odpowiednik na 6.18 to fork kuncy7 (NSS + ath11k wifili). Producent
  pokazuje, że NSS na 256 MB mieści się w 8 MiB rezerwacji.
- Do sprawdzenia: github.com/jerome3389-a11y/cr880x-ipq5000-nss (fork
  kuncy7, kernel 6.18, NSS 12.5-210), nieczytane.

### Krok 11: pomysły eksperymentalne (research 2026-12-04)

Ustalenia z kodu (zweryfikowane):
- `cpu_opp_table` IPQ5018 ma JEDEN punkt: 1008 MHz. Producent też (apss
  clk: 800 i 1008 MHz). Governor `performance` niczego nie zmienia, a
  overclocka nie ma czym zrobić.
- ath11k AHB: NAPI na `alloc_netdev_dummy` per irq_grp (ahb.c ~566), więc
  nie ma sysfs `threaded`. W 6.18 jest `dev_set_threaded(dev,
  NETDEV_NAPI_THREADED_ENABLED)`, a mt76 używa tego samego.
- memory-mode 1 i 2 mają te same num_vdevs/num_peers po stronie hosta
  (core.c ~2768). Mode 2 wyłącza tylko coldboot cal, więc dla RAM hosta to
  bez znaczenia.
- Kernel: PREEMPT_NONE, HZ=100, BPF_SYSCALL+JIT=y, NET_CLS_BPF jako moduł
  (kmod-sched-bpf).
- bridger (nbd, w drzewie `package/network/services/bridger`) to szybka
  ścieżka mostu przez eBPF tc. Brak danych o ath11k/DSA i o zysku.

Lista pomysłów przedstawiona właścicielowi (do decyzji, nic nie budowane).

### Krok 14: co można wyciągnąć z GPL producenta (pomysły, 2026-12-04)

Źródło: `/home/claude/mr80x-backup-2026-12-04/scratchpad/gpl/dl/`
(tar.gz + `list.txt`, 146 131 plików). Przedstawione właścicielowi jako lista:
1. `pause` w obu `fixed-link` łącza CPU (gmac1 i port 6) w DTS dumb AP: dziś
   go nie ma. Fork kuncy7 (AX55 v1, RTL8367S, 2.5G) zmierzył bez pause 466
   zamiast 940 Mbit/s uplinku Wi-Fi i 13% strat UDP w switchu; producent
   włącza pause w swoim sterowniku. Kandydat do dumb AP (2 linie DTS).
2. SDK Realteka w U-Boot producenta: `qca/src/u-boot-2016/drivers/net/
   rtl8367s`, `rtl8367sc`, `rtl8367/dal/rtl8367c` (init SerDes/HSGMII).
   Do porównania z 714/779 i backportem rtl8365mb.
3. Konfiguracja LED portów switcha w tym SDK (tylko jeśli diody źle działają).
4. `qca/src/linux-4.4/arch/arm64/boot/dts/qcom/qcom-ipq5018-thermal.dtsi`:
   progi temperatur (do limitów OC).
5. sysctl/pamięć 256M producenta (`package/base-files/files/etc/sysctl.conf`
   i reszta), m.in. min_free_kbytes.
6. DTS rodziny `qcom-ipq5018-mp03.*` (GPIO, reset switcha) do kontroli naszego DTS.
Zamknięte i niedostępne: qca-wifi, firmware Wi-Fi, skrypty Wi-Fi.
Czeka na wybór właściciela.

### Krok 27, punkty 15-20: research 2026-12-09 (okres ok. 2026-12-04..09 + tło)

Źródła czytane przez WebSearch i agenta web-fetch (tylko odczyt). **Uczciwie: w ostatnich 4-5 dniach
prawie nic nowego nie wyszło** (najnowsze wydanie kuncy7 to 2026.11.27; wątki i PR-y poniżej są z
sierpnia-listopada). Daty przy każdym punkcie.

**15. 256 MB + ath11k (najważniejsze dla dumb AP)**
- PR openwrt #24254 (eisbaw, page_frag per ring RXDMA; łatki 950 IRQ + 951 frag cache): **nadal
  otwarty** (ostatnia aktywność ok. 2026-12-02). Zgłoszone wyniki: MX4200 v1 bez łatki OOM po ok. 89 min,
  z łatką 6 h i MemAvailable 81-121 MiB; MX4200 v2: 0 restartów watchdoga przez 18 dni (bez łatki 3 w 4 dni);
  Davolink DVW-632X (IPQ5018 + 2x QCN6122) MemAvailable nie spadł poniżej ok. 157 MB przez 7+ dni
  (to ostatnie z niezweryfikowanego streszczenia). Testowany fw 2.9.0.1-02146, my mamy 2.7.0.1-01744.
  Nasz klocek ath11k-pagefrag = 960/961 (ta sama łatka), czeka na test.
- kuncy7 PR #50 (fanha99, zmergowany 2026-10-26): **osobny page_frag_cache na każdy pipe CE**. Bufory RX CE
  idą z dev_alloc_skb() i wolny pipe (WMI, pktlog) przypina 32 KiB kawałek. Pomiar page_owner na CR8806
  (IPQ5018 + QCN6122, 256 MiB): przypięte 16.5-17.9 MiB -> 4.3 MiB, przepustowość bez zmian. Autor: nie
  zależy od NSS. **Uzupełnia nasz pagefrag (RXDMA), nie dubluje go.** Kandydat na klocek `ce-pagefrag`.
- Wątek forum 252380 (Gameplayer-1-8, MR80X v2, sierpień-październik): post 3 "pamięć nigdy nie była
  problemem", post 20 każe użyć 911 z TX_COMP 8192, RXDMA_BUF 2048, monitor 128/128 (MemAvailable 0 -> ok.
  32 MB). c127dev (post 21): 2500base-x wstaje 8/8 przy zgodnym phy-mode po obu stronach. Post 22:
  MR80X v2 jest w mainline z wyłączonym Wi-Fi (938f67a5).
- Wątek 247147 (yanko-yankulov, marzec, 2x MR80X v2.20): 3 ringi RX 4096/1024/4096 po ok. 2 KiB; dwa
  zmniejszone do 128. Wynik: ok. 30-40 MiB available, 5 GHz UDP ok. 600 Mbit/s bez zmian względem 4K.
- kuncy7 PR #2 (gusfm, EX511 v2, zmergowany 2026-09-15): ringi pod 256M: RXDMA_BUF 4096->512, ERR_DST
  1024->128, MONITOR_DESC 4096->128, REFILL 2048->512; mdt_loader GFP_KERNEL (= nasza 0829).
- Sply-Dev AX23 v2 v0.6-test (nietestowany na sprzęcie): ringi LOWMEM tylko przy fw-memory-mode 2:
  RXDMA_BUF 512 (IPQ5018), ERR_DST/MON 128, MON_STATUS 512; 0013 usuwa zapas wyrównania ringów
  (ok. 0.9 MiB ciągłej pamięci na radio).
- **Nasz 911** (dumb AP): TX_COMP 24576, monitor 128/128, **RXDMA_BUF zostaje 4096**. Wszyscy inni
  schodzą z RXDMA_BUF do 512-2048. Kandydat na klocek `rings-lowmem` (RXDMA_BUF 1024, ERR_DST 128,
  MON_DESC 128, REFILL 512); dla 2.4 GHz 2x2 (max ok. 300 Mbit/s) 1024 x 2 KiB i tak wystarczy z zapasem.

**16. NSS / offload (forki)**
- kuncy7 releases: 2026.11.17 (zawieszki przewodowe to EEE na stanowisku zgłaszającego, nie FW NSS),
  2026.11.20 (12.5-210 std / 12.2-156 256m), 2026.11.23 (wybór FW przy starcie: <384 MB = 12.2-156,
  nadpisanie przez uci), 2026.11.24 (Lite-On WPX8324), 2026.11.27 (512 MB = profil 512M, mesh offload),
  2026.11.28 (RTL8367S, np. AX55 v1, zalewał ruchem inne porty mostka = wolny gigabit), 2026.11.30
  (auto-restart FW Wi-Fi jak w main), **2026.12.07** (w oknie: baza main 2026-12-06, kernel 6.18.66,
  nowe płyty 256m: TP-Link Archer Air R5 v1, Cudy P5 z U-Boot-mod; obrazy 256m "Not tested by us").
  MR80X/Mercusys nadal w żadnej grupie.
- Uwaga z README forka (tylko streszczenie wyszukiwarki, niezweryfikowane; w wydaniach brak): przy FW
  single-PD radio 2.4 GHz po kilku minutach przestaje kończyć nowe asocjacje, gdy włączony offload Wi-Fi.
  Dla klocka nss-wifi: testować asocjacje po >10 min.
- Wiele klonów forka (Colours-ATK, lysujy cr8806, tvliving, hzjnet, tribhoon); MR80X nadal nie wspierany.

**17. Bliźniacze konstrukcje IPQ5018**
- Xiaomi AX3000T RD03v2 (forum 252985): 2.4 GHz działa, bez crashy ath11k (status, bez liczb).
- Xiaomi AX6000 (issue openwrt #25268): radio IPQ5018 2.4 GHz pokazuje ok. 100% CCA/OBSS busy i błędy
  RXTD_OTA, radio ath10k obok 0.5%. **Sprawdzić u nas `iw dev wlan0 survey dump`** (czy busy ma sens).
- TP-Link Archer AX53 EU v1 (wiki): 2.4 GHz asocjacja i ruch działają, HE i przepustowość niepotwierdzone.
- TP-Link HX510 (forum 255114): port qualcommax, też czeka na #25153.
- Nikt nie publikuje liczb przepustowości 2.4 GHz na IPQ5018 (nasze 230-310 Mbit/s HE40 to rzadkie dane).

**18. OC / napięcie IPQ5018**
- kuncy7 PR #34 (nicefile, WIP, OC przez DTS), forum 248857 (25.12.2, 1.3 GHz domyślnie),
  kontrola111/mr80x-v2-overclock (nasze repo, 1512 MHz). Wszyscy: stałe 1.1 V, brak cpu-supply w DTS,
  więc opp-microvolt nic nie robi. Stromer PLL potwierdza zmianę L, a dalej chodzi na starej częstotliwości
  (to łata nasza 1001 full relock).
- **Nikt nie testował IPQ5018 powyżej 1.5 GHz ani z podniesionym napięciem.** Vmod rdzenia = teren
  nieznany. Ryzyko: SoC bez pomiaru temperatury rdzenia pod obciążeniem.
- PR openwrt #24653 (zawieszenie SoC po probe CMN PLL) i #25386 (namiltd, zawieszenie przy wyłączaniu
  gpll0_main): ważne dla 0999, która parkuje CPU na GPLL0.

**19. Firmware i 2.4 GHz**
- GL-B3000 (forum 210771 s. 39): fw 2.12 i 2.9 działają jak 2.7, 2.6 nie wstaje. qosmio daje 2.12 w
  ath11k-firmware-ipq5018. PR openwrt #25529 (linux-firmware 20260622) przenosi fw IPQ5018 do
  linux-firmware. Kandydat na klocek `fw-2.12` (tylko 2.4 GHz, osobny test RAM i stabilności).
- kuncy7 PR #70: ath11k zgłasza tx rate wybrany przez rate control (kosmetyka statystyk).

**20. Upstream**
- PR #25153 (779, SerDes po conduit up): otwarty (forum HX510 ok. 2026-11-03). c127dev twierdzi, że sam
  zgodny phy-mode daje 8/8. PR #26597 (c127dev, UNIPHY przy probe gmac, MR80X v2): martwy port CPU / FCS
  18/51 startów -> 0/32 przy sekwencji z pcs_init. namiltd PR #142 (rtl8365mb family D SerDes, UNIPHY
  2500base-x). Szczegóły 26597 i 25153: patrz dopisek niżej (drugi odczyt).
- **PR #26597 (c127dev, otwarty, namiltd zatwierdził 2026-11-19)**: nowa funkcja
  `qca_uniphy_pcs_preconfig()` wołana z dwmac-ipq5018 przy probe GMAC (z phy-mode z DT), zamiast przy
  pierwszym ndo_open conduitu. Powód: **U-Boot MR80X v2 oddaje UNIPHY w SGMII (MODE_CTRL 0x421, MISC2
  0x70), a trunk chodzi w 2500base-x**. Wynik autora (MR80X v2, pętla restartów z NAND): martwy port CPU
  albo błędy FCS w 18/51 startów -> 0/32. Inni: AX55 v1 2/15 -> 0/23 i 14/70 -> 0/40; H3C RC3000 v3
  4/7 -> 0/8. Pliki: `files/include/linux/pcs/pcs-qca-uniphy.h` + glue dwmac-ipq5018.
  **To najpewniej nasz "martwy trunk = restart".** Kandydat na klocek `uniphy-probe` (dumb AP, P1),
  razem z 779 (inna rzecz: kolejność SerDes po stronie switcha).
- PR #25153 (779): otwarty od 2026-09-13, MR80X v2: 2/12 złych startów bez, 0/16 z łatką. Ma go zastąpić
  wersja namiltd w #19644. Nic nie mówi, że #26597 go zastępuje (to dwie różne strony łącza).
- Issue #25268 (otwarte od 2026-09-19): radio IPQ5018 2.4 GHz (AX6000, fw 2.6) ok. 100% CCA busy, beacon
  failure 92/96, RXTD_OTA rośnie; drugi AX6000 nie powtarza (27-34%). Ruijie RG-MA3063 (IPQ5018 +
  QCN6122): RX clear 75-89%, PPDU OK 12/3500, działało RX tylko na łańcuchu 1, chain mask trzeba ustawić
  w BDF. **U nas: sprawdzić `iw dev phy0-ap0 survey dump` i statystyki fw; nasze 230-310 Mbit/s mówi, że
  problem nas raczej nie dotyczy**, ale tłumaczyłoby słabszy kanał 1.
- kuncy7 PR #70 (zmergowany 2026-11-10): ath11k bierze tx bitrate tylko z PPDU z rate control (bit 31
  USER_RATE TLV); bez niego "tx bitrate 6 Mbit/s" na bezczynnej stacji. Kosmetyka `iw station dump`.
- main qualcommax 2026-12-06: "disable pointer authentication and SVE" (cały target) + seria cpr4 dla
  IPQ6018/IPQ8074 (nie nasz SoC). Nie ma go w naszej bazie (22c74e20 = 2026-12-03); kuncy7 2026.12.07
  już go ma (baza 2026-12-06).

**Wnioski dla dumb AP (kolejność wg zysku/ryzyka):**
1. Klocek `uniphy-probe` (#26597): usuwa losowy martwy trunk 2.5G. Mała łatka, upstream ją zatwierdza.
2. Test obrazu pagefrag2 (już zbudowany w kolejce) + nowy klocek `ce-pagefrag` (kuncy7 #50, port na
   upstream ath11k) na kolejną rundę: razem pokrywają oba źródła przypiętych stron.
3. Klocek `rings-lowmem`: RXDMA_BUF 4096 -> 1024 (+ ERR_DST/MON_DESC 128, REFILL 512). Odzyskuje
   ok. 6 MiB na samym ringu RXDMA i zmniejsza przypinanie stron. Bezpieczny dla 2.4 GHz 2x2.
4. Klocek `fw-2.12` dopiero po ustabilizowaniu RAM (zmienia zbyt wiele naraz).
5. OC > 1512 i vmod: brak cudzych danych, eksperyment na własne ryzyko (temat oc).
