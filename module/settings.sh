valid_settings() {
 [ "$#" = 4 ] || return 1
 case "$1" in auto|sing-box|mihomo|hev|off) ;; *) return 1;; esac
 case "$2:$3" in 0:0|0:1|1:0|1:1) ;; *) return 1;; esac
 case "$4" in 3|5|10|20) ;; *) return 1;; esac
}
read_settings() {
 core=auto; wifi=1; usb=1; interval=3
 if [ -s preferences ]; then
  read -r a b c d < preferences || return 0
  if valid_settings "$a" "$b" "$c" "$d"; then core=$a; wifi=$b; usb=$c; interval=$d; fi
 elif [ -s choice ]; then
  read -r a < choice || :
  if valid_settings "$a" 1 1 3; then core=$a; fi
 fi
}
filter_links() {
 for link in $1; do
  case "$link" in
   wlan*|ap*|swlan*) [ "$wifi" = 0 ] || echo "$link" ;;
   rndis*|usb*|ncm*|eth*) [ "$usb" = 0 ] || echo "$link" ;;
  esac
 done
 return 0
}
