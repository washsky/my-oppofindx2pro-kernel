#!/system/bin/sh
set -eu
MODDIR=${0%/*}
. "$MODDIR/common.sh"
[ -f "$MODDIR/legacy-state" ] || exit 0
while read -r id state; do
    case " $legacy_ids " in *" $id "*) ;; *) echo 'Invalid legacy id'; exit 1 ;; esac
    [ "$state" != absent ] || continue
    if [ ! -d "/data/adb/modules/$id" ] && [ -d "$legacy_backup/$id" ]; then
        mv "$legacy_backup/$id" "/data/adb/modules/$id"
    fi
    [ -d "/data/adb/modules/$id" ] || { echo "Missing backup: $id"; exit 1; }
    case "$state" in
        enabled) rm -f "/data/adb/modules/$id/disable" ;;
        disabled) touch "/data/adb/modules/$id/disable" ;;
        *) exit 1 ;;
    esac
done < "$MODDIR/legacy-state"
