# Database development with Native AOT · 原生预编译数据库开发

[English](#english) · [简体中文](#简体中文)

## English

### Choose the right tool

Start the application with `Snap.Hutao.Remastered`. The **AOT Development** group in the [solution](./Snap.Hutao.Remastered.slnx) contains two build tools. The app ships the generated code and SQL. It never launches the tools, bundles their executables or installs a background service.

| Project | What it generates | When to run it |
| --- | --- | --- |
| [Snap.Hutao.Database.Schema](./Snap.Hutao.Database.Schema/) | Reads the original C# migrations and snapshot, then generates SQL and the [migration catalog](./Snap.Hutao.Remastered/Core/Database/Schema/) for startup without reflection. | After an EF upgrade or a migration change. Compare upgrades from historical databases before committing. |
| [Snap.Hutao.Database.Model](./Snap.Hutao.Database.Model/) | Uses the production context, 25 entities, queries and JSON DTOs to produce the [compiled model, accessors and query interceptors](./Snap.Hutao.Remastered/Model/Entity/Database/Compiled/). This avoids constructing the model or compiling LINQ at runtime. | After changes to mappings, queries, stored JSON or EF. Verify the native host as well. |

### Build and check

Run the commands from the repository root. These examples use Debug.

```powershell
# Build the solution and refresh generated files in dependency order
dotnet build src/Snap.Hutao.Remastered/Snap.Hutao.Remastered.slnx -c Debug -p:Platform=x64

# Generate files and run the managed checks
./scripts/Generate-DatabaseAot.ps1

# Compare generated files and run the native database host
./scripts/Generate-DatabaseAot.ps1 -Check -Native
```

1. The application has a build-order-only `ProjectReference` to Model, which references Schema. Schema emits SQL and the catalog after it builds.
2. Model first generates the model and accessors, then the query interceptors, and finally compiles the full host. The application collects the generated files once its references finish building.
3. A direct application `.csproj` build, Visual Studio and Cake use this sequence. Model declares incremental MSBuild inputs and outputs. Generators write files only when their contents change.

A regular build skips the historical database comparisons and native checks. Use [Generate-DatabaseAot.ps1](../../scripts/Generate-DatabaseAot.ps1) for those checks. Commit the generator sources and any generated changes alongside model, query, migration or dependency changes. CI updates its own workspace. Keep local `bin` and `obj` folders out of Git.

> [!IMPORTANT]
> Schema’s empty context with the production name exists only to read historical migrations. Do not run `migrations add` against it. New migrations require the production model and the complete historical snapshot at design time. Model does not currently provide that authoring workflow. Preserve every migration ID used in a released database, even when reorganizing the source history.

### What happens to a user database

At startup the native process validates the embedded SQL and applies pending migrations to the user’s SQLite database. It leaves completed migrations and existing history intact. The process never deletes the database and does not support automatic downgrades. If it finds an unknown ID, it reports the conflicting record and refuses to modify the database.

On **12 November 2026**, the project restored [`20261022144006_MakeBackpackEquippedAvatarIdNullable`](./Snap.Hutao.Remastered/Core/Database/Schema/20261022144006_MakeBackpackEquippedAvatarIdNullable.sql) from commit `7a7a03a7e`. Its ID had already reached `__EFMigrationsHistory` on some machines before its source was removed. A catalog of 47 entries rejected those valid 48-entry histories.

- With the first 47 migrations applied, migration 48 makes `backpack_items.EquippedAvatarId` nullable, removing the earlier `NOT NULL` and default-zero constraints. It copies existing items and restores indexes and foreign keys.
- A database that already records migration 48 skips the operation and keeps the existing row.

`MigrationId` identifies the applied change. `ProductVersion` records the full EF generator version. The generator writes that version once to [DatabaseMigrations.EfProductVersion](./Snap.Hutao.Remastered/Core/Database/Schema/DatabaseMigrations.g.cs). After executing each script, the application inserts the history record with parameters in the same transaction. SQL files contain schema and data operations, so patch upgrades avoid rewriting every script. Existing `10.0.x` and `11.0.0-rc.x` records remain intact. Content hashes protect the SQL, and `--check` compares the generated output.

### Why generate SQL in advance?

[EF Core 11](https://github.com/dotnet/efcore/blob/v11.0.0/src/EFCore.Relational/Extensions/RelationalDatabaseFacadeExtensions.cs) marks `Database.Migrate()` with `RequiresDynamicCode`. Microsoft documents [several deployment choices](https://learn.microsoft.com/en-us/ef/core/managing-schemas/migrations/applying), including bundles, SQL, command-line tools and runtime migration.

Here the C# migrations remain authoritative. EF generates reviewable SQL ahead of time so the native client can upgrade personal databases without a separate CoreCLR migration process. EF’s compiled model, `UnsafeAccessors` and precompiled query interceptors handle models and queries. The restriction on `Database.Migrate()` still applies.

### Version selection and coverage

[Directory.Packages.props](../../Directory.Packages.props) supplies central package versions for the application and generators. `HutaoDotNetPackageVersion=11.*` selects stable 11-series .NET and EF Core packages at NuGet restore time. This does not trigger application updates. There is no separate generator version, matching-version check or build-time override. To refresh floating dependencies explicitly, run the following command and build again.

```powershell
dotnet restore src/Snap.Hutao.Remastered/Snap.Hutao.Remastered.slnx --force-evaluate
```

The SDK supplies the build tools, `net11.0` identifies the target framework and the .NET runtime runs the managed tools. EF Core runtime, SQLite provider and Design services are separate NuGet packages. The repository calls Design services directly. The optional `dotnet-ef` tool should match the EF runtime’s major version if you install it. No `global.json` pins the SDK patch or feature band.

The two standalone AotSmoke projects, old fixtures, sample generator and file-format benchmarks were removed. Schema’s `--verify` compares the 48 registered migrations and the released `NOT NULL` variant. The checks do not cover every discarded historical branch. Model’s `-Native` verification exercises real entity CRUD and basic JSON round trips. The five former deep-format samples are outside this coverage.

- [EF installation and versions](https://learn.microsoft.com/en-us/ef/core/get-started/overview/install) · [Native AOT and precompiled queries](https://learn.microsoft.com/en-us/ef/core/performance/nativeaot-and-precompiled-queries) · [MSBuild](https://learn.microsoft.com/en-us/ef/core/cli/msbuild) · [SDK selection](https://learn.microsoft.com/en-us/dotnet/core/tools/global-json)
- Historical upstream references in Chinese, subject to availability, include the [database guide](https://snaphutaorp.org/zh/development/maintainers/database-aot) and [AOT delivery report](https://snaphutaorp.org/zh/development/maintainers/aot-readiness).

---

## 简体中文

### 选择开发工具

日常运行请将 `Snap.Hutao.Remastered` 设为启动项目。[解决方案](./Snap.Hutao.Remastered.slnx)中的 **AOT Development** 分组收录了两个构建工具。主程序使用它们生成的代码和 SQL，发布时不会捆绑或启动这两个工具，也不会安装后台服务。

| 项目 | 生成的内容 | 何时运行 |
| --- | --- | --- |
| [Snap.Hutao.Database.Schema](./Snap.Hutao.Database.Schema/) | 从 C# 迁移及快照生成 SQL 和[迁移目录](./Snap.Hutao.Remastered/Core/Database/Schema/)，避免 Native AOT 在启动时依赖反射发现迁移。 | 调整迁移或升级 EF 后重新生成，提交前与历史数据库的升级结果对照。 |
| [Snap.Hutao.Database.Model](./Snap.Hutao.Database.Model/) | 基于生产上下文、25 个实体、查询及 JSON DTO，生成[编译模型、访问器和查询拦截器](./Snap.Hutao.Remastered/Model/Entity/Database/Compiled/)，避免在运行时构造模型和编译 LINQ。 | 修改实体映射、查询、持久化 JSON 或 EF 版本后重新生成，并运行原生宿主验证。 |

### 构建与验证

在仓库根目录执行下列命令。示例均使用 Debug 配置。

```powershell
# 构建解决方案，按依赖顺序更新生成文件
dotnet build src/Snap.Hutao.Remastered/Snap.Hutao.Remastered.slnx -c Debug -p:Platform=x64

# 显式生成并运行托管验证
./scripts/Generate-DatabaseAot.ps1

# 比对生成内容并执行原生数据宿主验证
./scripts/Generate-DatabaseAot.ps1 -Check -Native
```

1. 主程序通过仅控制构建顺序的 `ProjectReference` 引用 Model，后者引用 Schema。Schema 在自身构建完成后生成 SQL 和迁移目录。
2. Model 先生成模型与访问器，接着生成查询拦截器，最后编译完整宿主。主程序等待项目引用构建结束后重新收集生成文件。
3. 直接构建应用 `.csproj`、使用 Visual Studio 构建解决方案或通过 Cake 发布都遵循这条依赖链。Model 声明了 MSBuild 增量输入和输出，生成器只在文件内容变化时写入。

普通编译会跳过历史库对照和原生验证。需要完整验证时请运行 [Generate-DatabaseAot.ps1](../../scripts/Generate-DatabaseAot.ps1)。仓库保留生成器源码及生成文件。提交模型、查询、迁移或依赖改动时，请同时提交对应的生成差异。CI 只更新自身工作区，本机的 `bin` 和 `obj` 无需提交。

> [!IMPORTANT]
> Schema 中与生产上下文同名的空上下文只用于读取历史迁移，禁止用它运行 `migrations add`。创建新迁移需要包含生产模型和完整历史快照的设计时环境。当前 Model 工具尚未提供这项流程。任何已在发布数据库中使用过的迁移 ID 都必须保留，整理源码历史时也一样。

### 用户数据库如何升级

启动时，原生进程校验内嵌 SQL，只对个人 SQLite 数据库应用待执行的迁移。已完成的迁移和历史记录保持原样。程序不会删除用户库，也不支持自动降级。发现未知 ID 时，程序会指出冲突记录并拒绝修改数据库。

**2026 年 11 月 12 日**，项目从提交 `7a7a03a7e` 恢复了 [`20261022144006_MakeBackpackEquippedAvatarIdNullable`](./Snap.Hutao.Remastered/Core/Database/Schema/20261022144006_MakeBackpackEquippedAvatarIdNullable.sql)。在该迁移的源码被移除前，部分数据库的 `__EFMigrationsHistory` 已登记过这个 ID。只有 47 条记录的目录会误拒绝这些有效的 48 条历史。

- 如果数据库已应用前 47 条迁移，第 48 条会将 `backpack_items.EquippedAvatarId` 改为可空，移除原有的 `NOT NULL` 和默认值 0 约束，复制既有物品数据并恢复索引及外键。
- 如果第 48 条已登记，启动时会跳过该操作并保留原记录。

`MigrationId` 标识已经应用的变更，`ProductVersion` 记录 EF 生成器的完整版本。生成器只在 [DatabaseMigrations.EfProductVersion](./Snap.Hutao.Remastered/Core/Database/Schema/DatabaseMigrations.g.cs) 中写入一次当前版本。每条脚本执行后，程序在同一事务内通过参数化语句登记历史。SQL 文件只包含结构和数据操作，补丁升级无需改写所有脚本。旧库中的 `10.0.x` 和 `11.0.0-rc.x` 记录原样保留。SQL 仍有内容哈希，`--check` 会比对生成结果。

### 为什么提前生成 SQL

[EF Core 11 源码](https://github.com/dotnet/efcore/blob/v11.0.0/src/EFCore.Relational/Extensions/RelationalDatabaseFacadeExtensions.cs)为 `Database.Migrate()` 标记了 `RequiresDynamicCode`。微软的[迁移部署文档](https://learn.microsoft.com/en-us/ef/core/managing-schemas/migrations/applying)提供迁移包、SQL、命令行工具和运行时迁移等多种选择。

本项目以 C# 迁移为依据，提前通过 EF 生成可审查的 SQL。这样原生客户端启动时即可升级个人数据库，无需另外启动 CoreCLR 迁移进程。EF 的编译模型、`UnsafeAccessors` 与预编译查询拦截器负责模型和查询，`Database.Migrate()` 的动态代码限制仍然存在。

### 版本选择与验证范围

应用及生成工具均使用 [Directory.Packages.props](../../Directory.Packages.props) 集中管理包版本。`HutaoDotNetPackageVersion=11.*` 在 NuGet 还原时选择稳定的 11 系列 .NET 配套包和 EF Core 包，不会触发应用启动更新。生成器没有独立版本变量、版本相等检查或构建期还原覆盖。若要主动刷新浮动依赖，执行以下命令后再次构建。

```powershell
dotnet restore src/Snap.Hutao.Remastered/Snap.Hutao.Remastered.slnx --force-evaluate
```

SDK 提供构建工具链，`net11.0` 标识目标框架，.NET 运行时负责执行托管工具。EF Core 运行库、SQLite 提供程序和 Design 服务各自使用独立的 NuGet 包。项目直接调用 Design 服务，`dotnet-ef` 为可选工具，安装时应与 EF 运行库主版本一致。仓库没有使用 `global.json` 固定 SDK 补丁或功能版本带。

两个独立的 AotSmoke 项目、旧测试样本、样本生成器及文件格式基准检查均已移除。Schema 的 `--verify` 验证登记的 48 条迁移和曾发布的 `NOT NULL` 列变体，未覆盖所有已删除或改写的历史分支。Model 的 `-Native` 验证覆盖真实实体的增删改查和基本的 JSON 往返，原有五份深层旧格式样本已不在验证范围内。

- [EF 安装和版本](https://learn.microsoft.com/en-us/ef/core/get-started/overview/install) · [Native AOT 与预编译查询](https://learn.microsoft.com/en-us/ef/core/performance/nativeaot-and-precompiled-queries) · [MSBuild 集成](https://learn.microsoft.com/en-us/ef/core/cli/msbuild) · [SDK 选择](https://learn.microsoft.com/en-us/dotnet/core/tools/global-json)
- [数据库指南](https://snaphutaorp.org/zh/development/maintainers/database-aot)和 [AOT 交付报告](https://snaphutaorp.org/zh/development/maintainers/aot-readiness)为上游历史资料，链接可能已无法访问。
