# Release history · 更新记录

[English](#english) · [简体中文](#简体中文) · [Downloads](https://github.com/QGhappyChenCheng/Snap.Hutao.Remastered-GPTRefrash/releases) · [README](./README.md)

## English

### GPTRefrash for Windows x64

GPTRefrash versions follow `0.2.x.YYMMDD`. The revision number advances even when several releases share a date. Select a version to see its files, migration instructions, checks and known limitations.

| Version | What changed for users |
| --- | --- |
| [0.2.8.261226](https://github.com/QGhappyChenCheng/Snap.Hutao.Remastered-GPTRefrash/releases/tag/v0.2.8.261226) | New profiles request administrator access at launch. Windows asks for consent before the elevated window opens. If you decline, the app continues with standard permissions. The launcher and restarted app share `Snap.Hutao.Data`, including the selected game path. Saved preferences take priority. |
| [0.2.7.261226](https://github.com/QGhappyChenCheng/Snap.Hutao.Remastered-GPTRefrash/releases/tag/v0.2.7.261226) | Frame rate moved to its own tab and switch. Launch presets and the overlay keep frame rate separate from legacy features. Migration preserves the previous effective state. |
| [0.2.6.261226](https://github.com/QGhappyChenCheng/Snap.Hutao.Remastered-GPTRefrash/releases/tag/v0.2.6.261226) | The updater again checks local installations for missing components. The launcher can complete this step after an upgrade from 0.2.5. Downloads still come from GPTRefrash and require SHA-256 verification. |
| [0.2.5.261226](https://github.com/QGhappyChenCheng/Snap.Hutao.Remastered-GPTRefrash/releases/tag/v0.2.5.261226) | New profiles start at 120 FPS. Foreground and background inputs, overlay sliders and presets share a 10–240 FPS range. The updater for this revision keeps existing local files and skips discovery in other folders. |
| [0.2.4.261226](https://github.com/QGhappyChenCheng/Snap.Hutao.Remastered-GPTRefrash/releases/tag/v0.2.4.261226) | The 0.2 line adopted the portable layout, launch presets, offline resources and update flow from 0.1.3. Both executables were rebuilt for GPTRefrash. |
| [0.2.0.261224 · Archive](https://github.com/QGhappyChenCheng/Snap.Hutao.Remastered-GPTRefrash/releases/tag/v0.2.0.261224) | The first GPT archive uses a single ZIP and `Launch-Hutao.cmd`. Its tested binary keeps the internal version `2.1.0.0`. Migrate to a new directory to preserve rollback. |

### Imported portable release

[0.1.3.261225](https://github.com/QGhappyChenCheng/Snap.Hutao.Remastered-GPTRefrash/releases/tag/v0.1.3.261225) preserves the archived application and offline resources. It added local component checks and Chinese troubleshooting messages. This repository repackaged the launcher and updater to use GPTRefrash. The imported tag retains its original number.

### Upstream record · 1.19.5

This entry describes the upstream distribution. Its original installation recommendation was `Snap.Hutao.Remastered.Deployment`. For the current portable fork, follow the [Windows guide](./README.md#english).

**Installation and startup**

- Unpackaged builds could run directly from an EXE. Inno Setup installations gained automatic updates. Phased initialization and skipping the Release pre-build check reduced startup time.
- Cake combined MSIX and installer builds and removed `onnxruntime.dll` automatically. Unused resources, including `LoadingPic`, were removed.
- Fixes covered loopback access, restarting an unpackaged app as administrator and secondary instances that stayed open. Failed starts now display an error.

**Accounts, history and interface**

- Switching accounts also changed the event calendar (#107). Pull totals no longer combined accounts incorrectly (#150), and Hutao Passport retried failed token refreshes.
- Cloud synchronization improved for Miliastra Wonderland wish records. Import and export gained support for all UIGF versions available at the time.
- The wish page shed its code-behind. The empty plugin view gained a different icon, and localization field names were corrected.

---

## 简体中文

### GPTRefrash Windows x64 便携版

本分支沿用 `0.2.x.年月日`，日期固定为六位数字。同一天发布多个版本时递增修订号 `x`。点击版本号可查看对应安装包、迁移步骤、验证结果和已知限制。

| 版本 | 用户可见的变化 |
| --- | --- |
| [0.2.8.261226](https://github.com/QGhappyChenCheng/Snap.Hutao.Remastered-GPTRefrash/releases/tag/v0.2.8.261226) | 新配置默认在启动时请求管理员权限。用户确认 Windows 授权后，胡桃以管理员身份打开。取消授权可继续以普通权限使用。重启后沿用 `Snap.Hutao.Data` 及保存的游戏路径，已有权限设置优先。 |
| [0.2.7.261226](https://github.com/QGhappyChenCheng/Snap.Hutao.Remastered-GPTRefrash/releases/tag/v0.2.7.261226) | 帧率解锁拥有独立页面和开关。启动预设与悬浮窗也将帧率功能和其他注入选项分开处理。升级时沿用原先实际生效的帧率状态。 |
| [0.2.6.261226](https://github.com/QGhappyChenCheng/Snap.Hutao.Remastered-GPTRefrash/releases/tag/v0.2.6.261226) | 恢复从本机旧安装中查找和补齐缺失组件。从 0.2.5 升级后，启动器可补做同步。下载仍使用 GPTRefrash，并强制校验 SHA-256。 |
| [0.2.5.261226](https://github.com/QGhappyChenCheng/Snap.Hutao.Remastered-GPTRefrash/releases/tag/v0.2.5.261226) | 新配置前台默认 120 FPS，前后台输入框、悬浮窗滑块和预设统一限制为 10–240 FPS。这个版本的更新脚本保留当前目录已有文件，跳过其他目录的组件查找。 |
| [0.2.4.261226](https://github.com/QGhappyChenCheng/Snap.Hutao.Remastered-GPTRefrash/releases/tag/v0.2.4.261226) | 0.2 系列沿用 0.1.3 的便携布局、启动预设、离线资源和更新流程，重新编译 GPTRefrash 的主程序与启动器。 |
| [0.2.0.261224 · 归档](https://github.com/QGhappyChenCheng/Snap.Hutao.Remastered-GPTRefrash/releases/tag/v0.2.0.261224) | 早期 GPT 版采用单一 ZIP 和 `Launch-Hutao.cmd`。已测试的程序保留内部版本号 `2.1.0.0`。迁移时请使用新目录，方便回退。 |

### 引入的便携版

[0.1.3.261225](https://github.com/QGhappyChenCheng/Snap.Hutao.Remastered-GPTRefrash/releases/tag/v0.1.3.261225) 沿用归档应用和离线资源，新增本机组件检测与中文故障提示。本仓库重新打包了启动器和更新脚本，将更新源改为 GPTRefrash。该归档标签保留原始编号。

### 上游历史记录 · 1.19.5

以下内容记录上游当时的发行方式。原版曾推荐使用 `Snap.Hutao.Remastered.Deployment` 自动安装。当前便携版请参阅[安装指南](./README.md#简体中文)。

**安装与启动**

- 支持脱离 MSIX 直接运行 EXE。通过 Inno Setup 安装的版本支持自动更新。Release 构建跳过预构建校验，配合分阶段初始化缩短启动时间。
- Cake 统一了 MSIX 和安装器的构建流程，自动移除 `onnxruntime.dll`，同时清理 `LoadingPic` 等闲置资源。
- 修复本机网络回环解锁、非打包模式下无法以管理员身份重启，以及部分情况下第二个实例未退出的问题。启动失败时显示错误信息。

**账号、记录和界面**

- 切换账号后，活动日历随之切换（#107）。修复不同账号抽数错误合并显示的问题（#150），胡桃通行证刷新令牌失败后会重试。
- 改进千星奇域颂愿记录的云端同步，支持当时所有版本的 UIGF 导入和导出。
- 移除祈愿页面的后台代码，更换未加载插件时的图标，并修正本地化字段名称。
