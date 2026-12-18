# Dumb AP build (2.4 GHz only, OpenWrt main)

Base: OpenWrt main commit `22c74e20` (kernel 6.18.66, backports 7.2).

| File | What |
|---|---|
| `openwrt-22c74e20.diff` | all changes to tracked files: our DTS (2.4 GHz only, ECC 4, Q6 boot-args), patches 714-01/02 (rtl8365mb reset / SerDes PLL), 0402 (ESMT SPI-NAND OTP), 911 (smaller ath11k rings), image profile, board.d network, caldata hotplug, ipq-wifi package, an IPv6 build toggle |
| `tree/` | new files to copy into the tree: patch 779 (SerDes after conduit up), the 2.4 GHz BDF and its README |
| `mr80x-dumbap/config.dumbap` | `.config` seed |
| `mr80x-dumbap/files/` | test overlay: fallback address 192.168.1.120, hostname, LuCI over HTTPS, apk. Review before use |
| `mr80x-dumbap/*.sh` | test tools run on the router or the build host: `memlog.sh` (free + pcp), `dplog.sh` (ath11k datapath), `wifitest.sh`, `wifiwatch.sh`, `cpusample.sh`, `verify-image.sh` (static checks of a built image) |
| `mr80x-dumbap/0829-*.patch`, `911-variant-C-*.patch` | optional patches used by blocks (coherent_pool with Q6, ring variant C) |
| `out-meta/` | `.config`, `.dts`, `.manifest`, verify output and sha256 of every image built in the last round (images themselves not included) |

The scripts contain absolute paths of the original build host (`/home/claude/...`); adjust them.
Build steps: see the main README. Extra features were added as blocks (`../blocks/`) with
`blocks/zloz.sh`.
