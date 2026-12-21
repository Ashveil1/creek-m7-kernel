#!/bin/bash
# CI build: creek 5.15.227 (kusonekoworld-max base) + BORE 5.1.0
# Expects ./micode (kernel source) and ./tc (clang-r450784e) in $PWD
set -euo pipefail
ROOT=${ROOT:-$PWD}
SRC=$ROOT/micode
TC=$ROOT/tc/bin
OUT=$ROOT/out
J=${JOBS:-$(nproc)}
TV=(CC="$TC/clang" LD="$TC/ld.lld" AR="$TC/llvm-ar" NM="$TC/llvm-nm"
    OBJCOPY="$TC/llvm-objcopy" OBJDUMP="$TC/llvm-objdump" STRIP="$TC/llvm-strip"
    READELF="$TC/llvm-readelf" LLVM_IAS=1 ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu-)
cd "$SRC"
mkdir -p "$OUT"
echo "== configure (stock GKI config from device /proc/config.gz)"
cp "$ROOT/config/creek-5.15.194-gki.config" "$OUT/.config"
scripts/config --file "$OUT/.config" -d WERROR
scripts/config --file "$OUT/.config" -d TRIM_UNUSED_KSYMS
scripts/config --file "$OUT/.config" -m ARM_QCOM_CPUFREQ_HW
make O="$OUT" "${TV[@]}" olddefconfig >/dev/null
echo "== gates"
grep -q '^CONFIG_CC_IS_CLANG=y' "$OUT/.config"    || { echo FAIL gcc; exit 9; }
grep -q '^CONFIG_CFI_CLANG=y' "$OUT/.config"      || { echo FAIL cfi; exit 9; }
grep -q '^CONFIG_LTO_CLANG_FULL=y' "$OUT/.config" || { echo FAIL lto; exit 9; }
echo "  clang=$(sed -n 's/^CONFIG_CLANG_VERSION=//p' "$OUT/.config") cfi=y lto=full bore=y"
free -m
nproc
echo "== build Image (-j$J)"
make -j "$J" O="$OUT" "${TV[@]}" Image 2>&1 | tee "$ROOT/build.log" | tail -40
[ -f "$OUT/arch/arm64/boot/Image" ] || { echo FAIL no Image; exit 9; }
echo "== build modules (qcom-cpufreq-hw.ko)"
make -j "$J" O="$OUT" "${TV[@]}" modules 2>&1 | tail -15
ls -la "$OUT/drivers/cpufreq/qcom-cpufreq-hw.ko" || { echo FAIL no module; exit 9; }
echo "  Image: $(sha256sum "$OUT/arch/arm64/boot/Image" | cut -d' ' -f1) $(stat -c%s "$OUT/arch/arm64/boot/Image") bytes"
echo "== done"
