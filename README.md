# POCO M7 4G (creek) — custom kernel, performance module, crDroid flash kit

Working repository for modding a **POCO M7 4G / Redmi 15 4G (codename `creek`, model 25062PC34G, Qualcomm Snapdragon 685 / SM6225, Adreno 610v2)** running **HyperOS 3.0.305.0.WBOMIXM (Android 16)**.

Contains everything needed to continue the project:

- a **custom GKI kernel 5.15.220** built from `yougotme101/kernel_msm-5.15` (branch `zepharo` = YASK/ZEPHARO) with
  - ReSukiSU (KernelSU) + SUSFS v2
  - BORE scheduler 5.1.0 (burst-oriented responsiveness)
  - HZ=300, PREEMPT, TCP BBR default, MGLRU enabled, Speculative Page Faults (GKI default), zram writeback, zram lz4kd default
  - LUT-based same-voltage CPU overclock hooks (OC disabled by default, driven by kernel cmdline)
- a **KernelSU module `perfprof`** (auto game detection + manual override: CPU/GPU/DDR-bus/thermal/VM tuning, restore in normal profile)
- scripts for **bootloader unlock** (official MiUnlock API via `miunlock`), **crDroid 13.1 flash**, **boot.img repack**
- all **docs**, **patches**, and **test logs/findings** from the real device.

> ⚠️ Bootloader unlock is still pending (Xiaomi 72 h rule). Current state: **ready to unlock after 2026-12-20 00:18 +07**.

## Repository layout

```
README.md                       this file
HANDOFF.md                      short state summary + next steps (read this first)
docs/
  01-device.md                  hardware, partitions, sysfs/thermal/DCVS findings, root status
  02-bootloader-unlock.md       MiUnlock flow, error codes 20041/20036, 72 h timer
  03-kernel-build.md            source, toolchain, patches, config deltas, build recipe
  04-kernel-versions.md         what changed in v1..v5, tests done, untested items
  05-perfprof-module.md         module design, tunables, how it was tested
  06-flash-and-rollback.md      step-by-step: unlock -> crDroid -> kernel -> module -> rollback
  07-open-items.md              known gaps, ideas, next tasks for the next agent
patches/
  all-changes-vs-upstream.patch     complete diff of ~/creek-kernel/src vs zepharo HEAD
  oc-lut-qcom-cpufreq-hw.patch      only the OC/LUT patch
  config-and-build-fixes.patch      Makefile warnings, gki_defconfig, extract-cert OpenSSL 4 fix
  bore-5.1.0-linux-5.15.patch       firelzrd BORE 5.1.0 for 5.15.y (upstream file)
  bore-0002-constgran-vanilla-max-OPTIONAL.patch  optional BORE granularity tweak (NOT applied)
scripts/
  build-kernel.sh               reproducible kernel build
  setup-ksu-susfs.sh            ReSukiSU + SUSFS v2 integration (run inside kernel src)
  mk-boot.py                    set kernel cmdline inside a boot image (for kernel cmdline params)
  flash-creek.sh / unlock-creek.sh / 51-android-creek.rules / device-info.txt
module/perfprof/                full source of the KernelSU module (installable: zip it)
backup-stock-checksums/         sha256 of the dumped stock slot_a partitions (images themselves kept local)
```

## Release artifacts (GitHub Releases)

Release: https://github.com/Ashveil1/creek-m7-kernel/releases/tag/v5

Large binaries are attached to releases, not committed:

- `boot-custom-kernel-v5.img` — stock `boot_a` + v5 kernel (flash with `fastboot flash boot`)
- `boot-custom-kernel-v4.img` — v4 kernel (OC hooks, no BORE)
- `boot-custom-kernel-v3.img` — v3 kernel (HZ=300, BBR, MGLRU, zram writeback/lz4kd)
- `perfprof-v1.1.zip` — KernelSU module
- `Image-v5` — raw kernel Image (for AnyKernel3 / repacking)
- `creek-ZEPHARO-KSU-v3-25691219.zip` — AnyKernel3 flashable zip of v3

sha256 hashes of all artifacts are in `HANDOFF.md`.

## Quick start (for the next agent)

1. Read `HANDOFF.md` and `docs/07-open-items.md`.
2. Check the unlock timer: `date`; unlock allowed after **2026-12-20 00:18 +07**.
3. Follow `docs/06-flash-and-rollback.md` in order.
4. All device testing commands assume `adb`/`fastboot` on Linux; root via KernelSU (`su -c`).

## Credits / licenses

- Kernel source: [yougotme101/kernel_msm-5.15](https://github.com/yougotme101/kernel_msm-5.15) (branch `zepharo`), GPL-2.0; based on Qualcomm msm-5.15 + Xiaomi drivers + YASK/ZEPHARO work (belowzeroiq, topnotchfreaks and contributors).
- BORE scheduler: [firelzrd/bore-scheduler](https://github.com/firelzrd/bore-scheduler) (GPL-2.0).
- KernelSU fork: [ReSukiSU](https://github.com/ReSukiSU/ReSukiSU) (GPL-2.0); SUSFS patches: simonpunk/susfs4ksu.
- AnyKernel3: osm0sis / topnotchfreaks.
- Modifications in this repo: GPL-2.0 (kernel patches) / MIT (scripts, docs, module).
