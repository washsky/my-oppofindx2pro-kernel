# PDEM30 kernel #11 VINTF compatibility experiment

Validated on 2026-12-04 (Asia/Shanghai), using USB and fastboot boot only. No permanent boot flash or system/vendor edits were performed.

## Scope and merge assessment

The #11 branch already includes both changes on top of kernel9-release (abb03406a):
- 3de6d1702: initialize binder-control device refcount.
- 871f25e7d: charger power-on trigger and charger-mode normalization.

This experiment retains both. The default branch and original #11 branch are unchanged.

## Actual failure

A read-only app_process reflection probe invoked android.os.Build.isBuildConsistent() and android.os.VintfObject.verifyWithoutAvb() in a new process. Original #11 returned false and 1 respectively. The resulting logcat explicitly reported FCM level 5 rejecting CONFIG_IP6_NF_NAT=y. Reading the device's compatibility_matrix.5.xml also found CONFIG_SYSVIPC=n required for its 4.19.110+ kernel requirements.

Final configuration disables IP6_NF_NAT and SYSVIPC, including their dependent options. PDEM30_SYSVIPC_ABI retains the actual original sysv_sem/sysv_shm fields and types in task_struct while IPC system calls remain disabled. This preserves existing module layouts without bypassing module CRC checks.

## SCM hypothesis and module startup

The first configuration-fixed candidate also carried a Git SHA and used build #12. Its consistency probe already returned true / 0, but existing early module loaders deliberately accept only the exact original #11 release and timestamp. Manual late loading restored WLAN but did not register the sound card.

The final candidate therefore preserves 4.19.157-perf+, build #11, and its original timestamp. It identifies itself as builder@pdem30-kernel11-vintf in /proc/version. It still contains no Git SHA in the kernel release, yet VINTF passes. The build writes its source commit separately into the artifact directory.

No existing Magisk/module loader script was edited. The final boot loaded modules automatically.

## Final validation

- Source build commit: 1bf661a62f0340729ec70d60ff290fb837a48207.
- Source tree: 9d45a44cffdf660c231114794d80c87540afce7c.
- Config SHA-256: af3e79b2284b09c23f05873340a38f6621d7a0039958cd363a557f09228b2bb0.
- Temporary boot image SHA-256: 99886262e335d1ea9beefa11704cc5088f1b1f848cce025e28cc55257aa73781.
- Retained exported symbol CRCs: all unchanged from #11.
- Removed exports: only nf_nat_masquerade_ipv6 and its register/unregister notifier functions.
- Captured versioned audio/WLAN module imports: no new incompatibilities.
- Signing public-key hash unchanged: 9b623063208a7f8cf7a187078d924622048f82a3c4f030617ec7dc3fc5910d9d.
- sys.boot_completed=1.
- Build.isBuildConsistent=true; VintfObject.verifyWithoutAvb=0.
- 31 modules automatically loaded; kona-mtp-snd-card registered.
- WLAN reconnected and obtained an address.
- BinderFS mount, default device creation, and unmount succeeded.
- Desktop observed without the system consistency error dialog.
- Full 96 MiB boot partition readbacks before and after both temporary boots match SHA-256 278460c89d2c1a791ae823984d30a58a86c55966d46ac9c2c5180919d835f8e4.

## Limits and reproduction

Run bash scripts/pdem30/build-kernel11-scm.sh with the required PDEM30_* variables, an isolated output seeded from the #11 build (including its original signing identity), and the current device boot backup. The historical script name is retained; its final behavior fixes VINTF configuration and preserves the module-loader release interface.

IPv6 iptables NAT and System V IPC are unavailable in this profile. Container/Linux programs relying on those features need separate validation. This is an experimental compatibility profile, not a claim of complete container or hardware regression coverage. Speaker playback, microphone capture and physical charger power-on were not retested in this task.

The device is left running the final temporary candidate. An ordinary reboot returns to the unchanged installed #11. No default-branch merge or permanent flash was performed. Local git transport failed; GitHub API commits publish identical source trees with different commit IDs.
