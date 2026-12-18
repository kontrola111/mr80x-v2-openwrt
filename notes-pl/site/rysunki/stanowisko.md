# Stanowisko pomiarowe

Kto z kim rozmawia podczas testów i pod jakim adresem. Linia ciągła = kabel, przerywana niebieska = Wi-Fi,
kropkowana pomarańczowa = UART (konsola routera).

<div class="rysunek">
<svg viewBox="0 0 980 560" role="img" aria-label="Schemat stanowiska pomiarowego">
  <defs><marker id="gr" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="7" markerHeight="7" orient="auto-start-reverse"><path d="M0,0 L10,5 L0,10 z" fill="currentColor" opacity="0.6"/></marker></defs>
  <!-- PC -->
  <rect class="ramka" x="20" y="30" width="250" height="150" rx="8"/>
  <text class="tytul" x="35" y="55">PC właściciela (Windows)</text>
  <text class="txt" x="35" y="80">Wi-Fi 6 (2x2): 192.168.1.105</text>
  <text class="txt" x="35" y="100">kabel: 192.168.1.100</text>
  <text class="mut" x="35" y="120">serwer TFTP (obrazy dla U-Boot)</text>
  <text class="mut" x="35" y="138">mostek UART, TCP 7000 (tylko dla VM)</text>
  <text class="mut" x="35" y="156">iperf3, MobaXterm (UART)</text>
  <!-- Telefon -->
  <rect class="ramka" x="20" y="220" width="250" height="70" rx="8"/>
  <text class="tytul" x="35" y="245">Telefon</text>
  <text class="mut" x="35" y="268">Termux iperf3, łączy się w HT MCS7</text>
  <!-- MR80X -->
  <rect class="ramka-akcent" x="340" y="30" width="300" height="400" rx="10"/>
  <text class="tytul" x="355" y="55">MR80X v2 (IPQ5018, 2x A53)</text>
  <text class="mut" x="355" y="74">.120 (zapasowy) i .103 (DHCP z Cudy)</text>
  <rect class="ramka" x="355" y="88" width="270" height="48" rx="6"/>
  <text class="txt" x="368" y="108">Radio 2.4 GHz (ath11k, firmware Q6)</text>
  <text class="mut" x="368" y="126">HE40 kanał 11, noscan</text>
  <rect class="ramka" x="355" y="148" width="130" height="62" rx="6"/>
  <text class="txt" x="365" y="170">CPU0</text>
  <text class="mut" x="365" y="187">IRQ ath11k</text>
  <text class="mut" x="365" y="202">odbiór z Wi-Fi</text>
  <rect class="ramka" x="495" y="148" width="130" height="62" rx="6"/>
  <text class="txt" x="505" y="170">CPU1</text>
  <text class="mut" x="505" y="187">IRQ eth1</text>
  <text class="mut" x="505" y="202">nadawanie do Wi-Fi</text>
  <rect class="ramka" x="355" y="222" width="270" height="36" rx="6"/>
  <text class="txt" x="368" y="245">most br-lan (bez firewalla)</text>
  <rect class="ramka" x="355" y="270" width="270" height="48" rx="6"/>
  <text class="txt" x="368" y="290">eth1 (gmac1) ⇄ trunk 2.5 Gbit</text>
  <text class="mut" x="368" y="308">2500base-x + pause, łatka 779</text>
  <rect class="ramka" x="355" y="330" width="270" height="48" rx="6"/>
  <text class="txt" x="368" y="350">switch RTL8367S</text>
  <text class="mut" x="368" y="368">porty lan1-3 + wan w jednym moście</text>
  <text class="mut" x="355" y="410">zasilacz 12 V / 1.5 A</text>
  <!-- switch i Cudy -->
  <rect class="ramka" x="700" y="330" width="110" height="48" rx="6"/>
  <text class="txt" x="718" y="359">switch LAN</text>
  <rect class="ramka" x="700" y="30" width="260" height="90" rx="8"/>
  <text class="tytul" x="715" y="55">Cudy 192.168.1.1</text>
  <text class="mut" x="715" y="78">router główny: NAT, DHCP, firewall</text>
  <text class="mut" x="715" y="96">Wi-Fi Cudy wyłączone na czas testów</text>
  <!-- Proxmox -->
  <rect class="ramka" x="680" y="420" width="280" height="130" rx="8"/>
  <text class="tytul" x="695" y="443">Proxmox "pvehost" 192.168.1.24</text>
  <text class="txt" x="695" y="466">VM 192.168.1.44: build, iperf3 -s,</text>
  <text class="txt" x="695" y="483">strona :8080, klient UART, Claude</text>
  <text class="uwaga" x="695" y="507">DNS 192.168.1.53: NIE RUSZAĆ</text>
  <text class="mut" x="695" y="528">OMV 192.168.1.34 (dyski)</text>
  <!-- połączenia -->
  <path class="lin-wifi" d="M270,95 C310,95 320,110 355,112"/>
  <path class="lin-wifi" d="M270,255 C320,255 320,130 355,124"/>
  <text class="mut" x="276" y="190" transform="rotate(-62 276 190)">Wi-Fi 2.4 GHz</text>
  <path class="lin" d="M625,354 L700,354"/>
  <path class="lin" d="M755,330 L755,120"/>
  <path class="lin" d="M755,378 L755,420"/>
  <path class="lin" d="M145,180 L145,200 M145,290 L145,470 L680,470"/>
  <text class="mut" x="152" y="460">kabel PC (.100) do sieci LAN</text>
  <path class="lin-uart" d="M240,180 C240,400 300,400 355,400"/>
  <text class="mut" x="210" y="395">UART 115200</text>
  <path class="lin-uart" d="M270,140 C520,10 860,10 900,420"/>
  <text class="mut" x="560" y="18">TCP 7000: VM czyta konsolę routera przez mostek na PC</text>
</svg>
</div>

## Jak idzie pomiar przepustowości

1. PC (albo telefon) łączy się z AP **MR80X-test** na routerze.
2. `iperf3` na PC wysyła do serwera `iperf3 -s` na VM .44 (albo odbiera z `-R`): ruch idzie przez radio routera,
   most i trunk 2.5G, potem kablem przez switch do Proxmoxa.
3. W tym czasie VM co 2 s czyta przez SSH obciążenie obu rdzeni routera (`cpusample.sh`) i pamięć (`memlog.sh`).
4. Wynik iperf3 wkleja właściciel, logi zostają w `mr80x-dumbap/logs/`.

## Jak startuje obraz testowy

1. Obraz `.itb` budowany na VM, pobierany na PC komendą `curl.exe` (strona [Obrazy](../../obrazy/)).
2. Właściciel w konsoli UART przerywa autostart i wpisuje komendę U-Boot (`tftpboot` z PC .100, potem `bootm`).
3. Obraz działa tylko w RAM (initramfs): niczego nie flashujemy.

!!! warning "Adres .53"
    Router uruchomiony z pamięci NAND (stary obraz z kroku 7) bierze adres 192.168.1.53, czyli Twój DNS.
    Naprawa tylko przez UART. Claude nigdy nie łączy się z .53.
