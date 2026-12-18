# MR80X v2: PEŁNY PORT OpenWrt (projekt z priorytetem od 2026-12-09)

Główny CLAUDE.md (zasady, sprzęt, VM, sposób pracy, klocki, dumb AP) jest importowany linią poniżej:
@/home/claude/openwrt/CLAUDE.md

**Pracując tutaj, zapisuj ustalenia do tego pliku.** Wyniki eksperymentów, z których korzystamy:
`/home/claude/mr80x-exp/CLAUDE.md` + jego tematy (szczególnie `tematy/nss`, `tematy/research`).

## Cel (właściciel, 2026-12-09 wieczorem)

"Do końca roku zrobimy wszystko. Póki co zmieniamy priorytet na pełen port na OpenWrt."
- Pełny port = wszystkie funkcje routera: routing z NAT, firewall, DHCP/DNS po stronie LAN, oba radia
  (2.4 GHz IPQ5018 + 5 GHz QCN6122), LuCI z HTTPS, apk.
- Termin: koniec 2026 roku (pełny port + dokończenie dumb AP: test pagefrag2, 24 h).
- Dumb AP wstrzymany w stanie: 6 obrazów w `/home/claude/openwrt/out` czeka na test (pagefrag2 pierwszy).

## Decyzja: baza = fork kuncy7 (NSS), zapas = upstream main (decyzja Claude, 2026-12-09)

Dlaczego fork (dane z naszych testów, `mr80x-exp/tematy/nss`):
1. NAT przez NSS + ECM: ok. 1 Gbit/s przy ok. 0% CPU; bez NSS 340-678 Mbit/s przy 60-93% CPU (krok 19).
   Dla routera to różnica zasadnicza, CPU zostaje dla Wi-Fi.
2. NSS już działał na MR80X (nsstest11, nssmax): tag_8021q na RTL8367S, 779, trunk 2.5G z pause 1.69 Gbit/s.
3. Fork ma profil pamięci 256m dla płyt IPQ5018 + QCN6122 z 256 MB (H3C RC3000, Ruijie RG-MA3063 = ten sam
   zestaw co MR80X): NSS FW 12.2-156 wybierany przy starcie (< 384 MB), ringi ath11k 256M (PR #2), osobny
   page_frag na pipe CE (PR #50). To dokładnie nasz główny problem (RAM przy dwóch radiach).
4. Fork używa upstreamowego stmmac (dwmac-ipq5018 + pcs-qca-uniphy), więc nasze klocki trunku pasują
   (uniphy-probe nakłada się czysto).
Ryzyka: fork poza upstreamem ("not upstreamable"), MR80X nie jest na liście płyt forka (profil dodajemy sami),
NSS + 2 radia na 256 MB niesprawdzone przez nikogo, obrazy 256m forka "Not tested by us".
Zapas: upstream main (P2) + programowy flow offload, jeśli RAM z NSS i dwoma radiami nie wystarczy.

## ZASADY BEZPIECZEŃSTWA SIECI dla trybu routera (Claude, 2026-12-09)

Router z DHCP i NAT w sieci właściciela może ją zepsuć. Dlatego:
1. **LAN obrazu NIGDY w sieci właściciela.** Domyślny LAN OpenWrt to 192.168.1.1 = Cudy (konflikt!).
   Każdy obraz pełnego portu ma w nakładce LAN 192.168.2.1/24 (uci-defaults), DHCP tylko na LAN.
2. **WAN** wpięty w switch właściciela, adres stały z puli 101-150 (jak w nsstest11: .112, gw .1, dns .1),
   sprawdzony z VM przez ping+ARP przed testem. Nigdy .53.
3. **Strona LAN:** PC właściciela bezpośrednio kablem (druga karta albo przepięcie) albo tylko Wi-Fi routera.
   Kabel z portu LAN routera do switcha właściciela = zakazany.
4. Firewall domyślny OpenWrt (wan zablokowany z zewnątrz) + reguła SSH/HTTPS z wan tylko na czas testów.
5. Start z NAND (obraz Gameplayera) nadal może zająć .53: przy złożonym routerze najpierw UART.

## Płytka i drzewo

- **P4 full** (nowa): fork kuncy7 tag `ipq50xx-2026.12.07` (main 2026-12-06, kernel 6.18.66) + profil MR80X
  z obojgiem radia + nakładka routera. Drzewo: `/home/claude/openwrt-exp-nss` (to samo co P3, nowa gałąź
  `mr80x-full`; P3 97f7eb6 zostaje w historii gita, zmiana DTS z nssmax zapisana jako diff w logs/).
- Obrazy: `/home/claude/mr80x-full/out/`, logi: `/home/claude/mr80x-full/logs/`.
- Pobieranie przez WWW: `http://192.168.1.44:8080/f/full/out/<plik>`, notatki `/md/full/CLAUDE.md`.

## Plan (etapy; każdy build osobno, po "Tak, do it")

1. Pobranie tagu forka 2026.12.07 + feeds (tylko pobranie). Zapis diffu DTS z nssmax.
2. **full-01** (build 2026-12-09, wynik w dzienniku) = P4 + klocki trunk-2g5 + pause. ZMIANA względem pierwszego planu (2026-12-09):
   nowy fork (2026.12.07) sam włącza offload Wi-Fi w NSS (`nss.init`: ath11k ładowany z nss_offload=1, gdy NSS
   uzbrojony) i sam WYŁĄCZA packet steering (`nss-offload.defaults`; autor zmierzył Wi-Fi->kabel przez router
   749/800 Mbit/s bez steeringu vs 619/626 z nim i straty n2h_rx_queue). Nasze klocki steering/irq-fork są z
   97f7eb6, więc na P4 zostają ustawienia forka ("as is"). Jedyna nowość względem P3 = oba radia (z offloadem
   NSS, jak fork dostarcza). Bez OC. Test: start, Q6 i oba radia, MemAvailable po 10 min i po 1 h z klientami,
   NAT WAN<->LAN (iperf3 VM <-> PC za LAN), Wi-Fi obu pasm, asocjacje po > 10 min (uwaga z README forka).
   Gdy Wi-Fi z offloadem zawiedzie: host mode dla Wi-Fi (fork robi to sam przy interfejsie mesh; do
   przygotowania prosty przełącznik w nakładce) albo `uci set nss.general.enabled=0` (całe NSS off).
3. full-02: + uniphy-probe (martwy trunk), full-03: + OC (1392 po powtórce pomiarów na 12 V).
4. Soak 24 h z ruchem, potem obraz sysupgrade (flashowanie tylko po decyzji właściciela).

## Klocki na P4

| Klocek | Status na P4 | Uwagi |
|---|---|---|
| trunk-2g5 | zbudowany (full-01), nietestowany | nowy klocek (dts.sed sgmii->2500base-x, speed 2500); na P3 działał jako sed w nssmax |
| pause | zbudowany (full-01), nietestowany | P1 i P3: działa |
| uniphy-probe | - | łatka nakłada się na fork (97f7eb6 sprawdzone); kandydat full-02 |
| steering, irq-fork | NIE na P4 | fork 2026.12.07 sam ustawia RPS (rps_default_mask) i wyłącza steering |
| oc | - | kandydat full-03 |

## Dziennik

- 2026-12-09 ok. 18:15: projekt założony (decyzja priorytetu właściciela). Bazę wybrał Claude (wyżej).
  Dumb AP: build pagefrag2-uniphy gotowy 18:20 (openwrt/out, sha256 9f1a71b1...).
- 2026-12-09 ok. 18:40-19:10 (zgoda "Tak do it" 18:3x na pobranie forka + przygotowanie + build full-01):
  - fork: `git fetch --depth 1 origin refs/tags/ipq50xx-2026.12.07`, gałąź `mr80x-full` od b5931dd, feeds
    update+install (log `logs/feeds-2026.12.07.log`). Stan P3 przed zmianą: `logs/p3-97f7eb6-nssmax-dts.diff`,
    `logs/p3-97f7eb6-nssmax.config`.
  - **P4 base** (niescommitowane w drzewie forka, kopia `p4-base.diff` + lista plików `p4-base.diff.untracked`):
    DTS: include ipq5018-nss.dtsi, nss_region 8 MiB, q6v5_wcss/wifi/wifi1 okay, calibration-variant
    "MERCUSYS-MR80X-V2" (musi pasować do naszych board-2.bin, wielkość liter!), wifi1 memory-region + węzły
    q6-region-qcn6122-1@4d200000 (13 MiB) i m3-dump-qcn6122-1@4df00000 jak Archer AX55 v1 / RG-MA3063,
    **nand-ecc-step-size 512 + nand-ecc-strength 4** (fork ich NIE MA; bez tego caldata z 0:art i UBI tp_data
    czytają się z przekłamanymi bitami). boot-args: wartość forka `<0x2 0x4 0x2 0x1b 0 0>` BEZ ZMIAN (nasz OEM
    z 4f05667 ma dodatkowy wpis PCIE0->UPD3; zmiana tylko po uzgodnieniu z właścicielem, gdyby QCN6122 nie wstał).
    ipq-wifi: board-mercusys_mr80x-v2.ipq5018/.qcn6122 z 4f05667 (BDF z firmware OEM EU) + wpis w Makefile.
    Profil: DEVICE_PACKAGES += ath11k-firmware-ipq5018-qcn6122 ipq-wifi-mercusys_mr80x-v2.
    Fork ma już dla MR80X: caldata obu radiów (0x1000, 0x26800), MAC z tp_data, 09_mount_tp_data.
  - Sucha kompilacja DTS (cpp + dtc z build_dir 6.18.64): OK, 3x okay, 2x variant, NSS, boot-args forka.
  - Seed `config.full` (CI forka common + 256m: NSS LOW, FW 12.2 + MR80X initramfs + LuCI HTTPS + apk + baner
    builder@buildhost). Nakładka `files/etc/uci-defaults/90-mr80x-full`: hostname MR80X-FULL, LAN 192.168.2.1/24,
    WAN static 192.168.1.112 (wolny wg ping+ARP 2026-12-09), gw/dns .1, SSH/HTTP(S) z WAN tylko z .44 i .100.
  - `verify-full.sh` (DTB, ECC, boot-args, radia, variant, NSS, pliki, moduły). zloz.sh: płytka P4 (kopia przed
    zmianą w scratchpadzie sesji), klocek trunk-2g5. Build full-01: `zloz.sh P4 mr80x-full-01-6.18.66 trunk-2g5 pause`.
- **full-01 GOTOWY (make 18:52-19:13):** `out/mr80x-v2-mr80x-full-01-6.18.66-initramfs.itb`, 14 966 704 B, sha256
  e9417882401b52db1750d1f0c87a29f8aee2fd2b6754485bb24dbc301dcc07b0 (obok .config/.dts/.manifest/.verify).
  verify 0 FAIL: ECC 4, boot-args forka, remoteproc + oba wifi okay, variant 2x, NSS region 8 MiB, regiony QCN6122,
  BDF obu radiów z variant MERCUSYS-MR80X-V2, FW NSS 12.2 (+12.5 w obrazie, wybór przy starcie), ECM, dnsmasq,
  fw4, LuCI HTTPS, apk, iperf3, trunk 2500base-x 2x + pause 2x, rootfs 36 628 KiB (NSS + LuCI + sqm + iperf3).
  Dwie wpadki Claude przy weryfikacji (poprawione, verify powtórzony na tym samym build_dir): verify-full.sh bez
  +x (zloz.sh teraz daje FAIL, gdy VERIFY niewykonywalny) i zła oczekiwana nazwa (`nss-up` zamiast `nss-dwmac-up`:
  na płytach dwmac fork instaluje nss-tools-dwmac). Nietestowany na sprzęcie.
- Bezpieczeństwo DHCP: dnsmasq OpenWrt przy `dhcp.lan.force=0` (domyślne) sprawdza, czy w sieci jest inny serwer
  DHCP, i wtedy go nie uruchamia na tym interfejsie. Siatka bezpieczeństwa, gdyby LAN routera trafił do sieci
  właściciela. **Nigdy nie ustawiać force=1 w nakładce** (nsstest11 miał force, ale z PC wpiętym bezpośrednio).
- Pobieranie (zgoda "Tak do it" 2026-12-09): `full` na białej liście ~/mr80x-www/server.py (CLAUDE.md, out, files,
  config.full, verify-full.sh, p4-base.diff; kopia przed zmianą server.py.przed-full-2026-12-09), usługa zrestartowana,
  linki sprawdzone: /f/full/out/... 200, /md/full/CLAUDE.md 200, stare /f/dumbap 200.
