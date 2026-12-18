# Temat: zaplanowane i wykonane buildy eksperymentów

Szczegóły przeniesione dosłownie z `mr80x-exp/CLAUDE.md` (podział 2026-12-09, decyzja właściciela).
Czytaj, gdy pracujesz nad: buildy EXP (Overclock, napitest1, cpooltest5, nsstest11), stan routera i kexec, plan 2026-12-07.
Zasady, stan i wnioski: `/home/claude/mr80x-exp/CLAUDE.md (importuje główny)` (wczytywany zawsze).
Nowe ustalenia z tego tematu dopisuj TUTAJ, a jednozdaniowy wniosek także w głównym pliku
(sekcja "Najlepsze znane rozwiązania").

---

### Krok 13: ZAPLANOWANE BUILDY EXP 1, 5, 11 (wykonać dopiero na prośbę)

Polecenie właściciela (2026-12-04): eksperymenty z listy pomysłów nr 1
(threaded NAPI), 5 (coherent_pool 512K), 11 (NSS z forka kuncy7). Zasada jak
przy Overclock: "as is" + LuCI z HTTPS + apk (luci-app-package-manager).
Nazwa: `openwrt-qualcommax-ipq50xx-mercusys_mr80x-v2-initramfs-uImage_<id>.itb`
w `dzisiajnoweexp/` (obok .manifest, .config, .verify z sha256).

Jeden skrypt: `exp/build-exp.sh <id>...` (bash -n OK), id:
`Overclock`, `napitest1`, `cpooltest5`, `nsstest11`. Buduje po jednym,
nice -n 10, log `logs/exp-<id>.log`. Przed każdym `make`
robi `make target/linux/clean`, bo eksperymenty dzielą drzewo, a DTS i łatki
jądra się zmieniają.

- **cpooltest5**: czysty upstream main (worktree `../openwrt-exp-upstream`,
  ten sam co Overclock), jedyna zmiana to `coherent_pool=2M` -> `512K` w
  `bootargs-append` DTS upstream. Upstream ma Q6 i Wi-Fi wyłączone, więc
  loader MPD nic nie alokuje i łatka loadera nie jest potrzebna. Pomiar:
  `free`, `/proc/meminfo`, `cat /sys/kernel/debug/dma_pools` i
  `dmesg | grep -i 'atomic pool'` na stocku (2M) i na 512K. Uzasadnienie
  (kuncy7, EX511): 2M to realnie ok. 8 MiB (3 pule, a pula DMA się podwaja).
  **Do dumb AP (Q6 włączone)** potrzebna łatka
  `exp/cpool/0829-soc-qcom-mdt_loader-allocate-MPD-segment-buffers-with-GFP_KERNEL.patch`
  (nasz odpowiednik 0828 z forka, którego nie ma w gałęzi c3po-tag-8021q;
  dry-run na 6.18.66 po 0812: OK). Bez niej Q6 pada z -12 przy puli < 2M.
- **napitest1**: NIE da się "as is", bo upstream ma Wi-Fi wyłączone (łatka
  byłaby martwa). Baza: nasz dumb AP 01-baza + `exp/napi/990-ath11k-ahb-threaded-napi.patch`
  (kopiowana do `package/kernel/mac80211/patches/ath11k/` tylko na czas
  buildu). LuCI HTTPS i apk 01-baza już ma. Skrypt odkłada referencyjny obraz
  01 z `dzisiajto/` i go przywraca, a po buildzie robi `mac80211/clean`.
  Parametr `ath11k_ahb napi_threaded` (domyślnie 1). Fallback:
  `options ath11k_ahb napi_threaded=0` w /etc/modules.conf i restart. Pomiar:
  iperf3 przez AP i `top` (wątki `napi/...` widoczne, softirq mniejsze).
  Porównanie z 01-baza.
- **nsstest11**: fork kuncy7/openwrt-nss-edma, gałąź c3po-tag-8021q (płytki
  clone `../openwrt-exp-nss`, feed nss = kuncy7/nss-packages;ipq50xx-rebase
  z feeds.conf.default forka). MR80X jest w forku tylko jako kopia DTS
  upstream (bez NSS, link sgmii 1G, Q6/Wi-Fi off). Dodaje się:
  `#include "ipq5018-nss.dtsi"` po ess (sprawdzone sed na DTS forka) oraz
  `&nss_region` 8 MiB (domyślnie 0818 daje 16 MiB; 8 MiB jak EX511 i jak
  producent). .config: `.github/ci/ipq50xx/common.config` bez linii CI
  (CCACHE, AUTOREMOVE, DEVEL, KERNEL_BUILD_*, TARGET_*/MULTI_PROFILE) i bez
  `wpad-mesh-mbedtls=m`, + `NSS_MEM_PROFILE_LOW`, `NSS_FIRMWARE_VERSION_12_2`
  (grupa 256m), + MR80X, initramfs, luci, luci-ssl, luci-app-package-manager.
  Wi-Fi zostaje wyłączone (as is), więc to test NSS po stronie Ethernet
  (nss-dp/dwmac, ECM, tag_8021q dla rtl8365mb), NAT na WAN, a nie Wi-Fi offload.
  Zostaje link sgmii 1G (as is; AX55 v1 w forku ma 2500base-x + pause).
  Sprawdzić: `dmesg | grep -i nss`, `cat /sys/kernel/debug/qca-nss-drv/stats/*`
  (jeśli jest), `free`, czy switch działa, iperf3 LAN<->WAN.
  Ryzyko: MR80X nie był testowany w forku, rtl8365mb z tag_8021q tylko na AX55 v1.

Kolejność, gdy właściciel poprosi: Overclock -> cpooltest5 (ten sam worktree,
przyrostowo) -> napitest1 (główne drzewo) -> nsstest11 (nowe drzewo, pełny
toolchain, najdłużej).

Wynik (2026-12-04, wszystkie 4 zbudowane, `dzisiajnoweexp/`, .verify z sha256):

| id | drzewo | kernel | rozmiar [B] | sha256 (początek) |
|---|---|---|---|---|
| Overclock | upstream a396f385 | 6.18.66 | 10 239 420 | 7368123f |
| cpooltest5 | upstream a396f385 | 6.18.66 | 10 237 876 | b3eb581b |
| napitest1 | nasze 01-baza + 990 | 6.18.66 | 11 287 508 | cf056dd5 |
| nsstest11 | kuncy7 97f7eb6 | 6.18.64 | 12 092 316 | 33df61f1 |

- Pierwsza próba (4 buildy w jednym zadaniu) padła na limicie 2 h zadania w
  tle. Teraz każdy build to osobne zadanie.
- Governor hosta powersave -> performance: VM 1.5-1.7x szybsza
  (`tools/cpubench.sh`, wyniki w `tools/cpubench.log`). CPU VM: Xeon E5-2650L v2.
  Czasy po zmianie: cpooltest5 ok. 15 min, napitest1 ok. 10 min, nsstest11 od zera ok. 1 h 05 min.
- napitest1 ma w `/etc/mr80x-variant` "01-baza" (zbudowany skryptem
  dzisiajto). Rozpoznać po sha256 albo `/sys/module/ath11k_ahb/parameters/napi_threaded`.
- nsstest11: w obrazie kmod-qca-nss-drv, -ecm, -dwmac-nss, qca-dsa-nss,
  **kmod-rtl8367s-nss**, nss-firmware-ipq50xx, nss-tools-dwmac, nssinfo,
  sqm-scripts-nss; DTB: 2 węzły qcom,nss, nss_region 8 MiB, coherent_pool=2M
  (as is). Fork MA JUŻ IPQ50xx w notifierze apss-ipq6018 (własna łatka), co
  potwierdza podejście 0999 z eksperymentu OC.
- Poprawiony błąd w build-exp.sh: `grep napi_threaded` z kodem 1 przy set -e
  ucinał .verify przed sha256 (dla Overclock uzupełnione ręcznie).

### Krok 15: stan routera i pomysł kexec (2026-12-05)

- Właściciel: MR80X działa z RAM (`tmpfs on /`), obraz dumb AP z kroku 7
  (r0-e2c87fb5, 6.18.64, hostname MR80X-AP, IP .101 z DHCP Cudy). We flashu
  jest inny system (najpewniej soft Mercusysa). Restart wraca do flasha.
  Obrazów `dzisiajto` ani eksperymentów jeszcze nie testował. Próba
  Overclock nie wyszła: wstał stary obraz, więc `mr80x-oc: not found`.
- Właściciel nie chce bawić się UART. Wgranie przez WWW (LuCI/panel
  Mercusysa) to flashowanie, więc wykluczone bez jego wyraźnej decyzji.
  Do tego Overclock nie ma Wi-Fi, a mamy tylko initramfs, nie sysupgrade.
- `CONFIG_KEXEC` jest wyłączony w generic/qualcommax config-6.18, więc
  działający obraz nie przeskoczy na inny.
- Pomysł `kexectest` (plan): obraz z `CONFIG_KEXEC=y` + kexec-tools.
  Jeden raz UART, potem kolejne obrazy z SSH: pobrać .itb, wyjąć jądro i
  DTB (FIT: kernel lzma, fdt), `kexec -l ... --dtb ... --command-line`, `kexec -e`.
  Ryzyka: Q6/ath11k po kexec (zatrzymać remoteproc przed skokiem; brak
  publicznych testów na IPQ5018), a zanik prądu albo zawieszenie (np. OC)
  przywraca flash i wtedy znowu UART. Każdy obraz eksperymentu musiałby też
  mieć kexec, żeby łańcuch trwał.


### Plan na 2026-12-07 (przemyślany wieczorem 2026-12-06)

Fork kuncy7 ma pełny offload Wi-Fi ath11k przez NSS (wifili):
`package/kernel/mac80211/patches/nss/ath11k/` 64 łatki, `nss_offload`
(module_param), profile 256/512 MB (207, 999-906), poprawki kuncy7 999-9xx
(lock leaks, wyjątki wifili, recovery). To jedyna droga, żeby most Wi-Fi <->
kabel w dumb AP szedł bez CPU. Ryzyko: RAM (forum: 256 MB profil, 30-35 Mbit/s
u LS3434).
1. Test nssmax (obraz z nocy): link 2500 + pause (dmesg, ethtool), UDP przez
   trunk bez strat?, routing `--bidir` (cel ok. 1.88 Gbit/s), ruch do routera:
   irqbalance / steering / nic x 1008 / 1512.
2. Dumb AP, pierwszy POMIAR Wi-Fi (główny cel, nigdy nie zmierzony liczbami):
   build "dumbap-oc" = 01-baza + fallback .120 + 0999/1001 + turbo OPP +
   mr80x-oc + perf (+ pause na trunku, jeśli 1 go potwierdzi). Przełączane w
   locie: frame_mode 2/1, OC 1008/1392/1512, irqbalance/steering, HE20/HE40.
   Potrzebny klient Wi-Fi z iperf3 (laptop albo telefon z aplikacją iperf3).
3. "nsswifi": fork + 2.4 GHz z naszego DTS (q6v5_wcss, wifi@c000000, NASZE
   boot-args bez zmian, pakiety BDF/firmware z dumb AP) + nss_offload=1.
   Porównanie z wynikiem 2. Przygotowanie ok. 1 h, build ok. 30 min.
4. RAM dla dumb AP: coherent_pool 512K + 0829 (+4.5 MiB), q6_region 27 MiB
   (+21 MiB, sprawdzić na sprzęcie), skrypt memmap. Ważne, jeśli 3 zje RAM.
5. Porządki: NAND router .53 -> .120 (linia uci), ewentualnie zgłoszenie do kuncy7 (podwójny NAT w ECM, MR80X
   z NSS działa na 1G line rate) - treść przygotuje Claude, wysyła właściciel.
Kolejność: 1, w trakcie testu 1 build 2 (jeden build naraz), test 2, potem 3.

nssmax zbudowany (2026-12-06 04:25, "buduj" od właściciela): 14 992 456 B,
sha256 c5ee7461d78371eb4906c99fb6c2b81b29e242fd1ec6bf5d224617b68782ba91.
Verify: DTB zgodny, 2x 2500base-x / 2x 2500 / 2x pause, turbo OPP 5, 2 węzły
NSS, nss_region 8 MiB, baner builder@buildhost, relock 0975 w jądrze,
PERF_EVENTS + ARM_PMU, perf, irqbalance 1.9.5 + luci-app-irqbalance,
95-nssmax, mr80x-oc. Wi-Fi/Q6 wyłączone (as is).
