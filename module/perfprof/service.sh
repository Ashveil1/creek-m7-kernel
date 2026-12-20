#!/system/bin/sh
MODDIR="${MODDIR:-/data/adb/modules/perfprof}"
# request drops, in priority order: shell-writable tmp, then the QS tile app's external files dir
REQS="/data/local/tmp/perfprof.req /storage/emulated/0/Android/data/org.creek.perfprof.tile/files/req /data/media/0/Android/data/org.creek.perfprof.tile/files/req"
sh "$MODDIR/bin/perfprof" apply
i=0
while true; do
  for R in $REQS; do
    if [ -f "$R" ]; then
      req=$(head -1 "$R" 2>/dev/null | tr -dc 'a-z')
      rm -f "$R" 2>/dev/null
      case "$req" in
        auto|game|normal|toggle) sh "$MODDIR/bin/perfprof" "$req" ;;
      esac
      break
    fi
  done
  m=$(cat /data/adb/perfprof/mode 2>/dev/null)
  if [ "$m" = auto ]; then
    sh "$MODDIR/bin/perfprof" apply
  else
    e=$(cat /data/adb/perfprof/effective 2>/dev/null)
    [ "$e" = game ] && sh "$MODDIR/bin/perfprof" refresh
  fi
  sleep 4
done
