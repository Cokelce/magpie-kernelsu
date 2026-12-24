#!/system/bin/sh
MODDIR=$(cd "$(dirname "$0")" && pwd) || exit 1
base=/data/local/magpie_ksu
umask 077
left=60
while [ "$(getprop sys.boot_completed)" != 1 ]; do
  [ "$left" -gt 0 ] || exit 1
  left=$((left-1))
  sleep 5
done
mkdir -p "$base" || exit 1
chmod 711 "$base" || exit 1
exec 9>"$base/service.lock" || exit 1
bb=/data/adb/ksu/bin/busybox
[ -x "$bb" ] || exit 1
"$bb" flock -n 9 || exit 0
if [ ! -s "$base/web.key" ]; then
  k=$(od -An -N 16 -tx1 /dev/urandom | tr -d '[:space:]')
  [ "${#k}" = 32 ] || exit 1
  printf '%s\n' "$k" > "$base/web.key.new" || exit 1
  mv "$base/web.key.new" "$base/web.key" || exit 1
fi
MAGPIE_WEB_KEY=$(cat "$base/web.key") || exit 1
[ "${#MAGPIE_WEB_KEY}" = 32 ] || exit 1
case "$MAGPIE_WEB_KEY" in *[!0-9a-f]*) exit 1;; esac
export MAGPIE_WEB_KEY

if [ ! -d "$base/home" ]; then
  mkdir "$base/home" || exit 1
  chown 2000:3003 "$base/home" || exit 1
fi
# Keep the R3 slot, including updates installed from the Web UI.
slot=$base/core-6738
if [ ! -d "$slot" ]; then
  mkdir "$slot" || exit 1
  chown 2000:3003 "$slot" || exit 1
fi
fresh=no
[ -e "$slot/magpie" ] || fresh=yes
export MP_DIGEST=f48cb5810953f8f1ffac3b4e0c54eeaa665d3114917dc7a48ac278b2f354ae4c
export MP_VERSION=0.1.6738
# The bundled executable is stdin; never run either executable as root.
if ! /system/bin/su -G 3003 2000 -c '
  set -eu
  umask 077
  export HOME=/data/local/magpie_ksu/home TMPDIR=/data/local/magpie_ksu/home
  cd /data/local/magpie_ksu/core-6738
  [ ! -L magpie ] || exit 1
  probe() { /system/bin/timeout 12 "$1" --version </dev/null 2>/dev/null; }
  if [ -f magpie ] && [ -x magpie ]; then
    if old=$(probe ./magpie); then
      old=${old#magpie }
      echo "$old" | grep -Eq "^[0-9]+[.][0-9]+[.][0-9]+$" || exit 1
      if [ "$old" = "$MP_VERSION" ]; then
        sum=$(sha256sum magpie)
        [ "${sum%% *}" != "$MP_DIGEST" ] || exit 0
      else
        highest=$(printf "%s\n" "$old" "$MP_VERSION" | /system/bin/toybox sort -V | tail -n 1)
        [ "$highest" = "$MP_VERSION" ] || exit 0
      fi
    else
      case $? in 126|127|132|139) :;; *) exit 1;; esac
    fi
  fi
  tmp=$(mktemp ./bundle.XXXXXX)
  trap "rm -f -- $tmp" EXIT
  dd of="$tmp" bs=1048576 2>/dev/null
  sum=$(sha256sum "$tmp")
  [ "${sum%% *}" = "$MP_DIGEST" ]
  chmod 700 "$tmp"
  [ "$(probe "$tmp")" = "magpie $MP_VERSION" ]
  if [ -f magpie ]; then
    ln -f magpie ./previous.new && mv -f ./previous.new ./magpie.previous || exit 1
  fi
  mv -f "$tmp" magpie
' 9>&- < "$MODDIR/magpie"; then
  echo 'Core check failed; original file retained.' >&2
fi
unset MP_VERSION MP_DIGEST
if [ "$fresh" = yes ] && [ -x "$slot/magpie" ]; then
  # Only initialize the updater on a fresh device, never reset user preferences.
  if [ ! -e "$base/home/.config/magpie/settings.json" ]; then
    "$bb" timeout 25 /system/bin/su -G 3003 2000 -c '
      export HOME=/data/local/magpie_ksu/home TMPDIR=/data/local/magpie_ksu/home
      cd "$HOME" && /data/local/magpie_ksu/core-6738/magpie update channel every &&
      /data/local/magpie_ksu/core-6738/magpie update auto on download 1h
    ' 9>&- || echo 'Updater setup failed; keeping bundled core.'
  fi
fi
[ -f "$slot/magpie" ] && [ -x "$slot/magpie" ] || exit 1
cd "$base" || exit 1
. "$MODDIR/logrotate.sh" || exit 1
base=$MODDIR
cd "$base" || exit 1
rotate_check || exit 1
owner=$$
log_watch 9>&- &
watch=$!
trap 'kill "$watch" 2>/dev/null || :' EXIT
trap 'exit 1' INT TERM

fail=0
while [ "$fail" -lt 4 ] && [ -d "$MODDIR" ] && [ ! -e "$MODDIR/disable" ] && [ ! -e "$MODDIR/remove" ]; do
  start=$(date +%s)
  /system/bin/su -G 3003 2000 -c '
    :
    umask 077
    export HOME=/data/local/magpie_ksu/home
    export TMPDIR=$HOME
    cd "$HOME" || exit 1
    exec /data/local/magpie_ksu/core-6738/magpie web --no-open --gateway --addr 127.0.0.1:3430
  ' 9>&- >> "$base/run.log" 2>&1
  rc=$?
  elapsed=$(( $(date +%s) - start ))
  if tail -n 1 "$base/run.log" | grep -q 'bind: address already in use'; then exit 1; fi
  if [ "$elapsed" -ge 300 ]; then
    fail=0
  else
    fail=$((fail+1))
  fi
  printf 'exit=%s elapsed=%s short_runs=%s\n' "$rc" "$elapsed" "$fail" >> "$base/run.log"
  [ "$fail" -lt 4 ] || exit 1
  sleep 15
done
