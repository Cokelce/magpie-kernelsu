rotate_check() {
  maxmb=5 days=7 interval=600 keepkb=256
  while IFS= read -r line || [ -n "$line" ]; do
    line=${line%%#*}
    case "$line" in *=*) ;; *) continue;; esac
    field=${line%%=*}
    field=${field%"${field##*[![:space:]]}"}
    value=${line#*=}
    value=${value#"${value%%[![:space:]]*}"}
    value=${value%"${value##*[![:space:]]}"}
    case "$value" in ''|0*|*[!0-9]*|??????*) continue;; esac
    case "$field" in
      LOG_MAX_MB) [ "$value" -le 1024 ] && maxmb=$value;;
      LOG_KEEP_DAYS) [ "$value" -le 365 ] && days=$value;;
      LOG_CHECK_INTERVAL) [ "$value" -ge 30 ] && [ "$value" -le 86400 ] && interval=$value;;
      LOG_BACKUP_KB) [ "$value" -le 1024 ] && keepkb=$value;;
    esac
  done < "$base/log.conf"
  now=$(date +%s) || return 1
  stamp=$base/log.epoch
  last=0
  if [ -f "$stamp" ]; then read -r last < "$stamp" || last=0; fi
  case "$last" in ''|0*|*[!0-9]*|???????????*) last=0;; esac
  if [ "$last" -eq 0 ] || [ "$last" -gt "$now" ]; then
    last=$now
    printf '%s\n' "$last" > "$stamp" || return 1
  fi
  log=$base/run.log
  [ -f "$log" ] || return 0
  size=$(stat -c %s "$log") || return 1
  if [ "$size" -lt "$((maxmb*1048576))" ] && [ "$((now-last))" -lt "$((days*86400))" ]; then return 0; fi
  tail -c "$((keepkb*1024))" "$log" > "$base/previous.tmp" || return 1
  mv -f "$base/previous.tmp" "$base/previous.log" || return 1
  # Writers use O_APPEND. Do not clear the file if it grew during the copy.
  [ "$(stat -c %s "$log")" = "$size" ] || return 0
  : > "$log" || return 1
  printf '%s\n' "$now" > "$stamp"
}

log_watch() {
  trap - EXIT INT TERM
  while kill -0 "$owner" 2>/dev/null; do
    sleep "$interval"
    kill -0 "$owner" 2>/dev/null || return 0
    rotate_check || continue
  done
}
