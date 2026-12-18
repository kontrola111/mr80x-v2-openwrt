# Research 9 grudnia 2026

Punkty 15-20 planu. Okres: ostatnie 4-5 dni plus tło, bo w samym oknie wyszło mało nowego.
Pełne notatki: [Eksp.: research](notatki/exp-research.md) (sekcja "Krok 27, punkty 15-20").

!!! success "Najważniejsze dla dumb AP"
    1. **Martwy trunk 2.5G ma znaną przyczynę.** U-Boot MR80X v2 zostawia UNIPHY w trybie SGMII, a trunk
       chodzi w 2500base-x. Poprawka [PR #26597](https://github.com/openwrt/openwrt/pull/26597) ustawia
       UNIPHY już przy starcie GMAC: u autora 18 z 51 złych startów spadło do 0 z 32. Kandydat na klocek `uniphy-probe`.
    2. **RAM: dwa źródła przypiętych stron.** Nasz klocek pagefrag (ring RXDMA) to jedno.
       Drugie to pipe CE, które poprawia [kuncy7 #50](https://github.com/kuncy7/openwrt-nss-edma/pull/50)
       (17 MiB przypiętych spadło do 4.3 MiB na płycie 256 MB). Kandydat na klocek `ce-pagefrag`.
    3. **Ring RXDMA_BUF:** wszyscy inni schodzą z 4096 do 512-2048, my wciąż mamy 4096. Kandydat na klocek `rings-lowmem`.

## Kandydaci na nowe klocki

| Klocek | Skąd | Co daje | Ryzyko |
|---|---|---|---|
| uniphy-probe | [openwrt #26597](https://github.com/openwrt/openwrt/pull/26597) | koniec losowo martwego trunku | małe, recenzent zatwierdził |
| ce-pagefrag | [kuncy7 #50](https://github.com/kuncy7/openwrt-nss-edma/pull/50) | ok. 13 MiB mniej przypiętej pamięci | średnie (port z forka NSS) |
| rings-lowmem | [kuncy7 #2](https://github.com/kuncy7/openwrt-nss-edma/pull/2), [forum 247147](https://forum.openwrt.org/t/a-simple-patch-to-get-ath11k-working-on-256mib-ram/247147) | ok. 6 MiB i mniej przypinania | małe przy 2.4 GHz 2x2 |
| fw-2.12 | [forum GL-B3000 s. 39](https://forum.openwrt.org/t/ipq5018-glinet-b3000-info/210771?page=39) | nowszy firmware (u innych działa jak 2.7) | zmienia dużo naraz, po RAM |

## 1. 256 MB i ath11k

- [PR #24254](https://github.com/openwrt/openwrt/pull/24254) (page_frag na ring RXDMA): **nadal otwarty**.
  U testerów: MX4200 bez łatki OOM po ok. 89 min; z łatką 6 h stabilnie, 18 dni bez restartu watchdoga.
  To ta sama łatka co nasz klocek `ath11k-pagefrag`.
- [Wątek MR80X v2 (252380)](https://forum.openwrt.org/t/mercusys-mr80x-v2-working-openwrt-with-patched-ath11k/252380):
  911 z TX_COMP 8192, RXDMA_BUF 2048, monitor 128/128 daje MemAvailable ok. 32 MB. MR80X v2 jest w mainline bez Wi-Fi.
- [Prosta łatka 256 MiB (247147)](https://forum.openwrt.org/t/a-simple-patch-to-get-ath11k-working-on-256mib-ram/247147):
  dwa ringi RX zmniejszone do 128 dają 30-40 MiB wolnego, a 5 GHz UDP ok. 600 Mbit/s bez zmian.
- [AX23 v2 v0.6-test](https://github.com/Sply-Dev/openwrt-archer-ax23-v2/releases/tag/v0.6-test): ringi LOWMEM
  (RXDMA_BUF 512) i dokładne rozmiary ringów. Wydanie nietestowane na sprzęcie.

## 2. NSS i offload (forki)

- [Wydania kuncy7](https://github.com/kuncy7/openwrt-nss-edma/releases): najnowsze **2026.12.07**
  (kernel 6.18.66, nowe płyty 256 MB: Archer Air R5 v1, Cudy P5). FW NSS wybierany przy starcie:
  poniżej 384 MB jest to 12.2-156. MR80X nadal nie jest wspierany.
- 2026.11.28: płyty z RTL8367S (AX55 v1, ten sam switch co nasz) zalewały ruchem inne porty mostka.

## 3. Bliźniacze płyty IPQ5018

- Xiaomi AX3000T RD03v2 ([forum](https://forum.openwrt.org/t/xiaomi-ax3000t-rd03v2-ipq5018-working-openwrt-installs-to-nand/252985?page=2)): 2.4 GHz działa.
- Xiaomi AX6000 i Ruijie RG-MA3063 ([issue #25268](https://github.com/openwrt/openwrt/issues/25268)):
  radio 2.4 GHz pokazuje 75-100% zajętości kanału. Drugi AX6000 tego nie powtarza. U nas warto
  sprawdzić `survey dump`, ale 230-310 Mbit/s sugeruje, że nas to nie dotyczy.
- Nikt nie publikuje liczb przepustowości 2.4 GHz na IPQ5018, więc nasze pomiary są rzadkie.

## 4. Podkręcanie i napięcie

- Wszyscy podkręcają przy stałym 1.1 V: [kuncy7 #34](https://github.com/kuncy7/openwrt-nss-edma/pull/34),
  [1.3 GHz (forum)](https://forum.openwrt.org/t/25-12-2-ipq5018-1-3ghz-overclocked-build/248857),
  [nasze 1512 MHz](https://github.com/kontrola111/mr80x-v2-overclock).
- **Nikt nie testował powyżej 1.5 GHz ani z wyższym napięciem.** Vmod rdzenia to teren nieznany.
- Zawieszenia zegarów IPQ5018: [#24653](https://github.com/openwrt/openwrt/pull/24653) (CMN PLL),
  [#25386](https://github.com/openwrt/openwrt/pull/25386) (gpll0_main). Ważne dla łatki 0999.

## 5. Firmware Wi-Fi

- 2.12 i 2.9 działają jak 2.7, a 2.6 nie wstaje (GL-B3000).
  [linux-firmware 20260622 (#25529)](https://github.com/openwrt/openwrt/pull/25529) przenosi FW IPQ5018 do linux-firmware.
- [kuncy7 #70](https://github.com/kuncy7/openwrt-nss-edma/pull/70): poprawny `tx bitrate` w `iw` (kosmetyka).

## 6. Upstream

| PR | Co | Stan |
|---|---|---|
| [#26597](https://github.com/openwrt/openwrt/pull/26597) | UNIPHY przy starcie GMAC | otwarty, zatwierdzony przez namiltd |
| [#25153](https://github.com/openwrt/openwrt/pull/25153) | nasza 779 (SerDes po conduit) | otwarty, MR80X 2/12 do 0/16 |
| [#24254](https://github.com/openwrt/openwrt/pull/24254) | page_frag RXDMA | otwarty |
| [#24919](https://github.com/openwrt/openwrt/pull/24919) | MR80X v2 bez Wi-Fi | w mainline |

W main 2026-12-06 doszło "qualcommax: disable pointer authentication and SVE". Nie ma tego w naszej bazie z 2026-12-03.
