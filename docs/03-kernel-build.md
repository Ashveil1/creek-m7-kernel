# 03 — Kernel build (source, toolchain, patches, config)

## Upstream

- Source: [`yougotme101/kernel_msm-5.15`](https://github.com/yougotme101/kernel_msm-5.15), branch **`zepharo`** (shallow clone `--depth 1`), ~1.5 GB (msm-5.15 + Xiaomi drivers = YASK/ZEPHARO family for topaz/tapas/sapphire/sapphiren/xun/**creek**).
  - `Makefile`: `VERSION=5 PATCHLEVEL=15 SUBLEVEL=220`
  - defconfig used: `arch/arm64/configs/gki_defconfig` (no per-device creek defconfig; device handled by in-tree Xiaomi drivers + AnyKernel3).
- Toolchain: **greenforce_clang** release 20261107 (`gf-clang-24.0.0-20261107.tar.gz`, 45 MB) — Cirrus clang 24.0.0 — unpacked to `~/creek-kernel/clang` (add `clang/bin` to PATH).
- AnyKernel3: [`topnotchfreaks/AnyKernel3`](https://github.com/topnotchfreaks/AnyKernel3) master (`device.name6=creek`, `block=boot`, `supported.versions=13-17`). Its `tools/magiskboot` is an **ARM 32-bit** static binary (run on device).
- Host: Arch-ish Linux, 8 cores, **3.7 GB RAM** + 9.5 GB swap (2 GB swapfile + 7.3 GB zram). Build with `-j6`, `LTO=thin`, takes ~25–40 min (LTO vmlinux + pahole/BTF stages are the slow/swap-heavy parts; peak memory nearly maxes the machine).

## Build steps (what was actually done)

```bash
mkdir -p ~/creek-kernel && cd ~/creek-kernel
git clone --depth 1 -b zepharo https://github.com/yougotme101/kernel_msm-5.15 src
mkdir clang && tar -xf gf-clang.tar.gz -C clang

cd src
# 1) KSU + SUSFS integration (script in scripts/setup-ksu-susfs.sh)
#    - curl -LSs https://raw.githubusercontent.com/ReSukiSU/ReSukiSU/main/kernel/setup.sh | bash -s main
#      -> clones KernelSU/, symlink drivers/kernelsu -> ../KernelSU/kernel, modifies drivers/Makefile+Kconfig
#    - git clone --depth=1 https://gitlab.com/simonpunk/susfs4ksu.git -b gki-android13-5.15 susfs4ksu
#    - patch -p1 < susfs4ksu/kernel_patches/50_add_susfs_in_gki-android13-5.15.patch
#      (2 hunks fail because of the CI "fake include" dance; fixed manually, see below)
#    - copy fs/susfs.c, include/linux/susfs.h, include/linux/susfs_def.h
#    - append CONFIG_KSU_SUSFS* block to gki_defconfig
# 2) apply BORE 5.1.0 for 5.15 (patches/bore-5.1.0-linux-5.15.patch) + fix C99 error in update_burst_score()
# 3) apply OC LUT patch (patches/oc-lut-qcom-cpufreq-hw.patch)
# 4) config/Makefile/extract-cert fixes (patches/config-and-build-fixes.patch)
# 5) build via scripts/build-kernel.sh
```

### Makefile warning suppressions appended (clang 24)

```
KBUILD_CFLAGS += -Wno-default-const-init-unsafe
KBUILD_CFLAGS += -Wno-uninitialized-const-pointer
KBUILD_CFLAGS += -Wno-implicit-function-declaration
KBUILD_CFLAGS += -Wno-sometimes-uninitialized
```

### gki_defconfig deltas (cumulative across v1..v5)

```
# LTO thin (gki_defconfig had LTO_CLANG_FULL=y)
CONFIG_LTO_CLANG=y
# CONFIG_LTO_CLANG_FULL is not set
CONFIG_LTO_CLANG_THIN=y
CONFIG_THINLTO=y
# module mounting / KSU
CONFIG_KALLSYMS=y
CONFIG_TMPFS_XATTR=y
CONFIG_TMPFS_POSIX_ACL=y
CONFIG_OVERLAY_FS=y
# optimization / tick
CONFIG_CC_OPTIMIZE_FOR_PERFORMANCE=y   (O3 is NOT available on arm64 in 5.15)
# CONFIG_CC_OPTIMIZE_FOR_SIZE is not set
CONFIG_NO_HZ_IDLE=y
CONFIG_HZ=300
CONFIG_HZ_300=y
# networking
CONFIG_TCP_CONG_ADVANCED=y
CONFIG_TCP_CONG_BBR=y
CONFIG_DEFAULT_BBR=y            # sets CONFIG_DEFAULT_TCP_CONG="bbr"
# zram / memory
CONFIG_ZRAM_DEF_COMP_LZ4KD=y    # CONFIG_ZRAM_DEF_COMP="lz4kd"
CONFIG_ZRAM_WRITEBACK=y
CONFIG_LRU_GEN_ENABLED=y        # MGLRU on by default (LRU_GEN was already =y in GKI)
# scheduler
CONFIG_SCHED_BORE=y
# SUSFS block
CONFIG_KSU_SUSFS=y
CONFIG_KSU_SUSFS_SUS_PATH=y
CONFIG_KSU_SUSFS_SUS_MOUNT=y
CONFIG_KSU_SUSFS_SUS_KSTAT=y
CONFIG_KSU_SUSFS_SPOOF_UNAME=y
CONFIG_KSU_SUSFS_ENABLE_LOG=y
CONFIG_KSU_SUSFS_HIDE_KSU_SUSFS_SYMBOLS=y
CONFIG_KSU_SUSFS_SPOOF_CMDLINE_OR_BOOTCONFIG=y
CONFIG_KSU_SUSFS_OPEN_REDIRECT=y
CONFIG_KSU_SUSFS_SUS_MAP=y
```

Already present in GKI config (no change needed): `CONFIG_PREEMPT=y`, `CONFIG_KSU=y` (ReSukiSU), `CONFIG_KSU_MULTI_MANAGER_SUPPORT=y`, `CONFIG_SPECULATIVE_PAGE_FAULT=y`, `CONFIG_LRU_GEN=y`, `CONFIG_KPROBES=y`, `CONFIG_DEBUG_INFO_BTF=y`, `CONFIG_ZRAM=y`, `CONFIG_CRYPTO_LZ4KD=y`, `CONFIG_CRYPTO_ZSTD=y`, `CONFIG_RSEQ` is **not set** (`HAVE_RSEQ=y`).

### After every `make gki_defconfig` (IMPORTANT)

`gki_defconfig` re-enables `CONFIG_MODULE_SIG=y`; with host OpenSSL 4.1 (ENGINE API removed) `scripts/extract-cert.c` fails to link. Fix (already applied):
- `scripts/extract-cert.c` line ~124: `#ifdef OPENSSL_IS_BORINGSSL` → `#if 1 /* OpenSSL 4 removed ENGINE API */`
- and/or disable module signing in out/.config:
  ```bash
  ./scripts/config --file out/.config -d MODULE_SIG -d MODULE_SIG_ALL -d MODULE_SIG_PROTECT
  make O=out ARCH=arm64 LLVM=1 CC=clang olddefconfig
  ```
  (`scripts/build-kernel.sh` does this automatically.)

## BORE patch notes

- Source file: `patches/bore-5.1.0-linux-5.15.patch` (from firelzrd/bore-scheduler `patches/legacy/linux-5.15-bore/0001-linux5.15.y-bore5.1.0.patch`, commit 1921b881…). Applies with fuzz/offsets to 5.15.220.
- Post-apply fix required (in `all-changes-vs-upstream.patch`): `update_burst_score()` had declarations after statements (`u8 prev_prio = ...` after code) → `-Werror -Wdeclaration-after-statement` fails with clang 24; declarations moved to the top.
- `0002-constgran-vanilla-max.patch` (optional constant latency 24 ms / min granularity 3 ms / wakeup granularity 4 ms) is **not applied** (it failed 1/3 hunks against 5.15.220). Could be reworked manually if constant granularity is wanted.
- Resulting sysctls under `/proc/sys/kernel/`: `sched_bore`, `sched_burst_smoothness_long/short`, `sched_burst_fork_atavistic`, `sched_burst_penalty_offset/scale`, `sched_burst_cache_lifetime`. Default `sched_bore=1`.

## SUSFS "fake include" details

The workflow removed `#include <trace/hooks/blk.h>` from `fs/namespace.c` and `#include <trace/hooks/mm.h>` from `fs/proc/task_mmu.c` before patching and restored them after; that made 2 patch hunks fail (the hunk that also adds the `susfs_def.h` include + externs). Fixed states in tree:
- `fs/namespace.c`: after `#include <linux/mnt_idmapping.h>` → `#ifdef CONFIG_KSU_SUSFS #include <linux/susfs_def.h> #endif`; after `#include <trace/hooks/blk.h>` → `#ifdef CONFIG_KSU_SUSFS_SUS_MOUNT extern bool susfs_is_current_ksu_domain(void); extern struct static_key_true susfs_is_sdcard_android_data_not_decrypted; #define CL_COPY_MNT_NS BIT(25) #endif`
- `fs/proc/task_mmu.c`: after `#include <linux/pkeys.h>` → `#include <trace/hooks/mm.h>` + `#if defined(CONFIG_KSU_SUSFS_SUS_KSTAT) || defined(CONFIG_KSU_SUSFS_SUS_MAP) || defined(CONFIG_KSU_SUSFS_OPEN_REDIRECT) #include <linux/susfs_def.h> #endif`

## Build command

```bash
cd ~/creek-kernel/src
export PATH=$HOME/creek-kernel/clang/bin:$PATH
ARGS="ARCH=arm64 LLVM=1 LTO=thin CLANG_TRIPLE=aarch64-linux-gnu- CROSS_COMPILE=aarch64-linux-gnu- AR=llvm-ar CC=clang"
make -j6 O=out $ARGS gki_defconfig
./scripts/config --file out/.config -d MODULE_SIG -d MODULE_SIG_ALL -d MODULE_SIG_PROTECT
make O=out ARCH=arm64 LLVM=1 CC=clang olddefconfig
make -j6 O=out $ARGS Image         # -> out/arch/arm64/boot/Image (~40.6 MB)
```
or `scripts/build-kernel.sh`.

Build logs: `~/creek-kernel/build.log` (v1), `build-v2.log`, `build-v3.log`, `build-v4.log`, `build-v5.log`.

## Repacking into a flashable boot image

Stock `boot_a.img` header v4: kernel raw at page 1 (offset 4096); **cmdline at offset 44 (1536 bytes), empty on stock**.

On device (magiskboot is ARM):
```bash
adb push Image /data/local/tmp/Image.v5
adb push AnyKernel3/tools/magiskboot /data/local/tmp/mb
adb push backup-stock/boot_a.img /data/local/tmp/boot_a.img
adb shell su -c '
  cd /data/local/tmp && rm -rf rp && mkdir rp && cd rp
  cp ../boot_a.img boot.img && ../mb unpack boot.img >/dev/null
  cp ../Image.v5 kernel && ../mb repack boot.img boot-v5.img
  cp boot-v5.img /data/local/tmp/boot-v5.img'
adb pull /data/local/tmp/boot-v5.img ~/creek-flash/boot-custom-kernel-v5.img
```
Kernel cmdline (used for OC module params) can then be set on the host without rebuilding:
```bash
python3 ~/creek-kernel/mk-boot.py in.img out.img "qcom_cpufreq_hw.creek_oc_little=1920000,1939200 qcom_cpufreq_hw.creek_oc_big=2822400"
```

## Patches in this repo

| file | content |
|---|---|
| `patches/all-changes-vs-upstream.patch` | complete `git diff` of `~/creek-kernel/src` vs upstream `zepharo` HEAD (SUSFS, ReSukiSU wiring, BORE (+fix), OC LUT, HZ/BBR/MGLRU/zram config, Makefile warnings, extract-cert fix) — 40 files, +3306/−21 |
| `patches/oc-lut-qcom-cpufreq-hw.patch` | only `drivers/cpufreq/qcom-cpufreq-hw.c` OC/LUT extension |
| `patches/config-and-build-fixes.patch` | `Makefile`, `arch/arm64/configs/gki_defconfig`, `scripts/extract-cert.c` |
| `patches/bore-5.1.0-linux-5.15.patch` | upstream BORE patch file |
| `patches/bore-0002-constgran-vanilla-max-OPTIONAL.patch` | optional BORE granularity override (not applied) |

Untracked files that are part of the source state but not in `git diff` (fetched by `setup-ksu-susfs.sh` / copied by SUSFS step): `KernelSU/` (ReSukiSU clone, ~98 MB), `drivers/kernelsu -> ../KernelSU/kernel` symlink, `fs/susfs.c`, `include/linux/susfs.h`, `include/linux/susfs_def.h`.
