#!/usr/bin/env bash
# Experimental #11 VINTF config fix with SCM stamp; never flashes a device.
set -euo pipefail
SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
: "${PDEM30_OUT_DIR:?Set a separate output directory}"
: "${PDEM30_CLANG_DIR:?Set the r399163b bin directory}"
: "${PDEM30_BASE_BOOT_IMAGE:?Set the current device boot backup}"
: "${PDEM30_ARTIFACTS_DIR:?Set a separate artifact directory}"
OUT="$PDEM30_OUT_DIR"
ARTIFACTS="$PDEM30_ARTIFACTS_DIR"
# Keep #11 signing identity; disable IPv6 iptables NAT and System V IPC as required by FCM 5.
test -s "$OUT/certs/signing_key.pem"
REV="$(git -C "$SRC" rev-parse --verify HEAD)"
test -z "$(git -C "$SRC" status --porcelain --untracked-files=no)" || { echo 'Commit tracked changes before stamping' >&2; exit 1; }
export PATH="$PDEM30_CLANG_DIR:$PATH"
export ARCH=arm64 LLVM=1 LLVM_IAS=0 CROSS_COMPILE=aarch64-linux-gnu- CLANG_TRIPLE=aarch64-linux-gnu-
export OPLUS_FEATURE_SECURE_KEVENTUPLOAD=yes PDEM30_BUILD=1
export KBUILD_BUILD_USER=builder KBUILD_BUILD_HOST=pdem30-kernel11-scm KBUILD_BUILD_VERSION=12
export LOCALVERSION="+-g${REV:0:12}"
export KBUILD_BUILD_TIMESTAMP="$(git -C "$SRC" show -s --format=%cD HEAD)"
mkdir -p "$ARTIFACTS"
cp "$SRC/configs/pdem30-kernel11-vintf.config" "$OUT/.config"
make -C "$SRC" O="$OUT" CC=clang HOSTCC=clang PDEM30_BUILD=1 olddefconfig
test "$(sha256sum "$OUT/.config" | cut -d' ' -f1)" = af3e79b2284b09c23f05873340a38f6621d7a0039958cd363a557f09228b2bb0
make -C "$SRC" O="$OUT" CC=clang HOSTCC=clang PDEM30_BUILD=1 Image.gz-dtb modules -j"${PDEM30_JOBS:-8}"
test "$(sha256sum "$OUT/.config" | cut -d' ' -f1)" = af3e79b2284b09c23f05873340a38f6621d7a0039958cd363a557f09228b2bb0
grep -Fx "#define UTS_RELEASE \"4.19.157-perf${LOCALVERSION}\"" "$OUT/include/generated/utsrelease.h"
cp "$OUT/arch/arm64/boot/Image.gz-dtb" "$OUT/Module.symvers" "$OUT/.config" "$ARTIFACTS/"
printf '%s\n' "$REV" > "$ARTIFACTS/source-commit.txt"
python3 "$SRC/scripts/pdem30/pack_ramonly_boot.py" "$PDEM30_BASE_BOOT_IMAGE" "$OUT/arch/arm64/boot/Image.gz-dtb" "$ARTIFACTS/boot-kernel11-scm-ramonly.img"
(cd "$ARTIFACTS" && sha256sum Image.gz-dtb Module.symvers .config boot-kernel11-scm-ramonly.img > SHA256SUMS)
