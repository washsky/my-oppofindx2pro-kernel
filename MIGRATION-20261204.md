# Kernel11 repository and Magisk consolidation: validation

Date: 2026-12-04 (Asia/Shanghai).

## Source organization

- Recommended mainline: kernel11-release, descending from the full-featured #11.
- kernel9-release remains frozen at abb03406ac90dcb6773f32af43e8256d370168b8.
- Kernel C code and full Droidspaces configuration are unchanged by this consolidation.
- One current kernel11 build script, versioned config and manual CI workflow.
- Historical debug branches remain evidence, not installation targets.

## Unified module

- ID: pdem30_kernel11_support.
- Asset: pdem30-kernel11-support.zip.
- SHA-256: efe7aaef86297ceceab7ff90e7c8471ca658f1f7aa6a27a890c8a341f6b80e6e.
- Compressed size: 92,120,843 bytes.
- 31 original signed audio/WLAN binaries copied unchanged from audited v2 payload.
- The exact original module load order is retained; no forced module loading.
- VINTF adapter retains the already-validated two edits and hash guards.
- Runtime SHA-256 manifest covers all installed payload and scripts.

## Reboot validation after replacing the active pair

- sys.boot_completed=1.
- Unified status log ends in COMPLETE; all 31 modules present.
- Native Build.isBuildConsistent=true; VintfObject.verifyWithoutAvb=0.
- kona-mtp-snd-card registered; WLAN reconnected.
- SYSVIPC and IPv6 NAT remain enabled.
- Droidspaces MUST HAVE checks pass; existing two containers auto-start.
- New mount API remains an unsupported recommendation on 4.19, as before.
- No boot/system/vendor partition flash; no unrelated Magisk modules changed.
- Speaker playback, microphone capture and physical charger cycle were not retested.

## Legacy migration

After reboot validation, the four old module directories were moved to
/data/adb/pdem30_kernel11_legacy. None were deleted. The new module alone is
visible/active as kernel support in Magisk. The saved original states are:

| Module | Original state |
|---|---|
| pdem30-audio-wifi-fix-v2 | enabled |
| pdem30_droidspaces_vintf | enabled |
| pdem30-kernel9-ramonly-modules | disabled |
| pdem30-ramonly-audio-modules | disabled |

The restore-legacy helper was exercised against an isolated directory fixture:
archived directories were restored, the two originally enabled flags removed,
the two originally disabled flags retained, and unknown module IDs rejected.
It was not used to change the successful live installation back to legacy mode.
Use the rollback command in KERNEL11-RELEASE.md if needed.

## Checks

- ZIP integrity and every runtime payload checksum verified.
- Original input package manifest and all original files verified.
- Shell syntax checks passed for new scripts and generated module scripts.
- Kernel config identity and required features checked.
- Workflow YAML parsed and its versioned base-image variable checked.
- Git diff whitespace check passed for the new changes.
- No full kernel recompile was needed: this task changed packaging and entry points.
