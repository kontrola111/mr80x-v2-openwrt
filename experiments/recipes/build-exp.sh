#!/bin/bash
# MR80X v2 experimental builds -> dzisiajnoweexp/. Run ONLY when the owner asks.
# Project: /home/claude/mr80x-exp (experiments), separate from the dumb AP
# tree /home/claude/openwrt, which only napitest1 builds in.
# Usage: /home/claude/mr80x-exp/exp/build-exp.sh <id>...   (one build at a time, in order)
#   Overclock   clean upstream main + CPU OC (0999 patch, turbo OPPs, mr80x-oc)
#   Overclock-diag  Overclock on the same base (a396f385) + perf, /dev/mem,
#               busybox devmem, ocdiag clock logging (1000 patch)
#   Overclock2  Overclock fixed: 1001 full PLL relock, OPPs 1104-1512, perf
#   cpooltest5  clean upstream main + coherent_pool=2M -> 512K
#   napitest1   our dumb AP 01-baza + ath11k threaded NAPI (upstream has no
#               Wi-Fi, so this one cannot be "as is", see CLAUDE.md step 13)
#   nsstest11   kuncy7/openwrt-nss-edma (c3po-tag-8021q) as is + MR80X NSS
#               enable (ipq5018-nss.dtsi + 8 MiB nss_region, 256m group)
# Every image: LuCI over HTTPS + apk with the LuCI software page.
# File name: <default initramfs name>_<id>.itb
set -e
PROJ=$(cd "$(dirname "$0")/.." && pwd)	# /home/claude/mr80x-exp
MAIN=/home/claude/openwrt		# dumb AP tree: git objects, dl/, napitest1
EXP=$PROJ/exp
OUT=$PROJ/dzisiajnoweexp
LOGD=$PROJ/logs
cd "$MAIN"
mkdir -p "$OUT" "$LOGD"
N=openwrt-qualcommax-ipq50xx-mercusys_mr80x-v2-initramfs-uImage
T=build_dir/target-aarch64_cortex-a53_musl
LUCI='CONFIG_PACKAGE_luci=y
CONFIG_PACKAGE_luci-ssl=y
CONFIG_PACKAGE_luci-app-package-manager=y'

upstream_tree() {	# clean worktree on the newest upstream main
	git -C "$MAIN" fetch --no-tags https://git.openwrt.org/openwrt/openwrt.git main:refs/remotes/upstream/main
	W=$MAIN/../openwrt-exp-upstream
	[ -d "$W" ] || git -C "$MAIN" worktree add --detach "$W" upstream/main
	cd "$W"
	git checkout -q --detach "${REV:-upstream/main}"
	git reset -q --hard && git clean -qfdx -e dl -e feeds -e staging_dir -e build_dir -e bin -e tmp
	[ -e dl ] || ln -s "$MAIN/dl" dl
	nice -n 10 ./scripts/feeds update -a >> "$LOG" 2>&1
	nice -n 10 ./scripts/feeds install -a >> "$LOG" 2>&1
	rm -rf files
}

nss_tree() {	# kuncy7 fork as is, newest c3po-tag-8021q
	W=$MAIN/../openwrt-exp-nss
	if [ -d "$W/.git" ] && [ -n "$NSS_REV" ]; then
		git -C "$W" checkout -q --detach "$NSS_REV"	# pinned, already local
	elif [ -d "$W/.git" ]; then
		git -C "$W" fetch -q --depth 1 origin c3po-tag-8021q
		git -C "$W" checkout -q --detach FETCH_HEAD
	else
		git clone -q --depth 1 -b c3po-tag-8021q https://github.com/kuncy7/openwrt-nss-edma.git "$W"
	fi
	cd "$W"
	git reset -q --hard && git clean -qfdx -e dl -e feeds -e staging_dir -e build_dir -e bin -e tmp
	[ -e dl ] || ln -s "$MAIN/dl" dl
	nice -n 10 ./scripts/feeds update -a >> "$LOG" 2>&1
	nice -n 10 ./scripts/feeds install -a >> "$LOG" 2>&1
	rm -rf files
}

stock_config() {	# stock profile, initramfs, + extra lines in $1
	printf '%s\n' 'CONFIG_TARGET_qualcommax=y' 'CONFIG_TARGET_qualcommax_ipq50xx=y' \
		'CONFIG_TARGET_qualcommax_ipq50xx_DEVICE_mercusys_mr80x-v2=y' \
		'CONFIG_TARGET_ROOTFS_INITRAMFS=y' "$LUCI" "$1" > .config
	nice -n 10 make defconfig >> "$LOG" 2>&1
}

build_and_collect() {	# $1 = id
	local B=bin/targets/qualcommax/ipq50xx K DTB R
	rm -rf $B
	# DTS and kernel patches change between experiments sharing a tree
	nice -n 10 make target/linux/clean >> "$LOG" 2>&1
	nice -n 10 make -j16 >> "$LOG" 2>&1 || { echo "FAIL $1, log: $LOG"; exit 1; }
	cp $B/$N.itb "$OUT/${N}_$1.itb"
	cp $B/openwrt-qualcommax-ipq50xx-mercusys_mr80x-v2.manifest "$OUT/${N}_$1.manifest"
	cp .config "$OUT/${N}_$1.config"
	K=$(ls -d $T/linux-qualcommax_ipq50xx/linux-[0-9]*/ | tail -1); K=${K%/}
	DTB=$T/linux-qualcommax_ipq50xx/image-ipq5018-mr80x-v2.dtb
	R=$T/root-qualcommax
	{
		echo "id: $1  drzewo: $PWD @ $(git rev-parse --short HEAD)  kernel: $(basename $K)"
		python3 -c "import sys; sys.exit(0 if open(sys.argv[2],'rb').read() in open(sys.argv[1],'rb').read() else 1)" \
			"$OUT/${N}_$1.itb" "$DTB" && echo "DTB w .itb: zgodny" || echo "DTB w .itb: NIEZGODNY"
		S=$($K/scripts/dtc/dtc -q -I dtb -O dts $DTB)
		echo "bootargs-append: $(grep -o 'bootargs-append = "[^"]*"' <<<"$S")"
		echo "notifier IPQ5018 (OC): $(grep -c QCOM_ID_IPQ5018 $K/drivers/clk/qcom/apss-ipq6018.c)"
		echo "turbo OPP: $(grep -c turbo-mode <<<"$S")  nss node: $(grep -c 'qcom,nss' <<<"$S")"
		echo "status: $(awk '/\{$/{d++; n[d]=$1} /\};/{d--} /status =/{if(n[d] ~ /remoteproc@cd00000|wifi@c000000|wifi@b00a040/) printf "%s %s ", n[d], $3}' <<<"$S")"
		echo "nss reserved: $(awk '/reserved-memory/{r=1} r && /memory@40000000/{m=1} m && /reg =/{print; exit}' <<<"$S")"
		for f in usr/sbin/mr80x-oc usr/bin/apk usr/sbin/uhttpd usr/sbin/px5g \
			www/luci-static/resources/view/package-manager.js usr/sbin/dnsmasq sbin/fw4 \
			lib/firmware/qca-nss0-retail.bin etc/init.d/nss etc/modules.conf; do
			[ -e $R/$f ] && echo "jest: /$f" || echo "brak: /$f"
		done
		ls $R/lib/libustream-ssl.so 2>/dev/null | sed 's#.*/#jest: #' || true
		grep -h "napi_threaded" $R/etc/modules.conf 2>/dev/null || true
		echo "sha256: $(sha256sum "$OUT/${N}_$1.itb" | cut -c1-64)  rozmiar: $(stat -c %s "$OUT/${N}_$1.itb")"
	} | tee "$OUT/${N}_$1.verify"
}

for ID in "$@"; do
	LOG=$LOGD/exp-$ID.log; : > "$LOG"
	case $ID in
	Overclock)
		upstream_tree
		cp "$EXP/oc/0999-clk-qcom-apss-ipq6018-park-ipq50xx-cpu-on-gpll0.patch" target/linux/qualcommax/patches-6.18/
		cat "$EXP/oc/opp-turbo.dtsi-block" >> target/linux/qualcommax/dts/ipq5018-mr80x-v2.dts
		mkdir -p files && cp -a "$EXP/oc/files/." files/
		stock_config ''
		build_and_collect $ID ;;
	Overclock-diag)
		REV=a396f385 upstream_tree
		cp "$EXP/oc/0999-clk-qcom-apss-ipq6018-park-ipq50xx-cpu-on-gpll0.patch" \
		   "$EXP/oc/1000-clk-qcom-ocdiag-logging.patch" target/linux/qualcommax/patches-6.18/
		cat "$EXP/oc/opp-turbo.dtsi-block" >> target/linux/qualcommax/dts/ipq5018-mr80x-v2.dts
		mkdir -p files && cp -a "$EXP/oc/files/." files/
		stock_config 'CONFIG_KERNEL_PERF_EVENTS=y
CONFIG_PACKAGE_perf=y
CONFIG_KERNEL_DEVMEM=y
CONFIG_BUSYBOX_CUSTOM=y
CONFIG_BUSYBOX_CONFIG_DEVMEM=y'
		build_and_collect $ID
		{ K=$(ls -d $T/linux-qualcommax_ipq50xx/linux-[0-9]*/ | tail -1)
		  echo "ocdiag w jadrze: $(grep -c ocdiag $K/drivers/clk/qcom/apss-ipq6018.c $K/drivers/clk/qcom/clk-alpha-pll.c | tr '\n' ' ')"
		  grep -E '^CONFIG_(PERF_EVENTS|ARM_PMU|DEVMEM)=' $K/.config | tr '\n' ' '; echo
		  for f in usr/bin/perf bin/busybox; do [ -e $T/root-qualcommax/$f ] && echo "jest: /$f"; done
		  grep -q devmem $T/root-qualcommax/bin/busybox && echo "busybox: devmem jest" || echo "busybox: devmem BRAK"
		  echo "sha256: $(sha256sum "$OUT/${N}_$ID.itb" | cut -c1-64)"
		} | tee -a "$OUT/${N}_$ID.verify" ;;
	Overclock2)
		REV=a396f385 upstream_tree
		cp "$EXP/oc/0999-clk-qcom-apss-ipq6018-park-ipq50xx-cpu-on-gpll0.patch" \
		   "$EXP/oc/1001-clk-qcom-apss-ipq-pll-ipq50xx-full-relock.patch" target/linux/qualcommax/patches-6.18/
		cat "$EXP/oc2/opp-turbo.dtsi-block" >> target/linux/qualcommax/dts/ipq5018-mr80x-v2.dts
		mkdir -p files && cp -a "$EXP/oc2/files/." files/
		# public release image: neutral kernel banner instead of user@VM-hostname
		stock_config 'CONFIG_KERNEL_PERF_EVENTS=y
CONFIG_PACKAGE_perf=y
CONFIG_KERNEL_BUILD_USER="builder"
CONFIG_KERNEL_BUILD_DOMAIN="buildhost"'
		build_and_collect $ID
		{ K=$(ls -d $T/linux-qualcommax_ipq50xx/linux-[0-9]*/ | tail -1)
		  echo "banner: $(strings $K/vmlinux | grep -m1 '^Linux version' | cut -c1-60)"
		  echo "1001 full relock: $(grep -c 'clk_alpha_pll_stromer_plus_ops' $K/drivers/clk/qcom/apss-ipq-pll.c) (oczekiwane 2)"
		  grep -E '^CONFIG_(PERF_EVENTS|ARM_PMU)=' $K/.config | tr '\n' ' '; echo
		  [ -e $T/root-qualcommax/usr/bin/perf ] && echo "jest: /usr/bin/perf"
		  grep -c ghz $T/root-qualcommax/usr/sbin/mr80x-oc | sed 's/^/mr80x-oc ghz: /'
		  echo "sha256: $(sha256sum "$OUT/${N}_$ID.itb" | cut -c1-64)"
		} | tee -a "$OUT/${N}_$ID.verify" ;;
	cpooltest5)
		upstream_tree
		grep -q 'coherent_pool=2M' target/linux/qualcommax/dts/ipq5018-mr80x-v2.dts
		sed -i 's/coherent_pool=2M/coherent_pool=512K/' target/linux/qualcommax/dts/ipq5018-mr80x-v2.dts
		stock_config ''
		build_and_collect $ID ;;
	napitest1)
		cd "$MAIN"
		PATCH=package/kernel/mac80211/patches/ath11k/990-ath11k-ahb-threaded-napi.patch
		cp "$EXP/napi/990-ath11k-ahb-threaded-napi.patch" $PATCH
		# keep the reference 01 image of dzisiajto/ untouched
		BK=$(mktemp -d)
		cp -a dzisiajto/mr80x-v2-01-baza-initramfs.itb dzisiajto/01-baza.* "$BK"/
		trap 'rm -f "$MAIN/$PATCH"; cp -a "$BK"/. "$MAIN/dzisiajto/"' EXIT
		nice -n 10 make package/kernel/mac80211/clean >> "$LOG" 2>&1
		mr80x-dumbap/build-dzisiajto.sh 01 >> "$LOG" 2>&1 || { echo "FAIL $ID, log: $LOG"; exit 1; }
		mv dzisiajto/mr80x-v2-01-baza-initramfs.itb "$OUT/${N}_$ID.itb"
		for x in manifest config verify; do mv dzisiajto/01-baza.$x "$OUT/${N}_$ID.$x"; done
		cp -a "$BK"/. dzisiajto/
		grep -q ath11k_ahb_napi_threaded $T/linux-qualcommax_ipq50xx/mac80211-regular/backports-*/drivers/net/wireless/ath/ath11k/ahb.c \
			&& echo "napi patch: w ath11k" | tee -a "$OUT/${N}_$ID.verify"
		echo "sha256: $(sha256sum "$OUT/${N}_$ID.itb" | cut -c1-64)" | tee -a "$OUT/${N}_$ID.verify"
		rm -f "$MAIN/$PATCH"; trap - EXIT
		# leave mac80211 unpatched for the normal dumb AP builds
		nice -n 10 make package/kernel/mac80211/clean >> "$LOG" 2>&1 ;;
	nsstest11)
		nss_tree
		D=target/linux/qualcommax/dts/ipq5018-mr80x-v2.dts
		grep -q '#include "ipq5018-nss.dtsi"' $D || sed -i 's|#include "ipq5018-ess.dtsi"|&\n#include "ipq5018-nss.dtsi"|' $D
		printf '\n/* nsstest11: 256 MiB board, 8 MiB NSS region as stock and the 256m group */\n&nss_region {\n\treg = <0x0 0x40000000 0x0 0x800000>;\n};\n' >> $D
		# fork CI config minus the CI-only lines, the target lines (stock_config)
		# and the =m mesh wpad that only feeds their package repository
		CFG=$(grep -vE 'CONFIG_TARGET_|CCACHE|AUTOREMOVE|KERNEL_BUILD_|^CONFIG_DEVEL|wpad-mesh|^#|^$' .github/ci/ipq50xx/common.config)
		stock_config "$CFG
CONFIG_NSS_MEM_PROFILE_LOW=y
CONFIG_NSS_FIRMWARE_VERSION_12_2=y"
		build_and_collect $ID ;;
	nssmax)
		# nsstest11 (same fork commit 97f7eb6, NSS FW 12.2, 8 MiB) plus:
		# 1. CPU trunk 2.5G HSGMII with pause, as the fork runs Archer AX55 v1
		#    (same IPQ5018 + RTL8367S); the only change fixed at build time
		# 2. OC: the fork already has the PLL relock (0973 + 0975, kuncy7), so
		#    only our turbo OPPs 1104-1512 (merged into its 1296 node, which
		#    becomes turbo: boot stays at 1008) + mr80x-oc + perf
		# 3. irqbalance on, packet steering off (both switchable at runtime)
		NSS_REV=97f7eb6 nss_tree
		D=target/linux/qualcommax/dts/ipq5018-mr80x-v2.dts
		grep -q '#include "ipq5018-nss.dtsi"' $D || sed -i 's|#include "ipq5018-ess.dtsi"|&\n#include "ipq5018-nss.dtsi"|' $D
		printf '\n/* nsstest11: 256 MiB board, 8 MiB NSS region as stock and the 256m group */\n&nss_region {\n\treg = <0x0 0x40000000 0x0 0x800000>;\n};\n' >> $D
		[ "$(grep -c 'phy-mode = "sgmii";' $D)" = 2 ] && [ "$(grep -c 'speed = <1000>;' $D)" = 2 ] && [ "$(grep -c 'full-duplex;' $D)" = 2 ] || { echo "FAIL $ID: DTS link lines changed"; exit 1; }
		sed -i -e 's/phy-mode = "sgmii";/phy-mode = "2500base-x";/' -e 's/speed = <1000>;/speed = <2500>;/' \
			-e 's/^\([[:space:]]*\)full-duplex;/&\n\1pause;/' $D
		cat "$EXP/oc2/opp-turbo.dtsi-block" >> $D
		mkdir -p files && cp -a "$EXP/nssmax/files/." files/
		CFG=$(grep -vE 'CONFIG_TARGET_|CCACHE|AUTOREMOVE|KERNEL_BUILD_|^CONFIG_DEVEL|wpad-mesh|^#|^$' .github/ci/ipq50xx/common.config)
		stock_config "$CFG
CONFIG_NSS_MEM_PROFILE_LOW=y
CONFIG_NSS_FIRMWARE_VERSION_12_2=y
CONFIG_KERNEL_PERF_EVENTS=y
CONFIG_PACKAGE_perf=y
CONFIG_PACKAGE_irqbalance=y
CONFIG_PACKAGE_luci-app-irqbalance=y
CONFIG_KERNEL_BUILD_USER=\"builder\"
CONFIG_KERNEL_BUILD_DOMAIN=\"buildhost\""
		build_and_collect $ID
		{ K=$(ls -d $T/linux-qualcommax_ipq50xx/linux-[0-9]*/ | tail -1)
		  echo "DTS link: $(grep -c '2500base-x' $D)x 2500base-x, $(grep -c 'speed = <2500>' $D)x 2500, $(grep -c 'pause;' $D)x pause (oczekiwane 2/2/2)"
		  echo "banner: $(strings $K/vmlinux | grep -m1 '^Linux version' | cut -c1-60)"
		  echo "relock 0975: $(grep -c 'clk_alpha_pll_stromer_plus_ops' $K/drivers/clk/qcom/apss-ipq-pll.c) (oczekiwane >=1)"
		  grep -E '^CONFIG_(PERF_EVENTS|ARM_PMU)=' $K/.config | tr '\n' ' '; echo
		  for f in usr/bin/perf usr/sbin/irqbalance usr/sbin/mr80x-oc etc/uci-defaults/95-nssmax \
			www/luci-static/resources/view/irqbalance.js; do
			[ -e $T/root-qualcommax/$f ] && echo "jest: /$f" || echo "BRAK: /$f"; done
		  echo "sha256: $(sha256sum "$OUT/${N}_$ID.itb" | cut -c1-64)"
		} | tee -a "$OUT/${N}_$ID.verify" ;;
	*) echo "unknown id $ID"; exit 1 ;;
	esac
	echo "OK $ID"
done
