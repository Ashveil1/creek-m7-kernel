# 01 — Device, partitions, sysfs findings

## Hardware / software (verified via adb, 2026-12-18)

| item | value |
|---|---|
| Model / codename | POCO M7 4G (25062PC34G), product `creek_p_global`, device `creek` |
| SoC | Qualcomm Snapdragon 685 (SM6225), 8 cores |
| CPU clusters | `policy0` = 4× Cortex-A53 (little), cpufreq 300 MHz – **1,900,800 kHz**; `policy4` = 4× Cortex-A73 (big), 300 MHz – **2,803,200 kHz** |
| CPU governors available | `performance schedutil walt ondemand conservative powersave userspace` (Xiaomi stock default = `walt`) |
| GPU | Adreno 610v2 (`kgsl-3d0`, `gpu_model=Adreno610v2`), frequencies 320 → **1260 MHz**, devfreq governor only `msm-adreno-tz` |
| RAM / zram | 8 GB RAM; zram0 = 6 GiB (default on stock), algorithms `lzo lzo-rle lz4 zstd` |
| OS | HyperOS OS3.0.305.0.WBOMIXM / Android 16 (SDK 36) / build BP2A.250605.031.A3 |
| Security patch | 2026-09-01; kernel 5.15.194-android13-8-00019-gf4321180a397-ab15212794 (#1 SMP PREEMPT Wed Apr 15 01:39 UTC 2026) |
| Bootloader | locked (`ro.boot.flash.locked=1`, vbmeta device_state locked, verified boot green); slot `_a` (virtual A/B) |
| SIM | Thai SIM slot 1 loaded |

Misc props seen: `ro.fota.oem=Xiaomi`; adb serial `8c788fb1`.

## Partition layout (`/dev/block/by-name`, slot _a)

| partition | node | size | content (from magiskboot unpack) |
|---|---|---|---|
| `boot_a` | sde11 | 96 MiB (100,663,296 B) | **Android boot header v4, kernel 47,577,600 B raw, NO ramdisk, cmdline empty** |
| `init_boot_a` | sde22 | 8 MiB | ramdisk (lz4_legacy) 2,031,370 B (generic init ramdisk) |
| `vendor_boot_a` | sde24 | 96 MiB | header v4, vendor ramdisk 11,294,603 B (lz4_legacy) + dtb 5,816,718 B, cmdline includes `bootconfig` |
| `dtbo_a` | sde17 | 24 MiB | device tree overlays |
| `recovery_a` | sde23 | 100 MiB | stock recovery |
| `vbmeta_a` / `vbmeta_system_a` | sde16 / sda7 | 64 KiB | AVB metadata |
| `super` | sda19 | ~ | dynamic partitions (system/vendor/product/…), Android 16 |

**Consequence:** replacing the kernel = replacing the kernel blob inside `boot` only. `vendor_boot` / `init_boot` ramdisks are untouched. `magiskboot` (ARM binary from AnyKernel3 tools) was used **on the device** (with root) to unpack/repack `boot_a.img`; the host has only the ARM magiskboot binary.

DTB lives inside `vendor_boot_a.img` (12+ dtbs, FDT magics found at offsets ~11.3 MB onwards). Extracting a dtb + `dtc` (built at `src/out/scripts/dtc/dtc`) shows:

```
qcom,cpufreq-hw {
    reg = <0xf521000 0x1000 0xf523000 0x1000>;   // freq-domain0 (little), freq-domain1 (big)
    reg-names = "freq-domain0", "freq-domain1";
    qcom,max-lut-entries = <12>;
};
```

There is **no OPP table for CPUs in DT** (only sdhc OPPs). See `docs/04-kernel-versions.md` for the hardware LUT mechanism.

## Stock backup (taken with root)

`~/creek-flash/backup-stock/` (339 MB) — slot `_a` dumps: `boot_a.img`, `init_boot_a.img`, `vendor_boot_a.img`, `dtbo_a.img`, `vbmeta_a.img`, `vbmeta_system_a.img`, `recovery_a.img` + `SHA256SUMS.txt` (checksums copied into `backup-stock-checksums/` in this repo).

Dump method (root): `dd if=/dev/block/by-name/<part> of=/data/local/tmp/bk/<part>.img bs=1M`, then `adb pull`.

## Root on stock

A KernelSU LKM session ("Jailbreak mode") is available after running the exploit chain (DFRoot app `df.root` v4.7 + KernelSU manager `me.weishu.kernelsu` v3.3.1, installed):
- Manager screen: `LKM`, `Working [Jailbreak mode]`, version 32680-5, SELinux Enforcing, 10 superuser entries, kernel 5.15.194.
- `/proc/modules` contains `kernelsu`.
- `adb shell su -c id` → `uid=0(root) ... context=u:r:ksu:s0` (the Shell uid 2000 needed to be granted in the KernelSU Superuser list once, then `/system/bin/su` existed).
- Root is **session-scoped**: lost on reboot; re-run the jailbreak chain after each boot until our own kernel (with built-in KSU) is flashed.

## Thermal stack (stock)

- `/vendor/bin/mi_thermald` (init service `mi_thermald`, started `on boot` in `/vendor/etc/init/init.mi_thermald.rc`).
- `/vendor/bin/hw/android.hardware.thermal@2.0-service.qti-v2` (init service `android.thermal-hal`).
- `/vendor/bin/hw/vendor.qti.hardware.perf-hal-service` (init service **`perf-hal-2-3`**).
- `/vendor/bin/hw/android.hardware.power-service` (power HAL).
- `thermal-engine` service is **commented out** in `/vendor/etc/init/init_thermal-engine-v2.rc`; `/vendor/etc/thermal-engine.conf` is empty.
- `/vendor/etc/thermal-map.conf` is binary/encrypted (not editable); `/vendor/etc/thermald-devices.conf` is a device list, not limits.
- MIUI services: `miui.powerkeeper.PerfEngService`, `miuiboosterservice`, `perfshielder`, `smartpower`, `thermalqos` (HyperOS only).

### Xiaomi `thermal_message` sysfs (`/sys/class/thermal/thermal_message/`)

Implemented in `drivers/thermal/mi_thermal_interface.c` (in the kernel tree). Files (root-only access from shell uid):
`ambient_sensor* board_sensor* balance_mode boost cpu_limits cpu_nolimit_temp flash_state market_download_limit modem_level modem_limit modem_rate poor_modem_limit power/ screen_state sconfig subsystem temp_state thermal_max_brightness uevent wifi_limit`

Semantics found in the source:
- `sconfig` (int, default 0) = thermal profile index (stored in an atomic; read by mi_thermald).
- `temp_state` (int, 0) — atomic thermal state set by daemon.
- `boost` (string) — free-form buffer.
- **`cpu_limits`** — write format `"cpu<N> <freq_khz>"` (e.g. `cpu0 1900800`, `cpu4 2803200`). It sets a `freq_qos` `FREQ_QOS_MAX` request for that policy to the highest LUT frequency ≤ requested. **This is what caps `scaling_max_freq` on stock** (mi_thermald had set 1804800 / 2208000). Writing `cpu0 1900800` / `cpu4 2803200` releases the cap.
- `cpu_nolimit_temp` (int, 0) — read by daemon (threshold semantics undocumented).

### Kernel thermal zones
28 zones (`thermal_zone*`), e.g. `mapss` (SoC), `cpuss-0..`, `gpu`, `quiet-therm`, `vbat`; modes `enabled` (writable `disabled`). 45 cooling devices (`cpufreq-cpu0` max=6, `cpufreq-cpu4` max=8, `pause-cpu4..7`, etc.). `rpm-smd-cdev`, `battery`, `panel0-backlight` were active on stock.

## Frequency table / LUT (critical finding)

`drivers/cpufreq/qcom-cpufreq-hw.c` with `qcom_soc_data` (not EPSS):
- `reg_freq_lut = 0x110`, `reg_volt_lut = 0x114`, `lut_row_size = 32`, `reg_perf_state = 0x920`, `reg_enable = 0`.
- LUT layout per row (u32): freq_lut: `LUT_SRC` bits[31:30], `LUT_CORE_COUNT` bits[18:16], `LUT_L_VAL` bits[7:0]; volt_lut: `LUT_VOLT` bits[11:0].
- freq = `xo_rate * lval / 1000` kHz (xo = 19.2 MHz → **19200 kHz × lval**), or if src==0 `cpu_hw_rate/1000` (fixed alternate).
- 12 rows per domain. **Little dom0 uses 7 rows, big dom1 uses 9 rows** → spare rows available. Observed lvals match: little 15(300M? via src0) 36,49,62,79,94,99; big 42,55,70,92,115,125,135,146.
- Driver stops reading when two consecutive rows give the same freq (so zero rows terminate the table).

## GPU (kgsl) sysfs — `/sys/class/kgsl/kgsl-3d0/`

`devfreq/governor` = `msm-adreno-tz` (**only** available governor), `devfreq/{min,max}_freq` 320000000..1260000000,
`min_pwrlevel`, `max_pwrlevel` (0 = fastest), `default_pwrlevel` (=6), `thermal_pwrlevel` (0 = no thermal cap),
`force_clk_on`, `force_bus_on`, `force_rail_on`, `bus_split` (1),
`gpu_available_frequencies`: 1260000000 1114800000 1025000000 785000000 600000000 465000000 320000000.

## Bus / DDR DCVS (vendor qcom dcvs, sysfs visible)

- `/sys/devices/system/cpu/bus_dcvs/DDR/1b8e300.qcom,bwmon-ddr/` (DDR bandwidth monitor devfreq):
  `min_freq`=768000, `max_freq`=2092000, `cur_freq`=2092000, `sample_ms`=4, `up_scale`, `down_count`, `down_thres`, `hyst_*`, `guard_band_mbps`, `mbps_zones`, etc.
- `/sys/devices/system/cpu/bus_dcvs/DDR/soc:qcom,memlat:ddr:{gold,gold-compute,silver,silver-compute}/`:
  each has `min_freq`/`max_freq`/`freq_map`/`ipm_ceil`/`spm_*`/…; max = 2092000 (gold) / 1017000 (silver), min = 768000/547000.
- `/sys/class/devfreq/kgsl-busmon` (governor `gpubw_mon`, min 320000000, max 1260000000) — GPU bus bandwidth vote devfreq.
- `/sys/kernel/msm_performance/parameters/{cpu_min_freq,cpu_max_freq}` (per-CPU min/max QoS from perf HAL; 0 / 2147483647 on stock).

## perf / misc notices

- `dmesg` readable as root; logcat accessible.
- `perf-hal-2-3` absence causes harmless `ANDR-PERF-CLIENT-SYS: Perf HAL Service 2.2 is not available` messages in logcat.
- `dumpsys window | grep mCurrentFocus` → parseable e.g. `mCurrentFocus=Window{4e10849 u0 co.instinct.mobile/co.instinct.mobile.MainActivity}` (used by perfprof auto-detect; regex tested).
- `input tap` via adb is blocked on this HyperOS by `SecurityException INJECT_EVENTS` (uiautomator dump works, taps do not).
