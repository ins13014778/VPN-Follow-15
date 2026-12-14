#!/system/bin/sh
set -eu
cd "$(dirname "$0")/../module"
sh ./panel.sh save sing-box 1 0 5 cn - - 000000000
[ "$(cat preferences)" = "sing-box 1 0 5 cn - - 000000000" ]
for args in "bad 1 1 3 cn - - 000000000" "hev 1 1 3 cn - - abcdefghi" "sing-box 1 1 3 cn bad/path -" "auto 1 9 3" "hev 1 0 0"; do
 if sh ./panel.sh save $args; then exit 1; fi
done
[ "$(cat preferences)" = "sing-box 1 0 5 cn - - 000000000" ]
. ./settings.sh
read_settings
[ "$(filter_links 'wlan2 rndis0 usb0')" = wlan2 ]
sh ./panel.sh save auto 0 1 3 follow - - 000000000
read_settings
[ "$(filter_links 'wlan2 rndis0')" = rndis0 ]
sh ./panel.sh save sing-box 1 1 3 cn example.cn github.com 010002220
read_settings
[ "$packs" = 010002220 ]
echo PASS
