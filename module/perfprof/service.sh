#!/system/bin/sh
MODDIR="${MODDIR:-/data/adb/modules/perfprof}"
sh "$MODDIR/bin/perfprof" apply
i=0
while true; do
  m=$(cat /data/adb/perfprof/mode 2>/dev/null)
  if [ "$m" = auto ]; then
    sh "$MODDIR/bin/perfprof" apply
  else
    e=$(cat /data/adb/perfprof/effective 2>/dev/null)
    [ "$e" = game ] && sh "$MODDIR/bin/perfprof" refresh
  fi
  sleep 4
done
