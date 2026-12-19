# 04 — Kernel versions (what changed, what was tested)

All builds: Linux **5.15.220-g7c82fae619f2**, clang 24.0.0, `PREEMPT`, `LTO=thin`, `gki_defconfig` + deltas from `docs/03-kernel-build.md`, ReSukiSU + SUSFS v2.

## v1 — baseline (build #1, 2026-12-19 ~11:16)
- ZEPHARO/YASK source as-is + ReSukiSU setup + SUSFS v2 integration.
- Output: `Image` 40,634,880 B → packaged with AnyKernel3 as `creek-ZEPHARO-KSU-25691219.zip`
  (sha256 `2f0f9d72fdb543928733202c37541bed0bc0e1a9ca9b9de6177c07b6580206ae`).
- No boot.img was made from v1.

## v2 — performance config (build #2, ~12:21)
- `CONFIG_HZ=300`, `CONFIG_TCP_CONG_BBR` + `CONFIG_DEFAULT_BBR=y`, zram default `lz4`.
- `CONFIG_CC_OPTIMIZE_FOR_PERFORMANCE_O3` was attempted but **impossible on arm64 5.15** (Kconfig `depends on ARC`) → stays O2.
- Not packaged separately.

## v3 — memory / RAM features (build #3, ~12:35)
- `CONFIG_LRU_GEN_ENABLED=y` — MGLRU (multi-gen LRU, Linux 6.1 feature; GKI 5.15 has it but off by default).
- `CONFIG_ZRAM_WRITEBACK=y` (idle/incompressible pages can go to a backing device) + default zram compressor `lz4kd` (`CONFIG_ZRAM_DEF_COMP_LZ4KD=y`, `CONFIG_CRYPTO_LZ4KD=y` was built-in already).
- Artifacts:
  - `creek-ZEPHARO-KSU-v3-25691219.zip` (AnyKernel3, sha256 `9ee2acbb360c2eff4d86a701c41427d0ee02b7466b428a3135e53f45f5464fb4`)
  - `boot-custom-kernel-v3.img` (stock boot_a + v3 Image, kernel cmdline empty, sha256 `d4b090c6fdc79dbf7ed5430fb3d12bc640638a2e9acd4bae926fb564ac0c1b27`)
- `CONFIG_SPECULATIVE_PAGE_FAULT=y` is already enabled by GKI config (verified in out/.config) — SPF was never missing.

## v4 — same-voltage LUT overclock hooks (2026-12-19 ~19:48)
Patch `drivers/cpufreq/qcom-cpufreq-hw.c` (`patches/oc-lut-qcom-cpufreq-hw.patch`):
- `creek_lut_dump()` — at probe, `pr_info("creek-lut: dom%d row%02d freq_lut=%08x src=%u lval=%u cc=%u volt_lut=%08x volt=%u")` for rows `0..creek_oc_rows-1` (default 12).
- `creek_lut_oc()` — runs at every domain probe before `qcom_cpufreq_hw_read_lut()`:
  - finds the first row with `core_count==0`, computes `max_volt` (max `LUT_VOLT` among valid rows) and `max_cc` (core count of row 0) and copies the `LUT_SRC` bits of the last valid row;
  - for each frequency in `creek_oc_little` (dom0) / `creek_oc_big` (dom1): freq must be a multiple of 19,200 kHz, > last stock freq, lval ≤ 255; writes
    `freq_lut = (src_bits) | (max_cc << 16) | lval`, `volt_lut = max_volt` (same max stock voltage), logs readback.
- Module params (kernel cmdline, built-in module `qcom_cpufreq_hw`):
  - `qcom_cpufreq_hw.creek_oc_little=<kHz>[,<kHz>…]`
  - `qcom_cpufreq_hw.creek_oc_big=<kHz>[,<kHz>…]`
  - `qcom_cpufreq_hw.creek_oc_rows=12`
- Spare LUT rows: little 5 (up to +5 steps: 1.9200 / 1.9392 / 1.9584 / 1.9776 / 1.9968 / 2.0160 GHz), big 3 (2.8224 / 2.8416 / 2.8608 GHz).
- Artifact: `boot-custom-kernel-v4.img` (sha256 `c9ccd0ec7a26884e31733c4954ac7512b5df12777a86bc2eeb5df6ea19428651`).
- **Untested on device**: whether LUT registers are writable from the AP (bootloader may lock) — dmesg dump/readback will tell after first boot. If not writable, the write logs will show old value in readback.

## v5 — BORE scheduler (2026-12-19 ~20:30, current)
- BORE scheduler 5.1.0 (firelzrd, legacy linux-5.15.y patch) + `CONFIG_SCHED_BORE=y` (default on, `sched_bore=1`).
  - `update_burst_score()` C99 declaration-after-statement fixed for clang 24 `-Werror`.
- Everything from v3+v4 included.
- Artifact: `boot-custom-kernel-v5.img` (sha256 `93836d8d511ef2f9aa1963118528e4d96af34e821eb9ec930260dce536363db4`), raw `Image` sha256 `f40e733cdc1e3ee36ee7b7e202c2b98706632b1dba86e501adb0f069c09438a3` (build `#5 SMP PREEMPT Sat Dec 19 20:13:57 +07 2026`).

## Evaluated but NOT done (with reasons)

| idea | why not |
|---|---|
| Per-VMA locks (6.3+) | requires maple tree (mm VMA tree replacement merged 6.1) + a ~30-patch series; too large/risky for 5.15 |
| EEVDF scheduler (6.6) | full CFS rewrite; BORE (designed for EEVDF/CFS) used instead |
| rseq time-slice extension / AccENC (6.16+) | very new, arm64+rseq changes; 5.15 config has `CONFIG_RSEQ` unset (`HAVE_RSEQ=y`); basic `CONFIG_RSEQ=y` could be tried |
| zsmalloc optimizations / direct ZRAM compressed writes (6.x) | large backports; zram writeback + lz4kd covers the practical gains |
| zstd library from newer kernel | 5.15 tree has old zstd copy; zram default is lz4kd anyway; `CONFIG_CRYPTO_ZSTD=y` is still available at runtime |
| Adreno 610 KGSL driver update | KGSL is a **vendor module** (`/vendor_dlkm/lib/modules/msm_kgsl.ko`, Xiaomi vendor tree), not built by the GKI kernel build; only sysfs tuning is possible |
| LTO=full | machine has 3.7 GB RAM; LTO=thin already used ~3.7 GB + swap, full would thrash/fail |
| CC_OPTIMIZE O3 | not selectable on arm64 in 5.15 (`depends on ARC`) |

## Device tests already done (with root on stock kernel 5.15.194)

- `perfprof` game/normal verified: cpufreq lock needs `thermal_message/cpu_limits` write (`"cpu0 1900800"`, `"cpu4 2803200"`) — after that `scaling_min/max_freq` = hwmax and `scaling_cur_freq` = max (1900800 / 2803200).
- GPU: devfreq governor only `msm-adreno-tz`; locking via `min_pwrlevel=0`, `max_pwrlevel=0`, `thermal_pwrlevel=0`, devfreq `min/max_freq=1260000000`, `force_clk/bus/rail=1`.
- Thermal: `stop mi_thermald`, `stop perf-hal-2-3`, `thermal_zone*/mode=disabled` accepted; normal mode restarts them and stock daemon re-applies its caps (observed 1804800 / 2592000) → restore works.
- Bus DCVS: game writes DDR bwmon `min_freq=max_freq=2092000`, `sample_ms=2`; memlat `min_freq=max` (gold 2092000 / silver 1017000); kgsl-busmon `min_freq=1260000000` — verified; normal restore: busmon back to 320000000, memlat gold back to 547000/768000 (driver adjusts min as it likes), swappiness etc restored.
- zram `comp_algorithm` cannot be changed at runtime while disksize>0 (write ignored) — kernel v3+ default lz4kd is the way.
