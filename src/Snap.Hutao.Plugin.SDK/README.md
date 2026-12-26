# Snap Hutao Plugin SDK

[English](#english) · [简体中文](#简体中文)

## English

The SDK defines the Snap Hutao plugin contract through Windows Runtime interfaces. Start with the [sample plugins](./samples/) or a [project template](./templates/). The [contracts](./contracts/) and [C# and C++ libraries](./libraries/) show how the host and a plugin communicate.

### Build a local distribution

From this directory, run [Build-Sdk.ps1](./build/Build-Sdk.ps1) in a Windows development environment.

```powershell
./build/Build-Sdk.ps1
```

The script writes NuGet packages, native headers and metadata, templates and PluginPack to `artifacts/sdk/<version>`. Use `-IncludePrototypeHost` to include the prototype host. Choose a new version or move the previous output before building again. The script leaves existing output intact and publishes nothing to NuGet. The SDK uses its own version number.

### Further reading

See the [tests](./tests/) and [build scripts](./build/) in this checkout. The original documentation links below are historical references. Access to the upstream site and [documentation sources](https://github.com/SnapHutaoRemasteringProject/Snap.Hutao.Remastered.Docs/tree/master/docs/en/development) may be limited.

- [Prerequisites and first plugin](https://snaphutaorp.org/en/development/PluginSDK2-GettingStarted) · [Architecture](https://snaphutaorp.org/en/development/PluginSDK2-Architecture) · [API reference](https://snaphutaorp.org/en/development/PluginSDK2-API)
- [Cookbook](https://snaphutaorp.org/en/development/PluginSDK2-Cookbook) · [XAML](https://snaphutaorp.org/en/development/PluginSDK2-Xaml) · [Package format](https://snaphutaorp.org/en/development/PluginSDK2-Packages)
- [Migrate from SDK 1.0](https://snaphutaorp.org/en/development/PluginSDK2-Migration) · [Testing](https://snaphutaorp.org/en/development/PluginSDK2-Testing)

---

## 简体中文

胡桃插件 SDK 通过 Windows 运行时接口定义插件契约。可以先运行[示例插件](./samples/)，也可以从[项目模板](./templates/)开始。查阅[接口定义](./contracts/)与 [C#、C++ 开发库](./libraries/)，可了解宿主与插件间的通信方式。

### 在本地生成开发包

使用 Windows 开发环境，在当前目录运行 [Build-Sdk.ps1](./build/Build-Sdk.ps1)。

```powershell
./build/Build-Sdk.ps1
```

脚本会把 NuGet 包、原生头文件和元数据、模板以及 PluginPack 写入 `artifacts/sdk/<version>`。需要原型宿主时可加上 `-IncludePrototypeHost`。再次构建前请改用新版本号或移走原有产物，脚本会保留已有目录，也不会向 NuGet 发布包。SDK 采用独立版本号。

### 开发资料

可直接查阅本目录的[测试](./tests/)和[构建脚本](./build/)。以下为原版文档的历史链接，上游站点和[文档源码](https://github.com/SnapHutaoRemasteringProject/Snap.Hutao.Remastered.Docs/tree/master/docs/en/development)可能无法访问。入门指南为中文，其余链接指向英文资料。

- [开发环境与首个插件](https://snaphutaorp.org/zh/development/PluginSDK2-GettingStarted) · [架构](https://snaphutaorp.org/en/development/PluginSDK2-Architecture) · [API 参考](https://snaphutaorp.org/en/development/PluginSDK2-API)
- [常见用法](https://snaphutaorp.org/en/development/PluginSDK2-Cookbook) · [XAML 开发](https://snaphutaorp.org/en/development/PluginSDK2-Xaml) · [包格式](https://snaphutaorp.org/en/development/PluginSDK2-Packages)
- [从 SDK 1.0 迁移](https://snaphutaorp.org/en/development/PluginSDK2-Migration) · [测试](https://snaphutaorp.org/en/development/PluginSDK2-Testing)
