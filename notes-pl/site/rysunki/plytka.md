# Płytka i zasilanie

Zdjęcia właściciela z 9 grudnia (router wyłączony i rozkręcony) i pomiary multimetrem. Opis ze zdjęć jest
odczytem napisów, nie dokumentacją producenta.

## Mapa zasilania (co zmierzone, co przypuszczenie)

<div class="rysunek">
<svg viewBox="0 0 980 300" role="img" aria-label="Mapa zasilania płytki">
  <rect class="ramka" x="10" y="110" width="140" height="60" rx="6"/><text class="tytul" x="22" y="136">Wejście 12 V</text><text class="mut" x="22" y="155">zasilacz 12 V / 1.5 A</text>
  <rect class="ramka" x="220" y="20" width="200" height="66" rx="6"/><text class="txt" x="232" y="44">U43 "CS10M" + duży dławik</text><text class="mut" x="232" y="62">przy SW1, zdjęcie 9</text><text class="mut" x="232" y="78">pierwsze obniżenie napięcia?</text>
  <rect class="ramka" x="220" y="110" width="200" height="66" rx="6"/><text class="txt" x="232" y="134">U15 "JWM3L" (JoulWatt)</text><text class="mut" x="232" y="152">srebrny dławik, R171/R176 (56k)</text><text class="mut" x="232" y="168">zdjęcia 7 i 8</text>
  <rect class="ramka-akcent" x="220" y="200" width="200" height="66" rx="6"/><text class="txt" x="232" y="224">drugi układ JW</text><text class="mut" x="232" y="242">czarny dławik, zdjęcie 6</text><text class="mut" x="232" y="258">rezystory dzielnika: do znalezienia</text>
  <rect class="ramka" x="520" y="110" width="200" height="66" rx="6"/><text class="tytul" x="532" y="136">1.37 V (zmierzone)</text><text class="mut" x="532" y="156">RAM DDR3L (nominalnie 1.35 V)</text>
  <rect class="ramka-akcent" x="520" y="200" width="200" height="66" rx="6"/><text class="tytul" x="532" y="226">1.092 V (zmierzone)</text><text class="mut" x="532" y="246">rdzeń SoC? (niepotwierdzone)</text>
  <rect class="ramka" x="520" y="20" width="200" height="66" rx="6"/><text class="txt" x="532" y="44">napięcie: nie mierzone</text><text class="mut" x="532" y="62">pewnie 3.3 V albo 5 V</text>
  <text class="mut" x="760" y="140">do 800 Ω do masy</text>
  <text class="mut" x="760" y="230">800 Ω do masy</text>
  <text class="mut" x="760" y="255">IPQ5018 albo RTL8367S (1.1 V)?</text>
  <path class="lin-przyp" d="M150,140 C185,140 185,53 220,53 M150,140 L220,143 M150,140 C185,140 185,233 220,233"/>
  <path class="lin" d="M420,143 L520,143 M420,233 L520,233"/>
  <path class="lin-przyp" d="M420,53 L520,53"/>
  <text class="mut" x="10" y="290">Linia ciągła = zmierzone, przerywana = przypuszczenie (skąd przetwornice biorą zasilanie, nie zbadano).</text>
</svg>
</div>

## Co już wiemy

| Element | Odczyt | Pomiar | Wniosek |
|---|---|---|---|
| U15 `JWM3L` | buck SOT-23, JoulWatt ("JW" = producent, reszta = kod części, nieznany) | wyjście **1.37 V**; R171 = 56.4k, R176 = 56.3k w układzie | zasilanie RAM DDR3L, **nie ruszać** |
| drugi układ JW (zdjęcie 6) | buck, ten sam drugi wiersz napisu | wyjście **1.092 V**, 800 Ω do masy | najpewniej rdzeń (zgodne z 1.1 V w tabeli OPP), do potwierdzenia ciągłością do kondensatorów przy SoC |
| U43 `CS10M` | buck z dużym dławikiem przy SW1 | nie mierzone | pewnie pierwsza przetwornica z 12 V |
| `2301` (Q12, Q13) | P-MOSFET | - | klucze zasilania (pewnie wzmacniaczy Wi-Fi) |
| `H1A` | mały tranzystor SOT-23 | - | sterowanie kluczy |
| `8239SD`, `8531HE` | QFN | - | najpewniej wzmacniacze radiowe Wi-Fi (FEM) |
| `JWT 48` | kwarc | - | zegar 48 MHz |

!!! danger "Zasady przy pomiarach na żywo"
    - Czerwona sonda tylko na duże kondensatory, nigdy na nóżki małych układów.
    - **Nie zbliżać się do rezystorów dzielnika przy włączonym routerze**: zwarcie dolnego rezystora daje
      maksymalne napięcie prosto w procesor.
    - Kabel w gnieździe V/Ω, nie A. Kabel sieciowy routera odpięty (NAND bierze .53).

## Vmod do 2 GHz: plan

1. Potwierdzić, że szyna 1.092 V idzie do procesora (ciągłość < 1 Ω do niemasowego końca kondensatora przy SoC).
2. Znaleźć dzielnik przy tym układzie (przy przetwornicy SOT-23-5 wejście FB jest zwykle po stronie z 2 nóżkami).
3. Zmierzyć rezystory w układzie; przyrost napięcia po dolutowaniu rezystora R równolegle do dolnego:
   **ΔV = Vout × R<sub>zmierzone</sub> / R** (wzór bezpieczny, nie trzeba znać Vref).
4. Kolejno rezystory stałe (najbezpieczniej) albo potencjometr **2 MΩ** (`205`) z rezystorem stałym szeregowo.
   Potencjometr właściciela `W202` = 2 kΩ: **nie nadaje się** (dałby maksymalne napięcie).
5. Kroki po ok. +25 mV, po każdym CoreMark na kolejnym progu. Proponowana granica 1.20 V, 1.25 V tylko krótko.

## Zdjęcia

<div class="galeria">
<figure><img src="../../img/plytka/01.jpg" loading="lazy"><figcaption>1: śruba radiatora HS7 (masa), tranzystor H1A</figcaption></figure>
<figure><img src="../../img/plytka/02.jpg" loading="lazy"><figcaption>2: procesor Qualcomm i kondensatory wokół (C3, C41, C48...)</figcaption></figure>
<figure><img src="../../img/plytka/03.jpg" loading="lazy"><figcaption>3: procesor z ramką osłony, kwarc JWT 48</figcaption></figure>
<figure><img src="../../img/plytka/04.jpg" loading="lazy"><figcaption>4: FEM 8239SD, P-MOSFET 2301 (Q12, Q13), Q10</figcaption></figure>
<figure><img src="../../img/plytka/05.jpg" loading="lazy"><figcaption>5: to samo miejsce, inne światło</figcaption></figure>
<figure><img src="../../img/plytka/06.jpg" loading="lazy"><figcaption>6: lewy górny róg: drugi układ JW (1.092 V); na dole U15</figcaption></figure>
<figure><img src="../../img/plytka/07.jpg" loading="lazy"><figcaption>7: U15 JWM3L (1.37 V, RAM), srebrny dławik, R171/R176</figcaption></figure>
<figure><img src="../../img/plytka/08.jpg" loading="lazy"><figcaption>8: U15 z innego kąta, FEM 8531HE u góry</figcaption></figure>
<figure><img src="../../img/plytka/09.jpg" loading="lazy"><figcaption>9: SW1, U43 CS10M z dużym dławikiem</figcaption></figure>
</div>
