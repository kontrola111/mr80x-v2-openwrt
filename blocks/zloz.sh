#!/bin/bash
# Składa obraz z płytki i klocków (zasada LEGO, główny CLAUDE.md).
# Użycie: klocki/zloz.sh <płytka> <nazwa> <klocek>...   (płytki P1 dumb AP, P4 pełny port)
# Klocek: klocki/<nazwa>/{patches/*.patch (jądro), patches-ath11k/*.patch (mac80211/ath11k), dts.sed, dts.append, config.frag, files/, verify.sh}.
# Drzewo płytki wraca do stanu sprzed buildu (DTS, łatki, files/) przy wyjściu.
set -e
KL=$(cd "$(dirname "$0")" && pwd)
P=$1; N=$2; shift 2
case $P in
P1) TREE=/home/claude/openwrt; OUT=$TREE/out; SEED=mr80x-dumbap/config.dumbap; FILES=mr80x-dumbap/files
    VERIFY=mr80x-dumbap/verify-image.sh; LOGD=/home/claude/mr80x-exp/logs ;;
P4) TREE=/home/claude/openwrt-exp-nss; OUT=/home/claude/mr80x-full/out; SEED=/home/claude/mr80x-full/config.full
    FILES=/home/claude/mr80x-full/files; VERIFY=/home/claude/mr80x-full/verify-full.sh; LOGD=/home/claude/mr80x-full/logs
    [ "$(git -C $TREE branch --show-current)" = mr80x-full ] || { echo "P4: drzewo nie na gałęzi mr80x-full"; exit 1; } ;;
*) echo "płytka $P: jeszcze nieobsługiwana"; exit 1 ;;
esac
cd $TREE
DTS=target/linux/qualcommax/dts/ipq5018-mr80x-v2.dts
PD=target/linux/qualcommax/patches-6.18
MP=package/kernel/mac80211/patches/ath11k
B=bin/targets/qualcommax/ipq50xx
LOG=$LOGD/zloz-$N.log
SAVE=$(mktemp -d); cp $DTS $SAVE/dts; ADDED=()
restore() { cp $SAVE/dts $DTS; for f in "${ADDED[@]}"; do rm -f "$f"; done; rm -rf files; cp -a $FILES files; rm -rf $SAVE; }
trap restore EXIT
rm -rf files; cp -a $FILES files
cp $SEED .config
for k in "$@"; do
	d=$KL/$k; [ -d $d ] || { echo "brak klocka $k"; exit 1; }
	for p in $d/patches/*.patch; do
		[ -e "$p" ] || continue
		[ -e $PD/$(basename $p) ] && { echo "łatka $(basename $p) już jest w drzewie"; exit 1; }
		cp $p $PD/; ADDED+=("$PD/$(basename $p)")
	done
	for p in $d/patches-ath11k/*.patch; do
		[ -e "$p" ] || continue
		[ -e $MP/$(basename $p) ] && { echo "łatka $(basename $p) już jest w drzewie"; exit 1; }
		cp $p $MP/; ADDED+=("$MP/$(basename $p)")
	done
	[ -f $d/dts.sed ] && sed -i -f $d/dts.sed $DTS
	[ -f $d/dts.append ] && cat $d/dts.append >> $DTS
	[ -f $d/config.frag ] && cat $d/config.frag >> .config
	[ -d $d/files ] && cp -a $d/files/. files/
	echo "klocek $k: nałożony"
done
mkdir -p files/etc; echo "$N" > files/etc/mr80x-variant; printf '%s\n' "$@" > files/etc/mr80x-klocki
cp $DTS $OUT/$N.dts
nice -n 10 make defconfig > $LOG 2>&1
cp .config $OUT/$N.config
rm -rf $B
echo "make start $(date +%T)"
nice -n 10 make -j16 >> $LOG 2>&1 || { echo "FAIL $(date +%T) (log $LOG)"; tail -30 $LOG; exit 1; }
echo "make koniec $(date +%T)"
I=$OUT/mr80x-v2-$N-initramfs.itb
cp $B/openwrt-qualcommax-ipq50xx-mercusys_mr80x-v2-initramfs-uImage.itb $I
cp $B/openwrt-qualcommax-ipq50xx-mercusys_mr80x-v2.manifest $OUT/$N.manifest
T=build_dir/target-aarch64_cortex-a53_musl
export K=$(ls -d $T/linux-qualcommax_ipq50xx/linux-6.18.*/ | tail -1); K=${K%/}
export R=$T/root-qualcommax
export DTBS=$(mktemp); $K/scripts/dtc/dtc -q -I dtb -O dts $T/linux-qualcommax_ipq50xx/image-ipq5018-mr80x-v2.dtb > $DTBS
{ [ -x $VERIFY ] || echo "FAIL: $VERIFY nie jest wykonywalny"
  $VERIFY $I
  for k in "$@"; do [ -x $KL/$k/verify.sh ] && { echo "== $k"; $KL/$k/verify.sh || echo "FAIL klocek $k"; }; done
} > $OUT/$N.verify 2>&1 || true
rm -f $DTBS
cat $OUT/$N.verify
grep -q FAIL $OUT/$N.verify && { echo "VERIFY FAIL"; exit 1; }
echo "DONE $I"
