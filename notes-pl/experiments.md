# MR80X v2: projekt EKSPERYMENTALNY (poboczny)

Główny CLAUDE.md (dumb AP, zasady, sprzęt, VM, sposób pracy) jest
importowany przez linię poniżej, więc zawsze jest w kontekście:

@/home/claude/openwrt/CLAUDE.md

**Pracując tutaj, zapisuj ustalenia WYŁĄCZNIE do tego pliku.** Główny plik
zmieniaj tylko przy zmianie rzeczy wspólnych albo gdy eksperyment przechodzi
do dumb AP.

Projekt poboczny, oddzielony 2026-12-04 od dumb AP (`/home/claude/openwrt`,
tamten CLAUDE.md). **Tutaj zapisujemy wszystkie eksperymentalne projekty
właściciela na tym routerze**: research, skrypty, łatki, wyniki i obrazy.
Nie mieszać z dumb AP: do tamtego drzewa nie wrzucać łatek eksperymentów
(wyjątek: napitest1 kopiuje łatkę tylko na czas buildu i ją sprząta).

**Cel eksperymentów (właściciel, 2026-12-07):** jak największa wydajność i
sprawność dumb AP. Wynik obiecujący dla pełnego portu OpenWrt (wszystkie
funkcje) trafia też na listę niżej i może uruchomić projekt
`/home/claude/mr80x-full` (zasady w głównym CLAUDE.md, "Cel pracy").

### Klocki: format (zasada LEGO w głównym CLAUDE.md, tam też katalog)

`klocki/<nazwa>/`:
- `klocek.txt`: co robi, płytki (P1/P2/P3) ze statusem na każdej, zależy od,
  wyklucza, wynik i numer kroku.
- `patches/<ścieżka w drzewie>/NNN-*.patch`: łatki kopiowane do drzewa.
- `dts.append`: blok dopisywany na koniec DTS płyty.
- `dts.sed`: zamiany sed w DTS (np. pause, 2500base-x).
- `config.frag`: linie dopisywane do seeda .config.
- `files/`: nakładka na `/files`.
- `verify.sh`: sprawdzenie w gotowym obrazie (DTB, rootfs, config).
`klocki/zloz.sh <płytka> <klocek>...` przygotowuje drzewo płytki, nakłada
klocki w podanej kolejności, buduje (nice, jedno zadanie w tle) i łączy
weryfikacje. Obecne `exp/*` i `build-exp.sh` zostają jako historia. Klocki
powstają z nich przy pierwszym składanym buildzie (dumbap-oc), żeby nie
przerabiać działających skryptów bez potrzeby.
Etap w cyklu eksperymentu: przetestowany OK -> klocek w katalogu -> użyty
w zestawie (dumb AP, pełny port).


| Wynik | Skąd | Dla pełnego portu |
|---|---|---|
| NSS + ECM: NAT 1G przy ~0% CPU (bez NSS 340-678 Mbit/s przy 60-93%) | krok 19 | kluczowe: routing i firewall bez CPU |
| Trunk 2500base-x + pause: 1.69 Gbit/s w obie strony, 0 strat w routerze | krok 21 | suma LAN<->WAN powyżej 1G |
| OC 1392 (+38% CoreMark, do +41% ruchu przy 2 rdzeniach); 1512 tylko do benchmarków | kroki 16-17, 21 | wszystko, co idzie przez CPU |
| Bez irqbalance: rozkład z forka + packet steering | krok 21 | domyślna konfiguracja |
| coherent_pool 512K (+4.5 MiB) | krok 19 | RAM przy dwóch radiach |
Główna przeszkoda: RAM przy obu radiach (z pierścieniami stock MemAvailable
0 kB). Pełny port startuje dopiero po pracach nad RAM (ścieżka, krok 22, pkt 3).

## Układ

- `exp/build-exp.sh <id>...`: buildy eksperymentów (Overclock, cpooltest5,
  napitest1, nsstest11). Jeden build na jedno zadanie w tle (limit 2 h).
- `exp/oc`, `exp/napi`, `exp/cpool`: łatki i pliki eksperymentów.
- `dzisiajnoweexp/`: obrazy `openwrt-...-initramfs-uImage_<id>.itb` +
  .manifest/.config/.verify. Nazwa: domyślna nazwa + `_<identyfikator>`.
- `logs/`: logi buildów. `tools/cpubench.sh`: benchmark VM (`tools/cpubench.log`).
- `docs/`: miejsce na notatki/research (GPL producenta w
  `/home/claude/mr80x-backup-2026-12-04/scratchpad/gpl/`).
- Drzewa buildów (duże, poza projektem): `/home/claude/openwrt-exp-upstream`
  (git worktree głównego repo, czysty upstream main), `/home/claude/openwrt-exp-nss`
  (fork kuncy7, c3po-tag-8021q). `dl/` w obu to symlink do `/home/claude/openwrt/dl`.

## Rejestr eksperymentów (aktualizować przy każdej zmianie statusu)

Status: plan -> gotowy do buildu -> zbudowany -> przetestowany (OK/NIE) -> do dumb AP / porzucony.

| id | pomysł (nr z listy) | baza | jedyna zmiana | status |
|---|---|---|---|---|
| Overclock | OC CPU (12) | upstream a396f385 | łatka 0999 + 7 turbo OPP + `mr80x-oc` | test 2026-12-05: Linux raportuje 1104-1704, czas pętli BEZ zmian (krok 16) |
| Overclock-diag | diagnoza OC | upstream a396f385 | Overclock + perf, /dev/mem, busybox devmem, łatka 1000 ocdiag | test 2026-12-06: przyczyna znaleziona (dynamiczny PLL_UPDATE nie działa), devmem: 840 i 1104 MHz OK; fix 1001 gotowy (krok 16) |
| Overclock2 | OC z poprawką | upstream a396f385 | 0999 + 1001 (pełny relock PLL), OPP 1104-1512, perf, mr80x-oc z `ghz` i ubi_off | zbudowany i **sprawdzony 2026-12-06**: jądro ustawia 1392/1512 (perf 1.392/1.512 GHz), CoreMark 9 368/10 165, stres 5 min 1512 0 błędów; plik w Releases jako mr80x-v2-overclock-initramfs.itb |
| cpooltest5 | coherent_pool (5) | upstream a396f385 | `coherent_pool=512K` | **działa 2026-12-06**: pule 3x512K, +4.5 MiB RAM |
| napitest1 | threaded NAPI (1) | dumb AP 01-baza | łatka 990 ath11k_ahb | zbudowany, czeka na test |
| nsstest11 | NSS z forka kuncy7 (11) | fork 97f7eb6 | `ipq5018-nss.dtsi` + nss_region 8 MiB | **działa na sprzęcie 2026-12-06** (NSS FW 12.2, ECM, tag_8021q); iperf3 do routera P4: TX 633 / RX 892 Mbit/s (bez NSS 391/784) |
| nssmax | NSS + 2.5G + OC + irqbalance (20) | fork 97f7eb6 | nsstest11 + trunk 2500base-x/2500/pause (jak AX55 v1) + turbo OPP 1104-1512 + mr80x-oc + perf + irqbalance on / packet steering off | **przetestowany 2026-12-07** (krok 21): 2.5G z pause OK, 1.69 Gbit/s; irqbalance gorszy od rozkładu forka; 1512 zawiesza się pod ruchem |
| kexectest | uruchamianie kolejnych obrazów bez UART | dumb AP | `CONFIG_KEXEC` + kexec-tools | plan |

## Nowy eksperyment: jak go prowadzić

1. Właściciel podaje pomysł i ewentualnie nazwę. Jeśli nie poda, id nadaje
   Claude: krótko + numer pomysłu (np. `bridgertest4`).
2. Wpis w rejestrze (status "plan") i sekcja "Krok N" w Ustaleniach: cel,
   baza ("as is" = czysty upstream main albo wskazany fork), JEDNA zmiana,
   pliki w `exp/<temat>/`, co mierzyć na sprzęcie, ryzyka.
3. Gałąź `case` w `exp/build-exp.sh`, `bash -n`, sucha próba łatek/DTS.
   Status "gotowy do buildu".
4. Build dopiero na zgodę właściciela, po jednym, każdy jako osobne zadanie
   w tle. Obraz `..._<id>.itb` + .verify do `dzisiajnoweexp/`. Status "zbudowany".
5. Wyniki testu właściciela wpisać niżej w "Wyniki testów". Status OK/NIE
   i wniosek. Jeśli zmiana ma trafić do dumb AP: decyzja zapisana w obu
   projektach, a łatka skopiowana do `mr80x-dumbap/`.

## Wyniki testów właściciela

(jeszcze brak; wklejać tu `free`, dmesg, iperf3, `top` z datą i id obrazu)

## Ustalenia

### Krok 22: raport z wykresami + ścieżka postępowania (2026-12-07)

Raport ze wszystkich pomiarów (NSS routing, CoreMark/OC, rdzenie A/B/C przy
1008/1392, 2.5G bidir, tabele): <private link removed>
kopia `docs/mr80x-wyniki.html`
(WWW: /f/exp/docs/mr80x-wyniki.html). Aktualizacja: publikacja tego samego
pliku ze scratchpadu albo z `url`.
Ścieżka (każdy krok zmienia jedną rzecz, buildy tylko po "buduj"):
1. **dumbap-oc** (projekt główny): 01-baza + fallback .120 + pause w obu
   fixed-link + OC 0999/1001 + mr80x-oc + perf + `tools/coretest.sh`. Pierwszy
   pomiar Wi-Fi <-> kabel per-rdzeń: IRQ (irqbalance / ręcznie / steering) x
   1008/1392 x frame_mode 2/1 x HE20/HE40. Potrzebny klient Wi-Fi z iperf3.
   Decyzja: najlepszy zestaw na stałe w obrazie.
2. **nsswifi** (fork 97f7eb6 + nasze 2.4 GHz, boot-args bez zmian,
   `nss_offload=1`, profil 256 MB). Porównanie z 1. Decyzja właściciela:
   upstream czy fork jako baza dumb AP.
3. RAM: coherent_pool 512K + 0829, q6_region 27M, skrypt "kto zjada RAM".
4. Roaming 802.11r/k/v z drugim AP, potem kandydat na obraz docelowy
   (flashowanie tylko decyzją właściciela).
5. Publikacja (GitHub jak OC) i zgłoszenie do kuncy7 (MR80X+NSS działa,
   podwójny NAT w ECM, pause, irqbalance maska 3).
Porządki: obrazy w
dzisiajto/ i out/ mają fallback .53 (nie uruchamiać), router po testach
routingu przepiąć z powrotem.
6. (dopisane 2026-12-07, nowy cel właściciela) **Pełny port OpenWrt**: po
   punkcie 3, gdy RAM pozwoli na oba radia. Pierwszy kandydat już jest
   (NSS + ECM). Projekt `/home/claude/mr80x-full`.

### Krok 26: katalog klocków i pierwszy obraz składany (2026-12-07)

Powstały `klocki/` (q6-48m, pause, oc, cpool512, narzedzia; każdy z klocek.txt,
dts.sed/dts.append/patches/config.frag/files i verify.sh) oraz `klocki/zloz.sh
<płytka> <nazwa> <klocki...>` (na razie P1; kopiuje łatki do drzewa na czas
buildu, przywraca DTS/łatki/files przy wyjściu, log `logs/zloz-<nazwa>.log`,
wynik i .verify/.config/.dts/.manifest w out/ dumb AP). 0999, 1001 i 0829
nakładają się czysto na jądro 6.18.66 P1 (dry-run). Pierwszy build:
2g-dumbap-best-6.18.66 (główny CLAUDE.md, plan właściciela 2026-12-07).

### Zasilanie routera (2026-12-08)
Właściciel: router był zasilany zasilaczem **5 V / 600 mA**. To najpewniej przyczyna cichych
zwisów SoC przy ruchu Wi-Fi (szczegóły w głównym CLAUDE.md). Nie wiadomo, od kiedy był ten
zasilacz: wyniki OC (zwis 1512 MHz pod ruchem, soak 1392) i trunku 2.5G mogą być zaniżone
albo zafałszowane spadkami napięcia. Przed powtórką OC ustalić zasilacz użyty w tamtych testach.

### Krok 27: raport 2, strona dokumentacji, research i kolejka buildów (2026-12-09, zgoda "tak do it")
Prośba właściciela (w drodze): wykresy z ostatnich testów (Wi-Fi, OC), rysunek poglądowy pomiarów,
propozycje buildów do zrobienia pod jego nieobecność, porządny research (fora, GitHub, dokumentacja,
bliźniacze konstrukcje IPQ5018, nieoficjalny offload Ethernet/Wi-Fi), okres 2026-12-05..09 osobno od
raportu z kroku 22. Propozycja Claude (numery jak w wiadomości):
- Wykresy 1-5: Wi-Fi HE20/HE40/kanał 1 vs PHY; CPU0/CPU1 i %/Mbit, frame_mode 1 vs 2; RAM free+pcp w czasie
  z diagnozy wycieku + bilans RAM; OC CoreMark vs MHz (12-06/12-08/12-09) z granicą 1608/1704; oś czasu zwisów 5 V vs 12 V.
- Rysunki 6-8: stanowisko pomiarowe (PC Wi-Fi, MR80X, switch, Cudy, VM .44, UART, IP); ścieżka pakietu i CPU +
  mechanizm page_frag; mapa zasilania płytki ze zdjęć (U15 1.37 V DDR3L, JW 1.092 V, U43).
- Buildy 9-13 (każdy = dumbap-best + JEDEN klocek): 9 pagefrag + poprawiony mr80x-oc, 10 q6-27m, 11 napi,
  12 slim (bez perf + kernel-slim), 13 OPP do 1992 MHz pod vmod (opcja). 14 rc1 po testach.
- Research 15-20: 256 MB + ath11k u innych, page_frag status; NSS/SFE/ECM/wifili na IPQ50xx; bliźniacze płyty
  (GL-B3000, Linksys MX2000/MX5500, AX55 v1, MR3000X...); OC/napięcie IPQ5018; wydajność 2.4 GHz ath11k i nowsze FW;
  status upstream łatek. Tylko źródła publiczne (bez wycieków poufnych dokumentów).
- Inne 21-25: test pagefrag po powrocie, soak 24 h z VM, kanał 13 (HE20 na 13 nie nachodzi na ISP-4347 z kanału 8),
  trwała naprawa .53 na NAND (decyzja właściciela), vmod: potwierdzić szynę 1.092 V.
- Dopisek właściciela: lokalna strona poglądowa (dokumentacja, schematy, klikanie, "co nad czym, co daje").
  Research silnika (2026-12-09): MkDocs 1.x bez utrzymania od 2024, Material for MkDocs w trybie utrzymania
  (wygaszany), następca Zensical (MIT, ten sam zespół, czyta mkdocs.yml). Wiki.js 2 (Node + baza, Git sync,
  v3 wiecznie beta), BookStack (PHP + MySQL, edycja WYSIWYG, bez Git). Rekomendacja Claude: **Zensical**
  (statyczna strona z naszych plików Markdown, bez bazy, mało RAM na VM, Claude edytuje pliki = tanio w
  tokenach), serwowana istniejącym mr80x-www na .44:8080 (tylko LAN), wykresy interaktywne z naszych logów
  (lokalne JS, bez CDN), Mermaid do schematów. Punkty 26-30 w wiadomości: silnik, struktura (Start, Mapa,
  Klocki, Obrazy z przyciskami kopiuj U-Boot/curl, Pomiary, Sprzęt, Research, Dziennik, Zasady), generator
  stron z danych, opcjonalne odchudzenie CLAUDE.md (historia -> strona), opcjonalnie Wiki.js/draw.io do edycji.
- Decyzja właściciela (2026-12-09): **NIE odchudzać** CLAUDE.md (pkt 29 odrzucony w tej formie). Zamiast tego
  podział na kilka plików CLAUDE.md wg tematów, bez usuwania treści: główny plik = zasady + środowisko + stan +
  "najlepsze znane rozwiązania" (jedno zdanie na wniosek) + tabela "temat -> plik, kiedy czytać"; szczegóły
  (historia, tabele, dane) przeniesione dosłownie do plików tematycznych, czytanych tylko przy pracy nad tematem.
  Rozmiar dziś: główny 78 KB, eksperymenty 76 KB (sesja w mr80x-exp wczytuje oba, ok. 155 KB). Pliki
  tematyczne = jednocześnie strony serwisu (Zensical). Wymaga "Tak, do it" (właściciel chce zatwierdzić plan).
- Propozycja właściciela: osobny CLAUDE.md "w języku Claude" + osobny polski dla właściciela, pełna jawność.
  Odpowiedź Claude: bez tajnego języka (słownik kosztowałby tokeny w każdej sesji, ryzyko błędów, brak jawności).
  Plan: `CLAUDE.md` (Claude, wczytywany zawsze) = zwięzły angielski, struktura (tabele, klucz: wartość, legenda
  skrótów na górze); zasady właściciela zostają po polsku słowo w słowo (dokładne frazy, np. "Tak, do it").
  `PROJEKT.md` (właściciel, po polsku, NIE nazywany CLAUDE.md, żeby Claude go nie ładował) = opis ludzkim językiem,
  strona startowa serwisu. Oba aktualizowane w tej samej turze. Pliki tematyczne: polska historia przeniesiona
  dosłownie. Serwis pokazuje też plik Claude (zakładka "Notatki Claude"). Czeka na "Tak, do it".
- **Ostateczna decyzja właściciela (2026-12-09): prosty podział, wszystko po polsku.** Pomysł z angielskim plikiem
  Claude i PROJEKT.md ODRZUCONY ("za dużo kombinowania"). Szczegóły tematów w osobnych CLAUDE.md (jak teraz, zwykły
  polski, treść przeniesiona dosłownie), a w głównym CLAUDE.md odnośniki: "pracujesz nad X -> przeczytaj plik Y".
- **Zgoda 2026-12-09 ("Ja jestem na tak ... tak do it"):** cały plan: podział notatek (WYKONANY, kontrola OK:
  główny 78 -> 24 KB, eksperymenty 76 -> 16 KB), Zensical + strona na .44:8080, wykresy i rysunki 1-8 + kopia
  raportu, buildy 10, 12, 11, 9 (+13 jako ostatni), research 15-20, dyski OMV przy braku miejsca.
  Nowe klocki: q6-27m, napi (990), slim, oc-1800-1992. Kolejka: q627m (make start 15:51) -> slim -> napi -> pagefrag2 -> oc2g.
- **Stan 2026-12-09 ok. 16:10:** strona dokumentacji działa (http://192.168.1.44:8080/, generator
  `~/mr80x-site/buduj.py`, stary indeks plików pod /pliki/). Research 15-20 ZROBIONY: wyniki w
  `tematy/research/CLAUDE.md` (sekcja "Krok 27, punkty 15-20") i na stronie Research. Najważniejsze: PR openwrt
  #26597 (UNIPHY przy probe GMAC) tłumaczy losowo martwy trunk; nowe klocki-kandydaci uniphy-probe, ce-pagefrag,
  rings-lowmem, fw-2.12 (tabela w głównym CLAUDE.md). Build 10 q627m GOTOWY (tematy/budowanie), build 12 slim w
  toku (make start 16:04). Raport jako jedna strona: `~/mr80x-site/raport.py` (+ raport.css, raport-wykresy.js)
  -> `~/mr80x-site/raport/index.html`; publikacja po ostatnim buildzie.
- 16:29: build 11 napi GOTOWY (tematy/budowanie). Pomyłka Claude: zloz.sh dla buildu 9 odpalony na ułamek sekundy
  i od razu przerwany (kill); drzewo sprawdzone (brak 960/961/0999/1001, DTS P1 27M bez turbo, files/ = nakładka),
  czyste. Zamknięte 3 stare procesy `tail -F` z dawnych Monitorów (scratchpad zloz-*.out). Build 9 pagefrag2 start ok. 16:30.
- 16:56: build 9 pagefrag2 i 13 oc2g GOTOWE; kolejka kroku 27 skończona (5/5, verify 0 FAIL po poprawkach
  verify.sh klocków oc (perf przy slim) i oc-1608-1704 (>= 7 turbo)). Raport opublikowany prywatnie (kopia: docs/report-pl).
  Publikacja z kopii w scratchpadzie (narzędzie nie czyta ~/mr80x-site); aktualizacja: `python3 ~/mr80x-site/raport.py`,
  skopiować raport/index.html do scratchpada i republish z base_version.
- **Zgoda 2026-12-09 ok. 17:00 ("Tak do it"):** build pagefrag2 + klocek uniphy-probe
  (`2g-dumbap-best-pagefrag2-uniphy-6.18.66`, klocki q6-48m pause oc cpool512 narzedzia ath11k-pagefrag uniphy-probe).
  Uwaga LEGO: pagefrag i uniphy-probe są oba nietestowane na sprzęcie; para do porównania = best-pagefrag2 (bez uniphy).
  Oferty bez zgody (czekają): ściąga z prostymi wyjaśnieniami na rozmowę o pracę, oczyszczona wersja dokumentacji
  (portfolio bez IP LAN, nazwy użytkownika Windows, szczegółów hosta).

