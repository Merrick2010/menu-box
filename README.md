# menu-box

一款面向 Godot 4.8 的通用菜单功能插件。插件把菜单页面、条目、会话状态、栈式导航、输入意图、动作分派和视图呈现解耦，业务界面只需提供页面节点、动作回调与可选的导航策略。

## 目录结构

- `addons/menu_box/components/`：`MenuController`、`MenuPage`、`MenuEntry`、`MenuInputRouter`、`MenuSceneHost`、`MenuSceneRegistration` 等场景组件。
- `addons/menu_box/core/`：菜单状态、会话、栈、上下文、意图与结果等运行时核心。
- `addons/menu_box/navigation/`：线性、网格与空间导航策略。
- `addons/menu_box/views/`：`MenuPresenter` 与可复用的 `MenuEntryView`。
- `addons/menu_box/icons/`：通过 `@icon` 绑定到插件入口与全部脚本类的 20 枚 Godot 原生风格 SVG 图标。
- `tests/`：无头单元测试及真实场景集成测试。

## 图标

插件入口、核心类、场景组件、导航策略、展示器与默认条目视图均配有专属图标。图标沿用 Godot 编辑器内置节点与资源图标的视觉语言：16 × 16 透明画布、官方编辑器配色、扁平纯色块面与透明镂空，不使用渐变、阴影、外圈或装饰性底纹。全部图标均为独立矢量 SVG，并在各脚本中通过 `@icon` 直接绑定，不依赖外部字体、图片或编辑器主题。

![MenuBox 图标总览](docs/icons-preview.png)

## 基本用法

1. 在项目的「项目设置 → 插件」中启用 MenuBox。
2. 在场景中添加 `MenuInputRouter`、`MenuPresenter` 和 `MenuController`，并为控制器配置 `router`、`presenter` 与 `initial_page_id`。
3. 在控制器下添加 `MenuPages` 节点，以 `MenuPage` 为页面、以 `MenuEntry` 为条目组织菜单；在页面脚本或场景控制器中通过 `MenuContext` 登记业务动作。
4. 业务动作返回 `MenuResult`（例如 `none`、`push`、`pop`、`replace` 或 `rejected`），即可驱动栈和视图更新。

完整的页面定义、动作登记、线性与网格导航、会话复用、禁用与拒绝反馈、编辑器预览以及鼠标激活示例可参考 `tests/scenes/menu_box_test.tscn`。该场景已设为项目主场景，可在 Godot 中运行后用方向键移动、`Z` 或 `Enter` 确认、`X` 或 `Escape` 返回，也可用鼠标悬停聚焦并左键激活。

需要在独立 `.tscn` 中实现叠加子菜单时，把 `MenuSceneHost` 接到控制器，并登记 `MenuSceneRegistration`。各层共用唯一的 `MenuStack` 和 `MenuContext`，宿主负责实例化、父层冻结或仅隔离输入、空闲复用、释放以及隔离的展示器绑定；`MenuResult.pop` / `cancel_requested` 可携带返回值，通过 `MenuStack.submenu_returned` 交还父层。可运行 `tests/scenes/menu_scene_stack_test.tscn` 体验多层嵌套、递归打开、缓存复用和返回值链路。

需要只用键盘或手柄操作时，关闭 `MenuInputRouter.mouse_input_enabled` 即可。菜单将忽略悬停和左键，保留当前焦点及全部键盘操作；运行时重新打开该属性即可恢复鼠标，场景式子菜单共享同一路由器，因此所有层同时生效。详见 [usage.md](usage.md) 的「输入、焦点与鼠标」。

**完整使用手册见 [usage.md](usage.md)**：涵盖安装、基础菜单、动作与结果、动态条目、导航、自定义视图、场景式子菜单、信号与常见配置问题。

## 测试

使用 Godot 4.8 命令行运行全部无头测试：

```powershell
godot --headless --path . --script res://tests/run_tests.gd
```

测试覆盖核心状态、会话、栈、上下文、意图与结果、输入路由器、导航策略、节点、展示器、编辑器预览，以及基础菜单和场景式子菜单真实场景中的完整交互链路。
