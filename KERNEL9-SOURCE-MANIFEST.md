# OPPO PDEM30 kernel #9 source snapshot

This directory is a clean, self-contained source snapshot assembled from the validated
#9 working tree. It is intentionally separate from the research/build workspace.

- Target: OPPO PDEM30 / Qualcomm SM8250 / arm64
- Kernel release: 4.19.157-perf+
- Baseline commit: recorded in `SOURCE-REVISION.txt`
- Validated config snapshot: `configs/pdem30-kernel9.config`
- Toolchain used for the validated build: Android Clang r399163b / Clang 11.0.5
- Hardware result: see the accompanying #9 hardware regression report in the research workspace.

The PDEM30 build selects only vendor device-tree project `19066`. The vendor `rootguard` and `include/linux/fs` source symlinks have been materialized as
ordinary directories. The 19 MB vendor source subset required by the kernel symlinks is
under `vendor/`, and 77 source symlinks have been rewritten to repository-relative paths.

No build output, kernel image, module binary, device log, or private signing key is included.
One legacy SLPI sensor-driver symlink points to an unavailable `msm_amss` source tree; the
current PDEM30 kernel configuration does not reference that driver. The old
`include/linux/cpu_jank_info.h` symlink is also dangling in the original source workspace
and has no active include reference in this configuration.
The OEM-compatible public certificate is retained at `certs/oppo_stock_module_signing.pem`.
The #9 module-signing public certificate is retained at `certs/pdem30-kernel9-module-signing.x509`;
its public-key SHA-256 is `9b623063208a7f8cf7a187078d924622048f82a3c4f030617ec7dc3fc5910d9d`.
The build-time module signing private key must be generated/provided separately and must
never be committed.
