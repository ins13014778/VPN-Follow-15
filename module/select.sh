select_path() {
 case "$1" in
 com.follow.clash|com.web3jsq.web3jsq|com.github.metacubex.clash.meta|com.github.metacubex.clash.root.recovery|com.v2ray.ang.fdroid)
  if [ "$2" = 0 ]; then echo vpn; else echo off; fi ;;
 none)
  if [ "$2" = 1 ]; then echo native
  elif [ "$3" = 1 ]; then echo socks
  else echo off; fi ;;
 *) echo off ;;
 esac
}
discover() {
 net=$(dumpsys connectivity 2>/dev/null | grep 'ni{VPN CONNECTED')
 pkg=none; vt=; dns=; uid=; port=; native=0; count=0
 if [ -n "$net" ]; then
  pkg=$(echo "$net" | sed -n 's/.*extra: VPN:\([^} ]*\).*/\1/p')
  vt=$(echo "$net" | sed -n 's/.*InterfaceName: \(tun[0-9]*\) .*/\1/p')
  dns=$(echo "$net" | sed -n 's/.*DnsAddresses: \[ \/\([0-9.]*\).*/\1/p')
 elif ip link show | grep -qE '^[0-9]+: tun[0-9]+:'; then pkg=unknown
 fi
 nativeif=$(ip link show | sed -n 's/^[0-9]*: \(cmf[0-9]*\):.*/\1/p' | head -1)
 if [ -n "$nativeif" ]; then native=1; fi
 if [ "$pkg" = none ] && [ "$native" = 0 ]; then
  sockets=$(ss -lntpe)
  for pair in com.follow.clash:17891 com.github.metacubex.clash.meta:17892 com.github.metacubex.clash.root.recovery:17893 com.v2ray.ang.fdroid:10808 com.web3jsq.web3jsq:7890; do
   app=${pair%:*}; p=${pair#*:}
   line=$(echo "$sockets" | grep -E "[:]${p} " | head -1)
   [ -n "$line" ] || continue
   idn=$(stat -c %u /data/data/"$app") || continue
   echo "$line" | grep -q " uid:$idn " || continue
   dumpsys activity services "$app" | grep -q 'isForeground=true' || continue
   candidate=$app; uid=$idn; port=$p; count=$((count+1))
  done
 fi
 mode=$(select_path "$pkg" "$native" "$count")
 case "$mode" in
 native) vt=$nativeif; dns=1.1.1.1 ;;
 socks) vt=vf15; dns=10.252.252.2 ;;
 vpn) echo "$vt" | grep -Eq '^tun[0-9]+$' && ip -4 addr show "$vt" | grep -q 'inet ' || mode=off ;;
 esac
 links=$(dumpsys tethering | awk '/ - TetheredState - lastError = 0/ && $1 ~ /^(wlan|ap|swlan|rndis|usb|ncm|eth)[0-9]+$/ {print $1}' | sort -u)
 read_core
 links=$(filter_links "$links")
 key="$mode $pkg $vt $dns $uid $port $(cat /sys/class/net/"$vt"/ifindex 2>/dev/null | grep . | head -1) $(echo "$links" | tr '\n' ' ')"
 [ "$mode" != socks ] || key="socks $candidate $uid $port $(echo "$links" | tr '\n' ' ')"
 if [ "$mode" = native ] && ip rule | grep -q "iif .* lookup 1700${nativeif#cmf}$"; then links=; key=native-shared; fi
 for dev in $links; do
  key="$key $dev:$(cat /sys/class/net/"$dev"/ifindex):$(ip -4 -o addr show dev "$dev" | awk 'NR==1{print $4}')"
 done
 if [ "$core" = off ]; then mode=off; fi
 if [ "$mode" = vpn ] && [ "$core" != auto ] && [ -n "$links" ]; then
  case "$pkg" in
   com.follow.clash) port=17891 ;;
   com.github.metacubex.clash.meta) port=17892 ;;
   com.github.metacubex.clash.root.recovery) port=17893 ;;
   com.v2ray.ang.fdroid) port=10808 ;;
   com.web3jsq.web3jsq) port=7890 ;;
  esac
  owner=$(stat -c %u "/data/data/$pkg")
  if [ -n "$owner" ] && ss -lntpe | grep -E "[:]${port} " | grep -q " uid:$owner "; then
   mode=bridge; vt=vf15; dns=10.252.252.2; key="bridge $port $key"
  else key="native-fallback $key"; fi
 fi
 if [ "$mode" = bridge ] || [ "$mode" = socks ]; then
  case "$core" in
   sing-box|mihomo) if [ -s "engines/$core.active" ]; then key="$key $(cat "engines/$core.active")"; fi ;;
  esac
 fi
 if [ "$core" = sing-box ]; then
  rulepath=rules
  if [ -s rules.active ]; then
   read -r rev unused < rules.active
   case "$rev" in *[!a-f0-9]*|'') ;; *) if [ -d "rules-$rev" ]; then rulepath="rules-$rev"; fi;; esac
  fi
  key="$key $rulepath $packs $policy $(echo "$directlist $clientlist" | cksum | cut -d" " -f1)"; fi
 key="$core $key"
 [ "$mode" != off ] || key=off
}
