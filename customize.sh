#!/system/bin/sh
[ "$KSU" = true ] || abort 'KernelSU required'
[ "$(getprop ro.product.cpu.abi)" = arm64-v8a ] || abort 'ARM64 required'
digest=$(sha256sum "$MODPATH/magpie") || abort 'Cannot verify binary'
[ "${digest%% *}" = f48cb5810953f8f1ffac3b4e0c54eeaa665d3114917dc7a48ac278b2f354ae4c ] || abort 'Bad Magpie digest'
set_perm_recursive "$MODPATH" 0 0 0755 0644
set_perm "$MODPATH/service.sh" 0 0 0755
set_perm "$MODPATH/action.sh" 0 0 0755
old=/data/adb/modules/magpie_ksu
legacy=/data/local/magpie_ksu
for item in log.conf run.log previous.log log.epoch; do
  src=$old/$item
  if [ ! -f "$src" ] && [ ! -f "$old/.module-logs" ]; then
    src=$legacy/$item
  fi
  if [ -f "$src" ] && [ ! -L "$src" ] && [ "$src" != "$MODPATH/$item" ]; then
    cp "$src" "$MODPATH/$item" || abort 'Log migration failed'
  fi
  if [ -f "$MODPATH/$item" ]; then
    set_perm "$MODPATH/$item" 0 0 0600
  fi
done
touch "$MODPATH/.module-logs" || abort 'Cannot mark log migration'
ui_print 'Magpie verified. Reboot, then tap Action.'
ui_print 'Private data retained in /data/local/magpie_ksu/home'
