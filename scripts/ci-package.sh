#!/bin/bash
# wrap the built Image in an AnyKernel3 zip (kernel-only; ROM modules stay stock)
set -euo pipefail
OUT=${1:-out}
DEST=${2:-artifacts}
IMG=$OUT/arch/arm64/boot/Image
[ -f "$IMG" ] || { echo "no Image"; exit 1; }
mkdir -p "$DEST"
WORK=$(mktemp -d)
git clone -q --depth 1 https://github.com/osm0sis/AnyKernel3 "$WORK/pack"
rm -rf "$WORK/pack/.git" "$WORK/pack/modules"
cp "$IMG" "$WORK/pack/Image"
cat > "$WORK/pack/anykernel.sh" <<'EOF'
kernel.string=creek 5.15.227 + BORE scheduler (POCO M7 4G / Redmi 15 4G)
do.devicecheck=1
device.name1=creek
device.name2=POCO M7 4G
device.name3=Redmi 15 4G
device.name4=POCO M7
device.name5=Redmi 15
do.modules=0
do.systemless=0
do.cleanup=1
do.cleanuponabort=0
supported.versions=
supported.patchlevels=
EOF
( cd "$WORK/pack" && zip -qr9 "$OLDPWD/$DEST/creek-5.15.227-bore-AnyKernel3.zip" . )
cp "$IMG" "$DEST/Image"
sha256sum "$DEST/Image" "$DEST/creek-5.15.227-bore-AnyKernel3.zip" > "$DEST/SHA256SUMS"
ls -la "$DEST"
