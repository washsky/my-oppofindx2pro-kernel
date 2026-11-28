# PDEM30 BinderFS / charger auto-boot kernel bring-up

Date: 2026-11-28  
Target: OPPO PDEM30 / Qualcomm SM8250 (Kona), project 19066  
Current device build observed: Android 12 / API 31, `OPPO/PDEM30/OP4A7A:12/RKQ1.211103.002/Q.202205171508:user/release-keys`  
Current installed kernel before this build: `4.19.157-perf+ #9`  
Source base: `abb03406a` (`kernel9-release`)  
Working branch: `pdem30-binderfs-charger-debug-20261128`

## Source changes in this branch

1. `drivers/android/binderfs.c`: initialize the binder-control `struct binder_device` owning reference with `refcount_set(&device->ref, 1)` immediately after successful allocation. The sibling BinderFS device creation path already does this; `binderfs_evict_inode()` decrements the reference on character inode eviction.
2. Charger auto-boot patch recovered from the uncommitted `kernel9-ac-power-on-experiment` worktree and its evidence backup:
   - `drivers/input/misc/qpnp-power-on.c`: read-only `trigger_en` diagnostics and enable USB/DC PON trigger bits on `PON_POWER_OFF_SHUTDOWN`, with a register readback/log.
   - `init/main.c` and `vendor/oplus/kernel/system/project_info/boot_mode.c`: when startup mode is `dc_charger` or `usb_charger`, normalize `androidboot.mode=charger` to `normal` in the kernel, `/proc/cmdline`, and init command-line copies before early parameter parsing.
3. `configs/pdem30-binderfs-kasan-debug.fragment`: optional high-instrumentation diagnostic fragment; not used for the first ABI-compatible boot image.

## Charger feature evidence and limitation

Historical evidence under `pdem30-power-on-evidence-20261128/` records an installed-kernel boot with `sys.boot_completed=1`, `ro.bootmode=normal`, `androidboot.mode=normal`, and `androidboot.startupmode=dc_charger`. The boot log shows the kernel command line normalized to `androidboot.mode=normal`. This supports the charger-mode normalization path working on the target device.

The shutdown path is `do_msm_poweroff()` -> `qpnp_pon_system_pwr_off(PON_POWER_OFF_SHUTDOWN)`. The patch sets `PON_DC_CHG` and `PON_USB_CHG` in the primary PMIC `QPNP_PON_TRIGGER_EN` register. Historical post-boot reads show those bits as zero, but the PMIC may reset the register after a successful power-on. The old `/sys/fs/pstore` was empty and there is no retained post-write readback from the actual shutdown event. Therefore the historical DC-charger boot is observed, while the precise shutdown-time PMIC write/readback still needs a fresh controlled test. Do not claim a fully instrumented PMIC write proof yet.

## Build profiles

### ABI-compatible first-boot candidate (#11)

- Output: `out-pdem30-binderfs-charger-abi-20261128/`
- Artifacts: `artifacts-pdem30-binderfs-charger-abi-20261128/`
- Config is byte-identical to `configs/pdem30-kernel9.config`, SHA-256 `33eeafc613390faa81fd22d1e2504a0bcdfad162b648c79a44de9ebe21309efe`.
- Toolchain: Android Clang r399163b / Clang 11.0.5, LLD 11.0.5, ARM64 GNU binutils.
- Build: `Image.gz-dtb modules`, PASS; `modules_install`, PASS.
- Kernel release: `4.19.157-perf+ #11`.
- All 12,790 original #9 `Module.symvers` symbol CRCs are unchanged; 51 additional in-tree module symbols are present. This preserves the existing #9 external module ABI.
- Existing #9 module-signing public-key fingerprint was reused locally and matches the installed #9 certificate. The staged `.ko` files carry the `~Module signature appended~` trailer. The private key is not in source control.
- `modules_install` emitted a non-fatal `depmod` warning that `modules.builtin.modinfo` was absent; module installation and depmod metadata generation completed.

Key hashes:

- `.config`: `33eeafc613390faa81fd22d1e2504a0bcdfad162b648c79a44de9ebe21309efe`
- `Image.gz-dtb`: `14fd7e4fb32ff8474fceb867090d85a24943a811ec0d5fcbf4f2d95609487e55`
- `vmlinux`: `f1ba2b0299c9ef007c7bcfacc829290f958279773e93858e4d25eae0193ec565`
- `Module.symvers`: `44dd9c3f177fa275640f9230471586e9cb63001efefdee5acec4b4728a34188e`
- RAM-only Android boot v2 image: `48f8672ee9fad3471ad00743148830bd8ba0e7f8c0c652a0afc8aca8cd006430`

The RAM-only boot image is 33,873,068 bytes. It was packed by replacing only the kernel segment in the read-only 96 MiB current #9 boot-partition backup (SHA-256 `399550d0db718ee5fd5bab1818541e3707ae95c6aae41495918719f61357c123`), preserving its ramdisk and DTB. It fits within the 100,663,296-byte boot partition. The packer reports Android boot header v2 and 4096-byte pages.

### KASAN diagnostic-only build (#10)

- Output: `out-pdem30-binderfs-charger-debug-20261128/`
- Artifacts: `artifacts-pdem30-binderfs-charger-debug-20261128/`
- `CONFIG_KASAN=y`, `CONFIG_KASAN_SW_TAGS=y`, outline instrumentation, Debug Objects, Atomic Sleep checks, DWARF4, KALLSYMS_ALL.
- Build: `Image.gz-dtb modules`, PASS.
- Image hash: `6fa551dfdc8b05903ea40652bdd648816ae053e3dbb6f766fb669b1db2337ccf`.
- RAM-only boot image hash: `2e3675f43c5fb0245305a391206e4c67a2add29e37520d19c142098d239b6e7e`.
- KASAN changes 8,807 existing module symbol CRCs relative to #9. Do not boot this diagnostic image with the existing #9 external module bundle. Use only with a matching rebuild of every required external module in a controlled environment.

## New hardware evidence: BinderFS refcount panic during reboot

On 2026-11-28, the first `adb reboot bootloader` attempt did not reach fastboot. The installed #9 kernel panicked during shutdown. The preserved pstore record reports `refcount_t: underflow; use-after-free`, `refcount_dec_checked`, and the call chain `binderfs_evict_inode()` -> `evict()` -> `iput()` -> dentry eviction -> `binderfs_kill_super()` -> `cleanup_mnt()`.

This directly confirms the BinderFS teardown refcount defect on the target device. In the current source, ordinary BinderFS device creation initializes `device->ref` to one, but `binderfs_binder_ctl_create()` did not. The new one-line initialization in this branch addresses that exact missing owner reference. See `evidence/binderfs-refcount-panic-20261128.txt`; raw pstore is preserved in the local research evidence directory and its SHA-256 is recorded there.

The panic explains why the requested reboot-to-bootloader did not reach fastboot. The device rebooted back into #9 after panic recovery. The new #11 image has not yet been booted. The host later recovered to #9 with boot ID `fdbb3781-5222-4c90-8f26-0f2a22d1129a`; battery remained at 100% and USB powered. The Redroid container is currently stopped. A corrected helper was compiled using this kernel tree's vendor UAPI (`binderfs_device.major/minor` are `__u8` here, unlike the generic NDK header's `__u32` fields); it successfully created the three named devices once, but they were lost on the subsequent host reboot. The original NDK-built helper returned `EINVAL` because its ioctl encoded the wrong structure size. The guest container was not restored after the later reboot to avoid another shutdown/unmount cycle on #9.

## Device state and first temporary boot

After the first reboot attempt, the PDEM30 recovered into its original installed `4.19.157-perf+ #9` kernel with a new boot ID. USB ADB was initially available, but the subsequent container stop/recovery caused the device transport to disappear; the last check showed Wi-Fi ADB offline and no USB Fastboot device. Battery had been 100% before the reboot. The original Redroid container was restarted from its saved configuration, but its custom BinderFS device paths were missing because the dynamic BinderFS nodes are not automatically recreated across host reboot.

A prior task had already performed a permanent `fastboot flash boot` for the installed #9 kernel; its read-only boot-partition backups are preserved. No additional reboot, `fastboot boot`, `fastboot flash`, partition write, or other device modification was performed in this bring-up. First device validation must use the ABI-compatible #11 image with `fastboot boot` only. Do not use `fastboot flash`. A USB data connection is required; the historical fastboot serial was `fc87f480`. After connecting USB and confirming `fastboot devices`, enter bootloader and boot the image. If temporary boot fails, `fastboot reboot` returns to the currently installed #9 boot partition.

After boot, verify `uname -a` shows #11, `sys.boot_completed=1`, all existing modules and services load, BinderFS mounts/eviction behave correctly, and the charger-mode normalization logs are present. Recreate the named BinderFS devices (`pdem30-binder`, `pdem30-hwbinder`, `pdem30-vndbinder`) using `BINDER_CTL_ADD` before restarting the Redroid container. Important: the existing `arm13-binderfs-add` helper was built against the generic NDK UAPI where `major`/`minor` are 32-bit; this vendor kernel UAPI defines them as 8-bit, so the ioctl number differs and the old helper returns `EINVAL`. A corrected temporary helper using the target kernel UAPI layout was compiled locally but could not be run after the device transport disappeared. Verify PMIC trigger state with the read-only `trigger_en` attributes and perform a separate real DC/USB charger power-on test. Do not permanently flash until all temporary-boot and recovery checks pass.
