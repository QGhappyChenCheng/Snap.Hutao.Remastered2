# Metadata bundle format · 元数据包格式

[English](#english) · [简体中文](#简体中文)

## English

### Release the producer and client together

`MetadataBuilder` writes `GenshinMetadata.*.hutaobin`. Both ends must agree on the binary layout. A client built for the earlier layout cannot read the new files, and the current client cannot read the old files. The producer has no `schema_version` or manifest to negotiate a format. The [original design, section 10.1](https://github.com/SnapHutaoRemasteringProject/Snap.Hutao.Remastered/blob/62fd33d7128a591ffdc45f403b630a6badc4184d/docs/proto-metadata.md) records this limitation. That historical link may be unavailable.

[ProtoCategoryTable](../Service/Metadata/Provider/Proto/ProtoCategoryTable.cs) checks the 30 categories the client consumes. The writer omits furniture and `ReliquaryAffixWeight` because the client ignores them.

### Find the active contract

Use the `*.proto` files here as a reference. The app and producer express the actual wire format through `[ProtoContract]` and `[ProtoMember]` on their models.

| Component | Implementation |
| --- | --- |
| Client | [Model/Metadata](../Model/Metadata/), [MetadataProtoModel](../Service/Metadata/Provider/Proto/MetadataProtoModel.cs) and [Wire/MetadataBundle](../Service/Metadata/Provider/Proto/Wire/MetadataBundle.cs) |
| Producer | `MetadataBuilder/Model`, `MetadataProtoModel` and `Core/Proto/Wire/MetadataBundle`. The original build machine kept the project in `D:\SnapHutaoRemasteringProject\MetadataBuilder`. |
| Serializer | Both projects use `protobuf-net.Core` 3.4.51 with the compile-time `[ProtoModel]` model and scalar serializers. No reflection model is available. |
| Compiler | Neither side runs `protoc` or `Grpc.Tools`. The old `Proto/Generated` directory and `scripts/Generate-MetadataProto.ps1` were removed. |
| Experimental API | Both projects include `PBN9001` in `NoWarn` because `[ProtoModel]` carries the `[Experimental]` attribute. |

### Preserve field numbers

Most numbers follow the earlier schema. Keep the following assignments when changing the models.

| Model | Field numbers and representation |
| --- | --- |
| `Material` | `protobuf-net` emits base members first. Flattened `DisplayItem` keeps 1–8, then `material_type` uses 9 and `effect_description` uses 10. |
| `Skill` | Talent fields retain the `AvatarTalent` numbers 1–6. |
| `ProudSkill` | This independent model keeps the `AvatarSkill` layout. 1 `group_id`, 2 `proud`, 3 `id`, 4 `name`, 5 `description`, 6 `special_description`, 7 `special_energy_type`, 8 `icon`, 9 `cd_time`. |
| `IdLevelParameters` | 1 `id`, 2 `level`, 3 `parameters` |
| `WeaponTypeValue` | 1 `init_value`, 2 `type`, 3 `value` |

The 44 identity structs use scalar `uint32` varints. A public `*Wire` member carries each `DateTimeOffset` as an ISO 8601 string while the application keeps its strongly typed property. The writer uses a model-level scalar surrogate to encode every `double` as a `float`, matching the client’s metadata numbers.

---

## 简体中文

### 生成端和客户端需要同步发布

`MetadataBuilder` 生成 `GenshinMetadata.*.hutaobin`。读写双方必须采用相同的二进制布局。旧客户端无法读取新格式的包，当前客户端也无法读取旧包。生成端还没有用于协商格式的 `schema_version` 或清单。[原设计文档第 10.1 节](https://github.com/SnapHutaoRemasteringProject/Snap.Hutao.Remastered/blob/62fd33d7128a591ffdc45f403b630a6badc4184d/docs/proto-metadata.md)记录了这一限制，该历史链接可能无法访问。

[ProtoCategoryTable](../Service/Metadata/Provider/Proto/ProtoCategoryTable.cs) 检查客户端使用的 30 类数据。家具和 `ReliquaryAffixWeight` 无需读取，生成端已停止写入这两类数据。

### 查找当前生效的契约

目录中的 `*.proto` 文件仅供查阅。程序和生成端通过模型上的 `[ProtoContract]` 与 `[ProtoMember]` 特性定义实际序列化格式。

| 组件 | 实现位置或方式 |
| --- | --- |
| 客户端 | [Model/Metadata](../Model/Metadata/)、[MetadataProtoModel](../Service/Metadata/Provider/Proto/MetadataProtoModel.cs) 及 [Wire/MetadataBundle](../Service/Metadata/Provider/Proto/Wire/MetadataBundle.cs) |
| 生成端 | `MetadataBuilder/Model`、`MetadataProtoModel` 和 `Core/Proto/Wire/MetadataBundle`。原构建机的项目目录为 `D:\SnapHutaoRemasteringProject\MetadataBuilder`。 |
| 序列化 | 两端均使用 `protobuf-net.Core` 3.4.51、编译期 `[ProtoModel]` 模型和标量序列化器，无运行时反射模型。 |
| 编译工具 | 两端均无需运行 `protoc` 或 `Grpc.Tools`。原有的 `Proto/Generated` 目录与 `scripts/Generate-MetadataProto.ps1` 已移除。 |
| 实验性 API | `[ProtoModel]` 标有 `[Experimental]`，因此两个项目均将 `PBN9001` 加入 `NoWarn`。 |

### 保持字段编号

大多数字段沿用早期架构。调整模型时请保留下列编号。

| 模型 | 字段编号和表示方式 |
| --- | --- |
| `Material` | `protobuf-net` 先写基类成员。展平后的 `DisplayItem` 沿用 1–8，`material_type` 使用 9，`effect_description` 使用 10。 |
| `Skill` | 天赋字段沿用 `AvatarTalent` 的 1–6。 |
| `ProudSkill` | 独立模型，沿用 `AvatarSkill` 布局。1 `group_id`、2 `proud`、3 `id`、4 `name`、5 `description`、6 `special_description`、7 `special_energy_type`、8 `icon`、9 `cd_time`。 |
| `IdLevelParameters` | 1 `id`、2 `level`、3 `parameters` |
| `WeaponTypeValue` | 1 `init_value`、2 `type`、3 `value` |

44 个标识结构体使用 `uint32` 标量变长编码。`DateTimeOffset` 通过公开的 `*Wire` 成员以 ISO 8601 字符串传输，应用内仍保留强类型属性。客户端的元数据数值统一为 `float`，生成端通过模型级标量代理把所有 `double` 编码为 `float`。
