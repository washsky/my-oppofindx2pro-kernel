#!/system/bin/sh
[ "$BOOTMODE" = true ] || abort 'Install from running Android only'
. "$MODPATH/common.sh"
check_kernel || abort 'This package requires the audited full-featured PDEM30 kernel11'
(cd "$MODPATH" && sha256sum -c PAYLOAD.sha256) || abort 'Package integrity check failed'
TARGET=/system/etc/vintf/compatibility_matrix.5.xml
HASH=$(sha256sum "$TARGET" | cut -d' ' -f1)
case "$HASH" in
    89dd4d98348834dd14dcc17f4b9a1dfa9691dccf066b6d7c090a0a535350107b|46e71068c5d13ec6710044c304a11850c6f0c462738d1b997c59eed4abfac093) ;;
    *) abort 'Unknown Android framework matrix; review before installing' ;;
esac
OLD=/data/adb/modules/pdem30_kernel11_support
if [ -f "$OLD/legacy-state" ]; then
    cp "$OLD/legacy-state" "$MODPATH/legacy-state"
else
    : > "$MODPATH/legacy-state"
    for id in $legacy_ids; do
        state=absent
        if [ -d "/data/adb/modules/$id" ]; then
            state=enabled
            [ ! -f "/data/adb/modules/$id/disable" ] || state=disabled
        fi
        echo "$id $state" >> "$MODPATH/legacy-state"
    done
fi
# All validation is finished before changing legacy module flags.
for id in $legacy_ids; do
    [ ! -d "/data/adb/modules/$id" ] || touch "/data/adb/modules/$id/disable"
done
set_perm_recursive "$MODPATH" 0 0 0755 0644
for script in "$MODPATH"/*.sh; do set_perm "$script" 0 0 0755; done
ui_print 'Audio/WLAN and VINTF are now one package; reboot to activate.'
ui_print 'Legacy modules are disabled, not deleted; rollback.sh restores their states.'
