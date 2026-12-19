#!/system/bin/sh
MODDIR="${MODDIR:-/data/adb/modules/perfprof}"
sh "$MODDIR/bin/perfprof" toggle
sh "$MODDIR/bin/perfprof" status
