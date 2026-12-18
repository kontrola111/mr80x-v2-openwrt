# Blocks

Each directory is one change that can be added to a base tree ("board"):

| Item in a block | Meaning |
|---|---|
| `klocek.txt` | description in Polish: boards it works on, dependencies, conflicts, status, result |
| `patches/` | kernel patches copied to `target/linux/...` |
| `patches-ath11k/` | patches for the mac80211/ath11k package |
| `dts.sed`, `dts.append` | edits to / text appended to the device tree |
| `config.frag` | `.config` lines |
| `files/` | files added to the image overlay |
| `verify.sh` | static check that the block really is in the built image |

`zloz.sh <board> <name> <blocks...>` applies the blocks to a clean tree, builds, runs the
verify scripts and restores the tree. It has the original host's paths and boards P1/P4
hard-coded; treat it as a template.

Block status (details in each `klocek.txt` and in `../FINDINGS.md`):

| Block | Status |
|---|---|
| `pause`, `trunk-2g5` | measured, works |
| `cpool512`, `q6-48m`, `narzedzia` (tools) | measured, works |
| `oc` (OPPs 1104-1512 + `mr80x-oc` tool) | measured; load stability to retest |
| `oc-1608-1704` | measured, **rejected** (oops / hang) |
| `oc-1800-1992` | built, only for a core-voltage mod |
| `ath11k-pagefrag`, `uniphy-probe`, `q6-27m`, `slim`, `napi` | built, untested |
| `debug-zwis` | built and booted, detectors printed nothing (hangs were the power supply) |

The CoreMark binary from `narzedzia/files/usr/bin/` is not included; build CoreMark for aarch64.
