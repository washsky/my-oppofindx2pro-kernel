# PDEM30 kernel #9 source snapshot build validation

Date: 2026-11-27 (workspace local time)

## Result

- `olddefconfig`: PASS; resulting `.config` is byte-identical to the captured #9 config.
- Full `Image.gz-dtb` build: PASS with Android Clang r399163b (11.0.5).
- In-tree `modules` build and `modules_install`: PASS (9 loadable in-tree modules).
- Kernel release: `4.19.157-perf+`.
- Build target was scoped to PDEM30 device-tree project `19066`.

## Configuration and ABI comparison

- Config SHA-256: `33eeafc613390faa81fd22d1e2504a0bcdfad162b648c79a44de9ebe21309efe`.
- Original #9 `Module.symvers`: 12,790 symbols.
- Snapshot build `Module.symvers`: 12,841 symbols.
- All 12,790 original symbols are present with identical CRCs; there are no missing or changed original entries.
- The 51 additional entries are exports from the 9 in-tree modules included by the `modules` target.

## Important signing qualification

This validation build did **not** receive the original #9 module-signing private key. Kbuild therefore used a different local signing key. Its image is a compile-validation artifact only and must not be booted with the already-installed #9 Magisk modules.

For CI hardware testing, configure Actions secret `PDEM30_MODULE_SIGNING_KEY` with the exact PEM contents of the existing #9 `certs/signing_key.pem`. The build script verifies its public-key fingerprint against the checked-in public certificate before proceeding. The private key itself is never stored in this source tree. Without that secret, the optional RAM-only boot step refuses to run.

The public-key SHA-256 reference is `9b623063208a7f8cf7a187078d924622048f82a3c4f030617ec7dc3fc5910d9d`.

## Validation artifact

The local compile-validation `Image.gz-dtb` SHA-256 (built with a temporary, non-matching signing key) is:

`33109ca59e83c631ca0ea3f9e4093561cda44f135319f81ae59ee2a9c027ef3d`

This is not the previously hardware-tested #9 boot image and is not marked hardware PASS.

## Remaining source-tree caveats

Three legacy symlinks remain unresolved in the original source snapshot: the generic device-tree bindings documentation link, `include/linux/cpu_jank_info.h`, and the optional `oppo_slpirst` driver link into an unavailable `msm_amss` tree. The selected PDEM30 build completed without these targets; no active include/Kconfig dependency on the latter two was found. They are documented rather than silently replaced with stubs.
