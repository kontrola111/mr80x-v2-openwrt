# Temat: budowanie obrazów dumb AP

Szczegóły przeniesione dosłownie z `openwrt/CLAUDE.md` (podział 2026-12-09, decyzja właściciela).
Czytaj, gdy pracujesz nad: build, łatki, DTS, profil, .config, nakładka files/, obrazy w out/ i dzisiajto/, kroki 1-8 (w tym rezerwacja Q6 i pierścienie ath11k), plan 2026-12-07, buildy best/debug/oc1704/pagefrag.
Zasady, stan i wnioski: `/home/claude/openwrt/CLAUDE.md` (wczytywany zawsze).
Nowe ustalenia z tego tematu dopisuj TUTAJ, a jednozdaniowy wniosek także w głównym pliku
(sekcja "Najlepsze znane rozwiązania").

---

## Ustalenia

### Krok 1: build stock (bez zmian), 2026-12-03

- Przechodzi. `openwrt-...-initramfs-uImage.itb` = 12 428 468 B, 137 pakietów.
- **Błąd w gałęzi:** profil nie miał `kmod-dsa-rtl8365mb` (jądro nie ma go
  wbudowanego, `# CONFIG_NET_DSA_REALTEK is not set`), więc obraz stock nie
  ma sterownika switcha, czyli nie działają porty LAN/WAN. Naprawione w
  `DEVICE_PACKAGES` razem z `kmod-mdio-gpio`. Stary obraz z README
  prawdopodobnie miał je dodane w .config.
- Komentarz w DTS przy `&mdio1` mówi o 1G SGMII, ale kod ma 2500base-x.
  Kod jest poprawny (README: 2.5G działa po e839879), komentarz jest nieaktualny.
- Komentarze "memory mode 2" przy `qcom,ath11k-fw-memory-mode = <1>` też są
  nieaktualne. Mode 1 = 8 vdev / 128 peer, dla AP w zupełności wystarcza.

### Krok 2: QCN6122 wyłączony, analiza rezerwacji pamięci

`&wifi1 { status = "disabled"; }`: ath11k nie sonduje radia, nie alokuje jego
pierścieni DP, a userpd 2 nie jest startowany. `boot-args` i `q6_region` bez
zmian.

Rezerwacja: `ipq5018.dtsi` (łatka 0189) daje `q6_region` = 0x4b000000 +
0x1b00000 (27 MiB). `ipq5018-qcn6122.dtsi` nadpisuje to na 0x3000000 (48 MiB),
czyli QCN6122 kosztuje **+21 MiB** (0x4cb00000..0x4e000000).

Co faktycznie leży w 48 MiB (nagłówki ELF firmware WLAN.HK.2.7.0.1-01744 oraz DT):

| Zakres | Co | Potrzebne dla 2.4 GHz |
|---|---|---|
| 0x4b000000-0x4b401000 | rootpd Q6 | tak |
| 0x4b500000-0x4b866000 | userpd1 (IPQ5018) | tak |
| 0x4b900000-0x4bd47000 | userpd2 (QCN6122 #1), ~4.3 MiB | nie |
| 0x4c06a000-0x4c247000 | userpd3 (QCN6122 #2, nieobecny) | nie |
| 0x4c400000 +256K | BDF IPQ5018 (`qcom,bdf-addr`) | tak |
| 0x4c440000-0x4c480000 | M3 IPQ5018 | tak |
| 0x4c4a0000-0x4c4e0000 | M3 QCN6122 | nie |
| 0x4d100000 +256K | BDF QCN6122 | nie |
| 0x4df00000 (do 0x4e000000) | M3 dump QCN6122 | nie |

CALDB nie jest używane (coldboot cal wyłączone, paddr 0), HOST_DDR też nie
(węzły wifi nie mają `memory-region`). Wszystko, czego potrzebuje 2.4 GHz,
kończy się na 0x4c480000, czyli mieści się w bazowych 27 MiB.

**Ocena:** zwolnienie 21 MiB (powrót `q6_region` do 0x1b00000, czyli
nieincludowanie `ipq5018-qcn6122.dtsi` albo nadpisanie `&q6_region` w DTS
płyty) jest **prawdopodobnie bezpieczne**, ale NIE zostało zastosowane:
- `boot-args` nadal deklarują QCN6122 na PCIE1 (UPD2), a ich nie zmieniamy.
  Nie wiadomo, czy rootpd tego firmware coś robi z tą informacją, zanim Linux
  zespawnuje userpd2. Musi to rozstrzygnąć test na sprzęcie.
- Usunięcie `ipq5018-qcn6122.dtsi` zmienia też compatible q6 (`ipq5018-q6-mpd`)
  i listę firmware, więc należałoby tylko nadpisać `&q6_region`, a dtsi zostawić.
Proponowany wariant testowy D: wariant zwycięski + `&q6_region { reg = <0x0
0x4b000000 0x0 0x1b00000>; };` w DTS płyty, boot-args bez zmian. Sukces = obie
`q6v5_wcss` / `userpd1` up, AP działa, w dmesg brak "segment outside" i crashy Q6.

### Krok 3: odchudzenie (decyzje)

`.config` w `mr80x-dumbap/config.dumbap`. Usunięte: dnsmasq, odhcpd-ipv6only,
odhcp6c (zarządzanie AP po IPv4 static, w dumb AP DHCPv6 jest zbędne),
firewall4, nftables-json, kmod-nft-offload (oraz zależne nf/nft), ppp,
ppp-mod-pppoe, USB (kmod-usb3/dwc3, płyta nie ma portu USB), e2fsprogs,
kmod-fs-ext4, losetup. LuCI w stocku i tak nie było.
Zamienione: wpad-basic-mbedtls -> wpad-mbedtls (802.11k/v/r). Dodane: iperf3.
Zostają: dropbear, logd, apk + ca-bundle + uclient-fetch (żeby dało się
doinstalować np. tcpdump), uboot-envtools, VLAN (CONFIG_VLAN_8021Q=y i
BRIDGE_VLAN_FILTERING=y wbudowane w jądro), kmod-dsa-rtl8365mb, kmod-mdio-gpio.

Firmware/BDF QCN6122 usunięte przez nowe pakiety, a nie przez łatanie
istniejących:
- `ath11k-firmware-ipq5018-qcn6122-2g`: ten sam Q6/M3 IPQ5018 z paczki
  2.7.0.1, bez `QCN6122/hw1.0/`. Celowo NIE `ath11k-firmware-ipq5018` z
  linux-firmware, bo to inna wersja firmware niż ta, z którą port był testowany.
  remoteproc (0805, `q6_wcss_load`) przy braku dodatkowego M3 robi `continue`.
  W dmesg pojawi się jedno "Direct firmware load ... QCN6122/hw1.0/m3_fw.mdt
  failed", co jest oczekiwane.
- `ipq-wifi-mercusys_mr80x-v2-2g`: tylko board-2.bin IPQ5018 (kopia tego samego BDF).
- `DEVICE_PACKAGES` profilu wskazuje teraz te pakiety. Profil jest więc
  2.4-only, tak samo jak DTS.

Nakładka `mr80x-dumbap/files` (kopiowana do `/files` przed buildem):
- `uci-defaults/90-mr80x-dumbap`: port `wan` dołączony do br-lan (4 porty w
  moście), usunięte interfejsy wan/wan6, ip6assign i ula_prefix,
  `packet_steering=1`. lan zostaje static 192.168.1.1/24, żeby obraz TFTP był
  osiągalny. Produkcyjnie: `uci set network.lan.proto=dhcp` (albo static w
  docelowej sieci).
- `init.d/cpu-performance` (S15): governor `performance` na obu rdzeniach,
  bo ścieżka danych jest ograniczona CPU.
- Konfiguracji wireless nie ruszamy (generuje się przy 1. starcie). Do testu:
  ```
  uci set wireless.radio0.htmode='HE40'; uci set wireless.radio0.channel='1'
  uci set wireless.default_radio0.ssid='test'; uci set wireless.default_radio0.encryption='sae-mixed'
  uci set wireless.default_radio0.key='...'; uci set wireless.default_radio0.ieee80211r='1'
  uci set wireless.default_radio0.ieee80211k='1'; uci set wireless.default_radio0.ieee80211v='1'
  uci set wireless.radio0.disabled='0'; uci set wireless.default_radio0.disabled='0'; uci commit; wifi
  ```
  HE40 na 2.4 GHz podwaja PHY rate, ale hostapd przy sąsiadach wróci do 20 MHz
  (bez `noscan`, celowo).

### Krok 4: warianty łatki 911 (2026-12-03)

(Rozmiary w tej tabeli są z pierwszej rundy, 101 pakietów. Aktualne obrazy
są opisane w kroku 6.)

Wszystkie z tym samym DTS/.config/nakładką. Różni je tylko dp.h (zweryfikowane
na rozpakowanym backports):

| Plik (`out/`) | Rozmiar [B] | TX_COMP | RXDMA_BUF | MON_BUF/DST |
|---|---|---|---|---|
| mr80x-v2-0-stock-both-radios-initramfs.itb | 12 428 468 | 8192 | 2048 | 128/128 |
| mr80x-v2-2g-dumbap-A-no911-initramfs.itb | 10 898 268 | 32768 | 4096 | 4096/2048 |
| mr80x-v2-2g-dumbap-B-911-orig-initramfs.itb | 10 898 672 | 8192 | 2048 | 128/128 |
| mr80x-v2-2g-dumbap-C-911-mononly-initramfs.itb | 10 898 936 | 32768 | 4096 | 128/128 |

| mr80x-v2-2g-dumbap-D-911-mononly-q6region27M-initramfs.itb | 10 898 676 | 32768 | 4096 | 128/128 |

Wariant D = C + `&q6_region { reg = <0x0 0x4b000000 0x0 0x1b00000>; };`
(rezerwacja 27 MiB zamiast 48 MiB, czyli +21 MiB dla Linuksa), boot-args bez
zmian (sprawdzone w DTB). Zbudowany tymczasowo: override NIE jest w DTS
w drzewie. Jeśli D działa na sprzęcie, dopisać ten blok na koniec
`ipq5018-mr80x-v2.dts`. Testować D dopiero po potwierdzeniu, że C działa,
żeby nie mieszać dwóch przyczyn awarii.

Dumb AP: 101 pakietów (stock 137). Manifesty A/B/C są identyczne.
Łatka wariantu C: `mr80x-dumbap/911-variant-C-monitor-rings-only.patch`.
W drzewie zostaje łatka 911 w wersji B (oryginał).

Oczekiwania przed testem: C powinno mieć prawie tyle wolnego RAM co B
(monitor to ~95% oszczędności), a nie ograniczać TX (DP_TX_IDR_SIZE =
TX_COMP). A przy jednym radiu powinno już nie dławić pamięci tak jak przy
dwóch (pomiar z dwoma radiami: MemAvailable 0 kB).
Do zmierzenia na sprzęcie: `free`, `/proc/meminfo` po `wifi up`, iperf3
TCP (1 i 4 strumienie, oba kierunki) klient Wi-Fi <-> host po kablu,
`top`/softirq podczas testu.

### Krok 6: odchudzanie pod RAM i przepustowość z roamingiem (2026-12-03)

Właściciel doprecyzował cel: chodzi o RAM w trakcie pracy, a priorytetem jest
maksymalna przepustowość kabel <-> 2.4 GHz z roamingiem.

Gdzie jest RAM (od największego):
1. Pierścienie DP ath11k: warianty A/B/C, łatka 911.
2. Rezerwacja Q6: wariant D, +21 MiB.
3. W teście initramfs cały rootfs leży w tmpfs (~20 MB, z czego 7.6 MB to
   firmware Q6). W docelowym obrazie squashfs na NAND rootfs NIE zajmuje
   RAM (najwyżej page cache, który da się zwolnić). **Pomiary wolnego RAM na
   initramfs są więc zaniżone o ~15-20 MB względem obrazu z NAND.**
   Segmentów firmware dla userpd2/3 (np. q6_fw.b16, 2.4 MB) NIE usuwam:
   qcom_mdt_load może wymagać wszystkich plików .bNN, ryzyko jest za duże
   jak na zysk tylko w initramfs.
4. Demony: kilka MB łącznie. Usunięte z obrazu: apk, ca-bundle,
   uclient-fetch, libustream, usign, openwrt-keyring (wyłączone
   CONFIG_SIGNED_PACKAGES), procd-ujail, procd-seccomp (wyłączone
   CONFIG_USE_SECCOMP), uboot-envtools. logd: log_size 32 KiB. sysntpd:
   `system.ntp.enabled=0` (sieć zarządzania nie ma bramy ani DNS).
   `disable` w uci-defaults nie wystarcza na initramfs, bo rc.d jest już
   wyliczone, dlatego flaga enabled. cron sam nie startuje bez crontabs.
5. Jądro: config IPQ50xx jest generyczny (USB/SCSI wbudowane, DEBUG_FS,
   KALLSYMS). Zysk rzędu kilkuset KB, a dotyka całego subtargetu. Na razie
   nie ruszane.

Przepustowość (CPU jest wąskim gardłem):
- `ath11k frame_mode=2` (Ethernet): firmware robi encap/decap 802.11<->802.3
  (mac80211 ustawia SUPPORTS_TX_ENCAP_OFFLOAD i RX_DECAP_OFFLOAD dla
  AP/STA), więc CPU nie buduje nagłówków 802.11. Ustawiane przez
  `/etc/modules.conf` (`options ath11k frame_mode=2`; kmodloader to
  obsługuje). Parametr jest czytany przy rejestracji hw, więc nie da się go
  przełączyć w locie. Stąd osobne warianty `-ethmode`.
- packet_steering=1, governor performance, brak netfilter na moście (bez
  firewall4 i bez br_netfilter).
- Mierzyć ruch PRZEZ AP (klient Wi-Fi <-> host po kablu). iperf3 na samym
  AP mierzy jego CPU, a nie przepustowość mostu.

Roaming: `/usr/sbin/mr80x-ap <ssid> <key> [mdid] [kanał] [htmode]`.
Ustawia: WPA2-PSK/CCMP, 802.11r FT-PSK (`ft_psk_generate_local=1`,
`ft_over_ds=0`, wspólne `mobility_domain`, bez list R0KH/R1KH), 802.11k
(neighbor i beacon report), 802.11v (bss_transition, wnm_sleep_mode),
disassoc_low_ack, country PL, domyślnie kanał 1 i HE40. Wszystkie AP w sieci
muszą mieć ten sam ssid, klucz i mdid. SAE świadomie pominięte (FT+SAE słabo
wspierane przez klientów).

Skrypt buildu: `mr80x-dumbap/build-variants.sh [A B C D C-eth D-eth]`,
logi w `$LOG` (domyślnie `mr80x-dumbap/logs`, nie commitować).
`mr80x-dumbap/config.dumbap` to krótki seed (NIE pełny .config).

Wyniki rundy 2 (90 pakietów, manifest identyczny we wszystkich wariantach;
q6_region i status wifi1 sprawdzone w DTB wyciągniętym z każdego .itb):

| Plik `out/mr80x-v2-2g-dumbap-...-initramfs.itb` | Rozmiar [B] | Pierścienie TX_COMP/RXDMA_BUF/MON | q6_region | frame_mode |
|---|---|---|---|---|
| A-no911 | 10 567 472 | 32768/4096/4096-2048 | 48 MiB | 1 (native wifi) |
| B-911-orig | 10 566 988 | 8192/2048/128-128 | 48 MiB | 1 |
| C-911-mononly | 10 567 264 | 32768/4096/128-128 | 48 MiB | 1 |
| D-911-mononly-q6region27M | 10 567 196 | 32768/4096/128-128 | 27 MiB | 1 |
| C-911-mononly-ethmode | 10 567 244 | 32768/4096/128-128 | 48 MiB | 2 (ethernet) |
| D-911-mononly-q6region27M-ethmode | 10 567 336 | 32768/4096/128-128 | 27 MiB | 2 |

rootfs initramfs: 18.9 MB (było 19.9 MB, stock ok. 26 MB).
Kolejność testów: C -> C-ethmode -> D -> D-ethmode, a A i B dla porównania
pamięci. Każdy krok zmienia jedną rzecz.

### Krok 7: nowa baza upstream main + jeden build (2026-12-03)

**Upstream ma oficjalny port MR80X v2** (938f67a5, Johan Alvarado, PR #24919).
Różnice względem naszego DTS:
- Wi-Fi i `q6v5_wcss` są WYŁĄCZONE ("256 MiB too few for ath11k"),
  memory-mode 2, inne `boot-args` (tylko QCN6122/UPD2), brak pakietu BDF.
- Link CPU: `sgmii` 1G. Autor przy 2500base-x widział martwy trunk w 2 na 12
  bootów (wyścig UNIPHY PLL, openwrt#25153).
- Brak jawnego `nand-ecc-strength` (upstream ma 0401 "default to 4-bit ECC").
- UART z pinctrl gpio28/29 (`blsp0_uart1`); nasz DTS celowo bez pinctrl.
- gmac0 wyłączony, conduit = eth0; MAC: 2.4 GHz = base-1, 5 GHz = base-2.
- Obraz: KERNEL_IN_UBI, factory.bin w kontenerze Mercusys fwup, sysupgrade A/B.

Decyzja: baza = upstream main. Bierzemy NASZ DTS (zasada właściciela), a z
upstreamu definicję obrazu, preinit tp_data i platform.sh. board.d/02_network
i caldata są dopasowane do naszego DTS (conduit eth1, eth0 = gmac0 + 4,
2.4 GHz = base + 2, bridge MAC stały). Nasze BDF (wariant
"MERCUSYS-MR80X-V2"); nowy ath11k nadal czyta starą nazwę
`qcom,ath11k-calibration-variant` jako fallback (core.c).

Łatki przeniesione z gałęzi 6.18 (cherry-pick -n, bez commitu):
- 478 spi-qpic-snand SET_FEATURE: **usunięta**, poprawka jest już w samym
  jądrze 6.18.64 (stable).
- 714-01/02 rtl8365mb reset 1 s + settle SerDes 98 ms: nakładają się z
  offsetem, sprawdzone ręcznie, że trafiają we właściwe funkcje (nowe
  backporty 942/943 rtl8365mb: VLAN/FDB/bridge offload/SGMII/HSGMII).
- 0402 ESMT bez OTP: zostaje dla pewności (przyczyna, czyli SET_FEATURE, jest
  już naprawiona).
- 911 ath11k: w drzewie wersja **C** (tylko monitor 128/128). Wszystkie
  łatki mac80211 nakładają się czysto na backports 7.2.
- 171bada (6.12 only): pominięta, upstream nie ma już 6.12.
- e6569e2 CMN PLL: już w upstream (86b584bd).

Projekt jedynego buildu:
- Rozmiar pierścieni jak w wariancie C. q6_region bez zmian (48 MiB):
  wariant D nie był testowany, więc nie łączymy dwóch niewiadomych.
- `frame_mode=2` (`/etc/modules.conf`). Fallback bez restartu:
  `echo 1 > /sys/module/ath11k/parameters/frame_mode; wifi`. Flagi hw są
  ustawiane przy rejestracji, a tryb vif w `update_vif_offload`
  (mac.c ~6893), więc zejście do native wifi w locie działa. W drugą stronę
  (1 -> 2) wymaga restartu.
- LuCI: luci-mod-admin-full + bootstrap + uhttpd(+ubus) + rpcd-mod-rrdns,
  HTTPS (px5g-mbedtls, libustream-mbedtls, samopodpisany certyfikat). Bez
  luci-app-firewall/ppp/package-manager. Dostęp z internetu: przez VPN na
  Cudy (WireGuard), NIE przez port forward na AP.
- Sieć: br-lan = lan1-3 + wan, `lan` proto dhcp (hostname MR80X-AP),
  `fallback` static 192.168.1.53/24 na br-lan, bez wan/wan6/ULA. DNS
  działa bez dnsmasq (boot linkuje /tmp/resolv.conf do resolv.conf.auto
  netifd), NTP zostaje włączone.
- irqbalance włączony, packet_steering=0 (wybór właściciela; da się
  przełączyć w LuCI: Network -> Interfaces -> Global network options).
- governor performance (init.d/cpu-performance), mac80211 bez mesh.
- Bez apk, ujail/seccomp, podpisów, uboot-envtools, USB, ext4, dnsmasq,
  odhcp*, firewall4/nft, ppp.
- Wi-Fi nieskonfigurowane (ręcznie w LuCI). Do roamingu w LuCI: Wireless ->
  Edit -> WLAN roaming: 802.11r, mobility domain wspólna dla AP,
  "Generate PMK locally", FT over the Air; 802.11k/v w Advanced.
- DTS: link CPU 2500base-x jak w naszej gałęzi. Dla 2.4 GHz nie daje to
  zysku (Wi-Fi < 1 Gbit), a upstream widział 2/12 martwych bootów przy
  2.5G. Zostawione, bo taka jest zasada właściciela. Objaw problemu: porty
  mają link, ale ruch nie przechodzi (`ethtool -S eth1`, licznik TX rośnie,
  RX stoi). Wtedy restart.

Wynik buildu (2026-12-03, OpenWrt r0-e2c87fb5, kernel 6.18.64):
`out/mr80x-v2-2g-dumbap-main-6.18.64-initramfs.itb`, 11 143 620 B,
sha256 a952abede7130824b9e7439c27d42f2d0c832e22a65bc6b28cc1df4f039c8973.
Manifest obok (116 pakietów).
Sprawdzone w DTB wyciągniętym z .itb: ECC 4, boot-args bez zmian, q6_region
48 MiB, wifi@c000000 okay, wifi@b00a040 disabled, 2500base-x. Sprawdzone w
cpio initramfs: board-2.bin (md5 19d9c82a...), modules.conf frame_mode=2,
uci-defaults, irqbalance, uhttpd, LuCI, wpad; brak QCN6122, apk, dnsmasq.
Pierścienie (dp.h): 32768/4096/128/128.

**Pułapka (naprawiona):** nowy upstreamowy `ipq-wifi/Makefile` bierze BDF
WYŁĄCZNIE z pobranego repo qca-wireless (`install-overlay`, wildcard tylko
`$(PKG_BUILD_DIR)`), choć komentarz nadal mówi o katalogu `files/`. Pierwszy
build miał przez to pusty pakiet (963 B) i obraz bez board-2.bin, czyli
2.4 GHz by nie wstało. Poprawka: do wildcard dopisany
`$(TOPDIR)/package/firmware/ipq-wifi/files/board-$(1).*`. Zawsze sprawdzać
rozmiar .apk ipq-wifi i obecność board-2.bin w rootfs.

Test na sprzęcie (do zrobienia przez właściciela):
1. Boot przez TFTP, sprawdzić w dmesg: rtl8365mb bez błędów, ath11k
   "FW memory mode: 1", brak "tx encap mode" warn; QCN6122 m3 "failed" jest
   oczekiwane.
2. `cat /sys/module/ath11k/parameters/frame_mode` -> 2,
   `cat /proc/interrupts` (czy irqbalance rozkłada ath11k/eth na CPU0/CPU1),
   `free`.
3. Wi-Fi w LuCI (HE40, kanał 1/6/11, 802.11r/k/v), iperf3 klient Wi-Fi <->
   host za Cudy, oba kierunki, `top` w trakcie.
4. Porównanie: `echo 1 > /sys/module/ath11k/parameters/frame_mode; wifi`
   i ten sam iperf3 (native wifi), oraz packet steering on/off w LuCI.

Opinia o NSS (forum 253014, kuncy7, wrzesień 2026): działa na GL-B3000
(QCA8337) z NSS FW 12.2, wifili dla 2.4 GHz po poprawce zegara. MR80X ma
RTL8367S, a ścieżka tag_8021q dla rtl8365mb jest dopiero w gałęzi
c3po-tag-8021q (AX55 v1). Na 256 MB: NSS rezerwuje 16 MiB + pbufy, a
LS3434 na profilu 256 MB dostał 30-35 Mbit/s. Dla 2.4 GHz (2x2 HE40, ok.
300-400 Mbit/s realnie) CPU IPQ5018 prawdopodobnie wystarcza bez NSS.
Wniosek: na razie nie, ewentualnie osobny projekt po pomiarach.

### Krok 8: test na sprzęcie + seria "dzisiajto" (2026-12-04)

Wynik testu buildu z kroku 7 (właściciel):
- Działa: switch, link 2.5G, 4 porty w br-lan, Q6 i userpd1, ath11k FW
  2.7.0.1 w mode 1, DHCP z Cudy, LuCI, AP + klient WPA2.
- `MemAvailable: 0 kB` (free 21.5 MB, shared 22 MB = rootfs initramfs).
  Jedna przyczyna to `vm.min_free_kbytes=16384` z `/etc/init.d/sysctl`
  base-files (każde urządzenie >128 MB). MemAvailable odejmuje progi high
  (ok. 20 MB). Druga to bufory ath11k i 21 MB nieużywanej rezerwacji Q6.
  Brak OOM. min_free zostaje, bo ath11k uzupełnia RX alokacjami atomowymi.
- Procesy userspace razem zajmują kilka MB, więc nie są problemem.
- HE40 na kanale 1 spadł do 20 MHz (sąsiedzi), ustawienie po stronie właściciela.

Decyzje właściciela (2026-12-04): monitor 128/128, TX_COMP 24576,
RXDMA_BUF 4096 (bez zmian), "wszystko od 5 GHz na amen", IPv6 usunąć
maksymalnie, obowiązkowo LuCI z HTTPS, LuCI irqbalance i apk z instalatorem
w LuCI. "Zezwalam na wszystko", 10 buildów do folderu `dzisiajto/`.

Zmiany bazy (drzewo robocze, nadal bez commitu):
- Baza przesunięta na upstream 22c74e20 (kernel **6.18.66**).
- Łatka 911: TX_COMP 24576 (zysk ok. 1.5 MB; 3 pierścienie TCL x 8192 x
  (32 B ring + 32 B tx_status)), monitor 128/128, RXDMA_BUF 4096.
- DTS: blok `BASE-Q6-27M` na końcu, czyli `q6_region` 27 MiB (+21 MiB dla
  Linuksa). boot-args bez zmian. PCIe w DTS i tak nie jest włączone.
- 11-ath11k-caldata: usunięta gałąź QCN6122 dla mercusys.
- **Nowa łatka 779** (rtl8365mb: SerDes bring-up po podniesieniu conduitu) z
  upstream PR #25153 (kuncy7, otwarty). Upstream na MR80X v2: 16/16 dobrych
  bootów przy 2500base-x, a bez łatki 2/12 złych. Działa razem z 714-01/02.
- IPv6: upstream ma `config IPV6 def_bool y` (bez promptu). W
  `config/Config-build.in` przywrócony prompt (`bool`, default y), a
  `KERNEL_IPV6` dziedziczy po nim. Seed: `# CONFIG_IPV6 is not set`, bez
  luci-proto-ipv6. uci-defaults usuwa nasłuch uhttpd na `[::]`, jeśli brak
  `/proc/sys/net/ipv6`. sysctl używa `-e`, więc wpisy net.ipv6 nie sypią
  błędami. Most nadal przepuszcza ramki IPv6 klientów (L2).
- apk wraca: apk-mbedtls, ca-bundle, SIGNED_PACKAGES (usign, keyring),
  luci-app-package-manager, luci-app-irqbalance. kmod-* z repo snapshot się
  NIE zainstalują (inny vermagic), a w initramfs instalacje są w RAM.
- Fallback IP był 192.168.1.53 (BŁĄD, konflikt z DNS; teraz .120) (osiągalny z sieci Cudy bez
  przestawiania PC). Zalecenie: wyłączyć .53 z puli DHCP Cudy.
- wpad-mbedtls zostaje w bazie, hostapd-mbedtls jest wariantem.

Ustalenia z kodu:
- `qcom_q6v5_mpd`: userpd mają `auto_boot=false` i startuje je ath11k przez
  `qcom,rproc`, więc pd-2/pd-3 nigdy nie wstają. Ale bootinfo w SMEM opisuje
  każdy węzeł pd-N (request_firmware dla każdego). Pusty `boot-args` daje
  -ENODATA i błąd, a brak właściwości oznacza cnt=0 i jest OK.
- wifi1 ma `qcom,rproc = <&q6_wcss_pd2>`, więc usunięcie pd2 wymaga
  usunięcia też wifi1.

Seria (skrypt `mr80x-dumbap/build-dzisiajto.sh`, weryfikacja
`mr80x-dumbap/verify-image.sh`; każdy obraz ma `/etc/mr80x-variant`):

| Nr | Zmiana względem 01 |
|---|---|
| 01-baza | wszystko powyżej |
| 02-q6-48M | q6_region 48 MiB (gdy Q6 nie wstaje na 27 MiB) |
| 03-z-ipv6 | IPv6 włączone (gdy brak IPv6 coś psuje) |
| 04-hostapd | hostapd-mbedtls zamiast wpad-mbedtls (bez wpa_supplicant) |
| 05-link-1G-sgmii | link CPU sgmii 1G zamiast 2500base-x (jak upstream) |
| 06-jadro-odchudzone | bez DEBUG_FS, KALLSYMS, IO_URING, ELF_CORE, SECCOMP, mac80211 debugfs |
| 07-zram | zram-swap |
| 08-q6-tylko-2g | usunięte wifi1/wifi2, pd-2/pd-3, boot-args, M3 QCN6122 z listy |
| 09-max | 04 + 06 + 07 |
| 10-max-q6-tylko-2g | 09 + 08 |

Wynik serii (2026-12-04): wszystkie 10 zbudowane i zweryfikowane
(`dzisiajto/NN-*.verify`, tam sha256; README.txt dla właściciela z kolejnością
testu). Przed 01 wykonano `make clean`. Rozmiary .itb: 01 11 285 636 B,
04 10 971 152, 06 10 822 404, 09 10 523 152, 10 10 522 064. rootfs 01:
22.9 MB (125 pakietów, więcej niż w kroku 7 przez apk/LuCI pkg manager).
- 03-z-ipv6 to TYLKO jądro z IPv6: pakiety userspace zostały z buildów bez
  IPv6 (budowane przyrostowo, nie śledzą CONFIG_IPV6). Pełny build z IPv6
  wymagałby `make clean`.
- gmac0 ma w dtsi `phy-mode = "sgmii"` (wewnętrzny PHY), nie mylić z linkiem
  CPU (gmac1 + port 6 switcha = 2500base-x, w 05 sgmii).
- Łatka 779 aktywna także przy sgmii (warunek to tylko compatible conduitu).

## Plan na 2026-12-07 (dumb AP)

- Pierwszy pomiar Wi-Fi <-> kabel liczbami (iperf3, klient Wi-Fi) na
  przebudowanym dumb AP (fallback .120 + OC 0999/1001 + mr80x-oc + perf,
  ewentualnie pause na trunku). Przełączać w locie: frame_mode 2/1, OC,
  irqbalance/steering, HE20/HE40. Pełny plan i NSS dla Wi-Fi: projekt
  poboczny, sekcja "Plan na 2026-12-07".
- **irqbalance pod lupą:** na nssmax domyślny irqbalance dał wszystkim IRQ
  maskę 3, czyli w praktyce wszystkie trafiały na CPU0 (99% softirq), CPU1
  stał, a TX spadł nawet o połowę. 01-baza dumb AP ma irqbalance włączony,
  więc w teście Wi-Fi porównać z ręcznym rozkładem IRQ i packet steeringiem,
  patrząc na każdy rdzeń osobno (`mr80x-exp/tools/coretest.sh` jako wzór).
- Wniosek z eksperymentów: stary komentarz w DTS o 4-13% strat przy HSGMII
  to najpewniej brak `pause` w fixed-link (ten sam objaw u kuncy7). Sprawdzane
  w obrazie nssmax.

Ścieżka postępowania i raport z wykresami (2026-12-07): projekt poboczny,
krok 22 (<private link removed> Następny krok
dumb AP: build **dumbap-oc** (01-baza + .120 + pause + OC + mr80x-oc + perf),
dopiero po "buduj", i pierwszy pomiar Wi-Fi per-rdzeń.

Kolejność testów (ustalona 2026-12-07 po soaku 1392):
1. Pomiar bazowy Wi-Fi BEZ buildu: router uruchomiony z NAND (obraz z kroku 7,
   6.18.64, frame_mode 2, irqbalance, fallback .120). Laptop z iperf3 na
   2.4 GHz <-> serwer iperf3 na VM .44 (kabel). Przełączanie w locie:
   irqbalance/steering, frame_mode 2->1. Na NAND nic nie commitować (overlay
   jest trwały), tylko zmiany w locie. Daje też realny RAM (squashfs).
2. dumbap-oc (po "buduj"), te same pomiary + OC 1008/1392 + pause. Zgodne z
   zasadą klocków: OC startuje wyłączone (turbo-mode), aktywnie nowy przy
   starcie jest tylko pause.
3. Potem po jednym klocku: napi (990), cpool512 + 0829, q6-27m; później nsswifi.
**Plan właściciela 2026-12-07 ("Tak do it"):** (a) pomiar przepustowości na
obrazie z mniejszymi buforami ath11k: obraz z kroku 7 przez TFTP, tuż po bootm
wyjąć kabel, w UART `uci set network.fallback.ipaddr='192.168.1.120'; uci commit
network; service network restart`, dopiero wtedy kabel; (b) w tym czasie build
**2g-dumbap-best-6.18.66** = P1 + klocki q6-48m, pause, oc, cpool512, narzedzia
(`mr80x-exp/klocki/zloz.sh`, wynik w out/). Właściciel chciał wszystkie
sprawdzone klocki naraz, więc zasada "jeden nowy klocek" tu nie obowiązuje
(nowe na P1: pause, oc w uśpieniu, cpool512 + 0829; najryzykowniejszy cpool512:
jeśli Q6/Wi-Fi nie wstanie, następny obraz bez niego). Domyślna polityka IRQ
(irqbalance/steering/ręcznie) zostanie wybrana po pomiarze (a) i dopisana do
nakładki; przepakowanie trwa kilka minut. Pominięte, bo niesprawdzone: q6-27m,
napi, kernel-slim, zram, hostapd; NSS tylko na P3.
Wynik buildu (2026-12-07, 15 min, make 02:48-03:03):
`out/mr80x-v2-2g-dumbap-best-6.18.66-initramfs.itb`, 14 183 628 B, sha256
2820ffe044bdfd5592dba5adce7480598b3dc5e1e57b1234efa5b9097b54062e (obok .verify,
.config, .dts, .manifest). Sprawdzone: ECC 4, boot-args bez zmian, q6 48 MiB,
2x 2500base-x + 2x pause, wifi@c000000 okay, 5x turbo OPP, 1001 relock, 0829
(GFP_DMA 0), coherent_pool=512K, pierścienie 24576/4096/128/128, frame_mode 2,
bez IPv6, fallback .120 (nakładka), perf/mr80x-oc/coremark2/coretest, baner
builder@buildhost. Drzewo P1 przywrócone (łatki klocków usunięte, DTS z 27M).
Uwaga RAM: perf z zależnościami (libbfd, libopcodes, libdw, objdump) to ok.
9 MB rootfs, w initramfs = 9 MB RAM (rootfs 31.9 MB vs 22.9 MB w 01-baza).
Do obrazu docelowego perf wyrzucić (mr80x-oc ma też pomiar pętlą czasową).
**Build dumbap-best-oc1704 (2026-12-09, "Tak do it", make 23:51-00:04):**
`out/mr80x-v2-2g-dumbap-best-oc1704-6.18.66-initramfs.itb`, 14 185 508 B, sha256
67a85b0dc827bf576e1091bd59e636ba230903a2c65e6c6c622a7860a51a326e (obok .verify,
.config, .dts, .manifest). Klocki: q6-48m pause oc oc-1608-1704 cpool512 narzedzia.
Sprawdzone: ECC 4, boot-args bez zmian, q6 48 MiB, 2x 2500base-x + 2x pause, OPP 1608
i 1704 po 1, turbo-mode razem 7, 0999, 0829, coherent_pool=512K, frame_mode 2. Drzewo
P1 przywrócone (DTS 27M, bez OPP turbo). Nietestowany na sprzęcie.
**Build dumbap-best-pagefrag (2026-12-09, make 00:49-01:01):**
`out/mr80x-v2-2g-dumbap-best-pagefrag-6.18.66-initramfs.itb`, 14 185 556 B, sha256
360dcad0134f641af896bd649e68da1d74313e91879cf186740cd306678e3117 (obok .verify/.config/.dts/.manifest).
Klocki: q6-48m pause oc cpool512 narzedzia ath11k-pagefrag. verify: ECC 4, boot-args bez zmian, q6
48 MiB, 2x 2500base-x + pause, 5 turbo OPP (do 1512), cpool 512K, 0829, frame_mode 2; ath11k: dp.h
frag_cache, 2x alloc z ringu, drain, IRQ enable w bloku napi, ath11k.ko nowszy od źródła. Ma STARY
mr80x-oc (błąd kolejności boost, ale top 1512 = stabilny). Nietestowany.

Stare obrazy (dzisiajto/, out/, napitest1) mają statyczny .53 (interfejs
fallback działa też przy DHCP): NIE uruchamiać, tylko przebudować.

**Build dumbap-best-q627m (2026-12-09, make 15:51-16:03, kolejka kroku 27, build 10):**
`out/mr80x-v2-2g-dumbap-best-q627m-6.18.66-initramfs.itb`, 14 185 900 B, sha256
7e24ebaa2c1b83657a39217514488e4dcce9299e4aa071d5e2e26a6664a7ee04 (obok .verify/.config/.dts/.manifest).
Klocki: pause oc cpool512 narzedzia q6-27m (bez q6-48m). verify: q6_region 0x1b00000 (27 MiB),
2x pause, 5 turbo OPP (do 1512), 0999/1001, cpool 512K, 0829 (GFP_DMA 0), rootfs 31 924 KiB.
Cel: +21 MiB RAM względem 48M; sprawdzić, czy Q6 i ath11k wstają z 27 MiB. Nietestowany.

**Build dumbap-best-slim (2026-12-09, make 16:04-16:15, kolejka kroku 27, build 12):**
`out/mr80x-v2-2g-dumbap-best-slim-6.18.66-initramfs.itb`, 10 896 348 B (-3.3 MB względem best), sha256
d0e896c7119078816c287b618f9ad0acde642f4d92773e6b2b7d650d30a40e5c. Klocki: q6-48m pause oc cpool512 narzedzia slim.
**rootfs 22 572 KiB zamiast 31 924 KiB (-9.1 MiB; initramfs siedzi w RAM, więc to zysk RAM)**. Bez perf,
DEBUG_FS, KALLSYMS, io_uring, ELF core, seccomp, debugfs mac80211 (brak soc_dp_stats i perf przy diagnozie).
Pierwszy verify dał FAIL tylko przez klocek oc (wymagał perf); oc/verify.sh poprawiony (perf niewymagany, gdy
w /etc/mr80x-klocki jest slim), verify powtórzony na tym samym build_dir: 0 FAIL. Nietestowany.

**Build dumbap-best-napi (2026-12-09, make 16:16-16:29, kolejka kroku 27, build 11):**
`out/mr80x-v2-2g-dumbap-best-napi-6.18.66-initramfs.itb`, 14 186 016 B, sha256
897cc0669c415001366515b3f302636887e2456c19ae4b837917d3e766507460. Klocki: q6-48m pause oc cpool512 narzedzia napi.
verify 0 FAIL: ahb.c napi_threaded 4, ath11k_ahb.ko ma parametr. Threaded NAPI włączone domyślnie
(`napi_threaded=1`); wyłączenie bez przebudowy: `echo "options ath11k_ahb napi_threaded=0" >> /etc/modules.d/ath11k`
i restart (initramfs: zmiana w locie przez rmmod/insmod niezalecana). Cel: rozłożyć RX Wi-Fi z CPU0 na wątek
jądra (limit CPU0 ok. 470 Mbit/s). Nietestowany.

**Build dumbap-best-pagefrag2 (2026-12-09, make 16:29-16:42, kolejka kroku 27, build 9) = NAJWAŻNIEJSZY DO TESTU:**
`out/mr80x-v2-2g-dumbap-best-pagefrag2-6.18.66-initramfs.itb`, 14 186 496 B, sha256
7d05e1260900e866992c57ed28ec27fae2c168a311118912788e3272ae28ab16. Klocki: q6-48m pause oc cpool512 narzedzia
ath11k-pagefrag. verify 0 FAIL (dp.h frag_cache 1, alloc z ringu 2, drain 1, ahb enable w bloku napi 1, ath11k.ko
nowszy od źródła). Różnica względem best-pagefrag (00:49): POPRAWIONY mr80x-oc (kolejność przełączania boost).
Zastępuje best-pagefrag. Protokół testu: `tematy/ram`. Nietestowany.

**Build dumbap-best-oc2g (2026-12-09, make 16:42-16:55, kolejka kroku 27, build 13, ostatni):**
`out/mr80x-v2-2g-dumbap-best-oc2g-6.18.66-initramfs.itb`, 14 183 684 B, sha256
a8596f05876a155415da5b65f2c68617a703e700904d5ab4228ccd6ab6100ea5. Klocki: q6-48m pause oc oc-1608-1704
oc-1800-1992 cpool512 narzedzia. 10 turbo OPP (1104..1992), ECC 4, boot-args bez zmian. Pierwszy verify: FAIL
tylko przez oc-1608-1704/verify.sh (oczekiwał dokładnie 7 turbo); poprawiony na >= 7, verify powtórzony: 0 FAIL.
**Tylko do próby z vmodem rdzenia** (przy 1.1 V: 1608 oops, 1704 zwis). Bez vmodu NIE uruchamiać `mr80x-oc ramp`
ani `set` powyżej 1512. Domyślnie startuje na 1008 MHz jak każdy obraz z klockiem oc. Nietestowany.

**Build dumbap-best-pagefrag2-uniphy (2026-12-09, make 18:08-18:20, zgoda 17:00):**
`out/mr80x-v2-2g-dumbap-best-pagefrag2-uniphy-6.18.66-initramfs.itb`, 14 186 764 B, sha256
9f1a71b184b7664cd790f30de0ca6afabed6361a8a8e10b8c99750315a321357. Klocki: q6-48m pause oc cpool512 narzedzia
ath11k-pagefrag uniphy-probe. verify 0 FAIL (preconfig w pcs-qca-uniphy.c 2, wywołanie w dwmac-ipq5018.c 1,
komunikat w vmlinux 1). Para do porównania: best-pagefrag2 (bez uniphy). Test uniphy: 20+ zimnych startów,
liczyć martwy trunk / błędy FCS. Drzewo po buildzie czyste (brak 0790). Nietestowany.
