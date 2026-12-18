# Notatki robocze (po polsku)

Surowe notatki z pracy nad routerem, zapisywane na bieżąco (2026-12-03 .. 2026-12-18).
Opublikowane tylko części techniczne. Usunięte: zasady współpracy, środowisko budowania,
sprawy innych urządzeń właściciela i uwagi osobiste. Adresy i nazwy sieci zamienione
(opis w głównym README, sekcja "What was changed for privacy").

| Plik | Zawartość |
|---|---|
| `dumbap.md` | projekt główny: cel, sprzęt, katalog klocków, najlepsze rozwiązania, ryzyka |
| `experiments.md` | projekt eksperymentów: rejestr, wyniki, kolejne kroki |
| `full-port.md` | pełny port: decyzje, plan, dziennik |
| `topics/budowanie.md` | buildy i łatki, kroki 1-8, wszystkie obrazy |
| `topics/wifi.md` | pomiary Wi-Fi, kanały, frame_mode |
| `topics/ram.md` | RAM i "wyciek" ath11k |
| `topics/zwisy-zasilanie.md` | zawieszenia, zasilacz, UART, NAND |
| `topics/oc.md` | podkręcanie, CoreMark, napięcie rdzenia, przetwornice na płytce |
| `topics/nss.md` | NSS, routing NAT, 2.5 Gbit, coherent_pool |
| `topics/research.md` | research: offload, GPL producenta, cudze porty i poprawki |
| `topics/buildy-exp.md`, `topics/narzedzia.md` | buildy eksperymentów, narzędzia (UART przez sieć) |
| `site/` | strony dokumentacji (mapa projektu, dziennik, research, rysunki) |

Ścieżki typu `/home/claude/...`, `mr80x-dumbap/...`, `klocki/...` odnoszą się do układu
katalogów na maszynie, na której to powstało. W tym repo: `dumbap/`, `blocks/`, `logs/`.
"Właściciel" w notatkach to właściciel routera, który robił testy sprzętowe.
