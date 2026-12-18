# Dziennik

Skrót dzień po dniu (szczegóły w notatkach i tematach).

## 2026-12-09

- Wi-Fi z PC Wi-Fi 6 na 12 V: HE20 155-187 Mbit/s, HE40 kanał 11 229-309, kanał 1 gorszy; CPU nie jest wąskim gardłem; frame_mode 2 nie oszczędza CPU.
- "Wyciek" RAM: to przypięte strony page_frag w ath11k (openwrt PR #24254); pcp ukrywa do 19 MB; z dwoma bezczynnymi klientami RAM kończy się w ok. 30 min. Zbudowany obraz best-pagefrag (po południu zastąpiony przez best-pagefrag2).
- OC: 1608 oops, 1704 zwis: granica 1512 MHz przy stałym ok. 1.1 V. Błąd w skrypcie mr80x-oc (boost) naprawiony.
- Oględziny płytki: U15 = 1.37 V (RAM DDR3L), drugi układ JW = 1.092 V (pewnie rdzeń).
- Podział notatek na tematy, strona dokumentacji, kolejka buildów: q627m, slim, napi, pagefrag2, oc2g (wszystkie zbudowane 15:51-16:55, nietestowane), research.
- Research: [PR #26597](https://github.com/openwrt/openwrt/pull/26597) tłumaczy losowo martwy trunk 2.5G (U-Boot zostawia UNIPHY w SGMII). Klocek uniphy-probe przygotowany. Kandydaci RAM: ce-pagefrag, rings-lowmem. Szczegóły: [Research](research.md).

## 2026-12-08

- Test dumbap-best: ciche zwisy 1-4 s po podłączeniu klienta, niezależnie od frame_mode, HT/HE i szyfrowania.
- Mostek UART przez sieć (PC → VM), obraz debug z detektorami zwisów: nic nie wypisały.
- **Przyczyna: zasilacz 5 V / 0.6 A.** Od 23:40 router na 12 V / 1.5 A; pierwszy test Wi-Fi z klientem przeżył.
- Powtórka OC od zera: 1008-1512 MHz wszystko validated, skalowanie liniowe.

## 2026-12-07

- Test nssmax (fork NSS): NAT 916 Mbit/s przy ok. 1% CPU; raport z wykresami; ścieżka postępowania.
- Zasada klocków (LEGO) i pierwszy obraz składany: dumbap-best.
- OC hosta Xeon zamknięty; OMV 8 zainstalowany na VM 202 (dyski 1 TB i FASTDROP).

## 2026-12-06

- OC działa (łatka 1001, pełny relock PLL): 1392 i 1512 MHz, CoreMark, publikacja na GitHubie.
- cpooltest5 (coherent_pool 512K) i nsstest11; test 2.5 Gbit.
- Odkryty konflikt adresu .53 (DNS właściciela); zapasowy adres dumb AP zmieniony na .120.

## 2026-12-05

- Stan routera, pomysł kexec; pierwsze OC: częstotliwość się nie zmieniała.

## 2026-12-04

- Test obrazu z kroku 7: działa (switch, 2.5G, Q6, AP), ale MemAvailable 0 kB.
- Seria 10 buildów "dzisiajto"; wydzielony projekt eksperymentów; research offloadu i GPL producenta.

## 2026-12-03

- Kroki 1-7: build stock, wyłączenie QCN6122, odchudzenie, warianty pierścieni ath11k, przejście na upstream main
  (oficjalny port MR80X v2) z naszym DTS; obraz 6.18.64.
