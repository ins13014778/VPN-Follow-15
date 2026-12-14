#!/system/bin/sh
cd "$(dirname "$0")" || exit 1
umask 077
# KernelSU standalone ash resolves ip to BusyBox, which rejects Android routing tables.
ip() { /system/bin/ip "$@"; }
. ./settings.sh
. ./cores.sh
. ./select.sh
case "$1" in
 status) discover; echo "$key"; cat state 2>/dev/null; exit 0 ;;
 run|clean|lab) ;;
 *) exit 2 ;;
esac
touch lock
exec 0<lock
if [ "$1" = clean ]; then flock 0 || exit 1; else flock -n 0 || exit 1; fi
set -f
boot_id=$(cat /proc/sys/kernel/random/boot_id)
if [ -n "$boot_id" ] && [ "$(cat boot 2>/dev/null)" != "$boot_id" ]; then
 : > undo
 : > pid
 echo "$boot_id" > boot
fi
# Journal only module-created objects, never flush a shared chain or table.
add() {
 "$@" || { echo "failed: $*" > last_failure; return 1; }
 echo "$*" >> undo
}
undo_one() {
 case "$1" in
 iptables|ip6tables) tool=$1; table=$5; shift 6; "$tool" -w 2 -t "$table" -D "$@" ;;
 ip) fam=$2; kind=$3; shift 4; ip "$fam" "$kind" del "$@" ;;
 esac
}
clean() {
 if [ -s undo ]; then
  awk '{a[NR]=$0} END{for(i=NR;i;i--) print a[i]}' undo > reverse
  : > pending
  while read -r row; do
   if ! undo_one $row 2>error; then
    grep -Ei 'No such process|No such device|Cannot find device|Bad rule|does a matching rule exist|No such file or directory|FIB table does not exist' error >/dev/null || echo "$row" >> pending
   fi
  done < reverse
  awk '{a[NR]=$0} END{for(i=NR;i;i--) print a[i]}' pending > undo
  if [ -s undo ]; then echo cleanup-pending > state; return 1; fi
 fi
 stop_tun || return 1
 echo off > state
}
fw() {
 tool=$1; tab=$2; chain=$3; shift 3
 add "$tool" -w 2 -t "$tab" -I "$chain" "$@"
}
share() {
 down=$1
 ip link show "$down" >/dev/null || return 1
 subnet=$(ip -4 route show table "$down" 2>/dev/null | awk '$1 ~ /^[0-9.]+\/[0-9]+$/ {print $1; exit}')
 [ -n "$subnet" ] || subnet=$(ip -4 route show table main dev "$down" | awk '$1 ~ /^[0-9.]+\/[0-9]+$/ {print $1; exit}')
 [ -n "$subnet" ] || { incomplete=1; return 0; }
 add ip -4 route add "$subnet" dev "$down" table 48765 || return 1
 add ip -4 rule add pref 10870 iif "$down" lookup 48765 || return 1
 add ip -4 rule add pref 10871 iif "$vt" to "$subnet" lookup 48765 || return 1
 fw iptables nat POSTROUTING -s "$subnet" -o "$vt" -j MASQUERADE || return 1
 fw iptables filter FORWARD -i "$down" -o "$vt" -j ACCEPT || return 1
 fw iptables filter FORWARD -i "$vt" -o "$down" -m conntrack --ctstate ESTABLISHED,RELATED -j ACCEPT || return 1
 fw ip6tables filter FORWARD -i "$down" -j REJECT || return 1
 # The hotspot advertises its own IPv6 DNS. Local requests hit INPUT, not FORWARD.
 for transport in udp tcp; do
  fw ip6tables filter INPUT -i "$down" -p "$transport" --dport 53 -j REJECT || return 1
 done
 if echo "$dns" | grep -Eq '^[0-9]+(\.[0-9]+){3}$'; then
  for proto in udp tcp; do
   fw iptables nat PREROUTING -i "$down" -p "$proto" --dport 53 -j DNAT --to-destination "$dns" || return 1
  done
 fi
 return 0
}
apply_all() {
 [ "$mode" != off ] || return 0
 [ -n "$links" ] || [ "$mode" = socks ] || return 0
 [ -z "$(ip -4 route show table 48765)" ] || return 1
 case "$mode" in socks|bridge) start_tun || return 1;; esac
 add ip -4 route add default dev "$vt" table 48765 || return 1
 if [ "$mode" = socks ]; then
  for cidr in 10.0.0.0/8 172.16.0.0/12 192.168.0.0/16 169.254.0.0/16 224.0.0.0/4; do
   add ip -4 route add throw "$cidr" table 48765 || return 1
  done
  add ip -4 route add 10.252.252.2/32 dev "$vt" table 48765 || return 1
  for range in 10000-$((uid-1)) $((uid+1))-19999; do
   [ "$range" != 10000-9999 ] && [ "$range" != 20000-19999 ] || continue
   add ip -4 rule add pref 10872 iif lo uidrange "$range" lookup 48765 || return 1
   add ip -6 rule add pref 10872 iif lo uidrange "$range" prohibit || return 1
  done
  for proto in udp tcp; do
   for range in 10000-$((uid-1)) $((uid+1))-19999; do
    [ "$range" != 10000-9999 ] && [ "$range" != 20000-19999 ] || continue
    fw iptables nat OUTPUT -p "$proto" --dport 53 -m owner --uid-owner "${range%-*}:${range#*-}" -j DNAT --to-destination "$dns" || return 1
   done
  done
  add ip -4 rule add pref 10873 to "$dns" lookup 48765 || return 1
 fi
 for iface in $links; do share "$iface" || return 1; done
 return 0
}
trap 'clean; exit' INT TERM HUP
case "$1" in
 clean) clean; exit ;;
 lab) read_core; mode=socks; uid=10328; vt=vf15; port=17891; dns=10.252.252.2; links=
 start_tun || { clean; exit 1; }
 add ip -4 route add default dev vf15 table 48765 && add ip -4 rule add pref 10872 iif lo uidrange 59991-59991 lookup 48765 && ip route get 1.1.1.1 uid 59991
 rc=$?
 clean || exit 1
 exit "$rc" ;;
esac
clean || exit 1
last=off
while [ ! -e disable ] && [ ! -e remove ] && [ ! -e pause ]; do
 discover
 if [ "$key" != "$last" ] || { [ "$vt" = vf15 ] && [ "$mode" != off ] && { [ "$mode" = socks ] || [ -n "$links" ]; } && ! ip link show vf15 >/dev/null 2>&1; }; then
  clean || { last=retry; sleep 3; continue; }
  incomplete=0
  if apply_all; then last=$key; [ "$incomplete" = 0 ] || last=retry; echo "$key incomplete=$incomplete" > state
  else clean; echo "failed $key" > state; last=retry; sleep 6; fi
 fi
 sleep "$interval"
done
clean
