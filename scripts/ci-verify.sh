#!/bin/bash
# verify: do the ROM's stock modules still load against this kernel's CRCs?
set -euo pipefail
OUT=${1:-out}
STOCK=${2:-stock-ko}
[ -f "$OUT/vmlinux.symvers" ] || { echo "no vmlinux.symvers"; exit 2; }
[ -d "$STOCK" ] && [ "$(ls -A "$STOCK" 2>/dev/null | head -1)" ] || { echo "no stock modules in $STOCK"; exit 2; }
echo "exports: $(wc -l < "$OUT/vmlinux.symvers")"
python3 - "$OUT" "$STOCK" <<'PY'
import os, subprocess, sys
out, stock = sys.argv[1], sys.argv[2]
kv = {}
for line in open(os.path.join(out, "vmlinux.symvers")):
    p = line.split("\t")
    if len(p) > 1: kv[p[1]] = p[0].lower()
ok = bad = 0
for f in sorted(os.listdir(stock)):
    if not f.endswith(".ko"): continue
    d = subprocess.run(["modprobe","--dump-modversions",os.path.join(stock,f)], capture_output=True, text=True).stdout
    mism = []
    for line in d.splitlines():
        b = line.split("\t")
        if len(b) == 2 and b[1].strip() in kv and kv[b[1].strip()] != b[0].strip().lower():
            mism.append(b[1].strip())
    if mism:
        bad += 1
        print(f"  REFUSED {f}: {', '.join(mism[:3])}")
    else:
        ok += 1
print(f"  {ok} load, {bad} refuse")
sys.exit(0 if bad == 0 else 9)
PY
