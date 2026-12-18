#!/bin/bash
# Build every MR80X v2 2.4 GHz dumb AP test image (initramfs) into out/.
# Usage: mr80x-dumbap/build-variants.sh [variant...]   (default: all)
#   A      no 911 patch
#   B      911 as shipped (TX_COMP 8192, RXDMA_BUF 2048, monitor 128/128)
#   C      911 monitor rings only (128/128), TX_COMP/RXDMA_BUF upstream
#   D      C + q6_region back to 27 MiB (temporary DTS override)
#   C-eth  C + ath11k frame_mode=2 (802.3 encap/decap offload)
#   D-eth  D + ath11k frame_mode=2
set -e
cd "$(dirname "$0")/.."
M=mr80x-dumbap
P=package/kernel/mac80211/patches/ath11k/911-ath11k-reduce-dma-buffer-to-save-memeory.patch
DTS=target/linux/qualcommax/dts/ipq5018-mr80x-v2.dts
B=bin/targets/qualcommax/ipq50xx
LOG=${LOG:-$M/logs}; mkdir -p out "$LOG"
ORIG_P=$(mktemp); git show HEAD:$P > "$ORIG_P"
cleanup() { git show HEAD:$P > $P; sed -i '/VARIANT-D-TEMP/,$d' $DTS; rm -rf files; cp -a $M/files files; }
trap cleanup EXIT

cp $M/config.dumbap .config
nice -n 10 make defconfig > /dev/null

LAST911=
for V in ${@:-A B C D C-eth D-eth}; do
  case ${V%-eth} in
    A) want=none;  NAME=A-no911 ;;
    B) want=B;     NAME=B-911-orig ;;
    C) want=C;     NAME=C-911-mononly ;;
    D) want=C;     NAME=D-911-mononly-q6region27M ;;
    *) echo "unknown variant $V"; exit 1 ;;
  esac
  [ "${V%-eth}" != "$V" ] && NAME=$NAME-ethmode

  case $want in
    none) rm -f $P ;;
    B) cp "$ORIG_P" $P ;;
    C) cp $M/911-variant-C-monitor-rings-only.patch $P ;;
  esac

  sed -i '/VARIANT-D-TEMP/,$d' $DTS
  if [ "${V%-eth}" = D ]; then
    printf '%s\n' '/* VARIANT-D-TEMP: 27 MiB Q6 carveout, QCN6122 is disabled */' \
      '&q6_region {' '	reg = <0x0 0x4b000000 0x0 0x1b00000>;' '};' >> $DTS
  fi

  rm -rf files; cp -a $M/files files
  if [ "${V%-eth}" != "$V" ]; then
    mkdir -p files/etc
    echo 'options ath11k frame_mode=2' > files/etc/modules.conf
  fi

  rm -rf $B
  if [ "$want" != "$LAST911" ]; then
    nice -n 10 make package/kernel/mac80211/clean > "$LOG/build-$V.log" 2>&1
    LAST911=$want
  fi
  nice -n 10 make -j$(nproc) >> "$LOG/build-$V.log" 2>&1 || { echo "FAIL $V (log: $LOG/build-$V.log)"; exit 1; }

  cp $B/openwrt-qualcommax-ipq50xx-mercusys_mr80x-v2-initramfs-uImage.itb out/mr80x-v2-2g-dumbap-$NAME-initramfs.itb
  cp $B/openwrt-qualcommax-ipq50xx-mercusys_mr80x-v2.manifest out/mr80x-v2-2g-dumbap-$NAME.manifest
  grep -hE "define DP_(TX_COMP|RXDMA_BUF|RXDMA_MONITOR_(BUF|DST))_RING_SIZE" \
    build_dir/target-*/linux-qualcommax_ipq50xx/mac80211-regular/backports-*/drivers/net/wireless/ath/ath11k/dp.h \
    > out/mr80x-v2-2g-dumbap-$NAME.rings
  echo "OK $V -> out/mr80x-v2-2g-dumbap-$NAME-initramfs.itb"
done
echo ALLDONE
