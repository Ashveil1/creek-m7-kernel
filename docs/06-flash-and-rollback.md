# 06 — Flash plan, OC test, rollback

Everything below happens **after** the unlock timer (see `docs/02-bootloader-unlock.md`).

## Pre-flight (before unlock time)

- [ ] Battery charged (phone was ~21–41 % during setup; charge to >60 %).
- [ ] Back up personal data (unlock wipes everything).
- [ ] Delete Google accounts on the phone (prevents FRP prompts at setup) — ~20 accounts were present; make sure you know credentials of at least one previously-synced account just in case.
- [ ] Do NOT log out of the Xiaomi account / do NOT re-add account & device (would restart the 72 h timer).
- [ ] Verify files still present & hashes match `HANDOFF.md`:
  - `~/creek-flash/crDroidAndroid-17.0-20261129-creek-v13.1.zip`
  - `~/creek-flash/recovery.img` (crDroid official recovery, 104,857,600 B)
  - `~/creek-flash/boot-custom-kernel-v5.img`
  - `~/creek-kernel/perfprof-v1.1.zip`
  - `~/creek-flash/backup-stock/*.img`
- [ ] `fastboot getvar unlocked` currently `no`; `adb devices` shows `8c788fb1`.

## Step 1 — Unlock bootloader

```bash
adb reboot bootloader          # or Vol- + Power
fastboot devices               # 8c788fb1 fastboot
cd ~/creek-flash && ./unlock-creek.sh
# Enter for "already logged in", Enter for dataCenterZone (Singapore), Enter to confirm wipe
fastboot getvar unlocked       # expect: unlocked: yes
```
Notes: MiUnlock CLI runs inside a tmux session if you want to drive it non-interactively (`tmux send-keys -t <sess> Enter`). Error 20036 again → read remaining hours and wait. After unlock the phone will factory-reset and reboot (may take a while; a "bootloader unlocked" warning screen is normal).

## Step 2 — Flash crDroid 13.1 (Android 17)

Official instructions for creek (crdroid.net/creek/13/install, first-time clean flash):
1. `adb reboot bootloader` → `fastboot flash recovery ~/creek-flash/recovery.img` (device is VAB; if needed `fastboot flash recovery_a`).
2. `fastboot reboot recovery` (or boot recovery via the fastboot menu: Vol+ / Power → Recovery).
3. In crDroid recovery: **Apply update → Apply from ADB**.
4. On PC: `adb sideload ~/creek-flash/crDroidAndroid-17.0-20261129-creek-v13.1.zip` (official signed zip, the crDroid recovery verifies signatures).
5. Back to main menu → **Format Data** → type `yes` → wait.
6. **Reboot system** → wait for first boot (takes several minutes). Skip GApps unless wanted (crDroid 13 vanilla; Android 17 ARM64 GApps optional via sideload in recovery).
7. Setup the phone enough to enable Developer options + USB debugging (needed for next steps). Do not need Google accounts.

## Step 3 — Flash the custom kernel (v5)

`boot-custom-kernel-v5.img` = stock `boot_a.img` repacked with the v5 `Image` (only the kernel blob differs, cmdline empty, ramdisk not in boot).

```bash
adb reboot bootloader
fastboot flash boot ~/creek-flash/boot-custom-kernel-v5.img     # slot _a active -> boot_a
fastboot reboot
```
Expected: device boots crDroid with kernel `5.15.220-g7c82fae619f2` and KernelSU integrated.

If crDroid tries to boot-loop: boot the flashed slot is not A/B switched by fastboot flash boot? (device is VAB with slot _a active after unlock) → roll back with stock boot (`fastboot flash boot ~/creek-flash/backup-stock/boot_a.img`) — note stock boot won't boot crDroid; to roll back crDroid's own kernel you must have saved crDroid's boot before flashing (see below).

**Recommended first**: after crDroid boots, get root? (crDroid without KSU has no root) — so save crDroid's boot **before** flashing v5 by reading `boot_a` with DFRoot root is unlikely; alternative: reflash crDroid recovery + sideload crDroid zip again to restore crDroid's own boot if needed (the ROM zip contains payload with boot). Actually crDroid OTA payload includes `boot`? (payload.bin of crDroid contains boot partition images). If a rollback of crDroid boot is needed: `fastboot flash recovery recovery.img` → boot recovery → sideload crDroid zip? (sideload applies full OTA — boot included) — check payload content if needed (payload-dumper-go).

After first boot with our kernel:
```bash
adb shell su -c 'uname -a; getprop ro.kernel.version'     # expect 5.15.220-g7c82fae619f2
adb shell su -c 'cat /proc/sys/kernel/sched_bore'          # 1 (BORE scheduler active)
adb shell su -c 'dmesg | grep -E "creek-lut|BORE" | head -30'
```
KernelSU manager should show `Working` (integrated) — install `perfprof-v1.1.zip` via Modules → Install from storage → reboot → `su -c perfprof status`.

## Step 4 — Optional: same-voltage OC (v4+ feature)

1. After boot, inspect the LUT dump (printed at cpufreq probe):
   ```bash
   adb shell su -c 'dmesg | grep creek-lut'
   ```
   Each domain prints rows 0..11 with `freq_lut`, `src`, `lval`, `cc`, `volt_lut`, `volt`. `last_valid`/`last_freq`/`max_volt`/`first_free` summary line too.
2. Level 1 test (1 extra step little, 1 big):
   ```bash
   cd ~/creek-kernel
   python3 mk-boot.py ~/creek-flash/boot-custom-kernel-v5.img ~/creek-flash/boot-oc-test.img \
     "qcom_cpufreq_hw.creek_oc_little=1920000 qcom_cpufreq_hw.creek_oc_big=2822400"
   adb reboot bootloader && fastboot flash boot ~/creek-flash/boot-oc-test.img && fastboot reboot
   ```
3. Verify: `dmesg | grep creek-lut` shows `row07 <- 1920000 kHz (lval=100 volt=NNNN) wrote=… readback=…`. If readback differs → LUT registers are locked by bootloader (OC not possible; revert boot to non-OC v5).
   If readback matches: `cat /sys/devices/system/cpu/cpufreq/policy0/scaling_available_frequencies` should now include 1920000; `cat /sys/devices/system/cpu/cpufreq/policy4/scaling_available_frequencies` include 2822400.
4. Stress test (game mode, run a heavy game or CPU burner for 10+ min, watch `dmesg` for `watchdog`/`SError`/`BUG`, random reboots = unstable). If unstable reduce to only big or none.
5. More steps: little `1920000,1939200,1958400,1968800…` — valid values are multiples of 19200 kHz (lval = freq/19200, lval ≤ 255): 1.9200, 1.9392, 1.9584, 1.9776, 1.9968, 2.0160 GHz (max 5 rows); big: 2.8224, 2.8416, 2.8608 GHz (max 3 rows). The kernel enforces `> last_freq`, multiple of 19200, lval ≤ 255.
6. Voltage used = **max stock LUT voltage** copied from stock rows; no voltage bump. So stability at higher clocks is silicon-dependent; the max stock voltage is capped by the stock LUT (the highest `volt` value seen in dump).

## Step 5 — perfprof tune check

```bash
adb shell su -c 'perfprof status'
adb shell su -c 'perfprof game'
adb shell su -c 'for p in /sys/devices/system/cpu/cpufreq/policy*; do echo $p $(cat $p/scaling_governor) $(cat $p/scaling_min_freq) $(cat $p/scaling_max_freq); done'
adb shell su -c 'perfprof normal'
```
- If `perfprof game` gets stuck when switching from game to normal: check `/data/adb/perfprof/orig` snapshot exists and values are sane.
- `thermal_message/cpu_limits` write is essential (see `docs/05-perfprof-module.md`).

## Rollback / recovery

| failure | action |
|---|---|
| kernel boot-loops on HyperOS stock | `fastboot flash boot ~/creek-flash/backup-stock/boot_a.img` |
| kernel boot-loops on crDroid | same trick needs crDroid boot: re-sideload crDroid zip via crDroid recovery (replaces boot), or extract `boot` from crDroid payload.bin |
| crDroid install fails / want stock again | flash full stock HyperOS fastboot ROM (keep `backup-stock/` for boot/vendor_boot/init_boot/dtbo/vbmeta) |
| bad OC cmdline | reflash `boot-custom-kernel-v5.img` (cmdline empty) |
| perfprof misbehaves | KernelSU manager → disable/remove module, or `su -c 'rm -rf /data/adb/modules/perfprof /data/adb/perfprof'` then reboot |

Backup files (slot `_a`): `boot_a.img`, `init_boot_a.img`, `vendor_boot_a.img`, `dtbo_a.img`, `vbmeta_a.img`, `vbmeta_system_a.img`, `recovery_a.img` in `~/creek-flash/backup-stock/` (hashes in `HANDOFF.md` / `backup-stock-checksums/SHA256SUMS.txt`). Slot `_b` is untouched stock as an additional safety net.

## Useful commands

```bash
fastboot getvar current-slot         # expect a
fastboot getvar unlocked             # expect yes after unlock
adb shell su -c 'uname -a'
adb shell su -c 'dmesg | grep creek-lut'
adb shell su -c 'cat /proc/sys/kernel/sched_bore'
adb shell su -c 'perfprof status'
```
