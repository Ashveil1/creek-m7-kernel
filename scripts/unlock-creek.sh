#!/usr/bin/env bash
# ปลด bootloader POCO M7 (creek) บน Linux ด้วย MiUnlockTool (official flow ผ่าน Xiaomi API)
set -euo pipefail
cd "$(dirname "$0")"
echo "[i] adb:"; adb devices -l 2>&1 | tail -n +2
echo "[i] fastboot:"; fastboot devices 2>&1 | tail -n +1
read -r -p "ต่อมือถือโหมด fastboot แล้วกด Enter เพื่อรัน miunlock (Ctrl+C ยกเลิก) "
exec .venv/bin/miunlock
