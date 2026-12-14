#!/system/bin/sh
cd "$(dirname "$0")" || exit 1
umask 077
. ./settings.sh
case "$1" in
 save)
  shift
  valid_settings "$@" || exit 2
  printf '%s %s %s %s %s %s %s %s\n' "$@" > preferences.$$ && mv preferences.$$ preferences || exit 3
  ;;
 status)
  read_settings
  echo "$core $wifi $usb $interval $policy $directlist $clientlist $packs"
  cat state 2>/dev/null || echo off
  /system/bin/ip -4 rule show | awk '$1=="10870:" && /lookup 48765( |$)/{for(i=1;i<NF;i++)if($i=="iif")print $(i+1)}'
  ;;
 rules)
  case "$2" in info) exec ./vfupdate info rules;; sync|rollback) ;; *) exit 2;; esac
  touch update.lock
  exec 0<update.lock
  flock -n 0 || exit 3
  exec ./vfupdate "$2" rules ;;
 engine)
  case "$2" in info|check|install|rollback) ;; *) exit 2;; esac
  case "$3" in sing-box|mihomo) ;; *) exit 2;; esac
  if [ "$2" = info ]; then exec ./vfupdate "$2" "$3"; fi
  touch update.lock
  exec 0<update.lock
  flock -n 0 || exit 3
  exec ./vfupdate "$2" "$3" ;;
 update)
  curl -q -fsS --max-time 12 --max-filesize 16384 --proto '=https' https://raw.githubusercontent.com/ins13014778/VPN-Follow-15/refs/heads/main/update.json ;;
 *) exit 2 ;;
esac
