# Findings: Mercusys MR80X v2 / MR3000X on OpenWrt (Dec 2026)

Status words used below:
- **measured**: tested on the router, numbers from logs in `logs/`;
- **built, untested**: the image was built and passed our static checks (`verify*.sh`), but never booted;
- **research**: taken from other people's work (links given), not reproduced here.

All Wi-Fi and stability results before 2026-12-08 23:40 were taken on a wrong power supply
and are void (section 1). Raw notes in Polish: `notes-pl/` (dates and step numbers match).

---

## 0. Test setups ("boards")

| Board | Base | Use |
|---|---|---|
| P1 dumb AP | OpenWrt main 22c74e20 (kernel 6.18.66, backports 7.2), our 2.4 GHz-only DTS, patches 714-01/02, 779, 0402, 911 | the main goal: wired dumb AP, 2.4 GHz only, LuCI |
| P2 upstream | clean OpenWrt main, Wi-Fi off | overclock and coherent_pool tests |
| P3 NSS fork | kuncy7/openwrt-nss-edma 97f7eb6, NSS FW 12.2, ECM, DSA tag_8021q | NSS routing tests |
| P4 full port | kuncy7 tag ipq50xx-2026.12.07 (b5931dd) + both radios + fixes below | full router (built, untested) |

Images were always initramfs booted from U-Boot over TFTP; nothing was flashed. Changes were
kept as small "blocks" (`blocks/`), one change each, so a test image = known-good blocks plus
at most one new block.

## 1. Power supply: the cause of most early "bugs" (measured)

The router ran for a week on a 5 V / 0.6 A adapter. Symptoms: silent hang (no panic, no
lockup detector output, watchdog reboot) 1-4 s after a Wi-Fi client associated, independent
of frame_mode, HT/HE and encryption; an older known-good image booted from flash hung the same way. A debug
image with soft/hard lockup detectors, RCU stall 10 s and ath11k debug printed nothing.
On the rated 12 V / 1.5 A supply the same images survived Wi-Fi traffic at once.
**Always test on the supply from the label.**

## 2. 2.4 GHz Wi-Fi as a dumb AP (measured, P1, 12 V)

Client: PC with a Wi-Fi 6 2x2 card, iperf3 to a wired host, 10 s runs, router at 1008 MHz.

| Mode | PC -> LAN, 1 / 4 streams | LAN -> PC, 1 / 4 streams | Max CPU per core |
|---|---|---|---|
| HE20, ch 11 | 171 / 155 Mbit/s | 160 / 187 Mbit/s | ~42% |
| HE40, ch 11, `noscan=1` | 309 / 280 Mbit/s | 229 / 285 Mbit/s | ~68% |
| HE40, ch 1 | 198 / 273 Mbit/s | 223 / 291 Mbit/s | ~57% |

- PHY rate was 286.7 Mbit/s (HE20) and 573.5 Mbit/s (HE40, HE-MCS 11, 2 streams). TCP reached
  only ~50-65% of PHY because of airtime: a neighbour AP at -24 dBm on channel 8 overlaps
  both 40 MHz options. **The CPU is not the bottleneck at these rates.**
- Work split: receiving from Wi-Fi loads CPU0 (ath11k IRQs), sending to Wi-Fi loads CPU1
  (Ethernet IRQs). Upload costs ~0.21% of CPU0 per Mbit/s, so CPU0 would saturate near
  ~470 Mbit/s; in clean air with HE40 2x2 packet steering would start to matter.
- HE40 needs `noscan=1`, otherwise hostapd falls back to 20 MHz because of overlapping BSSs.
- `frame_mode=2` (Ethernet encapsulation offload in ath11k) works with traffic but saves no
  measurable CPU (~0.3% CPU per Mbit/s in both modes). It can be switched at runtime:
  `echo 1 > /sys/module/ath11k/parameters/frame_mode; wifi`.

## 3. RAM on 256 MB (measured + research)

- MemTotal is ~183 MB. With Q6 (Wi-Fi firmware) up and the AP running, a fresh image had
  ~59 MB MemAvailable before Wi-Fi and ~33-39 MB after some traffic.
- **The "leak":** with two idle clients, free memory fell ~7 MB/min until MemAvailable hit
  0.3 MB in ~30 min. Slab, anon, shmem and vmalloc stayed flat; traffic returned memory.
  This matches openwrt PR #24254 (eisbaw, ["router out of memory"](https://blog.radix63.dk/posts/router-out-of-memory/)):
  RX buffers in the ath11k RXDMA rings take fragments from the shared per-CPU page_frag cache,
  and a few long-lived buffers pin whole 32 KB pages. Not a leak; `wifi down` does not give it back.
  The fix (private page_frag cache per RXDMA ring, our block `ath11k-pagefrag`, patches 960/961)
  is **built, untested** (image "best-pagefrag2").
- **Measure free + pcp, not MemFree.** Per-CPU page lists held up to ~19 MB on this kernel
  (pcp auto-tuning since 6.7); those pages are not counted in MemFree or MemAvailable.
  `dumbap/mr80x-dumbap/memlog.sh` logs both.
- Other RAM levers:
  - `coherent_pool=512K` instead of 2M: **+4.5 MiB** (measured). With Q6 enabled it needs patch
    `0829-...mdt_loader...GFP_KERNEL`, otherwise Q6 fails with -12. 2M costs ~8 MiB.
  - Q6 region 27 MiB instead of 48 MiB: +21 MiB, **built, untested**.
  - Slim kernel and rootfs (no perf, debugfs, kallsyms, io_uring, seccomp): rootfs -9.1 MiB,
    which is RAM on an initramfs, **built, untested**.
  - Patch 911 shrinks ath11k DMA rings (TX completion 24576, monitor 128/128); others go down
    to 512-2048 RXDMA buffers (research, not tried).
- Research for later: a separate page_frag for the CE pipe (kuncy7 #50) reduced pinned memory
  on a 256 MB Xiaomi CR8806 from 17 to 4.3 MiB.

## 4. CPU <-> switch trunk at 2.5 Gbit/s (measured + research)

- The RTL8367S is connected to the GMAC as a fixed link. 2500base-x works with patch 779
  ("bring the SerDes up once the conduit is up", kuncy7, openwrt PR #25153) and **`pause;` in
  both fixed-link nodes**; ethtool then reports "2.5Gbps/Full - flow control rx/tx". Without
  pause the NSS fork measured half the uplink and 13% UDP loss.
- `ethtool -A` cannot change pause on a fixed link; it must come from the DTS.
- **Randomly dead trunk after boot**: U-Boot leaves the UNIPHY in SGMII mode while Linux runs
  2500base-x. openwrt PR #26597 programs the UNIPHY at GMAC probe; its author reports 18/51
  dead trunks -> 0/32 on this router (and similar on Archer AX55 v1). Our block
  `uniphy-probe` is **built, untested** (image "best-pagefrag2-uniphy").

## 5. Routing with NSS offload (measured, P3)

- With the kuncy7 fork, NSS firmware 12.2 and ECM, NAT routing WAN -> LAN reached **916 Mbit/s
  at ~1% CPU**, versus 340 Mbit/s at 60% CPU without offload (1G trunk).
- With the 2.5G trunk and pause: ~767 + 927 = **~1.7 Gbit/s aggregate** through the router
  (NAT, NSS) at ~1% CPU, zero drops inside the router. Remaining losses were outside the router
  (the test hosts could not send and receive 1G at once).
- **Pitfall:** masquerading on the LAN zone (DNAT + SNAT on one connection) makes ECM create
  rules that never match; every packet goes to the host as an exception. Use plain DNAT.
- **irqbalance hurts:** its default puts all NSS IRQs on CPU0 (97-99% busy, CPU1 17-27%).
  The fork's own IRQ layout (NSS queue 1 on CPU1) plus packet steering was best (single-stream
  RX 774-835 Mbit/s).
- Without NSS (P2, 1008 MHz): router as iperf3 endpoint sends 451/391 Mbit/s (1/4 streams)
  and receives 743/784 Mbit/s. The GMAC has no TSO; IPQ5018 has no PPE. NSS is the only
  hardware offload path.

## 6. Overclocking (measured, P2/P3)

- Stock: one OPP, 1008 MHz, fixed ~1.1 V. The DTS has no `cpu-supply` and there is no CPR,
  so `opp-microvolt` does nothing.
- Raising the PLL multiplier alone does not work: the Stromer PLL reports lock but the CPU
  keeps the old frequency. Patch 1001 (full relock) plus 0999 (park the CPU on GPLL0 while
  reprogramming) fixes it. Published separately: https://github.com/kontrola111/mr80x-v2-overclock
- CoreMark scales linearly (~3.36 CoreMark/MHz/core). Every step from 1008 to 1512 MHz validated.
  **1512 MHz: 10 163 (+50.5%)**, 0 errors in a 10 min run at 43-45 C.
- A 60 min soak at **1392 MHz** under full routing load passed, and **1512 MHz** hung twice under
  heavy NSS traffic, but both happened on the wrong power supply (section 1), so neither result
  is reliable. On 12 V only the CoreMark sweep was repeated. Cautious advice: 1392 for daily use,
  1512 for benchmarks, until a load test on a proper supply says otherwise.
- **1608 MHz**: kernel oops within seconds. **1704 MHz**: SoC hang. 1512 is the last stable
  step at stock voltage on this unit. (Another user found an IPQ5000 limit of 1248-1272 MHz at
  1.1 V, kuncy7 issue #78: silicon varies.)

## 7. Core voltage and board power (partly measured)

- Nobody has published a voltage mod for IPQ5018 (searched English, Chinese and Russian
  sources). Qualcomm datasheets are under NDA. Pricier IPQ5018 routers (Xiaomi AX6000, Redmi
  AX5400) use an MPS MP5496 PMIC; this board uses discrete SOT-23-6 bucks.
- Converters found on the board (photos in `photos/`):
  - U15 `JWM3L` = **1.37 V, DDR3L RAM** (measured);
  - a second JW buck = **1.092 V**, probably the CPU core (matches the 1.1 V OPP), but its
    800 ohm to ground is high for a core rail: unconfirmed;
  - U12 `JWN6J` (L18), U11 `EG1OG` (L17, largest inductor, next to the switch), a `CSIOM`
    next to it, another `JWN6J` next to the NAND (L20), U43 `CS10M` near the power switch.
    All inductors are 4.7 uH. Their rail voltages were never measured.
  - None of these marking codes could be identified online.
- How to find the core rail safely: on a running board measure each inductor's output end
  against a heatsink screw (large pads, fewer slips than 0402 capacitors); on an unpowered
  board compare resistance to ground. The core is the ~0.9-1.1 V rail with the lowest resistance.
- How to raise it safely: a fixed resistor (optionally plus a multi-turn trimmer in series)
  **in parallel with the lower feedback resistor**. If it falls off, the voltage returns to
  stock. Never touch the upper resistor (open = full input voltage on the core). Do not
  probe the FB node live. Do not feed an external buck into the rail in parallel with the
  on-board regulator (the two fight, power sequencing breaks, and a cheap module whose trimmer
  loses contact puts its full input on the core).
- **Warning from experience:** a deliberate short-circuit test on the powered board destroyed
  U11 (it now shows <1 ohm to ground) and a small capacitor next to it. A lab supply's current
  limit does **not** protect on-board parts: the board's own capacitors dump their energy
  instantly. Its current limit only helps against slow faults such as a slipped probe.

## 8. Building the images: traps we hit

- **NAND ECC must be 4-bit** (`nand-ecc-strength = <4>`). Without it the Wi-Fi caldata in
  `0:ART` and the UBI volume `tp_data` read with silent bit flips. The NSS fork's DTS lacked it.
- **Board data (BDF):** the `variant=` in board-2.bin must equal `qcom,ath11k-calibration-variant`
  in the DTS exactly (case-sensitive strcmp, no fallback): `MERCUSYS-MR80X-V2`. Our BDFs come
  from the OEM EU firmware; they are identical across MR80X, MR3000X, MR1800X and MR70X.
  Per-unit calibration is read from `0:ART` at runtime (offsets 0x1000 and 0x26800).
- **Q6 boot-args:** declaring QCN6122 in the boot-args without its M3 firmware is harmless
  (userpd 2 fails as expected, userpd 1 runs 2.4 GHz).
- **Fallback IP:** a static fallback address in the image collided with a real host on the
  LAN. Pick a free address, and remember that the stock-like flash image kept root on tmpfs,
  so `uci commit` there is lost at reboot.
- **Kernel banner:** set `KERNEL_BUILD_USER` / `KERNEL_BUILD_DOMAIN` if you publish images;
  the default leaks the build machine name.
- On the NSS fork, the dwmac boards use `nss-dwmac-up` (not `nss-up`); the fork loads ath11k
  with `nss_offload=1` when NSS is armed and turns packet steering and flow offloading off.

## 9. What was built but never tested

| Image / block | Expected effect |
|---|---|
| best-pagefrag2 (dumb AP + `ath11k-pagefrag`) | idle AP no longer drains RAM |
| best-pagefrag2-uniphy (+ `uniphy-probe`) | no random dead 2.5G trunk |
| best-q627m (`q6-27m`) | +21 MiB RAM |
| best-slim (`slim`) | -9.1 MiB rootfs (RAM) |
| best-napi (`napi`, threaded NAPI for ath11k, patch 990) | Wi-Fi RX spread over both cores |
| best-oc2g (OPPs up to 1992 MHz) | only for a core-voltage mod |
| full-01 (P4: NSS + both radios + Wi-Fi NSS offload) | full router; check MemAvailable first |

The router was damaged (section 7) before any of these could be tested. Recipes, configs
and verify output are in `dumbap/out-meta/`, `full-port/out-meta/` and `logs/`.

## 10. Smaller notes

- The OEM firmware (GPL v2.30) is QSDK 11.4 with kernel 4.4, closed qca-wifi, NSS + ECM,
  an 8 MiB NSS region at 256 MB and no `coherent_pool=2M`.
- A 2.4 GHz-only profile can drop the QCN6122 reservations from the DTS.
- The CPU governor setting does nothing at stock (one OPP).
- ath11k firmware 2.12 for IPQ5018 works on a GL-B3000 like 2.7 (research); not tried here.
