Snap Hutao Remastered · GPTRefrash 0.2.9.261226
Windows x64 portable edition
English / 简体中文

ENGLISH

First launch
1. Compare the ZIP's SHA-256 with SHA256SUMS.txt from the same release. The executables are unsigned.
2. Extract the whole Full archive into a writable folder. Leave the App folder beside Snap.Hutao.Portable.exe. Start that launcher from the top level.
3. A new profile requests administrator access through Windows. Approve only a download you trust. If you decline, the app continues with ordinary permissions and access to some folders may be limited. An elevated session needs no second prompt.
4. Open Game Launcher → Game Path. Select YuanShen.exe for mainland China or GenshinImpact.exe for the international client. HoYoPlay itself cannot serve as the game path.

Settings and personal data
The administrator preference is under Settings → Administrator Mode → Auto Restart as Admin. This option leaves Windows sign-in startup disabled on a fresh profile. When upgrading, existing choices take priority. If you previously saved Off, turn the switch on and restart Snap Hutao to request elevation.
Snap.Hutao.Data holds personal data. Close the app and back up this folder before an upgrade, move or rollback. Keep the original GPT 0.2.0 archive separate and extract the new Full package into another directory.

Frame rate
Open Game Launcher → Frame rate and enable Unlock frame rate before starting the game. Injection Options can remain off. Both switches start off on a fresh profile. Existing profiles and presets keep the previously effective FPS setting. Changing one switch leaves the other alone.
The foreground target defaults to 120 FPS. Both targets accept 10–240 FPS, including the overlay sliders. Background limiting is off initially and defaults to 10 FPS when enabled. Valid saved values are retained. Out-of-range values are clamped to the nearest limit.
FOV and the option to disable character transparency default to off in new profiles and presets. These and other legacy features still require the injection switch. Frame-rate-only launches skip FullTrust.exe, Snap.ContentDelivery and UnlockerIsland_*.dll.
Use the existing launch or Windows display controls for window mode, resolution, monitor and HDR. Third-party software may affect game compatibility and account safety. Follow the game's terms of use.

Updates and local resources
After an upgrade, the built-in release notes window loads the latest GPTRefrash release on GitHub. If the page cannot load, retry or open it in your browser. You can close the window and continue using the app.
Run Update-Portable.cmd from the portable folder. The launcher and updater use GitHub repository ID 1508607949 to find releases, with this address as a fallback.
https://github.com/QGhappycc/Snap.Hutao.Remastered-GPTRefrash/releases/latest
The updater verifies the package's SHA-256 before installation. A missing or mismatched checksum stops the update. The smaller Update package reuses local images and metadata. Use Full for the first installation or to restore missing resources. The included offline snapshot is for 7.3. Sign-in, gameplay and live data require an internet connection.
The updater preserves valid local components and looks in common Snap Hutao folders for missing files. It verifies copied files and updates the local SHA-256 list. On the first start after using the 0.2.5 updater, the launcher can complete the missing synchronization step. Running the script again also retries this check on the current version.
-CheckOnly checks the release without changing local files. -SyncLocalOnly retries local recovery offline. Recovery does not start an old application or fetch components from another repository. Only use trusted installations. Without a valid local copy, recovery cannot supply the missing files. A successful checksum does not establish compatibility.

Licenses
See LICENSE.txt for the application license. This package uses 34736384/genshin-fps-unlock v3.6.1 under the MIT license. Its license is in App\FpsUnlocker\LICENSE-genshin-fps-unlock.txt.
https://github.com/34736384/genshin-fps-unlock/releases/tag/v3.6.1

────────────────────────────────────────────────────────

简体中文

第一次打开
1. 在同一发布页下载 SHA256SUMS.txt，核对 ZIP 文件的 SHA-256。程序没有代码签名。
2. 将完整包解压到可写目录，保留 App 文件夹与 Snap.Hutao.Portable.exe 的同级关系。双击根目录中的启动器。
3. 新配置默认通过 Windows 请求管理员权限。核实下载来源后再选择“是”。选择“否”会以普通权限继续打开，部分文件夹可能无法访问。已经具备管理员权限时不会再次请求。
4. 在「启动游戏 → 游戏路径」中选择国服的 YuanShen.exe 或国际服的 GenshinImpact.exe。请选中游戏本体，避免选到米哈游启动器或 HoYoPlay。

权限与个人数据
在设置的管理员模式中可以关闭「启动时自动以管理员权限重启」。这一选项不会开启开机自启动。升级沿用已保存的选择。如果旧配置保存了关闭状态，想使用管理员权限时请打开该开关并重启胡桃。
个人数据位于 Snap.Hutao.Data。升级、迁移或回退前请先退出程序并备份此目录。从 GPT 归档版 0.2.0 迁移时，请保留原目录并在新目录解压完整包。

独立帧率解锁
在「启动游戏 → 帧率解锁」开启独立帧率解锁，再启动游戏。无需打开「注入」总开关。全新配置默认关闭两个开关。升级后，旧配置和预设沿用原先实际生效的帧率状态。此后两个开关各自保存，互不影响。
前台目标默认 120 FPS。前后台输入框和悬浮窗滑块都支持 10–240 FPS。后台限帧初始关闭，启用后默认 10 FPS。已有有效数值会保留，超出范围的数值会调整到最近的上下限。
新配置与新预设默认关闭自定义视野和禁用角色虚化，这些旧功能仍由注入总开关控制。单独使用帧率解锁时，启动流程跳过 FullTrust.exe、Snap.ContentDelivery 和 UnlockerIsland_*.dll。
窗口模式、分辨率、显示器和 HDR 可在启动选项或系统设置中调整。第三方工具可能影响游戏兼容性和账号安全，请遵守游戏使用条款。

更新和本地资源
升级后，内置更新日志窗口打开本仓库最新的 GitHub 发布页。若页面加载失败，可以重试、在浏览器中打开，或关闭窗口继续使用工具。
在便携版根目录运行 Update-Portable.cmd 即可更新。启动器和脚本会优先按 GitHub 仓库编号 1508607949 查询，必要时通过以下地址检查更新。
https://github.com/QGhappycc/Snap.Hutao.Remastered-GPTRefrash/releases/latest
脚本在安装前核对 SHA-256，缺少校验值或不匹配时停止。增量包复用本地图片和元数据。首次安装或缺少资源时请选择完整包。随包附带 7.3 离线快照，登录、游戏和实时数据仍需联网。
脚本会保留已有的有效组件，从本机常见胡桃目录查找缺失文件，核对复制结果并更新本地 SHA-256 清单。通过 0.2.5 旧脚本升级后，启动器会在首次运行时补做同步。已经是最新版时也可以重新运行脚本重试。
-CheckOnly 仅检查版本，不改动本地文件。-SyncLocalOnly 可离线重试同步。同步不会启动旧程序，也不会从其他仓库获取旧组件。请仅使用可信的旧安装。本机缺少有效副本时无法补齐文件，校验成功也不代表组件与游戏版本兼容。

许可
应用许可证见 LICENSE.txt。独立帧率组件采用 34736384/genshin-fps-unlock v3.6.1，遵循 MIT 许可证。原许可证位于 App\FpsUnlocker\LICENSE-genshin-fps-unlock.txt。
https://github.com/34736384/genshin-fps-unlock/releases/tag/v3.6.1
