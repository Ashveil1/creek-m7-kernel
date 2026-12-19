# HANDOFF — POCO M7 (creek) custom kernel project

**Date written:** 2026-12-19 ~20:40 +07
**Device:** POCO M7 4G / Redmi 15 4G, codename `creek`, model 25062PC34G, product `creek_p_global`, region TH
**Stock:** HyperOS OS3.0.305.0.WBOMIXM, Android 16 (SDK 36), build BP2A.250605.031.A3, sec patch 2026-09-01, kernel 5.15.194-android13-8-00019-gf4321180a397-ab15212794
**Serial (adb):** `8c788fb1`
**SoC:** Snapdragon 685 (SM6225): 4× Cortex-A73 big (policy4, 300 MHz – 2.8032 GHz) + 4× Cortex-A53 little (policy0, 300 MHz – 1.9008 GHz), Adreno 610v2 (max 1.26 GHz), 8 GB RAM (zram 6 GiB)

## Current state (what is true right now)

- **Bootloader: LOCKED.** Xiaomi MiUnlock returned error 20036 (`Please unlock 29 hours later`) on 2026-12-18 19:18 +07 → **unlock allowed after 2026-12-20 00:18 +07** (use 01:18+ to be safe).
  - Rule: do NOT log out of the Xiaomi account on the phone, do NOT re-add account/device in MIUI, or the 72 h timer restarts.
- **Temporary root is available on stock** via a KernelSU "Jailbreak mode" LKM session (`su -c ...` works from adb shell; manager shows `LKM · Working [Jailbreak mode] · v3.3.1 (32680-5)`). It does **not** survive reboot — re-run the jailbreak/session again if needed (DFRoot app `df.root` 4.7 + KernelSU manager `me.weishu.kernelsu` are installed).
- **Kernel v5 built, packaged, not yet flashed/tested on device**: `~/creek-flash/boot-custom-kernel-v5.img` = stock `boot_a.img` + v5 `Image` (no ramdisk in boot; ramdisk lives in init_boot/vendor_boot).
- **perfprof module v1.1** tested on stock kernel with root (game/normal switch, bus, thermal, cpufreq locks verified); not yet installed as a module (needs our KSU kernel).
- **crDroid 13.1 (Android 17) zip + official recovery** downloaded and checksum-verified, waiting in `~/creek-flash/`.
- **Stock partitions (slot _a) backed up** in `~/creek-flash/backup-stock/` (boot_a, init_boot_a, vendor_boot_a, dtbo_a, vbmeta_a, vbmeta_system_a, recovery_a + SHA256SUMS.txt).

## Artifacts & sha256

| file | sha256 |
|---|---|
| `boot-custom-kernel-v5.img` (96 MiB, boot_a + v5 Image) | `93836d8d511ef2f9aa1963118528e4d96af34e821eb9ec930260dce536363db4` |
| `boot-custom-kernel-v4.img` (v4: + OC LUT hooks) | `c9ccd0ec7a26884e31733c4954ac7512b5df12777a86bc2eeb5df6ea19428651` |
| `boot-custom-kernel-v3.img` (v3: HZ300/BBR/MGLRU/lz4kd/writeback) | `d4b090c6fdc79dbf7ed5430fb3d12bc640638a2e9acd4bae926fb564ac0c1b27` |
| v5 raw `Image` (40,638,976 B) | `f40e733cdc1e3ee36ee7b7e202c2b98706632b1dba86e501adb0f069c09438a3` |
| `perfprof-v1.1.zip` (KSU module) | `6efa7b424beac6f42ee64b8a8c8a1e327cf03d9bffd9613da817276ac0af1a89` |
| `creek-ZEPHARO-KSU-v3-25691219.zip` (AnyKernel3, v3 Image) | `9ee2acbb360c2eff4d86a701c41427d0ee02b7466b428a3135e53f45f5464fb4` |
| `crDroidAndroid-17.0-20261129-creek-v13.1.zip` | `9993af64fa3c6560340e1fbc2976f04b1f5e3983a461e5d11ec352629f7d6ef7` |
| `recovery.img` (official crDroid recovery) | `10de7e82cfb75182e0e75df681a26140ab89c6e183cdaf2b389d54e546b58243` |
| stock `boot_a.img` | `a1a100324f55cb24b7d647f018a18ab742e023c2f339baa11a5647b8f5a1a885` |
| stock `vendor_boot_a.img` | `bbfb5b2102effc834cf503bb82446f054d5e90c5c0bbc79882448e379f55a0f8` |
| stock `init_boot_a.img` | `ccfce540dee91eb08e7d050282c92237887424cdc7fb04a3f0d034534306356d` |
| stock `dtbo_a.img` | `3df6a9170418db78bc57b967024916ce37c74ac5d73e7870db8a84b6d8c7eca6` |
| stock `recovery_a.img` | `6fcc4198228ddcfca17aefbc39a3356ecd97e0589e8a7254f39294c257a64db1` |
| stock `vbmeta_a.img` | `87c90122d514a0149641048ee0cbb2aa2f1bd9703aa365cb56f2aa990ed04686` |
| stock `vbmeta_system_a.img` | `94e2460fdfdc5ceeab0e5eaea0f6796867cb3400df64347d1ba517294daac16b` |

Local paths on this machine (may not exist elsewhere):
- kernel source `~/creek-kernel/src` (1.5 GB, zepharo + all patches, git repo)
- clang `~/creek-kernel/clang` (greenforce_clang 20261107)
- build logs `~/creek-kernel/build{,-v2,-v3,-v4,-v5}.log`
- flash kit `~/creek-flash/` (crDroid zip, recovery.img, boot*.img, backup-stock/, scripts, STATUS.md)

## Immediate next steps (after unlock time)

1. `adb reboot bootloader` → `cd ~/creek-flash && ./unlock-creek.sh` (tmux flow, Enter through prompts) → bootloader unlocked (wipes data).
2. Flash crDroid 13.1 via official recovery + `adb sideload` (see `docs/06-flash-and-rollback.md`).
3. After crDroid boots: back up crDroid's own boot image (root via our kernel or KernelSU later), then `fastboot flash boot boot-custom-kernel-v5.img`.
4. Install `perfprof-v1.1.zip` in KernelSU manager → reboot → test `perfprof game/normal`.
5. Check `su -c 'dmesg | grep creek-lut'` → verify LUT dump and whether spare-row writes took effect; then try same-voltage OC via cmdline (see docs).

## Known gotchas

- `CONFIG_CC_OPTIMIZE_FOR_PERFORMANCE_O3` is **not selectable on arm64 in 5.15** (Kconfig depends on ARC) — builds stay O2.
- Host has **OpenSSL 4.1** (no ENGINE API) → `scripts/extract-cert.c` ENGINE branch disabled + `CONFIG_MODULE_SIG` off; see `patches/config-and-build-fixes.patch`.
- Machine has only **3.7 GB RAM** → build with `-j6`, LTO=thin, takes ~25–40 min and heavy swap (zram+swapfile). GH Actions is a viable alternative.
- BORE 5.1.0 patch for 5.15 had a C99 declaration-after-statement error in `update_burst_score()` → fixed in source (included in `all-changes-vs-upstream.patch`).
- SUSFS patch: the CI workflow's "fake include" trick (removing `trace/hooks/blk.h` / `mm.h`) made 2 hunks fail → fixed manually in `fs/namespace.c` / `fs/proc/task_mmu.c` (already in the source & patch).
- Kernel frequency table is a **hardware LUT** read by `qcom-cpufreq-hw`, NOT a DT OPP table. Spare rows: little 5, big 3; step 19.2 MHz. `creek_oc_little/big` module params (kernel cmdline) write spare rows using the **max stock voltage**.
- `thermal_message/cpu_limits` holds a `freq_qos` max request (format `"cpuN <freq_khz>"` via `mi_thermal_interface.c`). mi_thermald sets it (1804800 / 2208000) — perfprof writes `cpu0 1900800` and `cpu4 2803200` to release it before locking `scaling_max/min_freq`.
- GPU has no `performance` governor (`msm-adreno-tz` only) → lock via `min/max_pwrlevel=0` + `devfreq min/max_freq=1260000000` + `force_clk/bus/rail=1`.
- Bus DCVS: `/sys/devices/system/cpu/bus_dcvs/DDR/` (`1b8e300.qcom,bwmon-ddr`, `soc:qcom,memlat:ddr:*`) + `/sys/class/devfreq/kgsl-busmon` (governor `gpubw_mon`).
- zram comp_algorithm cannot be changed at runtime without resetting zram; kernel v3+ defaults to `lz4kd` (stock kernel only has lzo/lzo-rle/lz4/zstd).
- Xiaomi thermal configs are encrypted/binary (`thermal-map.conf`); `thermal-engine` service is commented out; throttling comes from `mi_thermald` + thermal_message QoS.
- `adb devices -l` shows model `Infinix_X6891` sometimes (property spoof in a running session) — ignore, device is creek.
