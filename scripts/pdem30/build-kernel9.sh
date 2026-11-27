#!/usr/bin/env bash
set -euo pipefail

SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
OUT="${PDEM30_OUT_DIR:-$SRC/out-kernel9-build}"
ARTIFACTS="${PDEM30_ARTIFACTS_DIR:-$SRC/artifacts-kernel9}"
CLANG_DIR="${PDEM30_CLANG_DIR:-}"
JOBS="${PDEM30_JOBS:-$(getconf _NPROCESSORS_ONLN)}"
EXPECTED_CONFIG_SHA256="33eeafc613390faa81fd22d1e2504a0bcdfad162b648c79a44de9ebe21309efe"
EXPECTED_MODULE_SIGNING_PUBKEY_SHA256="9b623063208a7f8cf7a187078d924622048f82a3c4f030617ec7dc3fc5910d9d"
EXPECTED_BASE_BOOT_SHA256="6157fbc607e3ff645c5685b753b51aaf5003ca9da0779761f3a02f7be45d3ece"

if [[ -z "$CLANG_DIR" || ! -x "$CLANG_DIR/clang" ]]; then
  echo "Set PDEM30_CLANG_DIR to the Android Clang r399163b bin directory" >&2
  exit 2
fi
for tool in make bc bison flex openssl perl python3; do
  command -v "$tool" >/dev/null || { echo "Missing host tool: $tool" >&2; exit 2; }
done
for tool in aarch64-linux-gnu-gcc aarch64-linux-gnu-ld aarch64-linux-gnu-objcopy; do
  command -v "$tool" >/dev/null || { echo "Missing cross tool: $tool" >&2; exit 2; }
done
[[ -x /sbin/depmod ]] || { echo "Missing /sbin/depmod (install kmod)" >&2; exit 2; }

mkdir -p "$OUT" "$ARTIFACTS"
export PATH="$CLANG_DIR:$PATH"
export ARCH=arm64 LLVM=1 LLVM_IAS=0
export CROSS_COMPILE=aarch64-linux-gnu- CLANG_TRIPLE=aarch64-linux-gnu-
export OPLUS_FEATURE_SECURE_KEVENTUPLOAD=yes PDEM30_BUILD=1
export KBUILD_BUILD_USER=builder KBUILD_BUILD_HOST=pdem30-kernel9 KBUILD_BUILD_VERSION=9
export LOCALVERSION=+
export KBUILD_BUILD_TIMESTAMP="${KBUILD_BUILD_TIMESTAMP:-Fri Nov 27 00:27:38 CST 2026}"

cp "$SRC/configs/pdem30-kernel9.config" "$OUT/.config"
if [[ -n "${PDEM30_MODULE_SIGNING_KEY:-}" ]]; then
  mkdir -p "$OUT/certs"
  umask 077
  printf '%s\n' "$PDEM30_MODULE_SIGNING_KEY" > "$OUT/certs/signing_key.pem"
  chmod 0600 "$OUT/certs/signing_key.pem"
  ACTUAL_PUBKEY_SHA256="$(openssl pkey -in "$OUT/certs/signing_key.pem" -pubout -outform DER 2>/dev/null | sha256sum | awk '{print $1}')"
  if [[ "$ACTUAL_PUBKEY_SHA256" != "$EXPECTED_MODULE_SIGNING_PUBKEY_SHA256" ]]; then
    echo "Signing key does not match the #9 module bundle public certificate" >&2
    exit 5
  fi
else
  echo "WARNING: PDEM30_MODULE_SIGNING_KEY is unset; Kbuild will generate a new key." >&2
  echo "Existing #9 Magisk modules will not be signature-compatible with this kernel." >&2
fi
make -C "$SRC" O="$OUT" CC=clang HOSTCC=clang PDEM30_BUILD=1 olddefconfig
ACTUAL_CONFIG_SHA256="$(sha256sum "$OUT/.config" | awk '{print $1}')"
if [[ "$ACTUAL_CONFIG_SHA256" != "$EXPECTED_CONFIG_SHA256" ]]; then
  echo "Config changed after olddefconfig: $ACTUAL_CONFIG_SHA256" >&2
  diff -u "$SRC/configs/pdem30-kernel9.config" "$OUT/.config" || true
  exit 3
fi

make -C "$SRC" O="$OUT" CC=clang HOSTCC=clang PDEM30_BUILD=1 Image.gz-dtb modules -j"$JOBS"
make -C "$SRC" O="$OUT" CC=clang HOSTCC=clang PDEM30_BUILD=1 \
  INSTALL_MOD_PATH="$ARTIFACTS/modules-root" modules_install

if [[ -n "${PDEM30_MODULE_SIGNING_KEY:-}" ]]; then
  ACTUAL_CERT_PUBKEY_SHA256="$(openssl x509 -inform DER -in "$OUT/certs/signing_key.x509" -pubkey -noout | openssl pkey -pubin -outform DER 2>/dev/null | sha256sum | awk '{print $1}')"
  [[ "$ACTUAL_CERT_PUBKEY_SHA256" == "$EXPECTED_MODULE_SIGNING_PUBKEY_SHA256" ]] || { echo "Kbuild module-signing certificate mismatch" >&2; exit 6; }
fi

mkdir -p "$ARTIFACTS/kernel"
cp "$OUT/arch/arm64/boot/Image.gz-dtb" "$ARTIFACTS/kernel/Image.gz-dtb"
cp "$OUT/vmlinux" "$ARTIFACTS/kernel/vmlinux"
cp "$OUT/Module.symvers" "$ARTIFACTS/kernel/Module.symvers"
cp "$OUT/.config" "$ARTIFACTS/kernel/config"
cp "$SRC/SOURCE-REVISION.txt" "$ARTIFACTS/kernel/"
cp "$SRC/KERNEL9-SOURCE-MANIFEST.md" "$ARTIFACTS/kernel/"

if [[ -n "${PDEM30_BASE_BOOT_IMAGE:-}" ]]; then
  [[ -f "$PDEM30_BASE_BOOT_IMAGE" ]] || { echo "Base boot image not found" >&2; exit 4; }
  ACTUAL_BASE_BOOT_SHA256="$(sha256sum "$PDEM30_BASE_BOOT_IMAGE" | awk '{print $1}')"
  [[ "$ACTUAL_BASE_BOOT_SHA256" == "$EXPECTED_BASE_BOOT_SHA256" ]] || { echo "Base boot image is not the known-good #9 ramdisk/DTB base" >&2; exit 7; }
  python3 "$SRC/scripts/pdem30/pack_ramonly_boot.py" \
    "$PDEM30_BASE_BOOT_IMAGE" "$ARTIFACTS/kernel/Image.gz-dtb" \
    "$ARTIFACTS/kernel/boot-pdem30-kernel9-ramonly.img"
fi

(
  cd "$ARTIFACTS"
  find . -type f ! -name SHA256SUMS -print0 | sort -z | xargs -0 sha256sum > SHA256SUMS
)
echo "Kernel #9 build complete: $ARTIFACTS"
