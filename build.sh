#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
root=$PWD
out=$root/out/pafm00
: "${CLANG_BIN:?set CLANG_BIN to the Android clang-r399163b bin directory}"
export PATH="$CLANG_BIN:$PATH"
args=(-C "$root/kernel/msm-4.9" O="$out" ARCH=arm64 "KCFLAGS=-Wno-unknown-warning-option -Wno-pointer-sign" LOCALVERSION=+ CC="$CLANG_BIN/clang" LD=aarch64-linux-gnu-ld CROSS_COMPILE=aarch64-linux-gnu- CLANG_TRIPLE=aarch64-linux-gnu- OBJCOPY="$CLANG_BIN/llvm-objcopy")
case ${1:-kernel} in
wlan)
    test -s "$out/Module.symvers" || { echo "Run ./build.sh first" >&2; exit 1; }
    cmp pafm00/kernel.config "$out/.config"
    # This driver writes objects into its own tree and its sibling directories.
    work=$(mktemp -d "$root/out/wlan.XXXXXX")
    cp -a vendor/qcom/opensource/wlan/{fw-api,qca-wifi-host-cmn,qcacld-3.0} "$work/"
    qca=$work/qcacld-3.0
    "${MAKE:-make}" "${args[@]}" -j"${JOBS:-10}" M="$qca" MODNAME=wlan \
        CONFIG_QCA_CLD_WLAN=m WLAN_PROFILE=default WLAN_ROOT="$qca" \
        WLAN_COMMON_ROOT=../qca-wifi-host-cmn WLAN_COMMON_INC="$work/qca-wifi-host-cmn" \
        WLAN_FW_API="$work/fw-api" "KCFLAGS=-Wno-unknown-warning-option -Wno-pointer-sign -Wno-error" modules
    test -s "$qca/wlan.ko"
    echo "Unsigned WLAN module: $qca/wlan.ko"
    exit 0
    ;;
kernel) ;;
*) echo "Usage: ./build.sh [kernel|wlan]" >&2; exit 2 ;;
esac
mkdir -p "$out"
cp pafm00/kernel.config "$out/.config"
"${MAKE:-make}" "${args[@]}" olddefconfig
cmp pafm00/kernel.config "$out/.config"
"${MAKE:-make}" "${args[@]}" -j"${JOBS:-10}" Image.gz modules
