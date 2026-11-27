# PDEM30 kernel #9 build and CI

## What this reproduces

The build entry point sets `LOCALVERSION=+` and `KBUILD_BUILD_VERSION=9` to preserve the
validated device release `4.19.157-perf+` and `#9` build identity. It uses the checked-in
#9 `.config`, Android Clang r399163b
(11.0.5), ARM64 GNU binutils, `LLVM=1`, `LLVM_IAS=0`, and the OPLUS
`OPLUS_FEATURE_SECURE_KEVENTUPLOAD=yes` build flag. The device-tree build is scoped
to OPPO project `19066` (the PDEM30/Kona tree present in the validated build evidence),
rather than trying to build every unrelated OPPO/OnePlus/realme project listed in the
vendor aggregate Makefile. `olddefconfig` is required to
leave the checked-in config byte-identical (SHA-256
`33eeafc613390faa81fd22d1e2504a0bcdfad162b648c79a44de9ebe21309efe`).

Run locally:

```bash
export PDEM30_CLANG_DIR=/path/to/clang-r399163b/bin
export PDEM30_OUT_DIR=/path/to/a/new/out-directory
export PDEM30_ARTIFACTS_DIR=/path/to/a/new/artifacts-directory
./scripts/pdem30/build-kernel9.sh
```

The script never cleans or overwrites an existing output directory deliberately;
choose a fresh `PDEM30_OUT_DIR` and `PDEM30_ARTIFACTS_DIR` for each run. It builds
`Image.gz-dtb` and in-tree modules, installs the modules into an artifact staging
root, and writes SHA-256 checksums. The module-signing private key is never part of source. For a CI kernel that can load
the already-installed #9 Magisk module bundle, add GitHub Actions secret
`PDEM30_MODULE_SIGNING_KEY` containing the exact #9 `certs/signing_key.pem` PEM text.
If absent, Kbuild generates a new key and the resulting kernel must not be used with the
existing #9 module bundle; the optional device-boot step refuses to run in that case.

## GitHub Actions runner requirements

This source tree includes `.github/workflows/pdem30-kernel9.yml`. It intentionally
uses a self-hosted runner labelled `pdem30-kernel9` because the full source plus
vendor subset is large and the validated Android Clang r399163b toolchain is not
committed. Configure a Linux x86_64 runner with:

- Android Clang r399163b at `/opt/android-clang-r399163b/bin`
- `aarch64-linux-gnu-gcc`, `aarch64-linux-gnu-ld`, `aarch64-linux-gnu-objcopy`
- `make`, `bc`, `bison`, `flex`, `openssl`, `perl`, `python3`
- for optional hardware boot: Android platform-tools and a USB-connected, unlocked PDEM30

For optional RAM-only testing, set repository variable `PDEM30_BASE_BOOT_IMAGE`
to the runner-local known-good #9 boot image (the already-tested ramdisk/DTB base, SHA-256
`6157fbc607e3ff645c5685b753b51aaf5003ca9da0779761f3a02f7be45d3ece`), add secret `PDEM30_MODULE_SIGNING_KEY` with the
matching #9 module-signing private key, and manually dispatch the workflow with
`ramonly_boot=true` and the fastboot serial. The job uses only `fastboot boot`, waits for Android `sys.boot_completed=1`, and captures
read-only uname, Wi-Fi/process state, logcat and dmesg artifacts. It contains no
`fastboot flash`, `erase`, or partition-update command. Speaker playback and microphone
recording still require manual physical confirmation; the workflow does not fake those
results. The default
is `ramonly_boot=false`.

The base boot image is intentionally not committed: it is a device/OEM binary. The build script
checks its SHA-256 before repacking so a different ramdisk/DTB cannot be substituted silently.

## Scope and limitations

- The checked-in config and selected #9 source changes are snapshotted from the
  validated workspace; the source revision is in `SOURCE-REVISION.txt`.
- QCA6390 `qcacld-3.0` source and the Magisk module bundle are maintained separately
  from this kernel source snapshot. This workflow builds the kernel and in-tree
  modules; it does not claim to rebuild the external WLAN module bundle.
- The CI artifact is a build output, not a hardware PASS. Hardware validation still
  requires booting the generated image and checking WLAN, ADSP/PDR/FastRPC and Audio.
- No permanent partition write is performed by this workflow.

## Public repository and first push

The target GitHub repository is public and was empty when checked. The complete source
snapshot is approximately 994 MB, contains no individual file over 100 MB, and includes
vendor source files; confirm you have redistribution rights before making the initial
public push. The local source snapshot is prepared on branch `kernel9-release`; pushing
that branch from a network-enabled Git client will create the first repository content.

Do not add `certs/signing_key.pem` to Git. Store it only as the Actions secret described
above. The checked-in `.x509` file is public certificate material and is safe to publish.
