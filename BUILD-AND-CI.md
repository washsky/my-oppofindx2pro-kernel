# PDEM30 #11 build and packaging

## Kernel

Use `kernel11-release`. Its C sources include #9 plus BinderFS and charger changes.
`configs/pdem30-kernel11.config` is byte-identical to the full-featured #9 config:
SHA-256 `33eeafc613390faa81fd22d1e2504a0bcdfad162b648c79a44de9ebe21309efe`.
SYSVIPC and IPv6 NAT remain enabled.

```sh
export PDEM30_CLANG_DIR=/path/to/clang-r399163b/bin
export PDEM30_OUT_DIR=/path/to/fresh/out-kernel11-build
export PDEM30_ARTIFACTS_DIR=/path/to/artifacts-kernel11
export PDEM30_BASE_BOOT_IMAGE=/path/to/audited-current-kernel11-boot-backup.img
# Supply PDEM30_MODULE_SIGNING_KEY securely: the original shared #9/#11 key.
./scripts/pdem30/build-kernel11.sh
```

The script pins #11, LOCALVERSION=+, its established timestamp, Android Clang 11.0.5,
and project 19066. This preserves the existing module loader interface. It verifies
config, signing public key, and base boot hashes. The base is the current full
96 MiB #11 partition backup, SHA-256
`278460c89d2c1a791ae823984d30a58a86c55966d46ac9c2c5180919d835f8e4`.
The original #9 signing key is still required; never commit or publish it.
The script records the actual Git source commit separately from uname.

Only `.github/workflows/pdem30-kernel11.yml` is the current, manually dispatched CI entry. It uses a
self-hosted Linux x64 runner with Clang r399163b and ARM64 GNU binutils. Set the
repository variable `PDEM30_KERNEL11_BASE_BOOT_IMAGE` to the runner-local backup
path and retain secret `PDEM30_MODULE_SIGNING_KEY`. Hardware boot is opt-in,
uses only `fastboot boot`, and is never a permanent flash. CI artifacts alone do
not imply a hardware test passed. The old workflow remains on the frozen #9 branch.

## Unified Magisk package

Use the audited Audio/WLAN v2 payload, not the superseded #9 loader bundle.
The packager verifies its pinned original manifest and every file before copying.

```sh
python3 scripts/pdem30/package-kernel11-support.py   /path/to/audited-audio-wifi-v2   /path/to/original-compatibility_matrix.5.xml   /path/to/new/pdem30-kernel11-support
```

This creates `pdem30-kernel11-support.zip`. It includes 31 unchanged signed driver
modules, their existing load order, a guarded VINTF adapter and migration scripts.
The generator checks exactly two original XML values; no raw system matrix or
binary payload is tracked in source. This is packaging, not rebuilding the external
audio/WLAN drivers. Keep their original matching sources and provenance separately.

Validate the zip CRCs, PAYLOAD.sha256, shell syntax and package checksum, then install
with Magisk on the audited #11 kernel. The runtime checksum excludes the installer
(which Magisk removes) and generated migration/log files. Reboot and validate before
archiving any superseded module directories.

For original #9 reproduction use branch `kernel9-release` and its own build script.
Do not rename a newly changed kernel to #9 or use reduced-function VINTF experiments.
