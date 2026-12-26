# Contributing · 参与项目

[English](#english) · [简体中文](#简体中文)

## English

### Report a problem

For portable builds, search [GPTRefrash Discussions](https://github.com/QGhappycc/Snap.Hutao.Remastered-GPTRefrash/discussions) first. The fork’s issue tracker is disabled. Historical references include the [FAQ](https://snaphutaorp.org/zh/advanced/FAQ), an [exception guide](https://snaphutaorp.org/zh/advanced/exceptions) and [open bug reports](https://github.com/SnapHutaoRemasteringProject/Snap.Hutao.Remastered/issues?q=is%3Aissue+is%3Aopen+label%3ABUG).

Choose the relevant form where available. Give the version in the title bar, Windows build, package type and numbered steps from opening the application to the failure. Describe what you expected and what occurred. For a crash, find the matching .NET error in Windows Event Viewer. Redact private fields. If support needs the device ID requested on the upstream form, share it privately. Follow the [security policy](./SECURITY.md) for sensitive reports.

### Work on the Windows source

1. Install [Visual Studio 2026 Community](https://visualstudio.microsoft.com/downloads/). You can leave workload selection to Visual Studio. Close Visual Studio Installer after the initial installation.
2. Fork this repository and [clone your fork](https://github.com/user-attachments/assets/6d861b6b-d3b7-48d0-8241-257c9b7ead54) with a reliable connection.
3. Open [Snap.Hutao.Remastered.slnx](./src/Snap.Hutao.Remastered/Snap.Hutao.Remastered.slnx). Accept the prompted workloads and allow Visual Studio to reopen. Use x64 and select `Snap.Hutao.Remastered` as the startup project.
4. Test a Release build locally or inspect the artifacts of the workflow enabled in your fork. Older installer guidance refers to an MSBuild MSI and `Snap.Hutao.Remastered.Installer`. This tree includes [Inno Setup sources](./Installer/installer.iss). GPTRefrash users download portable ZIPs from [Releases](https://github.com/QGhappycc/Snap.Hutao.Remastered-GPTRefrash/releases).

### Propose changes

Target `main` for the public source archive, documentation and shared workflow changes. Portable changes belong on the corresponding `release/<version>` branch. The upstream `dev` and `develop` branches are absent here. Link the relevant discussion and include test results. GitHub [closing keywords](https://docs.github.com/en/get-started/writing-on-github/working-with-advanced-formatting/using-keywords-in-issues-and-pull-requests) can close linked issues when the work reaches the default branch.

### Test a branch with Canary

Open [Canary in GitHub Actions](https://github.com/QGhappycc/Snap.Hutao.Remastered-GPTRefrash/actions/workflows/canary.yml), choose **Run workflow** and select a branch. The build checks out the exact commit recorded for that run. It uses the public Windows source on that branch. The portable release process can also use a separate private snapshot.

- Source and build changes on `main` and development branches trigger Canary automatically. Documentation changes alone skip it. Pushes to `release`, `release/**`, `build`, `build/**`, `dev` and `dependabot/**` have separate rules and skip Canary. Start new branches from an updated branch tip so they inherit these filters.
- The run summary identifies the commit, MSIX version and SHA-256. The x64 Native AOT MSIX and debug symbols are available under **Artifacts** for seven days. The default MSIX is unsigned and intended for inspection. CI test signing requires a manual run on `main` with the test certificate and password configured.
- Canary leaves GitHub Releases, tags and the portable update feed unchanged. For a ready-to-use Windows build, choose the [latest portable release](https://github.com/QGhappycc/Snap.Hutao.Remastered-GPTRefrash/releases/latest).

### Alpha tests and portable release checks

[Alpha](https://github.com/QGhappycc/Snap.Hutao.Remastered-GPTRefrash/actions/workflows/alpha.yml) runs Debug and Release tests on Windows for source or build changes pushed to `main` and pull requests targeting `main`. The test reports stay in Actions for seven days. Alpha and Canary exclude the retired upstream download probe `RedirectionHeaderTest`. Dependabot uses the default branch for NuGet and GitHub Actions updates.

To inspect an Alpha MSIX, select **Run workflow** on `main`. The package builds after both test jobs pass. It is unsigned by default. Optional signing uses the CI test certificate. All outputs stay in Actions. Portable versions follow `0.2.x.YYMMDD` and keep their own release process.

The `build/` branches for the 2.1.0 EXE and offline variant produce test artifacts. The mirror branch for 0.1.3 and the 0.2.4–0.2.8 release branches check archived hashes and test an upgrade to the current stable release. The 0.2.5–0.2.8 installation and UI tests also replay their original tag using a temporary copy of the updater. The live upgrade uses the unmodified published script.

The two MirrorChyan jobs require the upstream owner and target the original installer and MSIX channels. GitHub marks them as **Skipped** on GPTRefrash releases. Check the versioned Windows run to verify a portable release.

### Rebuild the original documentation site

The original [documentation site](https://github.com/SnapHutaoRemasteringProject/Snap.Hutao.Remastered.Docs) lives in a separate repository. These instructions apply if you have access to that project or a local copy. Install [Node.js 24](https://nodejs.org/en/download/), clone or open the repository and run `npm install` followed by `npm run docs:dev` from its root. Preview on port `5173`.

To add a language, [ask the documentation team](https://github.com/SnapHutaoRemasteringProject/Snap.Hutao.Remastered.Docs/issues/new/choose) for help or copy `docs/zh` to `docs/<language_code>` and translate the copy. Under `docs/.vuepress`, duplicate `sidebar/zh.ts` and `navbar/zh.ts` with the new language code. Change `/zh/` routes, translate each `text` field and register the locale in `config.ts`, its DocSearch plugin and `theme.ts`.

---

## 简体中文

### 反馈问题

便携版问题请先搜索 [GPTRefrash 讨论区](https://github.com/QGhappycc/Snap.Hutao.Remastered-GPTRefrash/discussions)，本分支当前未启用 Issues。原上游资料可能已无法访问，历史链接包括[常见问题](https://snaphutaorp.org/zh/advanced/FAQ)、[程序异常说明](https://snaphutaorp.org/zh/advanced/exceptions)和[尚未关闭的缺陷报告](https://github.com/SnapHutaoRemasteringProject/Snap.Hutao.Remastered/issues?q=is%3Aissue+is%3Aopen+label%3ABUG)。

有对应表单时请选择合适的模板。请写明窗口版本号、Windows 版本和包类型，从打开程序开始逐步描述复现过程，并分别说明预期和实际结果。遇到崩溃，请在 Windows 事件查看器中找到对应的 .NET 错误并隐去私人信息。如需提供上游表单所列的设备 ID，请通过私下渠道提交。敏感问题请参阅[安全政策](./SECURITY.md#简体中文)。

### 在 Windows 上开发

1. 安装 [Visual Studio 2026 Community](https://visualstudio.microsoft.com/downloads/)。初次安装可暂不手动选择工作负载，完成后关闭 Visual Studio Installer。
2. Fork 本仓库，并在网络稳定时[克隆自己的分支](https://github.com/user-attachments/assets/6d861b6b-d3b7-48d0-8241-257c9b7ead54)。
3. 打开 [Snap.Hutao.Remastered.slnx](./src/Snap.Hutao.Remastered/Snap.Hutao.Remastered.slnx)。按提示补齐工作负载并允许 Visual Studio 重启。选用 x64，将 `Snap.Hutao.Remastered` 设为启动项目。
4. 本地构建 Release 版本，或查看自己仓库中已启用工作流的构建产物。早期安装器说明提到通过 MSBuild 生成 MSI 和 `Snap.Hutao.Remastered.Installer` 项目。当前目录包含 [Inno Setup 脚本](./Installer/installer.iss)。GPTRefrash 的便携 ZIP 在[发布页](https://github.com/QGhappycc/Snap.Hutao.Remastered-GPTRefrash/releases)下载。

### 提交改动

公开归档源码、文档和通用工作流的改动请提交到 `main`。便携版的改动在对应的 `release/<版本号>` 分支维护。本仓库没有上游的 `dev` 和 `develop` 分支。请附上相关讨论和验证结果。变更合入默认分支时，GitHub 可以根据[关联关键词](https://docs.github.com/en/get-started/writing-on-github/working-with-advanced-formatting/using-keywords-in-issues-and-pull-requests)自动关闭对应的议题。

### 用 Canary 测试分支

打开 [GitHub Actions 中的 Canary](https://github.com/QGhappycc/Snap.Hutao.Remastered-GPTRefrash/actions/workflows/canary.yml)，点击 **Run workflow** 并选择分支。工作流会检出本次运行记录的确切提交，使用该分支的公开 Windows 源码构建。正式便携版还可能使用单独的私有快照。

- `main` 和开发分支的源码或构建配置变更可自动触发 Canary。只改文档会跳过。向 `release`、`release/**`、`build`、`build/**`、`dev` 或 `dependabot/**` 推送时会跳过 Canary。新建分支时请从已更新的分支最新提交切出，以继承这些过滤规则。
- 运行摘要列出提交、MSIX 版本和 SHA-256。x64 Native AOT 测试包与调试符号分别存放在 **Artifacts** 中，保留七天。默认 MSIX 未签名，仅供检查。如需 CI 测试签名，须在 `main` 手动触发并预先配置测试证书和密码。
- Canary 保持 GitHub Releases、标签及便携版更新源不变。需要可直接使用的 Windows 程序时，请下载[最新正式便携版](https://github.com/QGhappycc/Snap.Hutao.Remastered-GPTRefrash/releases/latest)。

### Alpha 测试与便携版验证

向 `main` 推送源码或构建配置变更、提交以 `main` 为目标且包含这些变更的拉取请求时，[Alpha](https://github.com/QGhappycc/Snap.Hutao.Remastered-GPTRefrash/actions/workflows/alpha.yml) 会在 Windows 上分别执行 Debug 和 Release 测试。测试报告在 Actions 中保留七天。Alpha 和 Canary 都跳过访问已停用上游下载服务的 `RedirectionHeaderTest`。Dependabot 在默认分支检查 NuGet 和 GitHub Actions 依赖更新。

需要检查 Alpha MSIX 时，请在 `main` 上选择 **Run workflow**。两组测试通过后才会打包。默认不签名，也可以选择使用 CI 测试证书签名。所有产物仅保存在 Actions。正式便携版保持独立发布流程，版本号继续采用 `0.2.x.年月日`。

`build/` 下的 2.1.0 单文件 EXE 和离线构建分支仅生成测试产物。0.1.3 镜像分支与 0.2.4 至 0.2.8 发布分支会核对历史文件哈希，并用已发布的原始更新脚本实际升级到最新正式版。0.2.5 至 0.2.8 的安装与界面测试另用临时脚本副本读取对应标签的发布信息，还原当时的安装过程。

两个 MirrorChyan 任务只允许上游组织运行，面向原项目的安装程序和 MSIX 渠道。GPTRefrash 发版时它们会显示为 **Skipped**。要确认便携版是否验证通过，请查看对应版本分支的 Windows 运行记录。

### 在本机运行原文档站

[上游文档站](https://github.com/SnapHutaoRemasteringProject/Snap.Hutao.Remastered.Docs)单独维护。以下步骤适用于仍可访问仓库或保留了副本的开发者。安装 [Node.js 24](https://nodejs.org/en/download/) 并克隆文档仓库，在其根目录依次运行 `npm install` 和 `npm run docs:dev`，通过 `5173` 端口预览。

添加语言时可[联系文档团队](https://github.com/SnapHutaoRemasteringProject/Snap.Hutao.Remastered.Docs/issues/new/choose)协助，也可将 `docs/zh` 复制为 `docs/<language_code>` 并翻译副本。在 `docs/.vuepress` 中分别复制 `sidebar/zh.ts` 和 `navbar/zh.ts`，以目标语言代码命名。替换 `/zh/` 路径，翻译各项 `text`，最后在 `config.ts`、其中的 DocSearch 插件及 `theme.ts` 内注册新语言。
