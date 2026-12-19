#!/usr/bin/env bash
# Replicate the ReSukiSU + SUSFS integration steps from the YASK builder workflow
# run from ~/creek-kernel/src
set -uo pipefail
cd "$(dirname "$0")/src"

echo "[1/6] Installing ReSukiSU (KernelSU fork)..."
rm -rf ./KernelSU ./drivers/kernelsu
curl -LSs "https://raw.githubusercontent.com/ReSukiSU/ReSukiSU/main/kernel/setup.sh" | bash -s main || { echo "KSU setup failed"; exit 1; }

echo "[2/6] Cloning susfs4ksu (gki-android13-5.15)..."
rm -rf susfs4ksu
git clone --depth=1 https://gitlab.com/simonpunk/susfs4ksu.git -b gki-android13-5.15 susfs4ksu || { echo "susfs clone failed"; exit 1; }

echo "[3/6] Fake include patch handling..."
NS_FAKE_PATCHED=0; MM_FAKE_PATCHED=0
if grep -q '^#include <trace/hooks/blk.h>$' fs/namespace.c; then
  sed -i '/^#include <trace\/hooks\/blk.h>$/d' fs/namespace.c; NS_FAKE_PATCHED=1
fi
if grep -q '^#include <trace/hooks/mm.h>$' fs/proc/task_mmu.c; then
  sed -i '/^#include <trace\/hooks\/mm.h>$/d' fs/proc/task_mmu.c; MM_FAKE_PATCHED=1
fi

echo "[4/6] Applying SUSFS kernel patch..."
SUSFS_KERNEL_PATCH="susfs4ksu/kernel_patches/50_add_susfs_in_gki-android13-5.15.patch"
patch -p1 < "$SUSFS_KERNEL_PATCH" || echo "WARN: susfs kernel patch had failures"
cp -f susfs4ksu/kernel_patches/fs/susfs.c fs/susfs.c
cp -f susfs4ksu/kernel_patches/include/linux/susfs.h include/linux/susfs.h
[ -f susfs4ksu/kernel_patches/include/linux/susfs_def.h ] && cp -f susfs4ksu/kernel_patches/include/linux/susfs_def.h include/linux/susfs_def.h
rm -rf susfs4ksu
[ -L drivers/kernelsu ] || ln -sf ../KernelSU drivers/kernelsu

echo "[5/6] Adding SUSFS configs to gki_defconfig..."
CONFIG_FILE=arch/arm64/configs/gki_defconfig
cat >> "$CONFIG_FILE" <<'EOF'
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
EOF

echo "[6/6] Restoring fake includes..."
if [ "$NS_FAKE_PATCHED" = "1" ] && ! grep -q 'trace/hooks/blk.h' fs/namespace.c; then
  grep -q '^#include "internal.h"$' fs/namespace.c && sed -i '/^#include "internal.h"$/a #include <trace/hooks/blk.h>' fs/namespace.c
fi
if [ "$MM_FAKE_PATCHED" = "1" ] && ! grep -q 'trace/hooks/mm.h' fs/proc/task_mmu.c; then
  grep -q '^#include <linux/pkeys.h>$' fs/proc/task_mmu.c && sed -i '/^#include <linux\/pkeys.h>$/a #include <trace/hooks/mm.h>' fs/proc/task_mmu.c
fi
echo "DONE"
