#!/system/bin/sh
[ "$BOOTMODE" = true ] || abort 'Install from a running Android system only'
[ "$(getprop ro.product.model)" = PDEM30 ] || abort 'PDEM30 only'
HASH=$(zcat /proc/config.gz | sha256sum | cut -d' ' -f1)
[ "$HASH" = 33eeafc613390faa81fd22d1e2504a0bcdfad162b648c79a44de9ebe21309efe ] || abort 'Restore the full-featured original kernel11 first'
set_perm "$MODPATH/post-fs-data.sh" 0 0 0755
ui_print 'Adapts exactly two FCM5 requirements to the custom kernel.'
ui_print 'Original system/vendor partitions remain untouched.'
ui_print 'Disable this module and reboot to restore original policy.'
