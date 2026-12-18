# Router od środka

## Droga pakietu i który rdzeń co liczy

<div class="rysunek">
<svg viewBox="0 0 980 330" role="img" aria-label="Droga pakietu przez router">
  <defs><marker id="st" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="7" markerHeight="7" orient="auto"><path d="M0,0 L10,5 L0,10 z" fill="#888"/></marker></defs>
  <text class="tytul" x="10" y="24">Z Wi-Fi do kabla (PC wysyła, "PC → VM")</text>
  <rect class="ramka" x="10" y="40" width="120" height="58" rx="6"/><text class="txt" x="22" y="64">klient Wi-Fi</text><text class="mut" x="22" y="82">PC, telefon</text>
  <rect class="ramka" x="150" y="40" width="150" height="58" rx="6"/><text class="txt" x="162" y="64">radio + firmware</text><text class="mut" x="162" y="82">Q6 (WCSS), dekoduje</text>
  <rect class="ramka" x="320" y="40" width="150" height="58" rx="6"/><text class="txt" x="332" y="64">pierścienie RX</text><text class="mut" x="332" y="82">RXDMA/REO w RAM</text>
  <rect class="ramka-akcent" x="490" y="40" width="150" height="58" rx="6"/><text class="txt" x="502" y="64">CPU0: ath11k</text><text class="mut" x="502" y="82">IRQ + NAPI (softirq)</text>
  <rect class="ramka" x="660" y="40" width="130" height="58" rx="6"/><text class="txt" x="672" y="64">most br-lan</text><text class="mut" x="672" y="82">eth1 → trunk 2.5G</text>
  <rect class="ramka" x="810" y="40" width="160" height="58" rx="6"/><text class="txt" x="822" y="64">RTL8367S → LAN</text><text class="mut" x="822" y="82">→ VM .44</text>
  <path class="lin" marker-end="url(#st)" d="M130,69 L148,69 M300,69 L318,69 M470,69 L488,69 M640,69 L658,69 M790,69 L808,69"/>
  <text class="tytul" x="10" y="140">Z kabla do Wi-Fi (router nadaje, "VM → PC")</text>
  <rect class="ramka" x="810" y="156" width="160" height="58" rx="6"/><text class="txt" x="822" y="180">LAN → RTL8367S</text><text class="mut" x="822" y="198">trunk 2.5G → eth1</text>
  <rect class="ramka-akcent" x="640" y="156" width="150" height="58" rx="6"/><text class="txt" x="652" y="180">CPU1: eth1</text><text class="mut" x="652" y="198">IRQ + NAPI</text>
  <rect class="ramka" x="490" y="156" width="130" height="58" rx="6"/><text class="txt" x="502" y="180">most br-lan</text><text class="mut" x="502" y="198">bez firewalla</text>
  <rect class="ramka" x="320" y="156" width="150" height="58" rx="6"/><text class="txt" x="332" y="180">ath11k TX</text><text class="mut" x="332" y="198">pierścienie TCL</text>
  <rect class="ramka" x="150" y="156" width="150" height="58" rx="6"/><text class="txt" x="162" y="180">firmware + radio</text><text class="mut" x="162" y="198">frame_mode 2: nagłówki</text>
  <rect class="ramka" x="10" y="156" width="120" height="58" rx="6"/><text class="txt" x="22" y="180">klient Wi-Fi</text>
  <path class="lin" marker-end="url(#st)" d="M810,185 L792,185 M640,185 L622,185 M490,185 L472,185 M320,185 L302,185 M150,185 L132,185"/>
  <text class="mut" x="10" y="250">Zmierzone 9 grudnia (HE40): koszt ok. 0.3% CPU na Mbit/s. Odbiór z Wi-Fi obciąża głównie CPU0, nadawanie głównie CPU1.</text>
  <text class="mut" x="10" y="268">Przy wysyłaniu z PC przez Wi-Fi CPU0 skończyłby się przy ok. 470 Mbit/s, dziś eter daje ok. 310. Klocek "napi" ma rozłożyć odbiór na oba rdzenie.</text>
  <text class="mut" x="10" y="286">frame_mode 2: firmware sam zamienia nagłówki 802.11 ⇄ Ethernet. Działa, ale nie oszczędza mierzalnie CPU.</text>
</svg>
</div>

## Dlaczego bezczynny AP "gubił" RAM (page_frag)

<div class="rysunek">
<svg viewBox="0 0 980 300" role="img" aria-label="Przypięta strona page_frag">
  <text class="tytul" x="10" y="24">Jedna strona 32 KB z pamięci page_frag, pocięta na bufory po ok. 2 KB</text>
  <rect class="wol" x="10" y="40" width="58" height="46"/><rect class="wol" x="68" y="40" width="58" height="46"/><rect class="wol" x="126" y="40" width="58" height="46"/><rect class="wol" x="184" y="40" width="58" height="46"/>
  <rect class="wol" x="242" y="40" width="58" height="46"/><rect class="wol" x="300" y="40" width="58" height="46"/><rect class="zaj" x="358" y="40" width="58" height="46"/><rect class="wol" x="416" y="40" width="58" height="46"/>
  <rect class="wol" x="474" y="40" width="58" height="46"/><rect class="wol" x="532" y="40" width="58" height="46"/><rect class="wol" x="590" y="40" width="58" height="46"/><rect class="wol" x="648" y="40" width="58" height="46"/>
  <rect class="wol" x="706" y="40" width="58" height="46"/><rect class="wol" x="764" y="40" width="58" height="46"/><rect class="wol" x="822" y="40" width="58" height="46"/><rect class="wol" x="880" y="40" width="58" height="46"/>
  <text class="txt" x="358" y="108">↑ bufor czeka w pierścieniu RX</text>
  <text class="mut" x="10" y="108">szare: bufory już zwolnione</text>
  <text class="uwaga" x="10" y="140">Jeden czekający bufor trzyma całą stronę 32 KB. Bez ruchu bufory w pierścieniu się nie wymieniają.</text>
  <text class="txt" x="10" y="172">Bez poprawki: pierścienie RX ath11k i inne alokacje dzielą jedną pamięć page_frag na rdzeń.</text>
  <text class="txt" x="10" y="192">Bufory dla pierścieni długo czekają (AP bez ruchu), więc każdy przypina stronę, z której reszta jest już wolna.</text>
  <text class="txt" x="10" y="212">Ruch wymienia bufory i pamięć wraca: dlatego iperf "oddawał" RAM, a cisza go zjadała (ok. 7 MB/min z 2 klientami).</text>
  <text class="txt" x="10" y="242">Poprawka (openwrt PR #24254, klocek ath11k-pagefrag): każdy pierścień RXDMA ma własną pamięć page_frag,</text>
  <text class="txt" x="10" y="262">więc jego bufory nie przypinają cudzych stron. Rozmiary pierścieni bez zmian.</text>
  <text class="mut" x="10" y="288">Pułapka pomiaru: strony na listach per-CPU (pcp, do ok. 19 MB) nie liczą się w MemFree ani MemAvailable. Patrzymy na free + pcp.</text>
</svg>
</div>
