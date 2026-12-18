# Logs and measurements

Raw files, lightly sanitized (addresses, MACs, neighbour network names; see the main README).
Timestamps are local time of the test bench or of the router.

| Path | Content |
|---|---|
| `dumbap/debug-1208/` | UART log of the hang hunt with the lockup-detector image (the cause turned out to be the 5 V supply) |
| `dumbap/wifiwatch-1208-*`, `dumbap/open-1208/` | Wi-Fi association tests on the 5 V supply (void as performance data, useful as hang evidence) |
| `dumbap/wifi12v-1209/` | first valid Wi-Fi tests on 12 V: iperf3, CPU per core, neighbour scan |
| `dumbap/leak-1209/` | memory logs (`mem.tsv`, `mem2.tsv` with free + pcp, `dp.log` ath11k datapath) |
| `dumbap/dz-*.log`, `dzisiajto-run*.log` | build logs of a 10-image series (2026-12-04) |
| `experiments/exp-*.log`, `zloz-*.log` | build and verify logs of the experiment and block images |
| `experiments/ocsweep-1208/`, `ocsweep-1209/` | overclock sweeps with CoreMark (1608/1704 failures included) |
| `experiments/soak-1392-*` | 1392 MHz soak under routing load (taken on the 5 V supply) |
| `full-port/` | feeds update log, full-01 build log, the NSS test image's config and DTS diff |
