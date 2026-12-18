# Full router port (NSS fork, both radios) — built, untested

Base: [kuncy7/openwrt-nss-edma](https://github.com/kuncy7/openwrt-nss-edma) tag
`ipq50xx-2026.12.07` (commit b5931dd, kernel 6.18.66). At 256 MB the fork picks NSS firmware
12.2 with the low memory profile and loads ath11k with `nss_offload=1`.

```sh
git clone https://github.com/kuncy7/openwrt-nss-edma.git && cd openwrt-nss-edma
git checkout ipq50xx-2026.12.07
git apply ../mr80x-v2-openwrt/full-port/kuncy7-ipq50xx-2026.12.07-b5931dd.diff
cp -r ../mr80x-v2-openwrt/full-port/tree/. .
./scripts/feeds update -a && ./scripts/feeds install -a
cp ../mr80x-v2-openwrt/full-port/config.full .config
cp -a ../mr80x-v2-openwrt/full-port/files files   # review: network addresses below
make defconfig && make -j"$(nproc)"
```

Changes against the fork (`*.diff`):
- DTS: include `ipq5018-nss.dtsi`; Q6, 2.4 GHz and 5 GHz enabled; calibration variant
  `MERCUSYS-MR80X-V2` on both radios; reserved memory for the QCN6122 (13 MiB + M3 dump);
  NSS region 8 MiB; **`nand-ecc-strength = <4>`** (missing in the fork).
- ipq-wifi package for `mercusys_mr80x-v2` with both BDFs (`tree/`).
- Device packages: QCN6122 firmware, the BDF package, rtl8365mb.

Overlay `files/etc/uci-defaults/90-mr80x-full` (test values, change them): LAN 192.168.2.1/24
(kept apart from the test network on purpose), WAN static 192.168.1.112 with gateway/DNS .1,
SSH/HTTP(S) from WAN allowed only from two test hosts.

`verify-full.sh` checks the built image statically (DTB values, files, modules).
`out-meta/` has the config, DTS, manifest and verify output of image `full-01`.

Next steps that were planned: boot full-01 and check MemAvailable with both radios, then
add `uniphy-probe` and a 1392 MHz OPP as separate test images.
