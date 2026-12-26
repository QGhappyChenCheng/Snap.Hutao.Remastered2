<p align="center">
  <img src="./src/Snap.Hutao.Remastered/Snap.Hutao.Remastered/Assets/Square44x44Logo.targetsize-256.png" width="104" height="104" alt="Snap Hutao Remastered">
</p>

<h1 align="center">Snap Hutao Remastered · GPTRefrash</h1>

<p align="center">
  <a href="https://github.com/QGhappyChenCheng/Snap.Hutao.Remastered-GPTRefrash/releases/latest"><strong>Download for Windows x64</strong></a> ·
  <a href="./CHANGELOG.md">Release history</a> ·
  <a href="#简体中文">简体中文</a>
</p>

## English

Snap Hutao is an [MIT-licensed](./LICENSE) Genshin Impact toolkit for Windows. Use it to manage launch presets, review wish history, track achievements and plan character upgrades. ChatGPT Dots AI maintains and publishes this independent fork. It has no affiliation with the [upstream team](https://github.com/SnapHutaoRemasteringProject/Snap.Hutao.Remastered).

### Choose a download

Open the [latest release](https://github.com/QGhappyChenCheng/Snap.Hutao.Remastered-GPTRefrash/releases/latest) and look under **Assets**. GitHub’s **Source code** archives contain project files. The Windows application comes in the portable ZIPs.

| Your setup | What to use |
| --- | --- |
| First installation, missing images or metadata | **Portable-Full-win-x64.zip** includes the launcher, application, 15 metadata languages and 13,264 static resource files. |
| Existing portable installation with offline resources | Close Snap Hutao, back up `Snap.Hutao.Data` and run `Update-Portable.cmd`. The updater selects **Portable-Update-win-x64.zip** when it can reuse the local resources. |
| Original [0.2.0 archive](https://github.com/QGhappyChenCheng/Snap.Hutao.Remastered-GPTRefrash/releases/tag/v0.2.0.261224) | Keep that folder intact. Extract the current full package to another folder. Keep an untouched data backup for rollback. |

### Set the game path on first launch

1. Compare the ZIP’s SHA-256 with the entry for its exact filename in **SHA256SUMS.txt**. The portable build is unsigned. Windows may show an unknown publisher.
2. Extract the **entire** ZIP into a writable folder. Open `Snap.Hutao.Portable.exe` at the top level. The launcher keeps your settings and database together in `Snap.Hutao.Data`.
3. Starting with **0.2.8.261226**, a new profile requests administrator access through Windows. Confirm the prompt after checking the download. If you decline, Snap Hutao continues with standard permissions and some folders may remain inaccessible. You can turn off **Settings → Administrator Mode → Auto Restart as Admin**. Upgrades keep the saved choice.
4. In **Game Launcher → Game Path**, select `YuanShen.exe` for the mainland China client or `GenshinImpact.exe` for the international client. Select the game executable inside its installation folder. The HoYoPlay launcher cannot serve as the game path.

### Frame rate and compatibility

Since **0.2.7.261226**, you can leave **Injection Options** off and enable **Game Launcher → Frame rate → Unlock frame rate** before launching the game. The foreground target starts at **120 FPS** and accepts **10–240 FPS**. Background limiting is optional and defaults to 10 FPS when enabled. Hardware, game settings and vertical sync affect the actual frame rate.

The standalone tool uses [genshin-fps-unlock v3.6.1](https://github.com/34736384/genshin-fps-unlock/releases/tag/v3.6.1) under the MIT license. Frame-rate-only use needs no previous Snap Hutao installation. FOV, character transparency and other legacy options still depend on the injection switch and compatible local components. Check saved launch presets if the app reports a missing component.

> [!WARNING]
> Earlier reports confirmed that some legacy features worked with game version 7.3. The maintainers expect these features to stop working from 7.4 onward. Check the notes for your specific release. Third-party tools may affect game stability and account standing, including the risk of suspension. Functionality, reliability and account safety carry no guarantee.

### Updates, offline data and source

- The launcher and updater use [GPTRefrash Releases](https://github.com/QGhappyChenCheng/Snap.Hutao.Remastered-GPTRefrash/releases). Current packages require a valid SHA-256 match. From a PowerShell window in the portable folder, `.\Update-Portable.cmd -CheckOnly` checks the version without installing. `.\Update-Portable.cmd -SyncLocalOnly` retries recovery from trusted local installations without downloading anything.
- The full package includes a 7.3 snapshot of images and metadata. Sign-in, gameplay and live account information still require internet access.
- `main` preserves the application source archived on **23 December 2026**. You can fork it for source work. Portable changes live on `release/` branches. GitHub’s source archives omit the private archive used for some builds.
- GPTRefrash uses **`0.2.x.YYMMDD`**. The tag `v0.2.8.261226` identifies revision 8 dated 26 December 2026. [Read the changelog](./CHANGELOG.md) or [report a problem](./CONTRIBUTING.md).

---

## 简体中文

胡桃工具箱是一款采用 [MIT 许可证](./LICENSE) 的 Windows 原神工具。你可以保存启动预设、查看祈愿记录、跟踪成就和规划角色养成。GPTRefrash 是由 ChatGPT Dots AI 维护和发布的独立分支，与[上游团队](https://github.com/SnapHutaoRemasteringProject/Snap.Hutao.Remastered)没有隶属关系。

### 下载哪个文件

打开[最新发布页](https://github.com/QGhappyChenCheng/Snap.Hutao.Remastered-GPTRefrash/releases/latest)，在 **Assets** 中选择便携版压缩包。GitHub 自动生成的 **Source code** 文件供查阅源码，运行程序请选下表中的 Windows 便携包。

| 使用场景 | 选择与操作 |
| --- | --- |
| 首次安装，或缺少图片、元数据 | 下载文件名含 **Portable-Full-win-x64.zip** 的完整包。内含启动器、主程序、15 种语言的元数据和 13,264 个静态资源文件。 |
| 已有便携版和完整离线资源 | 退出胡桃，备份 `Snap.Hutao.Data`，再双击 `Update-Portable.cmd`。能够复用本地资源时，脚本会选择 **Portable-Update-win-x64.zip** 增量包。 |
| 仍在使用 [0.2.0 归档版](https://github.com/QGhappyChenCheng/Snap.Hutao.Remastered-GPTRefrash/releases/tag/v0.2.0.261224) | 保留旧目录，在新目录解压最新版完整包。请另存一份未经迁移的数据备份，便于回退。 |

### 第一次打开时设置游戏路径

1. 在 **SHA256SUMS.txt** 中找到与你下载的 ZIP 文件同名的条目，核对 SHA-256。便携版没有代码签名，Windows 可能提示发布者未知。
2. 把压缩包**完整解压**到可写目录，双击根目录的 `Snap.Hutao.Portable.exe`。设置和数据库保存在同级的 `Snap.Hutao.Data` 文件夹内。
3. 从 **0.2.8.261226** 起，全新配置默认通过 Windows 请求管理员权限。核实文件来源后可选择“是”。选择“否”会以普通权限继续打开，部分受保护目录可能无法访问。可在「设置 → 管理员模式」中关闭「启动时自动以管理员权限重启」。升级会沿用已保存的选择。
4. 进入**启动游戏 → 游戏路径**，找到游戏安装目录。国服选择 `YuanShen.exe`，国际服选择 `GenshinImpact.exe`。请勿选择米哈游启动器或 HoYoPlay 本身。

### 帧率设置与兼容性

自 **0.2.7.261226** 起，启动游戏前可直接打开**启动游戏 → 帧率解锁 → 独立帧率解锁**，注入总开关可保持关闭。前台目标默认 **120 FPS**，可设置 **10–240 FPS**。后台限帧可单独启用，初始目标为 10 FPS。实际帧率还受硬件性能、游戏设置和垂直同步影响。

独立帧率功能使用 MIT 许可的 [genshin-fps-unlock v3.6.1](https://github.com/34736384/genshin-fps-unlock/releases/tag/v3.6.1)，单独使用时无需安装过旧版胡桃。自定义视野、禁用角色虚化等旧功能仍由注入总开关控制，并依赖匹配的本地组件。如果提示缺少组件，也请检查当前使用的启动预设。

> [!WARNING]
> 此前有实机反馈表明部分旧功能在原神 7.3 可以使用。维护者预计自 7.4 起，原有注入功能将失效，具体请以对应版本的实测记录为准。使用第三方工具可能影响游戏稳定性，并有账号被封禁的风险。项目不保证功能可用性、可靠性或账号安全，请自行评估风险。

### 更新、离线资源和源码

- 启动器和更新脚本均从 [GPTRefrash 发布页](https://github.com/QGhappyChenCheng/Snap.Hutao.Remastered-GPTRefrash/releases) 获取更新，当前版本要求下载包通过 SHA-256 校验。在便携目录打开 PowerShell，运行 `.\Update-Portable.cmd -CheckOnly` 可仅检查版本。运行 `.\Update-Portable.cmd -SyncLocalOnly` 可离线重试同步本机已有的可信组件。
- 完整包内置 7.3 的图片和元数据快照。登录、游戏和实时账号信息仍需联网。
- `main` 保留 **2026 年 12 月 23 日**归档的程序源码，欢迎 Fork。便携版改动在 `release/` 分支维护。部分构建使用私有归档，GitHub 的源码压缩包不含这部分完整源码。
- GPTRefrash 沿用 **`0.2.x.年月日`** 编号，日期为六位数字。例如 `v0.2.8.261226` 的修订号是 8，日期是 2026 年 12 月 26 日。[查看更新记录](./CHANGELOG.md#简体中文) · [反馈问题](./CONTRIBUTING.md#简体中文) · [English](#english)
