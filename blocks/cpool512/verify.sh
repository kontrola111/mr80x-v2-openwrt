#!/bin/sh
b=$(grep -o 'coherent_pool=[0-9A-Za-z]*' "$DTBS" | head -1); echo "bootargs: $b"
g=$(grep -c 'GFP_KERNEL);' "$K/drivers/soc/qcom/mdt_loader.c"); d=$(grep -c ', GFP_DMA);' "$K/drivers/soc/qcom/mdt_loader.c")
echo "0829 mdt_loader: GFP_KERNEL $g, GFP_DMA $d (oczekiwane GFP_DMA 0)"
[ "$b" = coherent_pool=512K ] && [ "$d" = 0 ]
