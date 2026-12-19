# 05 — KernelSU module `perfprof` (v1.1)

Source: `module/perfprof/` (installable zip: `perfprof-v1.1.zip`, sha256 `6efa7b42…`). Works on stock HyperOS and crDroid (script is path-tolerant: it only writes files that exist).

## Layout

```
module.prop       id=perfprof, name=creek PerfProf, version v1.0 (zip is v1.1)
post-fs-data.sh   mkdir /data/adb/perfprof{,/orig}; default mode=auto; chmod bin; symlink /data/adb/ksu/bin/perfprof -> bin/perfprof
service.sh        runs `perfprof apply` at boot, then loops every 4 s:
                   - mode=auto  -> `perfprof apply` (auto detect)
                   - effective=game (manual game mode) -> `perfprof refresh` (watchdog re-assert)
action.sh         `perfprof toggle` then status (KernelSU manager Action button)
uninstall.sh      rm -rf /data/adb/perfprof; rm /data/adb/ksu/bin/perfprof
games.txt         default game package list (editable; /data/adb/perfprof/games.txt overrides/adds)
bin/perfprof      main script (POSIX sh, run as root)
```

State:
- `/data/adb/perfprof/mode` = `auto` | `game` | `normal` (persistent user choice; default auto)
- `/data/adb/perfprof/effective` = last applied `game` | `normal`
- `/data/adb/perfprof/orig/` = one-time snapshot of original sysfs values (created on first apply; `orig/.saved` marker)

## Commands

```bash
su -c perfprof status     # mode=… effective=…
su -c perfprof game       # force game profile (persistent until changed)
su -c perfprof normal     # force normal profile
su -c perfprof auto       # auto-detect (default): game when a game package is foreground, normal otherwise; screen off -> normal
su -c perfprof toggle     # cycle auto -> game -> normal -> auto (used by Action button)
su -c perfprof apply      # run auto detection once
su -c perfprof refresh    # fast re-assert of the game locks (CPU/GPU/thermal/bus)
```
`/data/adb/ksu/bin/perfprof` symlink is created at post-fs-data so `su -c perfprof ...` works (KernelSU adds `/data/adb/ksu/bin` to su PATH).

## Auto detection

- Foreground package: `dumpsys window | sed -n 's/.*mCurrentFocus=Window{[^ ]* u[0-9]* \([^/ ]*\)\/.*/\1/p' | head -1` (regex tested on stock: returns e.g. `co.instinct.mobile`, empty on `mCurrentFocus=null`).
- Screen check: `dumpsys power | grep -q 'mWakefulness=Awake'`.
- Game list: `games.txt` in module dir (default: PUBG/CODM/Free Fire/MLBB/Minecraft/Roblox/PES/eFootball/Genshin/HSR/Wild Rift/TFT/Fortnite/Clash*/Candy Crush/…) and optional `/data/adb/perfprof/games.txt` (exact package match via `grep -qxF`).
- Polling every 4 s only in auto mode; when a manual mode is set, the loop only does `refresh` in game (4 s) and sleeps otherwise.
- Cost note: `dumpsys window` every 4 s is not free; a lighter alternative (event log `logcat -b events`) or longer interval can be used later if battery matters.

## Game profile (`perfprof game`) — what it writes

**CPU** (each `/sys/devices/system/cpu/cpufreq/policy*`):
1. `echo "cpu<policy> <cpuinfo_max_freq>" > /sys/class/thermal/thermal_message/cpu_limits` ← **required** (releases the `freq_qos` FREQ_QOS_MAX cap that mi_thermald left at 1804800/2208000; see device doc)
2. `scaling_governor = performance`, `scaling_max_freq = hwmax`, `scaling_min_freq = hwmax` (→ 1900800 / 2803200 on stock)
3. `touchboost = 1` under `/sys/module/msm_performance/parameters/` (if present)

**GPU** (`/sys/class/kgsl/kgsl-3d0`):
- `devfreq/governor = performance` (fails silently; only `msm-adreno-tz` exists)
- `min_pwrlevel=0`, `max_pwrlevel=0`, `default_pwrlevel=0`, `thermal_pwrlevel=0`
- `force_clk_on=1`, `force_bus_on=1`, `force_rail_on=1`, `bus_split=0`
- `devfreq/min_freq = devfreq/max_freq = max(available_frequencies)` (1260000000)

**Thermal**:
- `thermal_zone*/mode = disabled` (all zones that expose `mode`)
- `thermal_message/sconfig = 0`
- `stop mi_thermald`, `stop perf-hal-2-3`, `stop vendor.perf-hal-2-3/2-4`, `stop thermal-engine`, `stop vendor.thermal-engine`, `stop thermal`; `setprop vendor.perf.hal.enable 0`
- Note: `android.thermal-hal` (QTI thermal HAL) is intentionally left running (mainly reporting; stopping it via `stop` did not stick anyway).
- kernel critical thermal trips remain (safety, cannot/should not be removed).

**Memory / VM**:
- `swappiness=160`, `vfs_cache_pressure=120`, `dirty_ratio=10`, `dirty_background_ratio=5`, `dirty_expire_centisecs=500`, `dirty_writeback_centisecs=500`
- zram compressor: prefers `lz4kd` if listed in `/sys/block/zram0/comp_algorithm`, else `lz4` (runtime change is ignored while disksize>0 — kernel v3+ defaults to lz4kd anyway)

**Bus / DDR DCVS** (all exist on stock; paths under `/sys/devices/system/cpu/bus_dcvs/DDR`):
- `1b8e300.qcom,bwmon-ddr`: `min_freq = max_freq` (2092000), `sample_ms = 2`
- `soc:qcom,memlat:ddr:*`: `min_freq = max_freq` (gold/gold-compute 2092000, silver/silver-compute 1017000)
- `/sys/class/devfreq/kgsl-busmon`: `min_freq = max_freq` (1260000000)

**IO**: for `/sys/block/{sda,sdb,sdc,sdd}`: `scheduler = none`, `read_ahead_kb = 512`.

## Normal profile (`perfprof normal`)

- CPU: governor **walt** (fallback schedutil), `scaling_max_freq = cpuinfo_max_freq`, `scaling_min_freq = cpuinfo_min_freq`, `cpu_limits` = hwmax (so mi_thermald can re-apply its own caps)
- GPU: restores snapshot (`gpu.gov`, pwrlevels, force_*, devfreq min/max freq; `bus_split`)
- Thermal: restores snapshot for zone `mode` (else `enabled`), `sconfig`, `start mi_thermald`, `start perf-hal-2-3`, `start thermal-engine` etc.
- VM / IO / zram algorithm / bus values: restored from `orig/` snapshot
- Verified on device: after normal, mi_thermald re-capped freqs to 1804800 / 2592000 (stock behaviour), busmon 320000000, swappiness 100.

## Snapshot keys in `/data/adb/perfprof/orig`

`cpu.<policy>.{gov,min,max}`, `gpu.{gov,minpl,maxpl,defpl,thermal,forceclk,forcebus,forcerail,bussplit,fmin,fmax}`, `tz.<zone>`, `sconfig`, `vm.*` (swappiness, vfs_cache_pressure, dirty_ratio, dirty_background_ratio, dirty_expire_centisecs, dirty_writeback_centisecs, min_free_kbytes, watermark_scale_factor), `bus.bw.{min,sample}`, `bus.busmon.min`, `bus.memlat.<i>.min` (i = glob order of memlat nodes), `zram.alg`, `io.<dev>.{sched,ra}`.

To re-snapshot cleanly (e.g. after changing device state): `su -c 'rm -rf /data/adb/perfprof/orig'` then run `perfprof game` once while in normal state.

## Test evidence (stock kernel 5.15.194, root session, 2026-12-19)

- `perfprof game` → policy0 `gov=performance min=1900800 max=1900800`, policy4 `min=2803200 max=2803200`, `cur` = max; GPU devfreq 1260000000; zone10 `disabled`; `mi_thermald=stopped`, `perf-hal-2-3=stopped`; swappiness 160; bus bwmon/memlat/busmon forced to max.
- `perfprof normal` → governor walt/schedutil, min/max from cpuinfo, daemons restarted (`init.svc.mi_thermald=running`, `perf-hal-2-3=running`), thermal zones enabled, swappiness 100, bus restored.
- Issue found & fixed during test: without the `cpu_limits` write, `scaling_max_freq` writes return 0 but the value stays capped (1804800/2208000) — the `cpu_limits` fix is in v1.1.
- Test artifacts left on device were removed (`/data/adb/perfprof`, `/data/local/tmp/pp*`).

## Install

1. Flash kernel v5 (`docs/06-flash-and-rollback.md`), boot, confirm KernelSU manager shows `Working` (not Jailbreak mode).
2. KernelSU manager → Modules → Install from storage → `perfprof-v1.1.zip` → reboot.
3. Verify: `su -c perfprof status` → `mode=auto effective=…`; `su -c perfprof game` etc.
