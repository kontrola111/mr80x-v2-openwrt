#!/bin/sh
# Sprawdza, że łatki page_frag weszły do zbudowanego ath11k (źródło backports w build_dir).
A=$(ls -d build_dir/target-aarch64_cortex-a53_musl/linux-qualcommax_ipq50xx/mac80211-regular/backports-*/drivers/net/wireless/ath/ath11k | head -1)
f=$(grep -c "frag_cache" $A/dp.h); a=$(grep -c "ath11k_dp_rx_alloc_skb(rx_ring" $A/dp_rx.c); d=$(grep -c "page_frag_cache_drain" $A/dp_rx.c)
i=$(sed -n '/^static void ath11k_ahb_ext_irq_enable/,/^}/p' $A/ahb.c | grep -B1 -A1 "ath11k_ahb_ext_grp_enable" | grep -c "napi_enabled = true")
echo "dp.h frag_cache: $f (oczekiwane 1), alloc z ringu: $a (oczekiwane 2), drain: $d (oczekiwane 1), ahb enable w bloku napi: $i (oczekiwane 1)"
[ "$f" = 1 ] && [ "$a" = 2 ] && [ "$d" = 1 ] && [ "$i" = 1 ] || { echo "FAIL ath11k-pagefrag"; exit 1; }
ko=$(find build_dir/target-aarch64_cortex-a53_musl/linux-qualcommax_ipq50xx/mac80211-regular -name ath11k.ko | head -1)
[ -n "$ko" ] && [ "$ko" -nt $A/dp_rx.c ] && echo "ath11k.ko nowszy niż dp_rx.c: OK" || { echo "FAIL ath11k.ko starszy niż źródło"; exit 1; }
