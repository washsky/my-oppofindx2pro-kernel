# Kernel11 release and unified support module

## Version decision

#11 is a descendant of the frozen #9 release: it adds BinderFS binder-control
reference initialization and charger power-on/mode normalization. The current
mainline retains the full #9/#11 config and original module ABI. #9 remains a
rollback baseline, not an active branch to merge the same changes into again.

The standard entry is `kernel11-release`. Historical experiment branches remain
as evidence and are not install/update targets. In particular, the experiment that
disabled SYSVIPC is not part of this release.

## One kernel support module

`pdem30_kernel11_support` replaces only these kernel-related modules:

| Legacy module | Previous state | Unified behavior |
|---|---|---|
| pdem30-audio-wifi-fix-v2 | enabled | Same 31 binaries and load order |
| pdem30_droidspaces_vintf | enabled | Same two FCM5 policy edits and hash guards |
| pdem30-kernel9-ramonly-modules | disabled | Superseded loader, stays inactive |
| pdem30-ramonly-audio-modules | disabled | Superseded loader, stays inactive |

Droidspaces runtime/init, LSPosed, Zygisk and unrelated personal modules remain
independent. Charger/BinderFS fixes are in the kernel, not duplicated by Magisk.

The new installer verifies device, kernel release/version/config, payload and
matrix identity before disabling old modules. `legacy-state` records their initial
enabled/disabled states. Runtime checksums verify the binaries and scripts before
loading; q6_pdr_dlkm is deliberately omitted because Q6 PDR is built into #11.
VINTF continues to check real kernel capabilities against an explicitly adapted
custom policy; the rest of the matrix is preserved. No Build hook or config spoofing.

## Migration and rollback

Install the unified zip using Magisk and reboot. Confirm 31 modules, the sound
card, Wi-Fi, native VINTF result 0 and `droidspaces check` before moving legacy
folders from `/data/adb/modules` into `/data/adb/pdem30_kernel11_legacy`.
Keep the archived folders for rollback; do not delete them casually.

To restore the original separate modules and their prior enabled states:

```sh
adb -s fc87f480 shell su -c 'sh /data/adb/modules/pdem30_kernel11_support/rollback.sh'
adb -s fc87f480 reboot
```

The rollback helper restores archived directories, preserves originally disabled
loaders as disabled, enables the originally active pair, and disables the unified
module. Removing the unified module via Magisk also restores legacy states, but
an additional reboot may be needed to start the restored loaders.
Disabling the unified module alone does not automatically enable legacy drivers;
use the rollback helper when you want the old working setup back.

Kernel downgrade is a separate operation: the unified package intentionally
refuses #9 and unknown kernels. Restore the appropriate #9 support bundle before
a kernel downgrade. This package never flashes a boot partition.

## Validation boundaries

Existing #11 hardware evidence covers the unchanged kernel C sources. This task
changes repository entry points and packages the same audited modules together.
It does not claim a new kernel binary build or physical charger cycle test.
The final migration report records reboot, drivers, VINTF and Droidspaces results.

See [the completed migration validation](MIGRATION-20261204.md).
