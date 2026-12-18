#!/bin/sh
# K = katalog jądra w build_dir (eksport z zloz.sh)
n=$(grep -c "qca_uniphy_pcs_preconfig" $K/drivers/net/pcs/pcs-qca-uniphy.c 2>/dev/null)
echo "pcs-qca-uniphy.c: qca_uniphy_pcs_preconfig $n (oczekiwane >= 2)"
m=$(grep -c "qca_uniphy_pcs_preconfig" $K/drivers/net/ethernet/stmicro/stmmac/dwmac-ipq5018.c 2>/dev/null)
echo "dwmac-ipq5018.c: wywołanie $m (oczekiwane 1)"
s=$(grep -ac "failed to preconfigure PCS" $K/vmlinux 2>/dev/null)
echo "vmlinux: komunikat preconfig $s (oczekiwane >= 1)"
[ "${n:-0}" -ge 2 ] && [ "${m:-0}" -eq 1 ] && [ "${s:-0}" -ge 1 ] || echo "FAIL uniphy-probe"
