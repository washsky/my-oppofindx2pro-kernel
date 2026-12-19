# 初代 Find X 的内核适配过程

本文按本地各阶段的构建记录、打包说明和实机回读整理。Git 提交按源码目录拆分，提交顺序不代表当时的实验顺序。下列补丁都已经包含在分支里，只用于审阅差异。

## 1. 先还原 H.15 基线

先从原机配置出发，保持 arm64、4.9.227-perf+、模块版本控制和签名校验。早期基线记录中 22 个模块的 2130 项导入匹配，这一步只检查构建结果。设备树独立编译遇到缺失的 PCIe 标签，因此后续沿用与 H.15 匹配的原机 DTB。原厂模块公钥用于验证旧签名，不能解决内核符号 CRC 已经改变的问题。

完整目录结构很重要。drivers/soc/oplus/system 指向同级 vendor 树，单拷内核目录会漏掉实际编译的 boot_mode.c。音频 techpack 也走独立的配置路径。[音频构建补丁](patches/audio-build.patch) 将 Makefile 中的全量 export 改为只导出 CONFIG_ 变量。

## 2. 先让 BinderFS 能被容器使用

[BinderFS 移植差异](patches/binderfs.patch) 以本地 companion 基线为参照。除了文件系统本身，还要配套 Binder 设备引用管理、进程日志节点、控制设备 ioctl、UAPI 和 SELinux 对 binder 文件系统的 genfs 标记。仅打开 Kconfig 无法补齐这些代码。

宿主仍使用原有的三个 Binder 设备。容器侧需要单独挂载 binder 文件系统，通过 binder-control 分配实例设备并交给对应容器。不要把宿主 Binder 节点直接复用给多个 Android 实例。启动后可只读检查：

```sh
grep -w binder /proc/filesystems
grep ' - binder ' /proc/self/mountinfo
getenforce
```

第一条看内核是否注册，第二条只显示调用进程所在挂载命名空间可见的实例。空结果不能单独证明内核缺少支持。

## 3. 从 V5 容器配置到 V7 网络

V5 引入 DroidSpaces 所需的命名空间、cgroup、文件系统和网络选项。V6 加入充电唤醒逻辑，V5、V6 的完整配置哈希相同。V6 和归档的 V7.2 配置只有一处差异，即关闭 ANDROID_PARANOID_NETWORK。这个调整是为了解决容器普通进程创建套接字的问题，仍需在 Android 上检查实际 UID 网络策略。

保留 WALT 时，当前内核 Kconfig 排除了 CFS_BANDWIDTH。内存和 PID 限制可以使用，CPU 配额不能照搬其他设备的设置。V8 尝试改过这个互斥条件，归档时已根据 V7.3 配置和基线还原。不要把后续实验目录当成实机版本。

## 4. 把接电唤醒、正常启动、镜像打包分开排查

[通电开机补丁](patches/power-on.patch) 包括 PMIC、内核启动入口和 Oplus 启动模式三处。前两处相对本地基线生成，第三处对照官方模块源码包中的 boot_mode.c。

| 阶段 | 发现与处理 |
| --- | --- |
| V6 | 正常关机时保留原有触发源并使能 USB/DC 唤醒。PMIC 唤醒后仍可能只进入充电界面。 |
| V7 → V7.1 | 替换内核后旧版 boot header ID 过期。按 Android boot v1 规则重算各段和对应长度的 SHA-1。 |
| V7.1 → V7.2 | 手工补零到分区大小会丢掉尾部 AVB 信息。改用已在 V4 验证的 MagiskBoot 流程，保留 ramdisk 和原厂 DTB，检查 header ID 和 footer 偏移。 |
| V7.2 → V7.3 | 插线时实机报告 startupmode=pon1、mode=charger，系统未完成启动。将 pon1 加入精确匹配的外部供电原因，保留 charger 前置判断，同步处理内核和用户空间命令行。 |

排查时先看是否被电源硬件唤醒，再看启动模式和 sys.boot_completed。V7.3 归档中已验证进入 Android、SELinux Enforcing 和 boot 回读。未对所有充电器、断电时长或电池状态做覆盖测试。

## 5. 解决 vendor 模块不兼容

先看模块加载日志。即使 uname -r 一样，module_layout 版本不匹配也会阻止加载。对照同一轮生成的 Module.symvers，使用 techpack/audio 的 14 个模块，并在独立目录构建 qcacld、qca-wifi-host-cmn 和 fw-api。模块文件名 qca_cld3_wlan.ko 与内核中显示的 wlan 对应。

最初只临时加载 WLAN。后续由 [WLAN 脚本](service.d/pafm00-wlan-v7-abi.sh) 和 [音频脚本](service.d/99-pafm00-audio-v7-abi.sh) 处理每次启动。音频按依赖顺序加载，再等声卡注册并请求原厂 HAL 重启。排查时查看 /data/adb 下两个 pafm00 开头的 service.log、/proc/asound/cards、init.svc.vendor.audio-hal 和 init.svc.audioserver。脚本校验失败时优先检查版本和哈希。

## 6. 归档复编记录

2026-12-20 在 Debian 独立输出目录中按 [构建说明](../README.md) 重编。Clang 探测曾报不支持强栈保护。查看探测 stderr 后发现是厂商的 -Wno-undefined-optimized 不被该版 Clang 识别，探测又将警告视为错误。按原成功构建的 .cmd 恢复 -Wno-unknown-warning-option 和 -Wno-pointer-sign，保留强栈保护。外部 WLAN 使用原构建的 -Wno-error，仍需审阅警告。

- olddefconfig 后完整配置与归档一致。Image.gz 及 23 个内核树内模块生成成功，外部 wlan.ko 单独生成。
- Module.symvers 与原始 V7.3 逐字节一致。14 个音频模块和 WLAN 的 .text 及 __versions 导入项逐个匹配，其中 WLAN 为 445 项。
- 手头有原版签名模块时，可以在仓库根目录重复以下比对，第二个参数使用构建脚本打印的实际文件路径。

```bash
python3 pafm00/verify-modules.py /path/to/vendor-modules-v7-abi /path/to/wlan.ko
```

比较工具先校验归档模块的 SHA-256，再比较代码和导入项。它不检查新签名、所有数据段或设备启动行为。本轮未刷写重编内核。
