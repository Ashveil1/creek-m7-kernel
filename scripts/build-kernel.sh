#!/usr/bin/env bash
# Reproducible build for the creek (POCO M7 4G) kernel:
#   ZEPHARO/YASK 5.15.220 + ReSukiSU (KernelSU fork) + SUSFS v2 + BORE scheduler
#   + HZ=300 + BBR + MGLRU + zram writeback/lz4kd + OC LUT hooks
#
# Expected layout (defaults):
#   ~/creek-kernel/src      <- git clone -b zepharo https://github.com/yougotme101/kernel_msm-5.15
#   ~/creek-kernel/clang    <- greenforce_clang release (Cirrus clang 24.0.0)
#
# Usage: scripts/build-kernel.sh [src_dir] [clang_dir]
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SRC="${1:-$HOME/creek-kernel/src}"
CLANG="${2:-$HOME/creek-kernel/clang}"
JOBS="${JOBS:-$(nproc)}"
export PATH="$CLANG/bin:$PATH"

ARGS=(ARCH=arm64 LLVM=1 LTO=thin CLANG_TRIPLE=aarch64-linux-gnu- CROSS_COMPILE=aarch64-linux-gnu- AR=llvm-ar CC=clang)

cd "$SRC"
# fresh config from defconfig (sets CONFIG_MODULE_SIG=y again, disable it because host OpenSSL 4 removed ENGINE API)
make -j"$JOBS" O=out "${ARGS[@]}" gki_defconfig
./scripts/config --file out/.config -d MODULE_SIG -d MODULE_SIG_ALL -d MODULE_SIG_PROTECT
make O=out "${ARGS[@]}" olddefconfig

make -j"$JOBS" O=out "${ARGS[@]}" Image
ls -la out/arch/arm64/boot/Image
strings out/vmlinux | grep -m1 'Linux version 5.15'
sha256sum out/arch/arm64/boot/Image
echo "Done. Repack into boot.img with magiskboot (see docs/06-flash-and-rollback.md)."
