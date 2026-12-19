#!/system/bin/sh
# SHA-pinned late-start recovery for the PAFM00 V7.3 Tavil/MAX98927 audio stack.
# Reversible Magisk service.d recovery; it never writes /vendor or boot.
set -eu

PATH=/system/bin:/system/xbin:/vendor/bin:/product/bin
export PATH
umask 077

LOG=/data/adb/pafm00-audio-v7-abi-service.log
MODDIR=/data/local/tmp/pafm00-audio-v7-20261212
EXPECTED_RELEASE='4.9.227-perf+'
EXPECTED_VERSION='#5 SMP PREEMPT Fri Dec 11 05:23:26 CST 2026'

exec >>"$LOG" 2>&1
log() { echo "[$(date '+%F %T')] $*"; }
fail() { log "ERROR: $*"; exit 1; }

check_environment() {
    [ "$(id -u)" = 0 ] || fail 'service hook is not root'
    [ "$(getenforce)" = Enforcing ] || fail 'Host SELinux is not Enforcing'
    [ "$(uname -r)" = "$EXPECTED_RELEASE" ] || fail "unexpected kernel release: $(uname -r)"
    [ "$(uname -v)" = "$EXPECTED_VERSION" ] || fail "unexpected kernel build: $(uname -v)"
    [ -d "$MODDIR" ] || fail "missing module directory: $MODDIR"
}

# basename|sysfs module name|expected SHA256
verify_module() {
    file=$1; name=$2; expected=$3
    path="$MODDIR/$file.ko"
    [ -r "$path" ] || fail "missing module: $path"
    actual=$(sha256sum "$path" | cut -d ' ' -f 1)
    [ "$actual" = "$expected" ] || fail "SHA256 mismatch for $file: $actual"
}

verify_all_modules() {
    verify_module pinctrl-wcd pinctrl_wcd f540baf5885a6ed9275577c07af6f6baf6687cec7064248fe5a21b945f0dfe06
    verify_module wcd-dsp-glink wcd_dsp_glink fd9e892f174a582d36fe9461db08a72f5cb611ad6812414964ec6b1a4bdea9f8
    verify_module snd-soc-wcd-spi snd_soc_wcd_spi 545e1a380a90a7351087bdbc6d04e365eed0dba6bf5d7e51491c6a5f6118867f
    verify_module wcd-core wcd_core bf14cb185163532d0e25414256c127b5f3f0858e540db8228b4f26156d9ddba9
    verify_module swr-wcd-ctrl swr_wcd_ctrl 066360f1423e1bd44ebeaf16212babe2e951b8c114fb3204cb4fa32efffa1548
    verify_module snd-soc-fsa4480 snd_soc_fsa4480 e47aae88b6bc832eed71e56186f93a026d17770f952d96fa79397f3e1a16877f
    verify_module snd-soc-as6313 snd_soc_as6313 79df04638542603798a443b1895db984ac554ae6927eb84f160f8e1cc38355c4
    verify_module snd-soc-wcd9xxx snd_soc_wcd9xxx 3bd2d30938c74a9385f119d75c0d39c718278ca9b00812a0489379546108e9d9
    verify_module snd-soc-wcd-mbhc snd_soc_wcd_mbhc 489b46f1a40b632a4425ddb93e6d4c0bea2d3d5640819febae34c45700f98074
    verify_module snd-soc-wcd934x snd_soc_wcd934x 98c5c41124f8720ac264a0099a2a72a605824bca36721e4bb340119031de91c8
    verify_module snd-soc-wsa881x snd_soc_wsa881x 6a0707246982cf0266df7927de570c78d9926e6a1b1d5e90569b9fcbb583ce6d
    verify_module snd-soc-ia6xx snd_soc_ia6xx 7da9b96db7ea8f74eca58746591023bc0a33c1b2473e04a73469418d46183327
    verify_module snd-soc-max989xx snd_soc_max989xx 8068c24fadee558a12f04478de844a99f4be5cdf6893b9ef8f7a1dafe364a15a
    verify_module snd-soc-sdm845 snd_soc_sdm845 d42e4c5a171c4ae1480a410ff100a1fea177f9ca108852cf8f2a90fa0606a8f2
}

load_module() {
    file=$1; name=$2
    if [ -d "/sys/module/$name" ]; then
        log "$name already loaded"
        return 0
    fi
    log "insmod $file.ko"
    insmod "$MODDIR/$file.ko" || fail "insmod failed: $file"
    tries=0
    while [ ! -d "/sys/module/$name" ] && [ "$tries" -lt 10 ]; do
        tries=$((tries + 1)); sleep 1
    done
    [ -d "/sys/module/$name" ] || fail "$name did not register"
}

verify_card() {
    tries=0
    while [ "$tries" -lt 30 ]; do
        if grep -q 'sdm845-tavil-snd-card' /proc/asound/cards 2>/dev/null && \
           [ -d /sys/kernel/debug/asoc/sdm845-tavil-snd-card/codec:max98927 ]; then
            log 'PASS: Tavil ASoC card includes codec:max98927'
            return 0
        fi
        tries=$((tries + 1)); sleep 1
    done
    fail 'Tavil card/MAX98927 component did not register'
}

log 'PAFM00 audio V7 ABI recovery: begin'
# service.d is a late-start hook; still wait explicitly for framework boot so
# the stock audio HAL restart event cannot race init's normal service startup.
tries=0
while [ "$(getprop sys.boot_completed)" != 1 ]; do
    [ "$tries" -lt 180 ] || fail 'sys.boot_completed timeout'
    tries=$((tries + 1))
    sleep 1
done
check_environment
verify_all_modules

if [ "${1:-service}" = '--check' ]; then
    log 'PASS: kernel/build/SELinux and all 14 module hashes verified'
    if grep -q 'sdm845-tavil-snd-card' /proc/asound/cards 2>/dev/null && \
       [ -d /sys/kernel/debug/asoc/sdm845-tavil-snd-card/codec:max98927 ]; then
        log 'PASS: current ASoC card has MAX98927 component'
    else
        log 'INFO: current ASoC card/MAX98927 component not registered yet'
    fi
    exit 0
fi

# The machine driver probes only once. If it is already present without the
# MAX98927 backend, fail closed rather than unloading/rebinding live audio.
if [ -d /sys/module/snd_soc_sdm845 ] && \
   { ! grep -q 'sdm845-tavil-snd-card' /proc/asound/cards 2>/dev/null || \
     [ ! -d /sys/kernel/debug/asoc/sdm845-tavil-snd-card/codec:max98927 ]; }; then
    fail 'snd_soc_sdm845 is already loaded without the expected MAX98927 card; refusing to unload/rebind'
fi

# Honor module dependencies and the proven machine-driver probe constraint:
# MAX98927 must register before snd-soc-sdm845 probes.
load_module pinctrl-wcd pinctrl_wcd
load_module wcd-dsp-glink wcd_dsp_glink
load_module snd-soc-wcd-spi snd_soc_wcd_spi
load_module wcd-core wcd_core
load_module swr-wcd-ctrl swr_wcd_ctrl
load_module snd-soc-fsa4480 snd_soc_fsa4480
load_module snd-soc-as6313 snd_soc_as6313
load_module snd-soc-wcd9xxx snd_soc_wcd9xxx
load_module snd-soc-wcd-mbhc snd_soc_wcd_mbhc
load_module snd-soc-wcd934x snd_soc_wcd934x
load_module snd-soc-wsa881x snd_soc_wsa881x
load_module snd-soc-ia6xx snd_soc_ia6xx
load_module snd-soc-max989xx snd_soc_max989xx
load_module snd-soc-sdm845 snd_soc_sdm845
verify_card

# Android's stock audioserver.rc defines this property as the supported HAL
# restart path. It restarts the vendor audio HAL after the card is registered.
log 'requesting stock sys.audio.restart.hal event'
setprop sys.audio.restart.hal 1
tries=0
while [ "$tries" -lt 60 ]; do
    hal=$(getprop init.svc.vendor.audio-hal)
    server=$(getprop init.svc.audioserver)
    prop=$(getprop sys.audio.restart.hal)
    if [ "$hal" = running ] && [ "$server" = running ] && [ "$prop" = 0 ]; then
        log 'PASS: vendor.audio-hal and audioserver running; restart property reset'
        log 'PAFM00 audio V7 ABI recovery: complete'
        exit 0
    fi
    tries=$((tries + 1)); sleep 1
done
fail "audio HAL restart timed out: vendor.audio-hal=$(getprop init.svc.vendor.audio-hal), audioserver=$(getprop init.svc.audioserver), sys.audio.restart.hal=$(getprop sys.audio.restart.hal)"
