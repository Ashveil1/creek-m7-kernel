#!/usr/bin/env bash
# POCO M7 (creek) — flash crDroid recovery helper
# usage: ./flash-creek.sh [--go]
set -euo pipefail
cd "$(dirname "$0")"

GO=0
[[ "${1:-}" == "--go" ]] && GO=1

ROM="$(ls crDroidAndroid-17.0-*-creek-v13*.zip 2>/dev/null | head -1 || true)"
WANT_SHA="9993af64fa3c6560340e1fbc2976f04b1f5e3983a461e5d11ec352629f7d6ef7"
REC="recovery.img"

ok=1
if [[ -z "$ROM" ]]; then echo "[x] ไม่พบ ROM zip ใน $(pwd)"; ok=0; fi
if [[ ! -f "$REC" ]]; then echo "[x] ไม่พบ $REC ใน $(pwd)"; ok=0; fi

if [[ -n "$ROM" ]]; then
  echo "[i] ตรวจ sha256 ของ $ROM ..."
  GOT="$(sha256sum "$ROM" | awk '{print $1}')"
  if [[ "$GOT" == "$WANT_SHA" ]]; then echo "[v] sha256 ตรง"; else
    echo "[x] sha256 ไม่ตรง! got=$GOT"; ok=0; fi
fi

if [[ ! -x "$(command -v fastboot || true)" ]]; then echo "[x] ไม่มี fastboot"; ok=0; fi

if command -v adb >/dev/null; then
  ADB="$(adb devices 2>/dev/null | awk 'NR>1 && $2=="device"{print $1}' | head -1 || true)"
  [[ -n "$ADB" ]] && echo "[i] adb เห็นเครื่อง: $ADB (อยู่ในโหมด system/Recovery)"
fi
FB="$(fastboot devices 2>/dev/null | awk 'NF>=2{print $1}' | head -1 || true)"
if [[ -z "$FB" ]]; then echo "[!] ไม่เห็นเครื่องใน fastboot (Vol Down + Power แล้วเสียบสาย)"; else echo "[i] fastboot เห็นเครื่อง: $FB"; fi

if [[ $ok -eq 0 ]]; then printf "\n[*] ยกเลิก: แก้ไฟล์ที่ขาดก่อน\n"; exit 1; fi
[[ -z "$FB" ]] && { printf "\n[*] รอเครื่องเข้า fastboot ก่อน\n"; exit 2; }

printf "\n[i] ตรวจสถานะ bootloader:\n"
fastboot getvar unlocked 2>&1 | grep -i unlocked || true

if [[ $GO -eq 0 ]]; then
  printf "\n[*] ไฟล์ครบ + เครื่องพร้อม — รันด้วย --go เพื่อแฟลช recovery\n"; exit 0
fi

printf "\n[*] แฟลช recovery.img ...\n"
fastboot flash recovery "$REC"
echo "[*] reboot เข้า recovery ..."
fastboot reboot recovery
echo
echo "ทำต่อบนมือถือ:"
echo "  1) Apply update -> Apply from ADB"
echo "  2) บนคอม: adb sideload $(basename "$ROM")"
echo "  3) (ออปชัน) reboot to recovery -> sideload GApps (Android 17 arm64)"
echo "  4) Format data -> พิมพ์ yes"
echo "  5) Reboot system"
