# Mercusys MR80X v2 / MR3000X on OpenWrt: research dump

[ENG](#english) | [PL](#polski)

## English

This repository is everything one hobby project learned about running current OpenWrt
(main, kernel 6.18) on the **Mercusys MR80X v2** (also sold as **MR3000X**): patches, device
tree changes, build recipes, test tooling, raw notes, logs, measurements and board photos.
It covers what worked, what did not, and what was built but never tested.

The project was closed in December 2026. The test router was damaged during hardware work
(see [FINDINGS.md](FINDINGS.md), section 9), so several finished images were never tried on
hardware. They are listed as **untested** everywhere. Nothing here is a polished release.

**Start with [FINDINGS.md](FINDINGS.md).** It is the English summary of all results with
numbers. The rest of the repository is the evidence behind it.

### Hardware in one paragraph

Qualcomm IPQ5018 (2x Cortex-A53, 1008 MHz, fixed ~1.1 V), 256 MB DDR3L, 128 MB SPI-NAND
(ESMT F50D1G41LB, needs 4-bit ECC), 2.4 GHz Wi-Fi 6 2x2 built into the SoC (ath11k on AHB),
5 GHz Wi-Fi 6 on a QCN6122, Realtek RTL8367S switch on a 2.5 Gbit/s (2500base-x) trunk to
the SoC. MAC addresses live in the UBIFS volume `tp_data`, Wi-Fi calibration in `0:ART`.

### Main results (details and caveats in FINDINGS.md)

| Topic | Result |
|---|---|
| Power supply | A 5 V / 0.6 A adapter caused silent hangs seconds after a Wi-Fi client joined. Use 12 V / 1.5 A. |
| 2.4 GHz Wi-Fi (dumb AP) | HE20 155-187 Mbit/s TCP, HE40 229-309 Mbit/s. Limited by airtime, not CPU. |
| RAM | Idle AP with clients drained free RAM to zero in ~30 min: page_frag pinning in ath11k RXDMA, not a leak. Fix built (untested). |
| 2.5G CPU trunk | Works with patch 779 + `pause` in both fixed-link nodes. Random dead trunk explained by openwrt PR #26597 (fix built, untested). |
| NSS (kuncy7 fork) | NAT 916 Mbit/s at ~1% CPU (340 Mbit/s at 60% without it); ~1.7 Gbit/s aggregate with the 2.5G trunk. |
| Overclock | 1512 MHz passes CoreMark (+50.5%), 1608/1704 MHz fail at stock voltage. Stability under load needs a retest on a proper supply. See [mr80x-v2-overclock](https://github.com/kontrola111/mr80x-v2-overclock). |
| Core voltage | No software control. Board power map started; no public vmod exists for IPQ5018. |

### Layout

| Path | What |
|---|---|
| [FINDINGS.md](FINDINGS.md) | All results, in English |
| `dumbap/` | 2.4 GHz-only "dumb AP" build on OpenWrt main 22c74e20: tree diff, extra files, config, overlay, test scripts |
| `full-port/` | Full router port on the kuncy7 NSS fork (tag ipq50xx-2026.12.07): diff, board files, config, overlay |
| `blocks/` | "Building blocks": one change each (patch, DTS fragment, config fragment, overlay) plus `zloz.sh` to combine them |
| `experiments/recipes/` | Build recipes of the experiment images (OC, NSS, coherent_pool, NAPI) |
| `tools/` | UART bridge over TCP, CoreMark and OC test scripts, soak test |
| `logs/` | UART logs, memory logs, Wi-Fi and routing measurements, build/verify logs |
| `photos/` | Board photos (power converters, burned U11) |
| `docs/` | HTML report with charts (Polish), drafts sent to the NSS fork author |
| `notes-pl/` | The raw working notes, in Polish, technical parts only |

### Building (short version)

Dumb AP (2.4 GHz only), on OpenWrt main:

```sh
git clone https://github.com/openwrt/openwrt.git && cd openwrt
git checkout 22c74e20
git apply ../mr80x-v2-openwrt/dumbap/openwrt-22c74e20.diff
cp -r ../mr80x-v2-openwrt/dumbap/tree/. .
./scripts/feeds update -a && ./scripts/feeds install -a
cp ../mr80x-v2-openwrt/dumbap/mr80x-dumbap/config.dumbap .config
cp -a ../mr80x-v2-openwrt/dumbap/mr80x-dumbap/files files   # test overlay, review it first
make defconfig && make -j"$(nproc)"
```

The full port works the same way on top of `kuncy7/openwrt-nss-edma` tag `ipq50xx-2026.12.07`
(see [full-port/README.md](full-port/README.md)). The overlays set test network addresses
(see below); change them for your network.

Every image in this project was an **initramfs** booted from U-Boot over TFTP. Nothing was
flashed:

```
setenv ipaddr 192.168.1.111; setenv serverip 192.168.1.100; tftpboot 0x44000000 <image>.itb; bootm 0x44000000
```

### What was changed for privacy

The notes and logs come from a home network. Before publishing:
- infrastructure addresses were replaced: `192.168.1.44` = build host, `.24` = hypervisor,
  `.34` = NAS, `.53` = the LAN's DNS server; `.1` (main router), `.100` (TFTP PC),
  `.111` (router in U-Boot) and `.120` (dumb AP fallback) are the real test values;
- MAC addresses are cut to the vendor prefix (`08:8a:f1:xx:xx:xx`);
- neighbouring Wi-Fi network names became `neighbour-AP-N`;
- photo metadata (EXIF) was removed;
- notes about the owner's other machines and personal remarks were removed.

Prebuilt images are not included (they carry a test overlay and none of the late ones was
tested). Binary tools (CoreMark, iperf3) are not included either; build them yourself.

### Credits

- **Tris**: project owner, all hardware work and testing.
- **Claude** (Anthropic AI): build engineering, analysis, notes and this write-up, under Tris's direction.
- The OpenWrt project and the upstream MR80X v2 port.
- **kuncy7**: the IPQ50xx NSS fork and the rtl8365mb patches used here (714, 779).
- **eisbaw**: the ath11k page_frag fix (openwrt PR #24254).
- The author of openwrt PR #26597 (UNIPHY programmed at GMAC probe).
- **Gameplayer-1-8**: the earlier MR80X v2 port.
- EEMBC CoreMark.

### License

Code (patches, device tree, scripts, configs) is GPL-2.0. Everything else (findings, notes,
measurements, logs, photos, report) is **CC BY-NC 4.0**: free for anyone to use, share and
build on for any non-commercial purpose. Details: [LICENSE.md](LICENSE.md).

---

## Polski

To repozytorium zawiera wszystko, czego nauczył się jeden hobbystyczny projekt uruchamiania
aktualnego OpenWrt (main, jądro 6.18) na **Mercusys MR80X v2** (też **MR3000X**): łatki, zmiany
w drzewie urządzeń, przepisy na buildy, narzędzia testowe, surowe notatki, logi, pomiary i zdjęcia
płytki. Jest tu to, co działa, to, co nie działa, i to, co zbudowano, ale nigdy nie przetestowano.

Projekt zamknięto w grudniu 2026. Router testowy uszkodził się przy pracach przy płytce, więc
kilka gotowych obrazów nigdy nie trafiło na sprzęt. Wszędzie są oznaczone jako **nietestowane**.

**Najważniejsze wnioski:**
1. **Zasilacz:** 5 V / 0.6 A powodował ciche zawieszenia kilka sekund po podłączeniu klienta
   Wi-Fi. Tylko 12 V / 1.5 A.
2. **Wi-Fi 2.4 GHz:** HE20 155-187 Mbit/s, HE40 229-309 Mbit/s (TCP). Ogranicza eter, nie CPU.
3. **RAM:** bezczynny AP z klientami zjadał wolną pamięć do zera w ok. 30 min. To nie wyciek,
   tylko przypinanie stron page_frag w ath11k (poprawka z PR #24254 zbudowana, nietestowana).
4. **Łącze 2.5G do switcha:** działa z łatką 779 i `pause` w obu fixed-link. Losowo martwe łącze
   tłumaczy PR #26597 (poprawka zbudowana, nietestowana).
5. **NSS (fork kuncy7):** NAT 916 Mbit/s przy ok. 1% CPU, razem ok. 1.7 Gbit/s przy 2.5G.
6. **Podkręcanie:** 1512 MHz przechodzi CoreMark (+50.5%), 1608 i 1704 nie. Stabilność pod ruchem do powtórki na dobrym zasilaczu.
7. **Napięcie rdzenia:** bez sterowania z softu. Zaczęta mapa przetwornic na płytce.
   **Przestroga:** celowe zwarcie na włączonej płytce spaliło przetwornicę U11; ograniczenie
   prądu zasilacza laboratoryjnego nie chroni układów na płytce.

Szczegóły po angielsku: [FINDINGS.md](FINDINGS.md). Surowe notatki po polsku: [notes-pl/](notes-pl/).
Licencja: kod GPL-2.0, reszta (wyniki, notatki, pomiary, zdjęcia) CC BY-NC 4.0, czyli wolno
używać, kopiować i rozwijać w dowolnym celu niekomercyjnym.

I miss you Rose.
