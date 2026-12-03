#!/system/bin/sh
set -eu
MODDIR=${0%/*}
TARGET=/system/etc/vintf/compatibility_matrix.5.xml
LOG="$MODDIR/status.log"
exec >"$LOG" 2>&1
echo "PDEM30 VINTF policy adaptation $(date)"
[ "$(getprop ro.product.model)" = PDEM30 ] || { echo 'SKIP: model mismatch'; exit 0; }
[ "$(uname -r)" = 4.19.157-perf+ ] || { echo 'SKIP: release mismatch'; exit 0; }
CONFIG_HASH=$(zcat /proc/config.gz | sha256sum | cut -d' ' -f1)
[ "$CONFIG_HASH" = 33eeafc613390faa81fd22d1e2504a0bcdfad162b648c79a44de9ebe21309efe ] || { echo 'SKIP: kernel config mismatch'; exit 0; }
SOURCE_HASH=$(sha256sum "$TARGET" | cut -d' ' -f1)
[ "$SOURCE_HASH" = 89dd4d98348834dd14dcc17f4b9a1dfa9691dccf066b6d7c090a0a535350107b ] || { echo 'SKIP: system matrix changed; rebuild adaptation'; exit 0; }
(cd "$MODDIR" && sha256sum -c matrix.sha256)
chmod 0644 "$MODDIR/matrix.xml"
chcon u:object_r:system_file:s0 "$MODDIR/matrix.xml"
mount -o bind "$MODDIR/matrix.xml" "$TARGET"
mount -o remount,bind,ro "$TARGET"
echo 'APPLIED: FCM5 4.19.110 SYSVIPC=y and IP6_NF_NAT=y; remaining policy unchanged'
