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

The original contribution guide directed code changes to `dev` and its PR form mentioned `develop`. Neither branch is currently present in this fork. Verify the destination before you submit. Here, `main` preserves the archived application source and hosts the public documentation. Portable changes are maintained on versioned `release/` branches. Link the relevant discussion and include test results. GitHub [closing keywords](https://docs.github.com/en/get-started/writing-on-github/working-with-advanced-formatting/using-keywords-in-issues-and-pull-requests) can close linked issues when the work reaches the default branch.

### Test a branch with Canary

Open [Canary in GitHub Actions](https://github.com/QGhappycc/Snap.Hutao.Remastered-GPTRefrash/actions/workflows/canary.yml), choose **Run workflow** and select a branch. The build checks out the exact commit recorded for that run. It uses the public Windows source on that branch. The portable release process can also use a separate private snapshot.

- Source and build changes on `main` and development branches trigger Canary automatically. Documentation changes alone skip it. Pushes to `release`, `release/**`, `build`, `build/**`, `dev` and `dependabot/**` have separate rules and skip Canary. Start new branches from an updated branch tip so they inherit these filters.
- The run summary identifies the commit, MSIX version and SHA-256. The x64 Native AOT MSIX and debug symbols are available under **Artifacts** for seven days. The default MSIX is unsigned and intended for inspection. CI test signing requires a manual run on `main` with the test certificate and password configured.
- Canary leaves GitHub Releases, tags and the portable update feed unchanged. For a ready-to-use Windows build, choose the [latest portable release](https://github.com/QGhappycc/Snap.Hutao.Remastered-GPTRefrash/releases/latest).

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

原贡献指南要求代码合入 `dev`，旧 PR 模板则写作 `develop`。本分支当前不存在这两个分支，提交前请核实目标。`main` 保留归档程序源码并承载公开文档，便携版修改在带版本号的 `release/` 分支维护。请附上相关讨论和验证结果。变更合入默认分支时，GitHub 可以根据[关联关键词](https://docs.github.com/en/get-started/writing-on-github/working-with-advanced-formatting/using-keywords-in-issues-and-pull-requests)自动关闭对应的议题。

### 用 Canary 测试分支

打开 [GitHub Actions 中的 Canary](https://github.com/QGhappycc/Snap.Hutao.Remastered-GPTRefrash/actions/workflows/canary.yml)，点击 **Run workflow** 并选择分支。工作流会检出本次运行记录的确切提交，使用该分支的公开 Windows 源码构建。正式便携版还可能使用单独的私有快照。

- `main` 和开发分支的源码或构建配置变更可自动触发 Canary。只改文档会跳过。向 `release`、`release/**`、`build`、`build/**`、`dev` 或 `dependabot/**` 推送时会跳过 Canary。新建分支时请从已更新的分支最新提交切出，以继承这些过滤规则。
- 运行摘要列出提交、MSIX 版本和 SHA-256。x64 Native AOT 测试包与调试符号分别存放在 **Artifacts** 中，保留七天。默认 MSIX 未签名，仅供检查。如需 CI 测试签名，须在 `main` 手动触发并预先配置测试证书和密码。
- Canary 保持 GitHub Releases、标签及便携版更新源不变。需要可直接使用的 Windows 程序时，请下载[最新正式便携版](https://github.com/QGhappycc/Snap.Hutao.Remastered-GPTRefrash/releases/latest)。

### 在本机运行原文档站

[上游文档站](https://github.com/SnapHutaoRemasteringProject/Snap.Hutao.Remastered.Docs)单独维护。以下步骤适用于仍可访问仓库或保留了副本的开发者。安装 [Node.js 24](https://nodejs.org/en/download/) 并克隆文档仓库，在其根目录依次运行 `npm install` 和 `npm run docs:dev`，通过 `5173` 端口预览。

添加语言时可[联系文档团队](https://github.com/SnapHutaoRemasteringProject/Snap.Hutao.Remastered.Docs/issues/new/choose)协助，也可将 `docs/zh` 复制为 `docs/<language_code>` 并翻译副本。在 `docs/.vuepress` 中分别复制 `sidebar/zh.ts` 和 `navbar/zh.ts`，以目标语言代码命名。替换 `/zh/` 路径，翻译各项 `text`，最后在 `config.ts`、其中的 DocSearch 插件及 `theme.ts` 内注册新语言。
