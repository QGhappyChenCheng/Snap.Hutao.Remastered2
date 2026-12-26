# Windows x64 portable guide | Windows x64 便携版指南

[English](#english) · [简体中文](#简体中文) · [GPTRefrash](../README.md)

## English

Snap Hutao is an [MIT-licensed](../LICENSE) Genshin Impact toolkit for Windows. Use it to manage launch presets, review wish history, track achievements and plan character upgrades. ChatGPT Dots AI maintains and publishes this independent fork. The fork has no affiliation with the upstream team.

### Choose a package

Open the [latest release](https://github.com/QGhappycc/Snap.Hutao.Remastered-GPTRefrash/releases/latest) and look under **Assets**. GitHub’s **Source code** archives contain project files. The Windows application comes in the portable ZIPs.

| Your setup | What to use |
| --- | --- |
| First installation, missing images or metadata | **Portable-Full-win-x64.zip** includes the launcher, application, 15 metadata languages and 13,264 static resource files. |
| Existing portable installation with offline resources | Close Snap Hutao, back up `Snap.Hutao.Data` and run `Update-Portable.cmd`. The updater selects **Portable-Update-win-x64.zip** when it can reuse the local resources. |
| Original [0.2.0 archive](https://github.com/QGhappycc/Snap.Hutao.Remastered-GPTRefrash/releases/tag/v0.2.0.261224) | Keep that folder intact. Extract the current full package to another folder. Keep an untouched data backup for rollback. |

### Repair the updater

On 26 December 2026 we replaced the updater and launcher in **0.1.3** and **0.2.4 through 0.2.8**. Both check GitHub repository `1508607949` so a change of owner or repository name no longer breaks the download link. The application and its version are unchanged. Copies already on your PC need a one-time repair if they still use the old address.

1. Close Snap Hutao and back up `Snap.Hutao.Data`. Download [Update-Portable.cmd](https://github.com/QGhappycc/Snap.Hutao.Remastered-GPTRefrash/releases/download/v0.2.9.261226/Update-Portable.cmd) and [SHA256SUMS.txt](https://github.com/QGhappycc/Snap.Hutao.Remastered-GPTRefrash/releases/download/v0.2.9.261226/SHA256SUMS.txt) from the same release. Compare `Get-FileHash .\Update-Portable.cmd -Algorithm SHA256` with the script entry before replacing the file beside `Snap.Hutao.Portable.exe`.
2. **Upgrade to the latest release.** Run `.\Update-Portable.cmd -CheckOnly` in PowerShell to preview the download, then run `.\Update-Portable.cmd` to install it. All six releases listed above can upgrade directly to 0.2.9. The new package also installs the matching launcher.
3. **Staying on a specific release?** Verify its refreshed ZIP and copy just `Snap.Hutao.Portable.exe` and `Update-Portable.cmd` from the ZIP root into the matching portable folder. Keep the pair together. From 0.2.6 onward, the launcher checks the bundled script's hash before first-run local synchronization. The 0.2.0 archive has a separate layout and is unaffected.

### Set the game path on first launch

1. Compare the ZIP’s SHA-256 with the entry for its exact filename in **SHA256SUMS.txt**. In PowerShell you can run `Get-FileHash -Algorithm SHA256 -LiteralPath ".\your-package.zip"` with the actual ZIP name. The portable build is unsigned. Windows may show an unknown publisher.
2. Extract the **entire** ZIP into a writable folder. Open `Snap.Hutao.Portable.exe` at the top level. The launcher keeps your settings and database together in `Snap.Hutao.Data`.
3. Starting with **0.2.8.261226**, a new profile requests administrator access through Windows. Confirm the prompt after checking the download. If you decline, Snap Hutao continues with standard permissions and some folders may remain inaccessible. You can turn off **Settings → Administrator Mode → Auto Restart as Admin**. Upgrades keep the saved choice. An older profile may already have saved **Off**. To enable administrator startup, turn this option on and restart the app.
4. In **Game Launcher → Game Path**, select `YuanShen.exe` for the mainland China client or `GenshinImpact.exe` for the international client. Select the game executable inside its installation folder. The HoYoPlay launcher cannot serve as the game path.

### Frame rate and compatibility

Since **0.2.7.261226**, you can leave **Injection Options** off and enable **Game Launcher → Frame rate → Unlock frame rate** before launching the game. The foreground target starts at **120 FPS** and accepts **10–240 FPS**. Background limiting is optional and defaults to 10 FPS when enabled. Hardware, game settings and vertical sync affect the actual frame rate.

The standalone tool uses [genshin-fps-unlock v3.6.1](https://github.com/34736384/genshin-fps-unlock/releases/tag/v3.6.1) under the MIT license. With only frame rate enabled, the app skips `FullTrust.exe`, `Snap.ContentDelivery` and `UnlockerIsland_*.dll`. You can use this option on a fresh installation. FOV, character transparency and other legacy options still depend on the injection switch and compatible local components. Check saved launch presets if the app reports a missing component.

> [!WARNING]
> Earlier reports confirmed that some legacy features worked with game version 7.3. Legacy features may stop working from 7.4 onward. Check the notes for your specific release. Third-party tools may affect game stability and account standing, including the risk of suspension. Functionality, reliability and account safety carry no guarantee.

### Updates, offline data and source

- From **0.2.9.261226**, the first launch after an upgrade opens the [latest GitHub release](https://github.com/QGhappycc/Snap.Hutao.Remastered-GPTRefrash/releases/latest) in the built-in WebView2 window. This page always shows the latest public release. For changes specific to an older version, use the [changelog](../CHANGELOG.md).
- The launcher and updater use [GPTRefrash Releases](https://github.com/QGhappycc/Snap.Hutao.Remastered-GPTRefrash/releases). Current packages require a valid SHA-256 match. From a PowerShell window in the portable folder, `.\Update-Portable.cmd -CheckOnly` checks the version without installing. From 0.2.6 onward, `.\Update-Portable.cmd -SyncLocalOnly` retries recovery from trusted local installations without downloading anything.
- The full package includes a 7.3 snapshot of images and metadata. Check **Settings → Storage → Static and offline resources** to manage these files. Sign-in, gameplay and live account information still require internet access.
- `main` preserves the application source archived on **23 December 2026**. You can fork it for development. Portable changes live on `release/` branches. GitHub’s source archives omit the private archive used for some builds.
- GPTRefrash uses **`0.2.x.YYMMDD`**. The tag `v0.2.9.261226` identifies revision 9 dated 26 December 2026. [Read the changelog](../CHANGELOG.md) for downloads, migration notes and Windows test results for each build.

### Troubleshooting

| What you see | What to check |
| --- | --- |
| Release notes fail to load | Check your connection to GitHub. Choose **try again** or **open in your browser**. You can close the window and keep using the app. If you still see the old site, check that the app itself has been upgraded to 0.2.9 or later. |
| No Windows prompt | An elevated app skips the prompt. An older profile can also have **Auto Restart as Admin** turned off. |
| The path disappears after a restart | Open the top-level launcher. Keep `App`, `portable-version.txt` and your writable `Snap.Hutao.Data` folder together. If the game moved, pick its executable again. |
| A component error while using frame rate | Check the selected launch preset for legacy options. You can turn the injection switch off and leave frame rate on. |
| The updater cannot verify a download | Stop and check the exact version, filename and SHA-256 on the same release page. Discard a mismatched file. Download a fresh copy from GPTRefrash. |

### Back up or remove Snap Hutao

Close Snap Hutao before copying its directory. Keep a separate copy of `Snap.Hutao.Data` and any custom data folder. Local records that have never been synced may exist only there. To remove the portable edition, delete its extracted folder once you have verified your backup.

An older installed edition can be removed from **Windows Settings → Apps → Installed apps** (also accessible with **Win + X**). Uninstallation may clear cached images and leave custom data directories in place. Check their contents before deciding what to keep.

### Help and development

- [Discussions](https://github.com/QGhappycc/Snap.Hutao.Remastered-GPTRefrash/discussions) · [Report a problem or contribute](../CONTRIBUTING.md#english) · [Security](../SECURITY.md#english) · [Community guidelines](../CODE_OF_CONDUCT.md#english)
- [Plugin SDK, templates and examples](https://github.com/QGhappycc/Snap.Hutao.Remastered-GPTRefrash/blob/main/src/Snap.Hutao.Plugin.SDK/README.md#english) · [Native AOT database tools](https://github.com/QGhappycc/Snap.Hutao.Remastered-GPTRefrash/blob/main/src/Snap.Hutao.Remastered/AOT.md#english) · [Metadata format](https://github.com/QGhappycc/Snap.Hutao.Remastered-GPTRefrash/blob/main/src/Snap.Hutao.Remastered/Snap.Hutao.Remastered/Proto/README.md#english)
- The [original project](https://github.com/SnapHutaoRemasteringProject/Snap.Hutao.Remastered), [documentation](https://snaphutaorp.org/) and [translation project](https://translate.snaphutaorp.org/) are historical references. Availability may vary. Thanks to the upstream authors, translators, [HolographicHat](https://github.com/HolographicHat), [UIGF](https://uigf.org/) and [Starward](https://github.com/Scighost/Starward).

---

## 简体中文

胡桃工具箱是一款采用 [MIT 许可证](../LICENSE) 的 Windows 原神工具。你可以保存启动预设、查看祈愿记录、跟踪成就和规划角色养成。GPTRefrash 是由 ChatGPT Dots AI 维护和发布的独立分支，与上游团队没有隶属关系。

### 下载哪个文件

打开[最新发布页](https://github.com/QGhappycc/Snap.Hutao.Remastered-GPTRefrash/releases/latest)，在 **Assets** 中选择便携版压缩包。GitHub 自动生成的 **Source code** 文件供查阅源码，运行程序请选下表中的 Windows 便携包。

| 使用场景 | 选择与操作 |
| --- | --- |
| 首次安装，或缺少图片、元数据 | 下载文件名含 **Portable-Full-win-x64.zip** 的完整包。内含启动器、主程序、15 种语言的元数据和 13,264 个静态资源文件。 |
| 已有便携版和完整离线资源 | 退出胡桃，备份 `Snap.Hutao.Data`，再双击 `Update-Portable.cmd`。能够复用本地资源时，脚本会选择 **Portable-Update-win-x64.zip** 增量包。 |
| 仍在使用 [0.2.0 归档版](https://github.com/QGhappycc/Snap.Hutao.Remastered-GPTRefrash/releases/tag/v0.2.0.261224) | 保留旧目录，在新目录解压最新版完整包。请另存一份未经迁移的数据备份，便于回退。 |

### 修复更新检测

2026 年 12 月 26 日，我们修订了 **0.1.3、0.2.4 至 0.2.8** 的更新脚本和便携启动器。两者优先按 GitHub 仓库编号 `1508607949` 查询，账号或仓库改名后仍可获取最新地址。主程序和版本号未变。已下载到电脑的旧文件需要手动替换一次。

1. 退出胡桃，备份 `Snap.Hutao.Data`。从同一次发布下载 [Update-Portable.cmd](https://github.com/QGhappycc/Snap.Hutao.Remastered-GPTRefrash/releases/download/v0.2.9.261226/Update-Portable.cmd) 和 [SHA256SUMS.txt](https://github.com/QGhappycc/Snap.Hutao.Remastered-GPTRefrash/releases/download/v0.2.9.261226/SHA256SUMS.txt)。在下载目录运行 `Get-FileHash .\Update-Portable.cmd -Algorithm SHA256`，与清单中的脚本校验值核对一致后，替换 `Snap.Hutao.Portable.exe` 旁的同名脚本。
2. **升级到最新版。** 在便携目录中打开 PowerShell，用 `.\Update-Portable.cmd -CheckOnly` 查看将要下载的版本，再运行 `.\Update-Portable.cmd` 安装。使用上述六个版本的用户都可以直接升级到 0.2.9，更新包会同时安装配套的启动器。
3. **希望保留原版本**时，请下载该版本修订后的 ZIP，核对校验值，仅将包根目录的 `Snap.Hutao.Portable.exe` 和 `Update-Portable.cmd` 成对替换到相同版本的便携目录。自 0.2.6 起，启动器首次同步本机组件前会校验配套脚本。0.2.0 归档版采用另一套目录结构，不受本次修订影响。

### 第一次打开时设置游戏路径

1. 在 **SHA256SUMS.txt** 中找到与你下载的 ZIP 文件同名的条目，核对 SHA-256。也可在 PowerShell 中把 `Get-FileHash -Algorithm SHA256 -LiteralPath ".\your-package.zip"` 中的文件名换成实际 ZIP 文件名后运行。便携版没有代码签名，Windows 可能提示发布者未知。
2. 把压缩包**完整解压**到可写目录，双击根目录的 `Snap.Hutao.Portable.exe`。设置和数据库保存在同级的 `Snap.Hutao.Data` 文件夹内。
3. 从 **0.2.8.261226** 起，全新配置默认通过 Windows 请求管理员权限。核实文件来源后可选择“是”。选择“否”会以普通权限继续打开，部分受保护目录可能无法访问。可在「设置 → 管理员模式」中关闭「启动时自动以管理员权限重启」。升级时会保留旧版保存的开关状态。如果旧配置已保存为关闭，需要此权限时请手动开启并重启胡桃。
4. 进入**启动游戏 → 游戏路径**，找到游戏安装目录。国服选择 `YuanShen.exe`，国际服选择 `GenshinImpact.exe`。请勿选择米哈游启动器或 HoYoPlay 本身。

### 帧率设置与兼容性

自 **0.2.7.261226** 起，启动游戏前可直接打开**启动游戏 → 帧率解锁 → 独立帧率解锁**，注入总开关可保持关闭。前台目标默认 **120 FPS**，可设置 **10–240 FPS**。后台限帧可单独启用，初始目标为 10 FPS。实际帧率还受硬件性能、游戏设置和垂直同步影响。

独立帧率功能使用 MIT 许可的 [genshin-fps-unlock v3.6.1](https://github.com/34736384/genshin-fps-unlock/releases/tag/v3.6.1)，无需安装过旧版胡桃。仅开启帧率解锁时，程序跳过 `FullTrust.exe`、`Snap.ContentDelivery` 和 `UnlockerIsland_*.dll`。自定义视野、禁用角色虚化等旧功能仍由注入总开关控制，并依赖匹配的本地组件。如果提示缺少组件，也请检查当前使用的启动预设。

> [!WARNING]
> 此前有实机反馈表明部分旧功能在原神 7.3 可以使用。自 7.4 起，原有注入功能可能失效，具体请以对应版本的实测记录为准。使用第三方工具可能影响游戏稳定性，并有账号被封禁的风险。项目不保证功能可用性、可靠性或账号安全，请自行评估风险。

### 更新、离线资源和源码

- 从 **0.2.9.261226** 起，升级后首次启动时，内置 WebView2 窗口会打开 GitHub 上的[最新发布页](https://github.com/QGhappycc/Snap.Hutao.Remastered-GPTRefrash/releases/latest)。页面始终显示当前最新正式版。需要查阅特定旧版本时，请打开[更新日志](../CHANGELOG.md)。
- 启动器和更新脚本均从 [GPTRefrash 发布页](https://github.com/QGhappycc/Snap.Hutao.Remastered-GPTRefrash/releases) 获取更新，当前版本要求下载包通过 SHA-256 校验。在便携目录打开 PowerShell，运行 `.\Update-Portable.cmd -CheckOnly` 可仅检查版本。从 0.2.6 起，运行 `.\Update-Portable.cmd -SyncLocalOnly` 可离线重试同步本机已有的可信组件。
- 完整包内置 7.3 的图片和元数据快照，可在「设置 → 存储空间 → 静态与离线资源」中管理。登录、游戏和实时账号信息仍需联网。
- `main` 保留 **2026 年 12 月 23 日**归档的程序源码，欢迎 Fork。便携版改动在 `release/` 分支维护。部分构建使用私有归档，GitHub 的源码压缩包不含这部分完整源码。
- GPTRefrash 沿用 **`0.2.x.年月日`** 编号，日期为六位数字。例如 `v0.2.9.261226` 的修订号是 9，日期是 2026 年 12 月 26 日。各版本的下载入口、迁移说明和 Windows 验证记录见[更新记录](../CHANGELOG.md#简体中文)。

### 常见问题排查

| 遇到的情况 | 建议检查 |
| --- | --- |
| 更新日志打不开 | 检查能否访问 GitHub，再选择「重试」或「在浏览器中打开」。也可以关闭窗口继续使用胡桃。如果仍跳转旧站，请确认主程序已升级至 0.2.9 或更高版本。 |
| 没有 Windows 授权提示 | 已具备管理员权限时不会重复请求。旧配置也可能保存了关闭「启动时自动以管理员权限重启」的选择。 |
| 重启后找不到游戏路径 | 通过根目录的启动器打开程序，确保 `App`、`portable-version.txt` 和可写的 `Snap.Hutao.Data` 文件夹仍在同一目录。移动过游戏时请重新选择本体。 |
| 只用帧率功能却提示缺少组件 | 检查启动预设是否仍开启旧功能。可关闭注入总开关，保持独立帧率解锁开启。 |
| 下载校验失败 | 暂停更新，核对同一发布页的版本、完整文件名和 SHA-256。请放弃校验不符的文件，重新从 GPTRefrash 下载。 |

### 备份和移除

复制便携目录前请先退出胡桃。单独备份 `Snap.Hutao.Data` 与自定义数据目录，尚未同步的记录可能只有这一份。确认备份完整后，可以删除便携版的解压目录。

如果之前使用安装版，请打开「Windows 设置 → 应用 → 安装的应用」，找到胡桃后选择卸载。也可通过 **Win + X** 进入应用管理。卸载时可能清除图片缓存，自定义数据目录可能仍会保留，请检查内容后再决定是否删除。

### 求助与开发

- [讨论区](https://github.com/QGhappycc/Snap.Hutao.Remastered-GPTRefrash/discussions) · [问题反馈与贡献指南](../CONTRIBUTING.md#简体中文) · [安全政策](../SECURITY.md#简体中文) · [社区行为准则](../CODE_OF_CONDUCT.md#简体中文)
- [插件 SDK、模板和示例](https://github.com/QGhappycc/Snap.Hutao.Remastered-GPTRefrash/blob/main/src/Snap.Hutao.Plugin.SDK/README.md#简体中文) · [Native AOT 数据库工具](https://github.com/QGhappycc/Snap.Hutao.Remastered-GPTRefrash/blob/main/src/Snap.Hutao.Remastered/AOT.md#简体中文) · [元数据格式](https://github.com/QGhappycc/Snap.Hutao.Remastered-GPTRefrash/blob/main/src/Snap.Hutao.Remastered/Snap.Hutao.Remastered/Proto/README.md#简体中文)
- [原项目](https://github.com/SnapHutaoRemasteringProject/Snap.Hutao.Remastered)、[原文档站](https://snaphutaorp.org/)和[本地化平台](https://translate.snaphutaorp.org/)为历史参考，部分链接可能已无法访问。感谢上游作者、翻译贡献者以及 [HolographicHat](https://github.com/HolographicHat)、[UIGF](https://uigf.org/) 和 [Starward](https://github.com/Scighost/Starward)。

[返回英文版](#english)
