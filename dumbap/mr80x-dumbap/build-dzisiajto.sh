#!/bin/bash
# MR80X v2 2.4 GHz dumb AP: build the "dzisiajto" test set, one image after
# another, into dzisiajto/. Every variant is the base (01) plus ONE change,
# except 09/10, which combine the low-risk extras.
# Usage: mr80x-dumbap/build-dzisiajto.sh [variant...]   (default: all, in a
# rebuild-friendly order). Logs: $LOG (default mr80x-dumbap/logs).
set -e
cd "$(dirname "$0")/.."
M=mr80x-dumbap
DTS=target/linux/qualcommax/dts/ipq5018-mr80x-v2.dts
B=bin/targets/qualcommax/ipq50xx
OUT=dzisiajto
LOG=${LOG:-$M/logs}; mkdir -p $OUT "$LOG"
DTS_SAVE=$(mktemp); cp $DTS "$DTS_SAVE"
restore() { cp "$DTS_SAVE" $DTS; rm -rf files; cp -a $M/files files; }
trap restore EXIT

name() {
	case $1 in
	01) echo 01-baza ;;
	02) echo 02-q6-48M ;;
	03) echo 03-z-ipv6 ;;
	04) echo 04-hostapd ;;
	05) echo 05-link-1G-sgmii ;;
	06) echo 06-jadro-odchudzone ;;
	07) echo 07-zram ;;
	08) echo 08-q6-tylko-2g ;;
	09) echo 09-max ;;
	10) echo 10-max-q6-tylko-2g ;;
	*) return 1 ;;
	esac
}

cfg_hostapd() { sed -i '/CONFIG_PACKAGE_wpad-mbedtls=y/d' .config
	printf '%s\n' '# CONFIG_PACKAGE_wpad-mbedtls is not set' 'CONFIG_PACKAGE_hostapd-mbedtls=y' >> .config; }
cfg_kslim() { printf '%s\n' '# CONFIG_KERNEL_DEBUG_FS is not set' '# CONFIG_KERNEL_KALLSYMS is not set' \
	'# CONFIG_KERNEL_IO_URING is not set' '# CONFIG_KERNEL_ELF_CORE is not set' \
	'# CONFIG_KERNEL_SECCOMP is not set' '# CONFIG_KERNEL_SECCOMP_FILTER is not set' \
	'# CONFIG_PACKAGE_MAC80211_DEBUGFS is not set' >> .config; }
cfg_zram() { echo 'CONFIG_PACKAGE_zram-swap=y' >> .config; }
cfg_ipv6() { sed -i '/CONFIG_IPV6 is not set/d;/CONFIG_KERNEL_IPV6 is not set/d' .config
	printf '%s\n' 'CONFIG_IPV6=y' 'CONFIG_KERNEL_IPV6=y' >> .config; }
dts_q6_48M() { sed -i '/BASE-Q6-27M/,/^};/d' $DTS; }
dts_sgmii() { sed -i 's/"2500base-x"/"sgmii"/' $DTS; }
dts_q6pure() { cat >> $DTS <<'EOF'

/* VARIANT-Q6PURE: Q6 told about the IPQ5018 userpd only. The QCN6122 wifi
 * nodes and userpd 2/3 are deleted, boot-args dropped (the driver then sends
 * an empty boot-args list) and the QCN6122 M3 is no longer requested. */
/delete-node/ &wifi1;
/delete-node/ &wifi2;
/delete-node/ &q6_wcss_pd2;
/delete-node/ &q6_wcss_pd3;
&q6v5_wcss {
	/delete-property/ boot-args;
	firmware-name = "ath11k/IPQ5018/hw1.0/q6_fw.mdt",
			"ath11k/IPQ5018/hw1.0/m3_fw.mdt";
};
EOF
}

for V in ${@:-01 02 05 08 04 07 06 09 10 03}; do
	N=$(name $V) || { echo "unknown variant $V"; exit 1; }
	cp "$DTS_SAVE" $DTS
	rm -rf files; cp -a $M/files files
	cp $M/config.dumbap .config
	case $V in
	02) dts_q6_48M ;;
	03) cfg_ipv6 ;;
	04) cfg_hostapd ;;
	05) dts_sgmii ;;
	06) cfg_kslim ;;
	07) cfg_zram ;;
	08) dts_q6pure ;;
	09) cfg_hostapd; cfg_kslim; cfg_zram ;;
	10) cfg_hostapd; cfg_kslim; cfg_zram; dts_q6pure ;;
	esac
	mkdir -p files/etc
	echo "$N" > files/etc/mr80x-variant
	nice -n 10 make defconfig > "$LOG/dz-$N.log" 2>&1
	cp .config $OUT/$N.config
	rm -rf $B
	nice -n 10 make -j16 >> "$LOG/dz-$N.log" 2>&1 || \
		{ echo "FAIL $N (log: $LOG/dz-$N.log)"; exit 1; }
	cp $B/openwrt-qualcommax-ipq50xx-mercusys_mr80x-v2-initramfs-uImage.itb \
		$OUT/mr80x-v2-$N-initramfs.itb
	cp $B/openwrt-qualcommax-ipq50xx-mercusys_mr80x-v2.manifest $OUT/$N.manifest
	$M/verify-image.sh $OUT/mr80x-v2-$N-initramfs.itb > $OUT/$N.verify 2>&1 || \
		{ echo "VERIFY FAIL $N"; cat $OUT/$N.verify; exit 1; }
	echo "OK $N"
done
echo ALLDONE
