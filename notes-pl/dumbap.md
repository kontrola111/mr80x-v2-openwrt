# Mercusys MR80X v2 / MR3000X: dumb AP 2.4 GHz (projekt główny)

Eksperymenty i forki to projekt poboczny: **`/home/claude/mr80x-exp/CLAUDE.md`**
(pracując nad eksperymentem, czytaj i zapisuj tam).

Notatki robocze dla kolejnych sesji. Opis starego portu i pułapek:
github.com/Gameplayer-1-8/openwrt_mrx80_v2 (README).

**Aktualna gałąź: `mr80x-v2-dumbap-main`** (fast-forward do upstream 22c74e20, kernel 6.18.66; pierwotnie e2c87fb5,
2026-12-03, kernel 6.18.64, backports 7.2). Zmiany są NIESCOMMITOWANE w
drzewie roboczym. Właściciel nie prosił o commit, a git nie ma tożsamości.
Stara gałąź `mercusys-mr80x-v2-6.18` + `git stash` "dumbap round2" zawiera
poprzednią rundę (warianty A-D na 6.18.39).

## PRIORYTET OD 2026-12-09 WIECZOREM: PEŁNY PORT

Właściciel: "Do końca roku zrobimy wszystko. Póki co zmieniamy priorytet na pełen port na OpenWrt."
Projekt: **`/home/claude/mr80x-full/CLAUDE.md`** (założony 2026-12-09; baza fork kuncy7 NSS, zasady
bezpieczeństwa sieci dla trybu routera: LAN obrazu nigdy w sieci właściciela). Dumb AP wstrzymany:
obrazy w out/ czekają na test (pagefrag2 pierwszy). Termin całości: koniec 2026.

## Cel pracy (aktualizacja właściciela 2026-12-07)

1. **Główny cel: dumb AP 2.4 GHz.**
2. Eksperymenty służą temu, żeby dumb AP był jak najwydajniejszy i jak
   najsprawniejszy. Kryterium wyboru eksperymentu: czy może poprawić dumb AP.
3. Jeśli eksperyment okaże się obiecujący dla **pełnego portu OpenWrt**
   (wszystkie funkcje: routing z NAT, firewall, oba radia 2.4+5 GHz), to
   robimy też pełny port. Kolejność: dumb AP pierwszy, jeden build naraz.

Pełny port (decyzja Claude): osobny projekt w `/home/claude/mr80x-full`
z własnym CLAUDE.md, zakładany przy pierwszej pracy nad nim. Do tego czasu
kandydaci są zapisani w projekcie pobocznym (sekcja "Kandydaci do pełnego
portu"). Zasada "nasz DTS z 4f05667" dotyczy tylko dumb AP. Pełny port może
wyjść z forka kuncy7 albo z upstreamu, zależnie od wyniku eksperymentów.
Zasady wspólne (ECC, boot-args, bez flashowania, nice, IP 101-150)
obowiązują też tam.

### Klocki (LEGO), zasada właściciela 2026-12-07

Każdy krok i eksperyment to klocek, a obraz to płytka plus zestaw klocków.
Dumb AP i pełny port to dwa różne zestawy z tego samego katalogu.
- Klocek = jedna zmiana (łatka, fragment DTS, fragment .config, nakładka
  files/, narzędzie) z opisem: na jakich płytkach działa, od czego zależy,
  z czym się wyklucza, status i wynik pomiaru.
- Status jest per płytka: klocek sprawdzony na forku nie jest automatycznie
  sprawdzony na dumb AP.
- Nowy zestaw do testu = sprawdzone klocki + najwyżej jeden nowy albo
  nieprzetestowany na tej płytce. Wtedy wiadomo, co zepsuło albo pomogło.
- Fizycznie: `/home/claude/mr80x-exp/klocki/<nazwa>/` (format w CLAUDE.md
  eksperymentów), składanie skryptem `klocki/zloz.sh <płytka> <klocki...>`.

Płytki:
- **P1 dumbap**: upstream 22c74e20 + nasz DTS + 714/779/0402 + profil 2.4 GHz
  + nakładka. Obraz z kroku 7 działa na sprzęcie.
- **P2 upstream**: czysty main, Wi-Fi wyłączone. Działa (Overclock2, cpooltest5).
- **P3 fork NSS**: kuncy7 97f7eb6, NSS FW 12.2, ECM, tag_8021q. Działa
  (nsstest11, nssmax).

| Klocek | Co | Sprawdzony na | Wynik / uwagi |
|---|---|---|---|
| oc | 0999 + 1001 + OPP 1104-1512 + mr80x-oc (na P3 tylko OPP + mr80x-oc, fork ma 0973/0975) | P2, P3 (na zasilaczu 5 V/0.6 A?) | do powtórki (2026-12-08): stare wyniki +38% przy 1392 i zwis 1512 pod ruchem niepewne; soak 60 min NIE uznany |
| pause | `pause;` w obu fixed-link trunku | P1, P3 | 2.5G z flow control (P1: "flow control rx/tx" po obu stronach, 2026-12-08), 1.69 Gbit/s bez strat w routerze (P3) |
| trunk-2g5 | 2500base-x CPU<->switch + łatka 779 (klocek dts.sed od 2026-12-09, dla DTS z sgmii) | P1, P3; zbudowany na P4 (full-01) | działa |
| irq-fork | IRQ NSS na CPU0, kolejka 1 na CPU1, bez irqbalance | P3 | lepszy od irqbalance (maska 3 = wszystko na CPU0) |
| steering | packet steering (RPS eth0/br-lan) | P3 | najlepszy RX przy 1 strumieniu, razem z irq-fork |
| cpool512 | coherent_pool=512K (+0829, gdy Q6 włączony) | P1 (z Q6), P2 (bez Q6) | +4.5 MiB; P1: Q6 + pd-1 + ath11k wstają z 512K (2026-12-08) |
| q6-27m | q6_region 27 MiB (klocek = brak q6-48m) | zbudowany na P1 (best-q627m, 2026-12-09) | +21 MiB, nietestowany |
| slim | bez perf, DEBUG_FS, KALLSYMS, io_uring, seccomp, debugfs mac80211 (po klocku oc) | zbudowany na P1 (best-slim, 2026-12-09) | rootfs -9.1 MiB (initramfs = RAM), obraz -3.3 MB; nietestowany |
| rings | 911: TX_COMP 24576, monitor 128/128 | P1 (wersja C) | RAM |
| ethmode | ath11k frame_mode=2 | P1 | AP + klient działa, bez pomiaru |
| napi | 990 threaded NAPI ath11k (param napi_threaded, domyślnie 1) | zbudowany na P1 (best-napi, 2026-12-09) | czeka na test |
| nss-ecm | routing NAT przez NSS (bez masq na LAN) | P3 | NAT 916 Mbit/s przy 1% CPU |
| nss-wifi | ath11k `nss_offload=1` | - | plan |
| fallback-120, ipv6-off, luci-https, apk | nakładka i config dumb AP | P1 | działa (.120 od 2026-12-07) |
| perf, coremark, coretest | narzędzia pomiarowe | P2, P3 | działa |
| kernel-slim, zram, hostapd, sgmii-1g, q6-tylko-2g | seria dzisiajto | zbudowane na P1 | nietestowane |
| ath11k-pagefrag | 960/961: osobny page_frag_cache na ring RXDMA (openwrt PR #24254) | zbudowany na P1 (best-pagefrag, potem best-pagefrag2 z poprawionym mr80x-oc, 2026-12-09) | ma usunąć narastanie RAM przy bezczynnym AP, nietestowany |
| debug-zwis | lockup detectory (buddy) + panic, RCU stall 10 s, ATH_DEBUG, `mr80x-debug on` | zbudowany na P1 (best-debug) | diagnoza zwisu po asocjacji klienta, nietestowany |
| uniphy-probe | PR openwrt #26597: UNIPHY ustawiany przy probe GMAC (U-Boot oddaje SGMII) | - | zbudowany na P1 (best-pagefrag2-uniphy, 2026-12-09), nietestowany; łatka pasuje też do P3; autor na MR80X v2: 18/51 martwych trunków -> 0/32 |
| ce-pagefrag | kuncy7 #50: osobny page_frag na pipe CE (port na upstream ath11k) | - | plan: CR8806 256M przypięte 17 -> 4.3 MiB, uzupełnia ath11k-pagefrag |
| rings-lowmem | 911+: RXDMA_BUF 1024, ERR_DST 128, MON_DESC 128, REFILL 512 | - | plan: inni schodzą do 512-2048, my mamy 4096 |
| fw-2.12 | ath11k fw IPQ5018 WLAN.HK.2.12 zamiast 2.7 | - | plan, po ustabilizowaniu RAM |
| oc-1608-1704 | 2 dodatkowe turbo OPP 1608 i 1704 MHz (1.1 V), wymaga oc | P1 (best-oc1704, 2026-12-09) | **odrzucony**: 1608 oops po kilku s, 1704 zawiesza SoC; 1512 = ostatni stabilny (CoreMark 10 163, +50.5%) |

Przykładowe zestawy:
- dumbap-oc = P1 + oc + pause + perf + coretest (pierwszy obraz składany).
- pełny port (szkic) = P3 + nss-ecm + nss-wifi + oc(1392) + pause + trunk-2g5
  + irq-fork + steering + cpool512 + rings + oba radia; RAM do sprawdzenia.

## Cel

Dumb AP tylko 2.4 GHz za routerem głównym (Cudy z OpenWrt robi routing, DHCP
i firewall). Router stoi w oknie, wpięty kablem przez switch do Cudy.
Priorytet: maksymalna przepustowość kabel <-> Wi-Fi, roaming 802.11r/k/v.
Panel WWW (LuCI) jest wymagany, Wi-Fi właściciel ustawia ręcznie.
Najnowszy kernel i najnowszy OpenWrt.

## Sprzęt w skrócie

IPQ5018 (2x A53 1.0 GHz), 256 MB RAM, SPI-NAND 128 MB (ESMT F50D1G41LB, 4-bit ECC),
2.4 GHz = wbudowane IPQ5018 (`c000000.wifi`, userpd 1, 2x2 ax),
5 GHz = QCN6122 (`b00a040.wifi`, userpd 2), oba przez ath11k, bez NSS.
Switch RTL8367S, CPU port 6. Brak MAC w DTS: adres bazowy z woluminu UBIFS
tp_data (preinit 09_mount_tp_data + board.d).

## Build (gałąź mr80x-v2-dumbap-main)

```
nice -n 10 ./scripts/feeds update -a && nice -n 10 ./scripts/feeds install -a
cp mr80x-dumbap/config.dumbap .config            # krótki seed
rm -rf files && cp -a mr80x-dumbap/files files   # nakładka (/files jest w .gitignore)
nice -n 10 make defconfig && nice -n 10 make -j16
```
Wynik: `bin/targets/qualcommax/ipq50xx/openwrt-qualcommax-ipq50xx-mercusys_mr80x-v2-initramfs-uImage.itb`.
`mr80x-dumbap/build-variants.sh` jest z poprzedniej rundy (stara gałąź).
Nie używać go na nowej bazie bez przeglądu.

Test TFTP (U-Boot 192.168.1.111, serwer TFTP 192.168.1.100, ustalone 2026-12-06):
`setenv ipaddr 192.168.1.111; setenv serverip 192.168.1.100;
tftpboot 0x44000000 <plik>.itb; bootm 0x44000000`.
Obraz bierze IP z DHCP (Cudy, hostname MR80X-AP). Bez DHCP osiągalny pod
**192.168.1.120** (do 2026-12-06 było .53 = konflikt z DNS właściciela). LuCI: http(s)://<ip>/, SSH root bez hasła (ustawić!).

## Stan teraz (2026-12-09)

- Router: wyłączony i rozkręcony (właściciel bada płytkę i zasilanie rdzenia, temat OC w eksperymentach).
  **2026-12-10: właściciel spalił U11 (przetwornica `EG1OG` przy L17, śrubie HS6 i switchu) przy pracach przy płytce;
  router do diagnozy/naprawy, NIE włączać bez limitu prądu.** Szczegóły: eksperymenty, `tematy/oc`.
  Po złożeniu startuje z NAND i zajmie .53 (DNS): kabel sieciowy odpięty albo przeniesienie przez UART.
- Najważniejszy następny test dumb AP: obraz z poprawką wycieku (pagefrag), protokół w `tematy/ram`.
- Kolejka buildów kroku 27 SKOŃCZONA (2026-12-09 16:55): q627m, slim, napi, pagefrag2, oc2g w `out/` (verify 0 FAIL,
  wszystkie nietestowane). Do testu najpierw **pagefrag2**. Strona dokumentacji: http://192.168.1.44:8080/.
  Research 15-20 zrobiony (eksperymenty: research); klocek uniphy-probe zbudowany (best-pagefrag2-uniphy).
- **Pełny port (priorytet):** płytka P4 = fork kuncy7 2026.12.07 + oba radia; obraz full-01 gotowy 19:13
  (`/home/claude/mr80x-full/out`, nietestowany). Szczegóły: `/home/claude/mr80x-full/CLAUDE.md`.

## Najlepsze znane rozwiązania (jedno zdanie na wniosek; szczegóły w tematach)

- Zasilanie tylko 12 V / 1.5 A; na 5 V / 0.6 A router cicho wisiał przy nadawaniu do klienta. [zwisy-zasilanie]
- Wi-Fi: kanał 11 HE40 z `noscan=1` najlepszy (ok. 230-310 Mbit/s TCP), HE20 ok. 155-187, kanał 1 gorszy;
  ogranicza eter (sąsiad ISP-4347 na kanale 8, -24 dBm), nie CPU. [wifi]
- frame_mode 2 działa z ruchem, ale nie oszczędza CPU (ok. 0.3% CPU na Mbit/s w obu trybach); zostaje 2. [wifi]
- Rozkład pracy: odbiór z Wi-Fi liczy CPU0 (IRQ ath11k), nadawanie do Wi-Fi CPU1 (IRQ eth1); limit CPU0
  przy wysyłaniu przez Wi-Fi ok. 470 Mbit/s. [wifi]
- RAM: bez poprawki page_frag bezczynny AP z klientami traci RAM do zera w ok. 30 min (to nie wyciek,
  tylko przypięte strony); liczyć free + pcp, nie samo MemFree. Poprawka: klocek ath11k-pagefrag. [ram]
- Trunk 2.5G: łatka 779 + `pause` w obu fixed-link; martwy trunk = restart. [budowanie, zwisy-zasilanie]
- OC: 1512 MHz to ostatni stabilny próg przy stałym ok. 1.1 V (+50.5% CoreMark); 1608 i 1704 odrzucone. [eksperymenty: oc]
- Płytka: U15 (JWM3L) daje 1.37 V = RAM DDR3L; drugi układ JW 1.092 V = prawdopodobnie rdzeń (niepotwierdzone). [eksperymenty: oc]
- Nigdy nie łączyć się z 192.168.1.53 (strażnik raz trafił w prawdziwy DNS); naprawa .53 tylko przez UART. [zwisy-zasilanie]
- Research 2026-12-09: losowy martwy trunk 2.5G ma znaną przyczynę (U-Boot zostawia UNIPHY w SGMII) i
  poprawkę PR #26597 (klocek uniphy-probe); RAM: inni zmniejszają RXDMA_BUF do 512-2048 i dzielą page_frag
  także na pipe CE. [eksperymenty: research]
- Miejsce na dysku VM: przy braku miejsca wolno używać dysków OMV (właściciel 2026-12-09), szczegóły w `tematy/vm-host`.


## Eksperymenty (projekt poboczny): stan wiedzy w skrócie

Szczegóły, research forków, skrypty, rejestr i obrazy:
**`/home/claude/mr80x-exp/CLAUDE.md`** (tam wszystkie dalsze ustalenia).
Pełne archiwum sprzed podziału: `/home/claude/mr80x-backup-2026-12-04/CLAUDE.md.glowny-z-archiwum`.
Wnioski ważne dla dumb AP (stan 2026-12-04):
- Sprzętowy offload: IPQ5018 nie ma PPE, GMAC nie ma TSO. Jedyna droga
  sprzętowa to NSS z forka kuncy7 (eksperyment nsstest11). Bez NSS jedynym
  offloadem Wi-Fi jest `frame_mode=2` (już w dumb AP).
- Producent (GPL v2.30): QSDK 11.4, jądro 4.4, zamknięte qca-wifi, NSS + ECM,
  NSS 8 MiB przy 256M, bez `coherent_pool=2M`.
- `coherent_pool=2M` kosztuje ok. 8 MiB. 512K przy włączonym Q6 wymaga łatki
  `mr80x-dumbap/0829-...GFP_KERNEL.patch` (kopia, niezastosowana; czeka na
  wynik cpooltest5 i decyzję).
- CPU ma jeden OPP 1008 MHz i stałe 1.1 V, więc `init.d/cpu-performance`
  w dumb AP nic nie daje. OC to osobny eksperyment.
- Threaded NAPI dla ath11k: łatka 990 (eksperyment napitest1, baza 01-baza).

## Ryzyka / otwarte sprawy

- **Zasilanie:** do 2026-12-08 router działał na zasilaczu 5 V / 600 mA. Każdy
  test (Wi-Fi, OC, trunk) robiony na nim jest podejrzany. Testować tylko na
  zasilaczu zgodnym z naklejką routera.

- **NAND NIE jest naprawiony (sprostowanie 2026-12-07):** obraz na NAND ma
  root na tmpfs (brak overlay/rootfs_data), więc `uci commit` ginie przy
  restarcie. Każdy start z NAND (też watchdog po zawieszeniu) znów bierze
  .53 = konflikt z DNS. Drugi raz 2026-12-07 00:00 (ok. 3 min), naprawione
  w locie (uci .120 + ifup fallback + ifup lan). Ochrona:
  `mr80x-exp/tools/guard250.sh` (co minutę: jeśli .53 ma MAC MR80X, loguje
  się na inny adres routera i przenosi na .120); cron był
  zainstalowany 2026-12-07 i tego samego dnia USUNIĘTY ("Tak, do it"), bo
  właściciel wgrał na NAND obraz Gameplayera (stary port), który nie bierze
  .53. Skrypt został jako plik.
- **NAND od 2026-12-07 = obraz Gameplayera** (wgrał właściciel). Nie jest to
  nasz dumb AP (sztywne MAC-i autora, link 1G), więc pomiar bazowy Wi-Fi z NAND
  odpada. Po wgraniu MR80X nie odpowiadał na .103/.111/.120; .1 = Cudy
  (80:af:ca:xx:xx:xx), .53 = DNS (xx:xx:xx:xx:xx:xx), oba OK. Adres obrazu
  Gameplayera nieznany (do ustalenia). Trwała naprawa wymaga
  nowego obrazu na NAND, czyli decyzji właściciela (flashowanie).
  Po każdym starcie z NAND: od razu sprawdzić .53 (ARP) i przenieść.
- **KONFLIKT IP (potwierdzony 2026-12-06):** 192.168.1.53 to główny DNS
  właściciela (VM Proxmox, MAC xx:xx:xx:xx:xx:xx). Fallback dumb AP to też
  .53: gdy MR80X (MAC 08:8a:f1:xx:xx:xx) działał na obrazie dumb AP, przejął
  .53 i DNS w sieci odpowiadał "connection refused". Fallback zmieniony w
  `mr80x-dumbap/files` na 192.168.1.120 (2026-12-06, zakres właściciela
  101-150, wolny wg ping/ARP). Obrazy w dzisiajto/ i out/ mają stare .53:
  NIE uruchamiać, przebudować.

- Brak `pause` w `fixed-link` łącza CPU (2500base-x, gmac1 i port 6). Fork
  kuncy7 na tym samym switchu zmierzył bez pause połowę uplinku Wi-Fi i 13%
  strat UDP. Kandydat do następnego buildu dumb AP (szczegóły: projekt
  poboczny, krok 14). Niezastosowane.

- frame_mode=2 na IPQ5018 z tym firmware jest niesprawdzone na sprzęcie.
  Objawy problemu: brak ruchu mimo asocjacji, ostrzeżenia "tx encap mode" w
  dmesg. Wtedy wróć do wariantu bez -ethmode.

- Brak testu na sprzęcie. Wszystko powyżej jest zweryfikowane tylko buildem
  i inspekcją DTB/rootfs.
- Q6 z boot-args deklarującymi QCN6122, a bez firmware M3 QCN6122: teoretycznie
  bezpieczne (userpd2 nie startuje), ale niesprawdzone. Jeśli Q6 nie wstanie,
  najpierw wróć do `ath11k-firmware-ipq5018-qcn6122` (DTS może zostać).
- Zmiany w profilu (DEVICE_PACKAGES, DTS) czynią tę gałąź 2.4-only. Do PR
  upstream trzeba by to rozdzielić (osobny profil albo sam fix rtl8365mb).
