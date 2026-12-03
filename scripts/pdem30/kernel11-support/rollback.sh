#!/system/bin/sh
set -eu
MODDIR=${0%/*}
sh "$MODDIR/restore-legacy.sh"
touch "$MODDIR/disable"
echo 'Legacy module states restored; reboot to finish rollback.'
