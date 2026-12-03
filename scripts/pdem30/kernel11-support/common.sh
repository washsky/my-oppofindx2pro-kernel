#!/system/bin/sh
check_kernel() {
    [ "$(getprop ro.product.model)" = PDEM30 ] || return 1
    [ "$(uname -r)" = 4.19.157-perf+ ] || return 1
    [ "$(uname -v)" = '#11 SMP PREEMPT Sat Nov 28 23:30:00 CST 2026' ] || return 1
    [ "$(zcat /proc/config.gz | sha256sum | cut -d' ' -f1)" = 33eeafc613390faa81fd22d1e2504a0bcdfad162b648c79a44de9ebe21309efe ] || return 1
}
legacy_ids='pdem30-audio-wifi-fix-v2 pdem30_droidspaces_vintf pdem30-kernel9-ramonly-modules pdem30-ramonly-audio-modules'
legacy_backup=/data/adb/pdem30_kernel11_legacy
