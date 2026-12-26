# Dependency injection · 依赖注入

[English](#english) · [简体中文](#简体中文)

## English

### Choose a service lifetime

Start with the shortest lifetime that matches the work. Each window owns a service scope so that multiple windows can open and close independently.

| Object | Lifetime | Where to create it |
| --- | --- | --- |
| `Window` | Transient | Create a fresh window each time. Open its scope with it and dispose of the scope when the window closes. |
| Window content | XAML element | Let XAML construct the element. Resolve its view model from the window’s scope. |
| Page view model | Scoped | Resolve it within the window’s scope. |
| Other view models | Usually transient | Consider a singleton only for a heavy view model that can safely share state. |

### Shared values

Use singletons sparingly. When XAML bindings and application code both need the same long-lived value, this project currently stores it in a singleton `Options` class. Treat that shared state as an exception when designing a service.

---

## 简体中文

### 选择服务生命周期

按实际使用时长选择服务生命周期。每个窗口单独管理自己的服务作用域，确保多个窗口可以独立打开和关闭。

| 对象 | 生命周期 | 创建方式 |
| --- | --- | --- |
| `Window` | 瞬时 | 每次创建新窗口，同时建立独立作用域。关闭窗口时释放对应作用域。 |
| 窗口内容 | XAML 元素 | 由 XAML 创建元素。与内容关联的视图模型应从窗口作用域解析。 |
| 页面视图模型 | 作用域内共享 | 从所在窗口的作用域解析。 |
| 其他视图模型 | 通常为瞬时 | 仅在创建成本高且状态可以安全共享时考虑单例。 |

### 需要长期共享的值

应尽量减少单例。如果 XAML 绑定和应用代码需要长期访问同一个值，项目目前将该值放在单例 `Options` 类中。这种做法引入了共享状态，设计其他服务时应视为特例。
