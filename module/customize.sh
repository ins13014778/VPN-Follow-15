[ "$ARCH" = arm64 ] || abort "arm64 only"
set_perm_recursive "$MODPATH" 0 0 0755 0644
for bin in hev sing-box mihomo vfupdate service.sh uninstall.sh; do
 set_perm "$MODPATH/$bin" 0 0 0755
done
cd "$MODPATH" || abort "module path"
sha256sum -c checksums || abort "Core checksum failed"
. ./settings.sh
old=/data/adb/modules/vpnfollow15
if [ -d "$old" ]; then
 (cd "$old" && read_settings && echo "$core $wifi $usb $interval $policy $directlist $clientlist $packs") > "$MODPATH/preferences" || abort "Cannot migrate settings"
 chmod 600 "$MODPATH/preferences"
fi
ui_print "VPN Follow 15 WebUI"
