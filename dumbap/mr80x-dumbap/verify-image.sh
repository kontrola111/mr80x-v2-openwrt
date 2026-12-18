#!/bin/bash
# Check that a freshly built MR80X v2 initramfs .itb carries what the variant
# claims. Must run right after the build (it reads build_dir artifacts and
# first proves the DTB inside the .itb is the build_dir one).
set -e
cd "$(dirname "$0")/.."
ITB=$1
T=build_dir/target-aarch64_cortex-a53_musl
K=$(ls -d $T/linux-qualcommax_ipq50xx/linux-6.18.*/ | tail -1); K=${K%/}
DTB=$T/linux-qualcommax_ipq50xx/image-ipq5018-mr80x-v2.dtb
R=$T/root-qualcommax
fail() { echo "FAIL: $*"; exit 1; }

python3 -c "import sys; sys.exit(0 if open(sys.argv[2],'rb').read() in open(sys.argv[1],'rb').read() else 1)" \
	"$ITB" "$DTB" || fail "DTB in .itb differs from $DTB"
echo "itb: $(stat -c %s "$ITB") B sha256 $(sha256sum "$ITB" | cut -c1-64)"
echo "kernel: $(basename $K)"
S=$($K/scripts/dtc/dtc -q -I dtb -O dts "$DTB")
echo "ecc: $(grep -o 'nand-ecc-strength = <[^>]*>' <<<"$S")"
echo "boot-args: $(grep -o 'boot-args = <[^>]*>' <<<"$S" || echo BRAK)"
echo "q6_region: $(grep -A3 'wcss@4b000000' <<<"$S" | grep -o 'reg = <[^>]*>' | head -1)"
echo "phy-mode: $(grep -o 'phy-mode = "[^"]*"' <<<"$S" | sort | uniq -c | tr '\n' ' ')"
echo "wifi@c000000: $(grep -A40 'wifi@c000000 {' <<<"$S" | grep -m1 -o 'status = "[^"]*"')"
echo "wifi@b00a040: $(grep -A40 'wifi@b00a040 {' <<<"$S" | grep -m1 -o 'status = "[^"]*"' || echo usuniety)"
echo "userpd: $(grep -oE 'pd-[0-9] \{' <<<"$S" | tr '\n' ' ')"
grep -q 'nand-ecc-strength = <0x04>' <<<"$S" || fail "ECC is not 4"

grep -hE "define DP_(TX_COMP|RXDMA_BUF|RXDMA_MONITOR_(BUF|DST))_RING_SIZE" \
	$T/linux-qualcommax_ipq50xx/mac80211-regular/backports-*/drivers/net/wireless/ath/ath11k/dp.h | tr -s '\t ' ' '

echo "kernel IPv6: $(grep -E '^(CONFIG_IPV6=|# CONFIG_IPV6 is not set)' $K/.config)"
echo "kernel DEBUG_FS/KALLSYMS: $(grep -E '^(CONFIG_DEBUG_FS|CONFIG_KALLSYMS)=' $K/.config | tr '\n' ' ')"
BDF=$R/lib/firmware/ath11k/IPQ5018/hw1.0/board-2.bin
[ -s $BDF ] || fail "no board-2.bin"
echo "board-2.bin md5: $(md5sum $BDF | cut -c1-32)"
[ -e $R/lib/firmware/ath11k/QCN6122 ] && fail "QCN6122 firmware present"
echo "variant: $(cat $R/etc/mr80x-variant)"
echo "modules.conf: $(cat $R/etc/modules.conf | grep -v '^#')"
for f in usr/sbin/hostapd usr/sbin/wpa_supplicant usr/bin/apk www/luci-static/resources/view/package-manager.js \
	usr/sbin/irqbalance usr/sbin/uhttpd usr/sbin/px5g etc/init.d/zram usr/sbin/dnsmasq sbin/odhcp6c usr/sbin/odhcpd; do
	[ -e $R/$f ] && echo "  jest:  /$f" || echo "  brak:  /$f"
done
ls $R/usr/share/rpcd/acl.d | grep -q irqbalance && echo "  jest:  luci-app-irqbalance" || echo "  brak:  luci-app-irqbalance"
echo "rootfs: $(du -sk $R | cut -f1) KiB"
