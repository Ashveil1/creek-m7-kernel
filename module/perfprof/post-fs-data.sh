#!/system/bin/sh
MODDIR="${MODDIR:-/data/adb/modules/perfprof}"
DATADIR=/data/adb/perfprof
mkdir -p "$DATADIR" "$DATADIR/orig"
[ -f "$DATADIR/mode" ] || echo auto > "$DATADIR/mode"
chmod 755 "$MODDIR/bin/perfprof"
mkdir -p /data/adb/ksu/bin 2>/dev/null
ln -sf "$MODDIR/bin/perfprof" /data/adb/ksu/bin/perfprof 2>/dev/null
