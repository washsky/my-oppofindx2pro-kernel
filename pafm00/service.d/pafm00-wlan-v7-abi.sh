#!/system/bin/sh
# Load the SHA-pinned PAFM00 qcacld module for the exact tested kernel.
# This is a late-start recovery hook: it never changes /vendor or the boot image.
# It respects the user's saved Wi-Fi setting and only enables Wi-Fi if it was
# already enabled before reboot.
set -eu

PATH=/system/bin:/system/xbin:/vendor/bin:/product/bin
export PATH
umask 077

LOG=/data/adb/pafm00-wlan-v7-abi-service.log
MOD=/data/local/tmp/pafm00-v7-modules/qca_cld3_wlan.ko
EXPECTED_SHA256=e97b037a6ec564b272592ccf14a423361ed11406eb8f308b9f01c2a98e7b65be
EXPECTED_RELEASE=4.9.227-perf+
EXPECTED_VERSION='#5 SMP PREEMPT Fri Dec 11 05:23:26 CST 2026'
exec >>"$LOG" 2>&1

log() { echo "[$(date '+%F %T')] $*"; }
fail() { log "ERROR: $*"; exit 1; }

log "PAFM00 WLAN V7 ABI recovery: begin"
[ "$(id -u)" = 0 ] || fail "service hook is not root"
[ "$(getenforce)" = Enforcing ] || fail "host SELinux is not Enforcing"

# Magisk service.d is late_start; explicitly wait for Android framework.
tries=0
while [ "$(getprop sys.boot_completed)" != 1 ]; do
    [ "$tries" -lt 180 ] || fail "sys.boot_completed timeout"
    tries=$((tries + 1))
    sleep 1
done

# Fail closed on any kernel change. This module was validated for this exact
# release/build, not merely for a matching uname release string.
[ "$(uname -r)" = "$EXPECTED_RELEASE" ] || fail "unexpected kernel release: $(uname -r)"
[ "$(uname -v)" = "$EXPECTED_VERSION" ] || fail "unexpected kernel build: $(uname -v)"
[ -r "$MOD" ] || fail "missing WLAN module: $MOD"
actual=$(sha256sum "$MOD" | cut -d ' ' -f 1)
[ "$actual" = "$EXPECTED_SHA256" ] || fail "WLAN module SHA256 mismatch: $actual"

if [ ! -d /sys/module/wlan ]; then
    log "Loading ABI-matched qcacld module"
    insmod "$MOD" || fail "insmod failed"
else
    log "WLAN module already loaded"
fi
[ -d /sys/module/wlan ] || fail "wlan module did not register"

wifi_pref=$(settings get global wifi_on 2>/dev/null || echo unknown)
if [ "$wifi_pref" != 1 ]; then
    log "Saved Wi-Fi setting is '$wifi_pref'; module loaded, Wi-Fi left disabled"
    exit 0
fi

# The stock HAL may already have attempted (and failed) to load the stock
# vendor module earlier in boot. Re-request enable after the compatible module
# is present so Android starts the vendor HAL and uses the saved network.
log "Saved Wi-Fi setting is enabled; requesting Android Wi-Fi enable"
if ! /product/bin/su -Z u:r:droidspacesd:s0 -c '/system/bin/cmd wifi set-wifi-enabled enabled' >/dev/null 2>&1; then
    log "WARNING: cmd wifi enable returned failure; module remains loaded"
    exit 0
fi

tries=0
while [ "$tries" -lt 60 ]; do
    status=$(/product/bin/su -Z u:r:droidspacesd:s0 -c '/system/bin/cmd wifi status' 2>/dev/null || true)
    if echo "$status" | grep -q 'Wifi is connected'; then
        log "PASS: Wi-Fi connected; wlan0=$(cat /sys/class/net/wlan0/operstate 2>/dev/null || echo unknown)"
        exit 0
    fi
    tries=$((tries + 1))
    sleep 2
done

log "WARNING: WLAN module loaded and Wi-Fi enabled, but no connected saved network was observed"
exit 0
