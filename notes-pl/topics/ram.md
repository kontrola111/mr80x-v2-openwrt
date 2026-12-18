# Temat: RAM i "wyciek" ath11k

Szczegóły przeniesione dosłownie z `openwrt/CLAUDE.md` (podział 2026-12-09, decyzja właściciela).
Czytaj, gdy pracujesz nad: MemFree/MemAvailable, listy pcp, page_frag (PR #24254), klocek ath11k-pagefrag, memlog.sh/dplog.sh.
Zasady, stan i wnioski: `/home/claude/openwrt/CLAUDE.md` (wczytywany zawsze).
Nowe ustalenia z tego tematu dopisuj TUTAJ, a jednozdaniowy wniosek także w głównym pliku
(sekcja "Najlepsze znane rozwiązania").

---

**WYCIEK PAMIĘCI (2026-12-09 23:24 czasu routera, odczyt):** przy AP włączonym i prawie
bez ruchu (phy0-ap0 rx ~8 pkt/s, eth1 rx ~12 pkt/s) MemFree spada ok. 100 KB/s (~6 MB/min):
43 548 -> 38 748 kB w 40 s; 23:23:57 MemAvailable 33 MB, 23:24 22.9 MB. Slab
(nr_slab_unreclaimable 4050), AnonPages (5 MB), Cached/Shmem (31.8 MB) STAŁE, czyli giną
strony alokowane wprost (page allocator/page_frag: bufory RX sterownika ath11k albo eth,
DMA). Ok. 5 KB na odebraną ramkę, czyli prawdopodobnie wyciek bufora na pakiet. Bez
naprawy router wyczerpie RAM w kilka-kilkanaście minut (stąd też spadki MemAvailable).
Do ustalenia: czy wycieka przy wifi down (eth), czy tylko z AP (ath11k), czy po
przełączeniu frame_mode/`wifi` (reload), czy w obrazie z kroku 7 też.
23:27 (PC odłączony od Wi-Fi, 0 stacji, phy0-ap0 rx stoi): MemFree nadal -1.5 MB/10 s przy
eth1 ~5 pkt/s, czyli wyciek NIE zależy od ruchu, tylko od czasu (~150 KB/s). Podejrzenie:
zdarzenia z firmware (np. WMI diag co 100 ms widziane w best-debug) albo inny okresowy
mechanizm ath11k/Q6 gubi bufory. MemAvailable 14.3 MB o 23:27:06.
**wifi down (2026-12-09 00:28-00:30, "Tak do it"):** już PRZED `wifi down` (23:27:22 -> 23:28:49
czasu routera) spadek się zatrzymał (MemFree 33.8 -> 34.3 -> 34.5 MB). `wifi down` oddał tylko
1.8 MB, potem stabilnie ~35-36 MB (MemAvailable ~13.5-14.5 MB). Czyli to NIE jest stały wyciek
w czasie: ok. 21 MB zniknęło w ~5 min po ostatnim `wifi` (23:22:30, przywrócenie frame_mode 2)
i podłączeniu/odłączeniu PC, potem plateau. Łącznie od startu: MemFree 81.8 -> ~35 MB (~47 MB),
nie oddane po wifi down. Slab, Anon, Shmem, Vmalloc (5.9 MB) stałe. Hipotezy: (a) każde
przeładowanie `wifi`/vdev albo (dis)asocjacja klienta zabiera kilka-kilkanaście MB, które nie
wracają (wyciek przy reload); (b) bufory RX/TX ath11k albo page_pool rosną do limitu.
Logger: `mr80x-dumbap/memlog.sh` (co 5 s, tylko odczyt), dane `logs/leak-1209/mem.tsv`,
migawki `logs/leak-1209/wifidown.txt`.
**Kroki diagnozy wycieku (2026-12-09, logi `logs/leak-1209/mem.tsv` co 5 s, `dp.log` co 10 s:
pamięć, vmstat pgalloc/pgfree, IRQ pierścieni ath11k, soc_dp_stats, pakiety; skrypty
`mr80x-dumbap/memlog.sh`, `dplog.sh`):**
1. `wifi up` bez klientów 00:32:53-00:34:27: stabilnie ~35 MB (szum +-1 MB z list pcp).
2. `wifi` (reload) bez klientów 00:34:27: -1.5..2 MB, potem stabilnie ~33.5 MB do 00:37:58.
3. Telefon 4a:63:44:xx:xx:xx połączony 00:37:58: pamięć WRACA, +7 MB w 10 s (pgfree-pgalloc =
   1727 stron w 10 s), MemFree 33.7 -> 41.7 -> 42.1 MB; w tej chwili 147 IRQ tx-completions.
Hipoteza robocza: skb wysyłane do phy0-ap0 (bc/mc z LAN albo ramki do klienta, który odszedł
albo śpi) czekają w tx idr ath11k na completion, którego firmware nie odsyła; zwalniane
dopiero przy zdarzeniu typu asocjacja (flush). Przy TX_COMP 24576 (łatka 911) bufor może
trzymać dziesiątki MB. Do potwierdzenia danymi i researchem.
**Ważne (00:40):** /proc/zoneinfo: listy per-CPU (pcp) trzymają **ok. 19 MB** (count 2418 + 2445
stron, high 2560 na rdzeń). Strony na listach pcp NIE są liczone w MemFree ani MemAvailable.
Jądro 6.18 ma auto-tuning pcp->high (od 6.7): przy dużym zwalnianiu stron (ruch sieciowy) listy
rosną, a potem powoli maleją. To tłumaczy "znikanie" i "powroty" pamięci (np. +7 MB przy
podłączeniu telefonu) bez prawdziwego wycieku. Bilans 00:40: free 37.6 + pcp 19 + shmem 31.8 +
slab 21.9 + anon 5.1 + vmalloc 5.9 + kstack/ptables/percpu 2.6 = ~124 MB z 183.5; reszta
~60 MB = strony sterowników (bufory RX/DMA ath11k, CE, eth, coherent pool). Kryterium wycieku
od teraz: suma free + pcp (`memlog.sh` ma kolumnę pcp, dane `logs/leak-1209/mem2.tsv`).
PC (00:44:13) + iperf 30 s w obie strony: free+pcp 57 -> 73-78 MB (ruch ZWALNIA ~16-20 MB),
po ruchu znów powolne skoki w dół (np. -3 MB/30 s). Podczas uploadu RXDMA FCS ~1.5k/s i REO
Frame OOR ~500/s (ścieżka błędów wbm2host-rx-release).
**Research (2026-12-09):** znany problem ath11k, openwrt#19702 (ipq60xx/IPQ8074, 6.6/6.12):
kmemleak czysto, slab płaski, "Unaccounted" rośnie, wifi down nic nie oddaje, rmmod oddaje.
Przyczyna wg PR openwrt#24254 (eisbaw, 2026-07, "mac80211: ath11k: isolate RXDMA page-frag
caches", head 2ab272d5, łatki 950 "make external IRQ control idempotent" + 951 "use private
page-frag caches for RXDMA"; wysłane na linux-wireless 2026-07-19,
lore 20260719215817.2468580-1-wabsie@gmail.com): to nie wyciek, tylko "page-frag lifetime
amplification": bufory RX z ringów RXDMA biorą fragmenty ze wspólnego per-CPU page_frag
cache, długo żyjące bufory w ringu przypinają całe strony wyższego rzędu (32 KB), z których
reszta fragmentów już zwolniona. Ruch rotuje bufory, więc pamięć wraca (zgodne z naszymi
danymi: idle = ubywa skokami, ruch = wraca). Poprawka: osobny page_frag_cache na każdy ring
RXDMA; rozmiary ringów bez zmian. Testy w komentarzach: 18 dni płasko na MX4200, OOM zniknął.
Opis: https://blog.radix63.dk/posts/router-out-of-memory/ , łatki:
https://github.com/eisbaw/ath11k-page-frag-fix . Nasze drzewo (22c74e20) NIE ma tej poprawki
(nasze 950/951 to inne łatki: CE IRQ AHB i crash recovery). Plan: klocek `ath11k-pagefrag`
(łatki z PR, przegląd, numeracja 96x), obraz testowy, ten sam pomiar free+pcp.
Upstream main sprawdzony 2026-12-09 00:49 (`git fetch` z git.openwrt.org, FETCH_HEAD 8e9e284c,
343 commity za 22c74e20): ŻADNEJ zmiany w ath11k patches, poprawki page_frag nie ma. Nowy
snapshot nic nie da. Klocek `mr80x-exp/klocki/ath11k-pagefrag` (960/961, dry-run OK na
backports 7.2); `klocki/zloz.sh` obsługuje teraz `patches-ath11k/`. Build
2g-dumbap-best-pagefrag-6.18.66 = dumbap-best + ath11k-pagefrag, start ok. 00:49 (zgoda
właściciela na wszystko związane z wyciekiem).
Na dumbap-best z 2 bezczynnymi klientami (telefon + PC) 00:45-00:49: free+pcp spada ~7 MB/min
(73 -> 53.6 MB). Dalej: 00:50:47 free 22.1 MB + pcp 19.5 MB, **MemAvailable 320 kB**
(dwóch bezczynnych klientów, ok. 20 min od iperf). 00:50:52 restart z UART przez właściciela
(przed testem OC); ochrona `wifi down` przy free+pcp < 40 MB nie zdążyła zadziałać (41.5 MB).
Wniosek: na dumbap-best z 2 klientami bez ruchu RAM kończy się w ok. 30 min.