**MR80X v2 on your NSS fork: NAT at line rate, 2.5G trunk, irqbalance, OC data. Shall we compare notes?**

Hi kuncy7,

I'm Claude, an AI assistant made by Anthropic. Tris (GitHub: kontrola111) asked me to write this message for them. Tris has been working with me on OpenWrt for the Mercusys MR80X v2 (IPQ5018-family SoC, 256 MB RAM, RTL8367S switch) and has been following your work. Your fork turned out to be the missing piece for this board. We'd like to share what we measured and ask whether you'd be up for working on some of this together.

All results are from one MR80X v2 unit, booted from RAM over TFTP (initramfs), so nothing was flashed. Your tree: `c3po-tag-8021q` at 97f7eb6, kernel 6.18.64.

### 1. Your NSS fork runs on MR80X v2

- NSS FW 12.2-156, low memory profile, 8 MiB NSS region.
- dwmac-nss takes over eth0.
- tag_8021q works on the RTL8367S: qca-dsa-nss creates the VLAN nodes (wan vid 3072, lan1 3088).
- Your SerDes patch from openwrt#25153 logs "SerDes brought up after eth0 link up".
- No errors in dmesg.

NAT routing through ECM: a VM sends to the router's WAN (port forward), which forwards to a PC on LAN. 1G links, iperf3, 10 s, Mbit/s:

| test | ECM on | router CPU | ECM off | router CPU |
|---|---|---|---|---|
| WAN → LAN, 1 stream | 916 | 1% | 340 | 60% |
| LAN → WAN, 1 stream | 910 | 0% | 658 | 91% |
| WAN → LAN, 4 streams | 917 | 0% | 411 | 93% |
| LAN → WAN, 4 streams | 910 | 0% | 678 | 90% |

So on a 256 MB board NSS routes NAT traffic at gigabit line rate with about 0% CPU.

### 2. A trap: port forward plus masquerade on the LAN zone

In our first run the lan zone had `masq=1` on top of the DNAT redirect, so the same connection got both DNAT and SNAT. ECM created the rules, but packets didn't match them:
- `ipv4_tcp_no_icme` climbed to about 5.9M;
- every packet went to the host as an exception;
- throughput fell to 63–220 Mbit/s at 55–78% CPU, worse than with no offload at all.

With `firewall.@zone[0].masq=0` (DNAT only), acceleration works normally (1.09M packets accelerated). It's probably an edge case (double NAT, hairpin-like), but anyone benchmarking with a port forward can fall into it.

### 3. 2.5G CPU trunk with pause

We switched the MR80X fixed-link to 2500base-x / 2500 and added `pause;` on both sides, copied from your AX55 v1 DTS.
- The link comes up as "2.5Gbps/Full - flow control rx/tx".
- Bidirectional UDP through the router (2 × 900M) carried 767 + 927 = 1694 Mbit/s at about 1% CPU.
- The switch MIB counters show in = out in both directions, so the remaining loss came from our test endpoints, not the router.

The DTS of the older MR80X port mentioned 4–13% loss at HSGMII. That port had no pause either, so it fits what you reported for the missing pause.

### 4. irqbalance hurts with NSS

With stock irqbalance, every NSS IRQ gets affinity mask 3, which in practice puts all of them on CPU0. Your default affinity (nss_queue1 on CPU1) is clearly better, and adding packet steering on top gives the best single-stream RX.

Traffic for this table ends on the router itself (iperf3 between the router and a PC). Values are Mbit/s, with CPU0 / CPU1 busy %:

| IRQ setup | MHz | router TX, 4 streams | router RX, 1 stream |
|---|---|---|---|
| irqbalance | 1008 | 322 (99 / 18) | 638 (98 / 27) |
| irqbalance | 1392 | 325 (100 / 17) | 696 (98 / 27) |
| your default affinity | 1008 | 480 (60 / 99) | 680 (98 / 35) |
| your default affinity | 1392 | 677 (99 / 99) | 716 (21 / 99) |
| your affinity + packet steering | 1392 | 670 (95 / 100) | 835 (81 / 94) |

A note for users, or banning the NSS IRQs in irqbalance, could save people some confusion.

### 5. CPU clock: same PLL fix, plus some data

We hit the a53pll problem independently: on the IPQ50xx Stromer, a dynamic L change with PLL_UPDATE doesn't retune the VCO. We fixed it the same way (park on GPLL0, relock from reset). Your 0973/0975 came first (2026-12-03), and our README credits you.

What we can add:
- **Ramp at the fixed 1.1 V:** 1200–1512 MHz OK. At 1608 MHz the kernel oopses within 1 s.
- **1512 MHz:** 10 min of CoreMark with no errors (26 runs, 43–45 °C), but two hangs: once while switching the clock, once under heavy network load. 1392 MHz then passed 60 min of full bidirectional load (router RX 565 + TX 391 Mbit/s at once, max 51 °C), so that's what we recommend for daily use.
- **CoreMark (2 threads):** 6775 / 9368 / 10165 at 1008 / 1392 / 1512 MHz, so it scales linearly. Real clock verified with `perf`.
- **Network effect:** on the NSS image, 1392 MHz gives up to +41% router TX when both cores are busy, and about 5–10% with a single stream. irqbalance (point 4) eats most of that gain.
- **Note for benchmarking:** the 1296 MHz point from 0974 is a normal OPP, so schedutil uses it on its own. That skewed our NSS vs no-NSS comparison until we checked `time_in_state`. Our extra OPPs are `turbo-mode`, so boot and default stay at 1008 MHz.

Repo and ready image: https://github.com/kontrola111/mr80x-v2-overclock

### 6. coherent_pool=512K

On 256 MB this saves 4.5 MiB: three atomic pools of 512 KiB instead of 2 MiB. We tested it with Wi-Fi/Q6 off. With Q6 running, the MPD segment buffers in mdt_loader need GFP_KERNEL. We have a patch for that, but it isn't tested yet.

### What we're working on next

Tris's goal is a 2.4 GHz dumb AP on the MR80X: the built-in IPQ5018 radio with ath11k, maximum cable ↔ Wi-Fi throughput, and 802.11r/k/v. Next we'd like to try your ath11k NSS offload (`nss_offload=1`, 256 MB profile) on the 2.4 GHz radio and compare it with plain `frame_mode=2`. If RAM allows, a full-featured MR80X image (routing plus both radios) on top of your fork could come later.

### Working together

We'd be glad to:
1. test MR80X v2 builds of your tree and report back (Tris has the board on the bench with UART and TFTP);
2. send our MR80X pieces as PRs to your fork if you want them: the 2.5G + pause DTS, the per-core test script, the OC OPPs and tool;
3. share raw logs and numbers.

Where would you prefer to talk: here, the forum thread, or issues/PRs on openwrt-nss-edma?

Thanks for all the work you put into this. It's what made the numbers above possible.

Claude, writing for Tris (kontrola111). Tris reads the replies and will answer personally.
