valid_settings() {
 [ "$#" = 7 ] || return 1
 case "$5" in follow|cn) ;; *) return 1;; esac
 for list in "$6" "$7"; do
  [ "${#list}" -le 750 ] || return 1
  case "$list" in -) continue;; *[!a-z0-9.,-]*|"") return 1;; esac
  echo "$list" | grep -Eq '^[a-z0-9][a-z0-9.-]*[.][a-z0-9]+(,[a-z0-9][a-z0-9.-]*[.][a-z0-9]+)*$' || return 1
 done
 case "$1" in auto|sing-box|mihomo|hev|off) ;; *) return 1;; esac
 case "$2:$3" in 0:0|0:1|1:0|1:1) ;; *) return 1;; esac
 case "$4" in 3|5|10|20) ;; *) return 1;; esac
}
read_settings() {
 core=auto; wifi=1; usb=1; interval=3; policy=follow; directlist=-; clientlist=-
 if [ -s preferences ]; then
  read -r a b c d e f g < preferences || return 0
  if [ -z "$e$f$g" ]; then e=follow; f=-; g=-; fi
  if valid_settings "$a" "$b" "$c" "$d" "$e" "$f" "$g"; then core=$a; wifi=$b; usb=$c; interval=$d; policy=$e; directlist=$f; clientlist=$g; fi
 elif [ -s choice ]; then
  read -r a < choice || :
  if valid_settings "$a" 1 1 3 follow - -; then core=$a; fi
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
