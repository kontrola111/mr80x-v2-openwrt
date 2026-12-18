# Temat: narzędzia: dostęp do UART i skrypty

Szczegóły przeniesione dosłownie z `mr80x-exp/CLAUDE.md` (podział 2026-12-09, decyzja właściciela).
Czytaj, gdy pracujesz nad: mostek UART (uart-bridge/uart-client), uart-tftpboot, zasady pracy z UART.
Zasady, stan i wnioski: `/home/claude/mr80x-exp/CLAUDE.md (importuje główny)` (wczytywany zawsze).
Nowe ustalenia z tego tematu dopisuj TUTAJ, a jednozdaniowy wniosek także w głównym pliku
(sekcja "Najlepsze znane rozwiązania").

---

### Dostęp Claude do UART routera (2026-12-08)

Właściciel poprosił "spróbuj się na uart podłączyć". MobaSSHTunnel nie przenosi
portu COM, a na PC .100 nie ma serwera SSH (port 22 zamknięty). Rozwiązanie:
- `tools/uart-bridge.py` (PC, Python + pyserial): otwiera COMx, pokazuje konsolę
  w oknie i przyjmuje klawiaturę, loguje do `uart-<data>.log` obok skryptu,
  serwuje konsolę po TCP 7000 TYLKO dla 192.168.1.4. MobaXterm musi zwolnić COM.
- `tools/uart-client.py` (VM): `log <plik>` (ciągły zapis, reconnect),
  `send "<komenda>" [s]`, `peek [s]`.
Czytanie konsoli = odczyt. Wpisywanie komend zmieniających stan = protokół zgody.
Wskazówka właściciela (2026-12-08): gdy konsola UART milczy, trzeba kilka razy
nacisnąć Enter, wtedy pojawia się logowanie/prompt (OpenWrt "Please press Enter
to activate this console"). `uart-client.py send` budzi konsolę sam: do 3x Enter,
aż zobaczy `#`, dopiero potem komenda.
