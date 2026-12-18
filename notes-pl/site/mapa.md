# Mapa projektu

<div class="rysunek">
<svg viewBox="0 0 980 400" role="img" aria-label="Mapa projektu">
  <defs><marker id="mp" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="7" markerHeight="7" orient="auto"><path d="M0,0 L10,5 L0,10 z" fill="#888"/></marker></defs>
  <rect class="ramka-akcent" x="20" y="20" width="300" height="150" rx="10"/>
  <text class="tytul" x="36" y="46">1. Dumb AP 2.4 GHz (cel główny)</text>
  <text class="txt" x="36" y="70">płytka P1: upstream 22c74e20, kernel 6.18.66,</text>
  <text class="txt" x="36" y="88">nasz DTS, łatki 714/779/0402, LuCI, roaming</text>
  <text class="mut" x="36" y="112">działa: Wi-Fi HE40 ok. 230-310 Mbit/s (12 V)</text>
  <text class="mut" x="36" y="130">problem: RAM przy bezczynnych klientach</text>
  <text class="mut" x="36" y="148">katalog: ~/openwrt</text>
  <rect class="ramka" x="340" y="20" width="300" height="150" rx="10"/>
  <text class="tytul" x="356" y="46">2. Eksperymenty (klocki)</text>
  <text class="txt" x="356" y="70">OC, NSS, RAM, NAPI, zasilanie</text>
  <text class="txt" x="356" y="88">kryterium: czy poprawia dumb AP</text>
  <text class="mut" x="356" y="112">płytka P2: czysty upstream (Wi-Fi wyłączone)</text>
  <text class="mut" x="356" y="130">płytka P3: fork NSS kuncy7 97f7eb6</text>
  <text class="mut" x="356" y="148">katalog: ~/mr80x-exp</text>
  <rect class="ramka" x="660" y="20" width="300" height="150" rx="10"/>
  <text class="tytul" x="676" y="46">3. Pełny port OpenWrt (później)</text>
  <text class="txt" x="676" y="70">NAT, firewall, oba radia 2.4 + 5 GHz</text>
  <text class="txt" x="676" y="88">kandydat: P3 + NSS/ECM + Wi-Fi</text>
  <text class="mut" x="676" y="112">warunek: RAM pozwoli na oba radia</text>
  <text class="mut" x="676" y="130">katalog: ~/mr80x-full (nie założony)</text>
  <path class="lin" marker-end="url(#mp)" d="M340,95 L322,95"/>
  <path class="lin-przyp" marker-end="url(#mp)" d="M640,95 L658,95"/>
  <text class="mut" x="20" y="205">Zasada klocków: obraz = płytka + klocki; nowy zestaw do testu = sprawdzone klocki + najwyżej jeden nowy.</text>
  <text class="tytul" x="20" y="240">Klocki wg stanu (na P1, dumb AP)</text>
  <text class="txt" x="20" y="265">sprawdzone: pause, trunk-2g5 (779), cpool512 + 0829 (z Q6), ethmode (frame_mode 2), q6-48m, narzędzia, oc (do 1512)</text>
  <text class="txt" x="20" y="287">zbudowane, czekają na test: ath11k-pagefrag (wyciek), q6-27m (+21 MiB), napi (oba rdzenie), slim (-9 MB), debug-zwis</text>
  <text class="txt" x="20" y="309">odrzucone: oc-1608-1704 (niestabilne przy 1.1 V)</text>
  <text class="txt" x="20" y="331">tylko na P3: nss-ecm (NAT 916 Mbit/s przy 1% CPU), irq-fork, steering; nss-wifi: w planie</text>
  <text class="mut" x="20" y="365">Szczegóły i statusy: strona Klocki. Wnioski: strona Start.</text>
</svg>
</div>

## Ścieżka (od 9 grudnia)

1. **Test poprawki wycieku** (best-pagefrag2): czy free + pcp jest płaskie z bezczynnymi klientami. Najważniejsze dla dumb AP.
2. Po jednym klocku na dumbap-best: q6-27m (+21 MiB RAM), slim (-9 MB), napi (odbiór Wi-Fi na obu rdzeniach).
3. Kanał 13 (mniej nakładania na sąsiada ISP-4347).
4. **rc1**: zwycięzcy z 1-3 razem = kandydat na obraz docelowy; test 24 h z logiem pamięci.
5. Roaming 802.11r/k/v z drugim AP.
6. Obok, dla zabawy: vmod rdzenia i próba 2 GHz (obraz z progami do 1992 MHz w kolejce).
7. Pełny port dopiero, gdy RAM pozwoli na oba radia.
