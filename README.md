# OPPO PDEM30 kernel #11

当前推荐：**`kernel11-release` + 一个 Magisk 配套包 `PDEM30 Kernel 11 Support`**。

#11 是 #9 的后续版本，已经包含 #9，不需要再把二者重复合并。保留完整
Droidspaces 配置（包括 SYSVIPC、IPv6 NAT），并加入通电自启和 BinderFS 引用计数修复。

| 入口 | 用途 |
|---|---|
| `kernel11-release` | 推荐主线：完整 #11 内核及统一配套模块 |
| `kernel9-release` | 原 #9 冻结回滚基线 |
| 历史调试分支 | 排查记录，不作为安装入口；关闭 SYSVIPC 的实验不推荐用于 Droidspaces |

## 安装与验证

1. 使用完整 #11 内核，版本 `4.19.157-perf+ #11`。
2. 安装 [Release 中的统一 Magisk 包](https://github.com/washsky/my-oppofindx2pro-kernel/releases/tag/kernel11-20261204)，然后重启。
3. 核对声卡、Wi-Fi、`droidspaces check` 和系统一致性。

统一包负责：音频驱动、QCA6390 WLAN、两项受保护的 VINTF 策略适配，以及旧内核模块迁移。
Droidspaces 本体、LSPosed、Zygisk、显示类模块均是独立组件，不包含在这个内核配套包里。
安装程序会禁用旧的内核配套模块；验证后可归档，保留回滚副本。不要同时启用新旧加载器。

## 文档

- [版本、模块迁移和回滚](KERNEL11-RELEASE.md)
- [内核构建和统一模块打包](BUILD-AND-CI.md)
- [VINTF 适配原理与早期验证记录](VINTF-DROIDSPACES-20261204.md)
- [BinderFS 与通电自启的来源和验证范围](BUILD-VALIDATION-20261128.md)

## 当前范围

这台 PDEM30 已验证系统一致性、Droidspaces 必需项、音频驱动注册、Wi-Fi 和两个容器自启。
4.19 不提供 5.2 才引入的新挂载 API，Droidspaces 检查会保留该推荐项提示。
物理通电自启、扬声器播放和麦克风录音不在本次模块合并的重复测试范围内。

VINTF 模块调整的是自定义内核的框架兼容策略，不代表保持原厂认证。
它只适配已核对的机型、内核配置和矩阵哈希；系统更新后需重新核对。
构建产物和模块私钥不进入 Git。外部音频/WLAN 模块以独立审计载荷打包，不声称由内核 CI 重编译。
