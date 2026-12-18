#!/bin/sh
t=$(grep -c 'turbo-mode;' "$DTBS"); echo "OPP turbo-mode: $t (oczekiwane >= 5)"
r=$(grep -c clk_alpha_pll_stromer_plus_ops "$K/drivers/clk/qcom/apss-ipq-pll.c"); echo "1001 relock: $r (oczekiwane 2)"
p=$(grep -c 'GPLL0\|gpll0' "$K/drivers/clk/qcom/apss-ipq6018.c"); echo "0999 gpll0 w apss-ipq6018.c: $p"
[ -x "$R/usr/bin/perf" ] && echo "jest: /usr/bin/perf"; [ -x "$R/usr/sbin/mr80x-oc" ] && echo "jest: /usr/sbin/mr80x-oc"
# perf wymagany, chyba że w zestawie jest klocek slim (celowo usuwa perf)
pf=0; [ -x "$R/usr/bin/perf" ] && pf=1; grep -qx slim "$R/etc/mr80x-klocki" 2>/dev/null && { pf=1; echo "slim: perf niewymagany"; }
[ "$t" -ge 5 ] && [ "$r" = 2 ] && [ $pf = 1 ] && [ -x "$R/usr/sbin/mr80x-oc" ]
