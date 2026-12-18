#!/bin/sh
A=$(ls -d build_dir/target-aarch64_cortex-a53_musl/linux-qualcommax_ipq50xx/mac80211-regular/backports-*/drivers/net/wireless/ath/ath11k | head -1)
n=$(grep -c "napi_threaded" $A/ahb.c); echo "ahb.c napi_threaded: $n (oczekiwane >= 3)"
ko=$(find build_dir/target-aarch64_cortex-a53_musl/linux-qualcommax_ipq50xx/mac80211-regular -name ath11k_ahb.ko | head -1)
s=$(strings "$ko" | grep -c "napi_threaded"); echo "ath11k_ahb.ko zawiera napi_threaded: $s"
[ "$n" -ge 3 ] && [ "$s" -ge 1 ]
