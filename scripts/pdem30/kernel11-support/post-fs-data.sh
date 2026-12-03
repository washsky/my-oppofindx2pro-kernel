#!/system/bin/sh
set -eu
MODDIR=${0%/*}
. "$MODDIR/common.sh"
exec >"$MODDIR/status.log" 2>&1
echo "PDEM30 unified support: $(date)"
check_kernel || { echo 'SKIP: unsupported kernel/device'; exit 0; }
(cd "$MODDIR" && sha256sum -c PAYLOAD.sha256)
sh "$MODDIR/load-modules.sh"
sh "$MODDIR/apply-vintf.sh"
echo 'COMPLETE: audio/WLAN loaded and VINTF policy applied'
