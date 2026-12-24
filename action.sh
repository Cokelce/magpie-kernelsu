#!/system/bin/sh
key=$(cat /data/local/magpie_ksu/web.key) || exit 1
case "$key" in *[!0-9a-f]*) exit 1;; esac
ready=no
for pid in $(pidof magpie); do
  [ "$(readlink /proc/$pid/exe)" = /data/local/magpie_ksu/core-6738/magpie ] || continue
  /system/bin/toybox nc -w 2 127.0.0.1 3430 </dev/null >/dev/null 2>&1 && ready=yes
done
if [ "${#key}" -ne 32 ] || [ "$ready" != yes ]; then
  echo 'Magpie not ready. Check /data/adb/modules/magpie_ksu/run.log privately.'
  exit 1
fi
if ! /system/bin/am start --user 0 -a android.intent.action.VIEW -c android.intent.category.BROWSABLE -d "http://127.0.0.1:3430/?k=$key" >/dev/null 2>&1; then
  echo 'Could not open browser.'
  exit 1
fi
echo 'Opening local Magpie dashboard.'
