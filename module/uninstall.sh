#!/system/bin/sh
cd "$(dirname "$0")" || exit 1
touch pause
sleep 6
sh ./follow.sh clean
