# OPPO Find X PAFM00 · H.15 · DroidSpaces V7.3

[适配过程、版本演进与复编排错](pafm00/PORTING.md) · [三份关键补丁](pafm00/patches)

适用机型为初代 Find X（PAFM00，骁龙 845，Android 11）。本分支从实机对应的本地工作树独立归档。仓库中 Find X2 Pro 的构建经验可供参考，两款机型的内核、DTB 和模块均不可混用。

2026-12-20 复核时，实机运行 `4.9.227-perf+ #5`，boot 分区的 64 MiB 回读 SHA-256 与 V7.3 镜像一致。两个 Magisk 启动脚本及其加载的 15 个模块均与本地归档匹配。这里提供源码、配置和脚本。原机镜像、模块二进制、签名私钥和设备日志不在 Git 中。

## 源码索引

| 功能 | 入口与说明 |
| --- | --- |
| DroidSpaces | [完整配置](pafm00/kernel.config) 是构建基准。[配置片段](pafm00/droidspaces-4.9.fragment) 记录 namespaces、cgroups、veth、网桥、NAT 等选项，不能代替完整配置。 |
| BinderFS | [文件系统实现](kernel/msm-4.9/drivers/android/binderfs.c)、[Binder 驱动](kernel/msm-4.9/drivers/android/binder.c)、[UAPI](kernel/msm-4.9/include/uapi/linux/android/binderfs.h) 和 [SELinux](kernel/msm-4.9/security/selinux/hooks.c)。保留宿主 binder、hwbinder、vndbinder，容器实例的挂载和节点分配由用户空间负责。 |
| 关机后接电唤醒 | [QPNP 驱动](kernel/msm-4.9/drivers/input/misc/qpnp-power-on.c) 仅在 PON_POWER_OFF_SHUTDOWN 路径使能 PMIC 的 USB/DC 唤醒位，保留其他触发源。 |
| 从充电模式进入系统 | [早期启动入口](kernel/msm-4.9/init/main.c) 和 [Oplus 启动模式](vendor/oplus/kernel/system/project_info/boot_mode.c)。实机插线曾报告 pon1，V7.2 只识别 usb_charger 和 dc_charger，导致停在充电界面。V7.3 增加 pon1，仅在 androidboot.mode=charger 且启动原因匹配时改为 normal。 |
| 声音与 Wi‑Fi | [音频驱动](kernel/msm-4.9/techpack/audio)、[Qualcomm WLAN](vendor/qcom/opensource/wlan)、[Magisk 启动脚本](pafm00/service.d)。 |

## 在 Debian 上构建

用 Git 检出并保留符号链接。内核相对路径依赖同层的 vendor，路径需避免空格。使用 Android Clang r399163b（11.0.5，6875598）、GNU Make 4.3、GNU AArch64 和 ARM EABI binutils 2.44。宿主需要 C 构建工具、OpenSSL 开发头、bc、bison、flex、Perl 和 Python 3，确保 python 可调用。交叉工具前缀分别为 aarch64-linux-gnu- 和 arm-linux-gnueabi-。

```bash
git clone --single-branch -b pafm00-h15-v7.3 https://github.com/washsky/my-oppofindx2pro-kernel.git pafm00
cd pafm00
export CLANG_BIN=/opt/clang-r399163b/bin  # 按实际安装目录修改
export MAKE=make JOBS=8
./build.sh
./build.sh wlan
```

[构建脚本](build.sh) 将完整配置复制到 out/pafm00，运行 olddefconfig 后逐字节比对，配置变化时停止。输出包括 arch/arm64/boot/Image.gz、Module.symvers 和 techpack/audio 下的模块。脚本会覆盖输出目录中的 .config。音频 Makefile 仅导出 CONFIG_ 变量，避免整个 Make 环境过大。

WLAN 需要单独构建。分支中的 WLAN 子树与 [OPPO SDM845 官方模块源码](https://github.com/oppo-source/android_kernel_modules_and_devicetree_oppo_sdm845/tree/676e3a63ad25d750ac47fd44d27a0e39ace585d0/source/android/vendor/qcom/opensource/wlan) 一致。脚本在 out 下复制独立工作目录，避免外部模块编译修改源码。生成的 wlan.ko 在原机部署时命名为 qca_cld3_wlan.ko。

**Image.gz 不能直接写入 boot。** 原机打包使用已验证的 V4 引导头和原厂 ramdisk，内核后拼接匹配的原厂 DTB，用 MagiskBoot 重新打包。早期版本沿用了旧头信息，最终版校验了 Android v1 header ID 和 AVB footer 偏移。这里的构建命令不打包、不刷机。

## Wi‑Fi 和声音为何需要 Magisk

原厂 vendor 模块在新内核上遇到 module_layout CRC 不匹配。早期记录只验证了临时加载，后续实机已使用 Magisk 的 /data/adb/service.d 晚启动脚本，无需改写只读 vendor。两个文件均为实机脚本原文，不能直接当作 Magisk ZIP 安装。

| 脚本 | 原机依赖与行为 |
| --- | --- |
| [pafm00-wlan-v7-abi.sh](pafm00/service.d/pafm00-wlan-v7-abi.sh) | 加载 /data/local/tmp/pafm00-v7-modules/qca_cld3_wlan.ko，保留用户的 Wi‑Fi 开关状态。原机 qcacld 5.2.022.7F 的 445 个符号 CRC 全部匹配。 |
| [99-pafm00-audio-v7-abi.sh](pafm00/service.d/99-pafm00-audio-v7-abi.sh) | 从 /data/local/tmp/pafm00-audio-v7-20261212/ 按依赖加载 14 个模块，检查声卡后通过 sys.audio.restart.hal 请求重启音频 HAL。 |

[模块校验清单](pafm00/modules.sha256) 对应原机的已签名文件。将这 15 个文件放在同一目录后可用 sha256sum -c 校验。脚本同时限定 uname -r、uname -v 和模块哈希。原机版本为 `#5 SMP PREEMPT Fri Dec 11 05:23:26 CST 2026`。

重新构建会生成自己的模块签名密钥。内核启用了 MODVERSIONS 和 MODULE_SIG_FORCE。只使用与新内核同批构建的模块，在所有裁剪完成后用该输出树的 scripts/sign-file、SHA-512 和同批 certs/signing_key.pem、certs/signing_key.x509 签名。私钥应离线保管。核对符号版本、签名和实际构建标识后，再为新版本生成独立的哈希清单并更新脚本副本。保留原脚本的检查，避免混装。停用修复时可移出对应 service.d 脚本后重启，不要强行卸载使用中的驱动。

## 验证范围与限制

- 实机复核见到 wlan0 已启用、sdm845-tavil-snd-card 已注册，vendor.audio-hal 与 audioserver 在运行。未做扬声器试听、麦克风录音或重新断电插线测试。
- 历史记录验证了 DroidSpaces 7.3.0 上 Alpine 的停止再启动、数据持久化、NAT、DNS、HTTPS、内存及 PID 限制。SELinux 保持 Enforcing，OverlayFS 虽已编译，测试挂载曾被 associate 权限拒绝。
- 保留 SCHED_WALT 及其对 CFS_BANDWIDTH 的互斥约束，CPU 配额不可用。归档排除了后续 V8 在 init/Kconfig 中取消此约束的实验。为兼容容器网络关闭了旧版 ANDROID_PARANOID_NETWORK 的 AID_INET 检查，这会放宽原有套接字访问限制。
- 下表用于识别原始 V7.3。时间戳、构建计数和本地签名密钥会影响重编产物，不能以镜像哈希代替 ABI 和实机验证。

| 原始文件 | SHA-256 |
| --- | --- |
| kernel.config | `0acf6d71068f0d5eea5def3de5f2e4bc15101bff6393c576a4ecabc8886acadc` |
| Module.symvers | `b3e273bef88d6fe19018d0ceb48daf5a8542c6b0bf227857b0bc49c52e0eb1e1` |
| Image.gz | `21a9c9febc9bba523308ba324b80b6018f37a6e947ca151e964d773f5c0a535a` |
| boot-droidspaces-pafm00-v7.3-magiskboot.img | `d3c31cae95415dcfab81694bae7ab3f059b5d1859f5c6c55de396497a3d5750e` |
