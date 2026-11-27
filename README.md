# OPPO PDEM30 kernel #9 (Linux 4.19.157)

Independent source snapshot for the RAM-only validated PDEM30 / Qualcomm SM8250
kernel candidate. The hardware-tested #9 candidate passed WLAN connectivity,
ADSP/PDR/FastRPC runtime checks, speaker playback and microphone recording.

This repository is the source/build reproduction project. It does not contain the
hardware-tested boot image, Magisk module binaries, device logs, or private signing
keys. The original #8 rollback baseline remains separate.

## Build

See [`BUILD-AND-CI.md`](BUILD-AND-CI.md) and run:

```bash
export PDEM30_CLANG_DIR=/path/to/clang-r399163b/bin
export PDEM30_OUT_DIR=/path/to/a/fresh/out-directory
export PDEM30_ARTIFACTS_DIR=/path/to/a/fresh/artifacts-directory
./scripts/pdem30/build-kernel9.sh
```

The checked-in configuration is `configs/pdem30-kernel9.config`. The build pins
`LOCALVERSION=+`, build number `#9`, Clang r399163b, and PDEM30 device-tree project
19066. The build script rejects config drift.

## GitHub Actions

`.github/workflows/pdem30-kernel9.yml` uses a self-hosted runner with the exact
Android Clang toolchain. Hardware boot is opt-in and uses only `fastboot boot`.
To reuse the already-installed #9 Magisk module bundle, Actions secret
`PDEM30_MODULE_SIGNING_KEY` must contain the exact existing #9 module-signing key;
never commit that key. Supply the runner-local known-good #9 boot image (the tested
ramdisk/DTB base, SHA-256 `6157fbc607e3ff645c5685b753b51aaf5003ca9da0779761f3a02f7be45d3ece`)
through repository variable `PDEM30_BASE_BOOT_IMAGE`.

## Status

- #9 hardware regression: PASS (see the handoff report in the original work area)
- Independent source `olddefconfig`: PASS, exact config hash
- Independent `Image.gz-dtb` compilation: PASS
- GitHub Actions execution: pending publication and self-hosted runner setup
- New CI kernel hardware test: pending matching signing secret and opt-in RAM-only boot

The build validation report records the temporary-key limitation of the local compile
check. Do not treat that temporary-key image as a hardware-tested release.
