# 07 — Open items, ideas, and notes for the next agent

## Must-do after unlock (in order)

1. Run the unlock at/after **2026-12-20 00:18 +07** (`docs/02-bootloader-unlock.md`) and verify `fastboot getvar unlocked` = yes.
2. Flash crDroid 13.1 and boot it (`docs/06-flash-and-rollback.md`).
3. Flash `boot-custom-kernel-v5.img` → verify boot, `uname -a` = 5.15.220-g7c82fae619f2, KernelSU `Working`, `/proc/sys/kernel/sched_bore` = 1.
4. Install `perfprof-v1.1.zip` (KernelSU Modules) → reboot → test `perfprof game/normal/auto`, check CPU/GPU/bus/thermal values.
5. `dmesg | grep creek-lut` → verify the LUT dump (rows/voltages) and whether LUT writes take effect (readback). If LUT writes don't stick → tell the user OC isn't possible (bootloader-locked LUT); if they do → test 1-step OC via cmdline (see 06) with stress testing.

## Untested / uncertainties

- **v3/v4/v5 kernels have never run on the device** (bootloader locked). The only runtime-tested code is the perfprof script (against the stock 5.15.194 kernel with root) and the stock system.
- crDroid kernel compatibility: our kernel is built from Xiaomi/YASK GKI 5.15 with Xiaomi drivers (stock vendor modules). On crDroid (Android 17, stock vendor partition) it should boot — untested. If it doesn't, options: stay on HyperOS with our kernel (DFRoot not needed; KSU integrated), or build a kernel from crDroid's own kernel source and apply the same patches (BORE/HZ/BBR/MGLRU/zram/OC LUT — note crDroid's kernel may already ship different config; patches target 5.15.y so likely apply).
- BORE + clang 24: compiled but not stress-tested; if scheduler instability appears, boot with `sched_bore=0` on cmdline (mk-boot.py) or rebuild without `CONFIG_SCHED_BORE`.
- LUT OC: register write permission from AP unknown; voltage = max stock LUT voltage; no thermal headroom beyond thermal unlock; unstable freq can hang/reboot.
- GPU governor only `msm-adreno-tz`; KGSL is a vendor module so no driver updates.
- `perfprof` auto-detect uses `dumpsys window` every 4 s; could be optimized (logcat events) if battery drain matters.
- zram comp_algorithm can't be changed at runtime without resetting zram; kernel defaults lz4kd since v3.

## Ideas / optional next steps

- Enable `CONFIG_RSEQ=y` (5.15 has HAVE_RSEQ; currently off) — small, low risk.
- Consider `CONFIG_SCHEDSTATS=n` / `CONFIG_SCHED_DEBUG=n` to trim scheduler debug overhead (small).
- Kernel cmdline temperature policy: after unlock, could add `sched_bore=1` etc. explicitly; sensor/thermal: could try writing richer values to `thermal_message` (`cpu_nolimit_temp`, `sconfig` values) — semantics not documented in source (driver just stores atomics); test cautiously.
- Optional BORE granularity patch `patches/bore-0002-constgran-vanilla-max-OPTIONAL.patch` (constant 24 ms latency / 3 ms min gran / 4 ms wakeup gran) — failed 1/3 hunks; can be manually merged if constant granularity is wanted.
- More perfprof profiles (e.g. "balanced", per-game lists) or a small WebUI/APK; charging bypass (`fcc=0` like X14 Optimizer) for gaming while plugged; thermal guard that auto-reverts at e.g. 50 °C.
- Add GApps (Android 17 arm64) if the user wants Google apps on crDroid.
- If local builds get too slow (3.7 GB RAM): move the build to GitHub Actions (the upstream `yougotme101/kernel_msm-5.15` repo already has a `builder` branch workflow with inputs: kernel source URL/branch, device `gki`, LTO `thin/full`, `buildKSU`). Replicate the local patch set in the workflow, or fork and commit the patched source.
- Build a `Image.noksu` variant (no KSU) alongside `Image.ksu` for AnyKernel3's volume-key selection (CI workflow has this option), if a non-root build is ever wanted.
- Consider `LTO=full` on a machine with more RAM for maybe small perf gain.
- Investigate whether crDroid's kernel ships newer/better KGSL or Xiaomi drivers; if so, prefer crDroid source for future kernels.

## Important file locations (original machine)

- `~/creek-kernel/src` — full patched kernel tree (git; `git diff` = all changes; `git -C src status` shows untracked KernelSU/, fs/susfs.c, include/linux/susfs*.h, `.orig` backups).
- `~/creek-kernel/clang` — toolchain.
- `~/creek-kernel/{setup-ksu-susfs.sh,mk-boot.py,perfprof/,AnyKernel3/}`; `perfprof` & `perfprof-v1.0/1.1.zip`; `AnyKernel3/Image.ksu` (v3 image inside AnyKernel3? last copied was v3; update before using AnyKernel3 zip).
- `~/creek-flash/` — ROM zip, recovery, boot images, `backup-stock/`, `unlock-creek.sh`, `flash-creek.sh`, `STATUS.md`.
- `~/creek-flash/STATUS.md` and `~/creek-kernel/README.md` have the chronological log of what was done and when (Thai/English mixed).
- Agent Drive copies: `/creek-flash/STATUS.md` saved 2026-12-18 (pre-v3); this git repo is the canonical handoff.

## Debug notes

- KernelSU jailbreak-mode root is session-scoped; after any reboot on stock you must re-run the DFRoot/KernelSU jailbreak flow (manager shows `Working [Jailbreak mode]` when live). After flashing our kernel, KSU is integrated and root is normal.
- `adb shell su` needs the Shell uid granted once in KernelSU Superuser (was done in the last session; may need re-grant after reboot if KSU state resets).
- `adb devices -l` sometimes prints model `Infinix_X6891` (property spoof from a running tweak) — ignore.
- On device, `magiskboot` from AnyKernel3 is ARM 32-bit — run it on the device, not on the host (host magiskboot would need a Linux build).
- Host `dtc` was built inside the kernel tree: `~/creek-kernel/src/out/scripts/dtc/dtc`.
