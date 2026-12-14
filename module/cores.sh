next_core() {
 case "$1" in
 auto) echo sing-box;; sing-box) echo mihomo;; mihomo) echo hev;; hev) echo off;; *) echo auto;;
 esac
}
read_core() {
 read_settings
 case "$core" in auto|sing-box|mihomo|hev|off) ;; *) core=auto;; esac
}
stop_tun() {
 [ -s pid ] || return 0
 child=$(cat pid)
 case "$child" in *[!0-9]*|'') return 1;; esac
 case "$(readlink /proc/$child/exe)" in
 "$PWD/hev"|"$PWD/sing-box"|"$PWD/mihomo"|"$PWD"/engines/sing-box-*|"$PWD"/engines/mihomo-*)
  kill "$child" 2>/dev/null || :
  for i in 1 2 3 4 5 6 7 8 9 10; do
   kill -0 "$child" 2>/dev/null || break
   sleep 0.2
  done
  if kill -0 "$child" 2>/dev/null; then return 1; fi ;;
 esac
 : > pid
}
engine_path() {
 engine="./$core"
 case "$core" in
 sing-box|mihomo)
  if [ -s "engines/$core.active" ]; then
   read -r ver prev < "engines/$core.active"
   case "$ver" in *[!0-9.]*|'') return 1;; esac
   if [ -x "engines/$core-$ver" ]; then engine="./engines/$core-$ver"; fi
  fi ;;
 esac
}
start_tun() {
 engine_path || return 1
 ip link show vf15 >/dev/null 2>&1 && return 1
 case "$port" in 17891|17892|17893|10808|7890) ;; *) return 1;; esac
 case "$core" in
 sing-box)
 rules=""
 if [ "$clientlist" != "-" ]; then
  domains=$(echo "$clientlist" | sed 's/,/","/g')
  rules="$rules"'{"domain_suffix":["'"$domains"'"],"action":"route","outbound":"client"},'
 fi
 if [ "$directlist" != "-" ]; then
  domains=$(echo "$directlist" | sed 's/,/","/g')
  rules="$rules"'{"domain_suffix":["'"$domains"'"],"action":"route","outbound":"local"},'
 fi
 rulepath=${rulepath:-rules}
 sets='{"tag":"china","type":"local","format":"binary","path":"'"$rulepath"'/cn.srs"}'
 remaining=$packs
 for setname in apple-cn microsoft@cn steam@cn category-games-cn category-media-cn github google openai category-ads-all; do
  code=${remaining%"${remaining#?}"}
  remaining=${remaining#?}
  case "$code" in
   1) target='"action":"route","outbound":"local"';;
   2) target='"action":"route","outbound":"client"';;
   3) target='"action":"reject"';;
   *) continue;;
  esac
  sets="$sets"',{"tag":"'"$setname"'","type":"local","format":"binary","path":"'"$rulepath/$setname"'.srs"}'
  rules="$rules"'{"rule_set":"'"$setname"'",'"$target"'},'
 done
 if [ "$policy" = cn ]; then
  rules="$rules"'{"rule_set":"china","action":"route","outbound":"local"},'
 fi
 cat > sb.json <<EOF
{
 "log":{"level":"error"},
 "experimental":{"cache_file":{"enabled":true,"path":"sb-cache.db","store_fakeip":true}},
 "dns":{"servers":[{"type":"udp","tag":"domestic","server":"223.5.5.5","routing_mark":131072},{"type":"tcp","tag":"remote","server":"1.1.1.1","detour":"client"},{"type":"fakeip","tag":"virtual","inet4_range":"198.19.0.0/16"}],"rules":[{"query_type":"A","server":"virtual"},{"query_type":["AAAA","HTTPS","SVCB"],"action":"reject","method":"default"}],"final":"remote","strategy":"ipv4_only"},
 "inbounds":[{"type":"tun","interface_name":"vf15","address":["10.252.252.1/30"],"mtu":1400,"auto_route":false,"stack":"gvisor"}],
 "outbounds":[{"type":"direct","tag":"local","routing_mark":131072,"domain_resolver":{"server":"domestic","strategy":"ipv4_only"}},{"type":"socks","tag":"client","server":"127.0.0.1","server_port":$port,"version":"5"}],
 "route":{"rule_set":[$sets],"rules":[{"port":53,"action":"hijack-dns"},${rules}{"action":"route","outbound":"client"}],"final":"client"}
}
EOF
 set -- "$engine" run -c sb.json ;;
 mihomo)
 cat > meta.yaml <<EOF
mode: rule
log-level: error
ipv6: false
allow-lan: false
tun:
  enable: true
  device: vf15
  stack: gvisor
  mtu: 1400
  auto-route: false
  auto-detect-interface: false
  dns-hijack: ["any:53","tcp://any:53"]
  inet4-address: ["10.252.252.1/30"]
dns:
  enable: true
  ipv6: false
  enhanced-mode: redir-host
  fake-ip-range: 10.252.252.1/24
  nameserver: ["tcp://1.1.1.1#client"]
proxies:
  - {name: client, type: socks5, server: 127.0.0.1, port: $port, udp: true}
rules:
  - MATCH,client
EOF
 set -- "$engine" -d "$PWD" -f "$PWD/meta.yaml" ;;
 auto|hev)
 cat > tunnel.yml <<EOF
tunnel:
  name: vf15
  mtu: 1400
  ipv4: 10.252.252.1
socks5:
  port: $port
  address: 127.0.0.1
  udp: 'udp'
mapdns:
  address: 10.252.252.2
  port: 53
  network: 198.18.0.0
  netmask: 255.254.0.0
  cache-size: 4096
EOF
 set -- ./hev tunnel.yml ;;
 *) return 1 ;;
 esac
 "$@" </dev/null >core.log 2>&1 &
 child=$!
 echo "$child" > pid
 for i in 1 2 3 4 5 6 7 8 9 10; do
  sleep 0.3
  kill -0 "$child" 2>/dev/null || break
  if ip -4 addr show vf15 2>/dev/null | grep -q 'inet 10.252.252.1/'; then return 0; fi
 done
 stop_tun
 return 1
}
