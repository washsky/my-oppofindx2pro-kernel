> Historical standalone-module record. Current installations should use the unified [Kernel11 Support package](KERNEL11-RELEASE.md). Its VINTF behavior is unchanged.

# PDEM30: keep Droidspaces features and adapt VINTF policy

This branch starts from the original full-featured #11 commit 09f503c7f.
It retains the BinderFS refcount fix, charger auto-boot changes, SYSVIPC and
IPv6 iptables NAT. No kernel source or kernel configuration changes are needed.
It supersedes the reduced-function configuration experiment for Droidspaces use.

## What changes

The original OPPO framework FCM5 matrix requires CONFIG_SYSVIPC=n and
CONFIG_IP6_NF_NAT=n for the unconditional 4.19.110 kernel requirements.
Those restrictions conflict with the custom Droidspaces kernel profile.

The generated Magisk module changes exactly those two values from n to y.
Every HAL requirement, other kernel option, conditional kernel requirement,
version check and other FCM level remains unchanged. The native VINTF check
continues to run against the real /proc/config.gz. This is an explicit custom
framework compatibility policy, not a claim of stock Android certification.
It does not hook Build.isBuildConsistent(), hide a dialog, falsify kernel config,
or disable the global compatibility check.

Only /data/adb/modules/pdem30_droidspaces_vintf is installed persistently.
Its post-fs-data script bind-mounts the adapted XML read-only at boot; system,
vendor and boot partition contents are unchanged. Magisk is required.

Guards require PDEM30, kernel release 4.19.157-perf+, the exact original #11
config SHA-256 and the audited original matrix SHA-256. Unknown kernels or
changed system matrices are skipped. The reduced-function experimental kernel
does not match this module's guards.

## Reproduce

Pull /system/etc/vintf/compatibility_matrix.5.xml from the unmodified system
view before installing this module, then run on the build host:

```sh
python3 scripts/pdem30/prepare-vintf-droidspaces.py matrix5-original.xml output-module
```

This creates output-module.zip, installable with Magisk from the original #11.
The generator refuses any unknown matrix and checks that reversing only the two
value edits restores the entire original XML byte-for-byte.

## Validation on 2026-12-04 (Asia/Shanghai)

- Original kernel config SHA-256: 33eeafc613390faa81fd22d1e2504a0bcdfad162b648c79a44de9ebe21309efe.
- Original matrix SHA-256: 89dd4d98348834dd14dcc17f4b9a1dfa9691dccf066b6d7c090a0a535350107b.
- Adapted matrix SHA-256: 46e71068c5d13ec6710044c304a11850c6f0c462738d1b997c59eed4abfac093.
- Without the overlay: Build.isBuildConsistent=false and verifyWithoutAvb=1.
- With a temporary overlay: true and 0.
- Unmounting it restores the original matrix hash and false / 1 results.
- After installing and rebooting: post-fs-data reports APPLIED; true / 0 in a
  fresh app_process probe, including the init mount namespace.
- CONFIG_SYSVIPC=y and CONFIG_IP6_NF_NAT=y remain enabled.
- Droidspaces v7.2.0 check: all MUST HAVE items pass. IPv6 NAT, user namespaces,
  memory/CPU/process limits and other OPTIONAL probes pass. The only failed
  RECOMMENDED item is the new mount API, which requires kernel 5.2+ and is
  unrelated to this adaptation.
- Droidspaces show reports two running existing containers; boot module reports
  two started, zero failed.
- 31 external modules loaded and kona-mtp-snd-card registered.
- Full boot partition hash remains 278460c89d2c1a791ae823984d30a58a86c55966d46ac9c2c5180919d835f8e4.

No new kernel build, permanent flash, default-branch merge, container setup
change, or operation on another phone was performed in this adaptation.

## Rollback

Disable PDEM30 Droidspaces VINTF policy adaptation in Magisk and reboot.
Alternatively, from authorized USB ADB:

```sh
adb -s fc87f480 shell su -c 'touch /data/adb/modules/pdem30_droidspaces_vintf/disable'
adb -s fc87f480 reboot
```

That restores the original matrix policy and may bring back its consistency
warning, because the full-featured kernel is intentionally retained. Do not
flash the earlier reduced-function kernel if complete Droidspaces support is
the objective. Rebuild/review this adaptation after an Android system update.
