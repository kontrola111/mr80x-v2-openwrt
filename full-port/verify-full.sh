#!/bin/bash
# Sprawdza świeży obraz P4 (pełny port, fork kuncy7 + MR80X z obojgiem radia).
# Uruchamiać zaraz po buildzie, z katalogu drzewa (zloz.sh robi to sam): czyta build_dir.
ITB=$1
T=build_dir/target-aarch64_cortex-a53_musl
K=$(ls -d $T/linux-qualcommax_ipq50xx/linux-6.18.*/ | tail -1); K=${K%/}
DTB=$T/linux-qualcommax_ipq50xx/image-ipq5018-mr80x-v2.dtb
R=$T/root-qualcommax
fail() { echo "FAIL: $*"; }

python3 -c "import sys; sys.exit(0 if open(sys.argv[2],'rb').read() in open(sys.argv[1],'rb').read() else 1)" \
	"$ITB" "$DTB" || fail "DTB w .itb inny niż $DTB"
echo "drzewo: $(git rev-parse --short HEAD) ($(git branch --show-current)), kernel: $(basename $K)"
echo "itb: $(stat -c %s "$ITB") B sha256 $(sha256sum "$ITB" | cut -c1-64)"
S=$($K/scripts/dtc/dtc -q -I dtb -O dts "$DTB")
echo "ecc: $(grep -o 'nand-ecc-strength = <[^>]*>' <<<"$S")"
grep -q 'nand-ecc-strength = <0x04>' <<<"$S" || fail "ECC nie jest 4"
echo "boot-args: $(grep -o 'boot-args = <[^>]*>' <<<"$S")"
grep -q 'boot-args = <0x02 0x04 0x02 0x1b 0x00 0x00>' <<<"$S" || fail "boot-args inne niż w forku"
for n in remoteproc@cd00000 wifi@c000000 wifi@b00a040; do
	st=$(awk -v n="$n" '$1==n{f=1} f && /status =/{print $3; exit}' <<<"$S")
	echo "$n: $st"; [ "$st" = '"okay";' ] || fail "$n nie okay"
done
c=$(grep -c 'calibration-variant = "MERCUSYS-MR80X-V2"' <<<"$S"); echo "calibration-variant MERCUSYS-MR80X-V2: $c (oczekiwane 2)"; [ "$c" = 2 ] || fail "variant"
echo "nss: $(grep -c 'qcom,nss' <<<"$S") węzłów qcom,nss; region: $(awk '/reserved-memory/{r=1} r && /memory@40000000/{m=1} m && /reg =/{print; exit}' <<<"$S" | tr -s ' \t' ' ')"
grep -q 'reg = <0x00 0x40000000 0x00 0x800000>' <<<"$S" || fail "nss_region nie 8 MiB"
echo "qcn6122 regiony: $(grep -cE 'q6-region-qcn6122-1@4d200000|m3-dump-qcn6122-1@4df00000' <<<"$S") (oczekiwane 2)"
echo "baner: $(strings $K/vmlinux | grep -m1 '^Linux version' | cut -c1-70)"
strings $K/vmlinux | grep -m1 '^Linux version' | grep -q claude && fail "baner z nazwą hosta Claude"

for f in lib/firmware/ath11k/IPQ5018/hw1.0/board-2.bin lib/firmware/ath11k/QCN6122/hw1.0/board-2.bin \
	lib/firmware/ath11k/IPQ5018/hw1.0/q6_fw.mdt lib/firmware/ath11k/QCN6122/hw1.0/m3_fw.mdt \
	etc/init.d/nss usr/sbin/nss-dwmac-up usr/sbin/dnsmasq sbin/fw4 usr/sbin/odhcpd usr/sbin/uhttpd usr/sbin/px5g \
	usr/bin/apk www/luci-static/resources/view/package-manager.js usr/bin/iperf3 etc/uci-defaults/90-mr80x-full; do
	[ -e $R/$f ] && echo "jest: /$f" || fail "brak /$f"
done
for b in $R/lib/firmware/ath11k/IPQ5018/hw1.0/board-2.bin $R/lib/firmware/ath11k/QCN6122/hw1.0/board-2.bin; do
	[ -e $b ] && echo "$(basename $(dirname $(dirname $b))) board-2: $(strings -n 8 $b | grep -o 'variant=[A-Za-z0-9-]*' | sort -u | tr '\n' ' ')"
done
ls $R/lib/firmware/qca-nss0* 2>/dev/null | sed 's#.*/#nss fw: #'
for m in ecm qca-nss-drv ath11k_ahb; do
	p=$(find $R/lib/modules -name "$m.ko" 2>/dev/null | head -1)
	[ -n "$p" ] && echo "moduł: $m" || echo "moduł BRAK: $m"
done
echo "rootfs: $(du -sk $R | cut -f1) KiB"
