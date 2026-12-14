#!/system/bin/sh
cd "$(dirname "$0")" || exit 1
until [ "$(getprop sys.boot_completed)" = 1 ]; do sleep 5; done
unset ASH_STANDALONE
exec /system/bin/sh ./follow.sh run
