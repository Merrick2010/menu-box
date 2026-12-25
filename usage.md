# MenuBox 使用手册

这份手册说明 MenuBox 的工作方式、配置步骤和常用写法。示例基于 Godot 4.8，所有脚本都使用插件内的全局类名。先看第 2 节了解各对象的分工，再按第 3 节搭一个能运行的菜单，其余部分按需查阅。

## 目录

1. [安装与目录](#1-安装与目录)
2. [先理解这些对象](#2-先理解这些对象)
3. [最小可运行菜单](#3-最小可运行菜单)
4. [页面、会话和条目状态](#4-页面会话和条目状态)
5. [动作与 MenuResult](#5-动作与-menuresult)
6. [输入、焦点与鼠标](#6-输入焦点与鼠标)
7. [导航策略](#7-导航策略)
8. [条目外观与自定义视图](#8-条目外观与自定义视图)
9. [编辑器预览与外观](#9-编辑器预览与外观)
10. [独立场景的子菜单](#10-独立场景的子菜单)
11. [内置示例和测试](#11-内置示例和测试)
12. [排查问题](#12-排查问题)
13. [API 速查](#13-api-速查)

## 1. 安装与目录

把 `addons/menu_box/` 复制到项目，然后在「项目设置 → 插件」中启用 MenuBox。插件没有外部依赖，不需要添加 autoload；`addons/menu_box/menu_box.gd` 只是编辑器插件入口，不用挂到菜单节点上。

启用插件时，它会把 `addons/menu_box/templates/` 中的两份起步模板补到项目的 `res://script_templates/`：`MenuEntryView/menu_entry_view.gd` 和 `NavigationPolicy/navigation_policy.gd`。安装只补缺少的文件，不覆盖或改写项目里已经存在的内容；停用插件也不会删除这些模板。目录名是 Godot 识别模板适用基类的依据，不要移动或重命名模板文件。

在编辑器里新建脚本时，打开或勾选「使用模板」（英文界面为 `Use Templates`），再从模板列表选择「自定义条目视图」或「自定义导航策略」。如果列表里只有空的模板骨架，先确认这个勾选项已打开。模板只提供一个可编辑的覆写方法骨架，不含可运行的菜单业务。

`MenuInputRouter` 自身不预设任何键位。最简单的是直接填写逻辑键码：

| 直接按键槽位 | 示例 | 用途 |
| --- | --- | --- |
| `confirm_key` | `KEY_ENTER` | 确认当前条目 |
| `cancel_key` | `KEY_ESCAPE` | 请求返回上一页 |
| `move_up_key` / `move_down_key` / `move_left_key` / `move_right_key` | `KEY_W` / `KEY_S` / `KEY_A` / `KEY_D` | 移动焦点 |

也可以在「项目设置 → 输入映射」中建立工程动作，把动作名填入 `confirm_action`、`cancel_action` 和四个 `move_*_action`。手柄按钮、方向轴和自定义组合键映射成工程动作后，就能由动作名槽位接收。鼠标悬停、移出和左键不需要单独映射。

动作名与直接按键六个槽位都支持留空，留空时插件不会自动回退到 `confirm`、`ui_accept` 等名字或任何键位。六个旧工程动作名只保留在示例场景和集成测试的显式配置里；升级后的业务场景需自行设置动作名或直接按键。

插件文件按职责分开：

```text
addons/menu_box/
├── icons/         所有脚本的编辑器图标
├── nodes/
│   ├── components/ 页面、条目、控制器、输入路由器、场景宿主
│   └── views/      条目展示器、通用视图、原生控件视图和自定义视图基类
├── refcounted/
│   ├── core/       状态、会话、上下文、动作结果、栈
│   └── views/      条目显示快照
├── resources/
│   ├── menu_scene_registrations/  场景子菜单登记资源
│   ├── layout_navigation_policies/ 自动布局导航策略
│   ├── linear_navigation_policies/ 线性导航策略
│   ├── grid_navigation_policies/   网格导航策略
│   ├── spatial_navigation_policies/ 空间导航策略
│   ├── navigation_policies/        导航策略基类
│   ├── menu_entry_styles/ 条目外观参数资源
│   ├── menu_skins/ 菜单皮肤资源与 presets/ 配色预设
│   ├── menu_sounds/ 提示音资源类型，不含音频文件
│   └── fonts/      Deltarune 预设使用的字体
├── templates/     新建脚本模板源码，按适用的基类名分目录
└── menu_box.gd    编辑器插件入口，负责补装模板
```

项目根目录另有 `script_templates/`，里面是本插件为当前项目准备好的两份模板副本，因此不启用插件也能在新建脚本时选用。复制插件到其他项目时只需要复制 `addons/menu_box/`，由启用插件完成安装。

## 2. 先理解这些对象

MenuBox 把“配置”“运行时数据”和“显示”分开。场景节点只提供初始配置，菜单运行后修改的是页面会话中的状态对象。

| 对象 | 负责什么 | 什么时候创建 |
| --- | --- | --- |
| `MenuEntry` | 在检查器里填写一个条目的初始 id、类型、值、标签和状态 | 场景编辑时 |
| `MenuEntryState` | 条目的运行时数据：值、是否可用、是否可见、能否聚焦、位置、自定义数据 | 页面创建会话时从 `MenuEntry` 转换 |
| `MenuState` | 一页的全部 `MenuEntryState` 和当前焦点 id | 随 `MenuSession` 创建 |
| `MenuPage` | 声明页面 id、条目、起始焦点、导航策略，并创建或复用会话 | 场景中的普通节点 |
| `MenuContext` | 保存页面工厂、动作处理器和共享服务 | `MenuController.setup()` 创建 |
| `MenuSession` | 对一页执行移动、聚焦、确认、取消，以及修改条目数据 | 压入页面时由 `MenuPage` 创建 |
| `MenuStack` | 保存会话栈。哪个会话在顶层，就由它接收输入和切换页面 | 控制器初始化时创建，整个菜单只有一个 |
| `MenuInputRouter` | 把输入事件换成移动、聚焦、确认、取消意图 | 场景节点 |
| `MenuPresenter` | 按条目状态创建和更新视图，显示焦点，处理条目上的鼠标操作 | 场景节点 |
| `MenuController` | 找到并连接页面、栈、路由器、展示器和场景宿主 | 场景节点，通常只有一个 |
| `MenuSceneHost` | 给打包场景、固定节点树或工厂生成的子菜单建立独立层，控制层级、暂停、隐藏和释放 | 只有使用多级子菜单时需要 |

一次确认的流程如下：

1. `MenuInputRouter` 收到确认输入（命中动作名或直接按键），生成 `MenuIntent.confirm()`，交给 `MenuStack.dispatch()`。
2. 栈把意图交给顶层 `MenuSession`。会话确认焦点条目，返回 `MenuResult.submitted(entry_id)`。
3. 栈按“当前页面 id + 条目 id”查找动作处理器；找不到时再按“条目 id”查找全局处理器。
4. 处理器返回新的 `MenuResult`。返回 `push`、`pop`、`replace` 等结果时，栈负责创建、压入或弹出会话；返回 `none` 时只保留处理器已经做的修改。
5. 栈发出对应信号，绑定它的 `MenuPresenter` 更新视图。页面切换时，新会话的视图才会出现。

`MenuEntryState.kind` 是给业务和视图工厂使用的普通 `StringName`，可以取 `button`、`toggle`、`slider` 或项目自己的类型。插件不会根据 `kind` 自动执行某个动作，动作始终由注册的处理器决定。

## 3. 最小可运行菜单

先做一个不依赖独立子场景的两页菜单。节点如下：

```text
Main（Control，挂 main_menu.gd，铺满视口）
├── Entries（VBoxContainer）
├── MenuInputRouter
├── MenuPresenter            view_container = Entries
└── MenuController           presenter = MenuPresenter
                             router = MenuInputRouter
                             initial_page_id = root
                             auto_setup = false
    └── Pages
        ├── RootPage         MenuPage，page_id = root
        │   ├── Settings     MenuEntry，entry_id = settings，label = 设置
        │   ├── Sound        MenuEntry，entry_id = sound，label = 音效
        │   │                kind = toggle，value = true，value_text = 开启
        │   └── Quit         MenuEntry，entry_id = quit，label = 退出
        └── SettingsPage     MenuPage，page_id = settings
            └── Back         MenuEntry，entry_id = back，label = 返回
```

检查器里要设置的内容：

- `MenuPresenter.view_container` 指向 `Entries`，展示器会把条目视图放在这个容器中。不要手动向容器里添加视图。
- `MenuInputRouter` 和 `MenuPresenter` 是控制器的兄弟节点，因此需要在 `MenuController` 上显式指定这两个引用。`auto_setup` 自动查找时只检查控制器自己的子节点。
- 每个 `MenuEntry.entry_id` 在所属页面内唯一，`MenuPage.page_id` 在控制器内唯一。
- `MenuEntry.label` 留空时，通用视图显示 `entry_id`。`value_text` 是数值或状态右侧的显示文字。
- `initial_focus_id` 留空时会选择第一个可聚焦条目。

业务脚本可以这样写：

```gdscript
extends Control

@onready var controller: MenuController = $MenuController


func _ready() -> void:
	if not controller.setup():
		return
	var context: MenuContext = controller.context
	context.register_page_action(&"root", &"settings", _on_open_settings)
	context.register_page_action(&"root", &"sound", _on_toggle_sound)
	context.register_page_action(&"root", &"quit", _on_quit)
	context.register_page_action(&"settings", &"back", _on_back)


func _on_open_settings(_context: MenuContext, _entry: MenuEntryState) -> MenuResult:
	return MenuResult.push(&"settings")


func _on_toggle_sound(_context: MenuContext, entry: MenuEntryState) -> MenuResult:
	var session: MenuSession = controller.stack.get_active_session()
	var next_enabled: bool = not bool(entry.value)
	entry.metadata[&"value_text"] = "开启" if next_enabled else "关闭"
	session.set_entry_value(entry.id, next_enabled)
	return MenuResult.none()


func _on_back(_context: MenuContext, _entry: MenuEntryState) -> MenuResult:
	return MenuResult.pop()


func _on_quit(_context: MenuContext, _entry: MenuEntryState) -> MenuResult:
	get_tree().quit()
	return MenuResult.none()
```

运行后，上下键移动焦点，`confirm` 打开设置或切换音效，`cancel` 在设置页返回根页。根页已经是最底层，按取消键不会退出游戏；根页的退出需要自己的条目和处理器。

`setup()` 可以重复调用，已经初始化时直接返回 `true`。`auto_setup = true` 时，控制器会在自己的 `_ready()` 里调用 `setup()`，早于父节点的 `_ready()`。需要先在业务脚本里补充页面或动作时，关闭 `auto_setup` 并在准备好的位置调用一次。控制器至少要有 `initial_page_id` 或业务代码主动 `push_page()`；只调用 `setup()` 不会替项目决定初始页面。

## 4. 页面、会话和条目状态

### 4.1 MenuEntry 与 MenuEntryState

`MenuEntry` 是可编辑的初始数据，`to_state()` 会把它转换为运行时对象：

| MenuEntry 属性 | 转换后的位置 | 说明 |
| --- | --- | --- |
| `entry_id` | `MenuEntryState.id` | 页面内唯一 |
| `kind` | `MenuEntryState.kind` | 业务类型；未填写时取 `button` |
| `value` | `MenuEntryState.value` | 任意类型，例如布尔、整数或枚举 |
| `label` | `metadata[&"label"]` | 非空时写入自定义数据 |
| `value_text` | `metadata[&"value_text"]` | 非空时写入自定义数据 |
| `is_enabled` | `MenuEntryState.is_enabled` | 是否允许确认 |
| `is_visible` | `MenuEntryState.is_visible` | 是否显示；隐藏条目不能获得焦点 |
| `can_focus` | `MenuEntryState.can_focus` | 关闭后不能用方向键或焦点操作选中 |
| `position` | `MenuEntryState.position` | 网格和空间导航使用的逻辑坐标 |
| `extra` | `MenuEntryState.metadata` | 非空字典合并进 metadata，键会转成 `StringName` |

运行时的 `MenuEntryState` 不会反向修改原 `MenuEntry`。场景里的 `MenuEntry` 只是新会话的模板；需要初始状态、重新开始等需求可以重建会话或自行重置状态。

`MenuEntryState` 的字段是 `id`、`kind`、`is_enabled`、`is_visible`、`can_focus`、`value`、`position`、`metadata: Dictionary[StringName, Variant]` 和 `view_scene: PackedScene`。通用视图读取 `metadata[&"label"]` 和 `metadata[&"value_text"]`，其余键可以自由使用。`view_scene` 用于给单个条目指定视图模板，见第 8 节。

### 4.2 获取会话和条目

动作处理器收到的 `entry` 已经是当前会话中的状态对象。也可以从当前会话按 id 查询：

```gdscript
var session: MenuSession = controller.stack.get_active_session()
if session == null:
	return
var volume: MenuEntryState = session.get_entry(&"volume")
if volume != null:
	print("当前值：", volume.value)
```

`get_focused_entry()` 返回当前焦点条目，没有焦点时为 `null`；`session.state.focus_id` 是同一信息的 id 形式。`session.state.find_entry(id)` 是底层查询，页面会话通常直接用 `session.get_entry(id)`。

`controller.stack.get_active_session()` 取栈顶会话。处理子菜单返回时，信号已经给出对应的子会话和父会话，优先使用信号参数，不要假设当前栈顶仍是某个固定值。

### 4.3 修改值和显示内容

`MenuSession` 提供一组设置方法，成功返回 `true`，条目不存在返回 `false`：

| 方法 | 效果 |
| --- | --- |
| `set_entry_value(id, value)` | 修改条目值并通知视图 |
| `set_entry_enabled(id, enabled)` | 启停条目；焦点失效时会自动修复 |
| `set_entry_visible(id, visible)` | 显示或隐藏条目；焦点失效时会自动修复 |
| `set_entry_focusable(id, focusable)` | 控制能否获得焦点；焦点失效时会自动修复 |
| `set_entry_position(id, position)` | 修改导航坐标；纯坐标变化不会重建所有条目 |
| `set_focus(id)` | 直接聚焦一个可聚焦条目。传入空 id 可清空焦点 |
| `refresh_focus()` | 当前焦点无效时按策略修复；已经有效则不动 |

给已有值重新赋相同的值不会发信号。只改 `metadata`、或者确实要把同值刷新一次，可以修改条目后调用 `session.upsert_entry(entry)`；它会将当前对象按 id 更新并通知展示器。值变化时，修改显示文字后再调用 `set_entry_value()` 即可：

```gdscript
func _on_volume(_context: MenuContext, entry: MenuEntryState) -> MenuResult:
	var session: MenuSession = controller.stack.get_active_session()
	var value: int = clampi(int(entry.value) + 10, 0, 100)
	entry.metadata[&"value_text"] = "%d%%" % value
	session.set_entry_value(entry.id, value)
	return MenuResult.none()
```

列表变化由以下方法处理：

- `session.upsert_entry(state)`：id 已存在时原位替换，不存在时追加到末尾。
- `session.remove_entry(id)`：移除条目；被移除的是焦点时会选择新的可用焦点。
- `session.replace_entries(entries)`：用一组新的 `MenuEntryState` 整体替换。参数必须是非空的 `Array[MenuEntryState]`，每个 id 非空且不重复，否则返回 `false` 且不改变原状态。
- `session.set_focus(&"")` 清空焦点，适用于暂时不提供任何项的页面。

动态创建条目时先准备完整状态，再插入会话：

```gdscript
func _on_add_extra(_context: MenuContext, _entry: MenuEntryState) -> MenuResult:
	var session: MenuSession = controller.stack.get_active_session()
	var existing_ids: Array[StringName] = session.state.get_entry_ids()
	var index: int = 1
	while existing_ids.has(StringName("extra_%d" % index)):
		index += 1
	var extra := MenuEntryState.new(StringName("extra_%d" % index), &"toggle", true)
	extra.metadata[&"label"] = "额外选项"
	extra.metadata[&"value_text"] = "开启"
	if session.upsert_entry(extra):
		session.set_focus(extra.id)
	return MenuResult.none()
```

`MenuState` 的底层方法也可以直接用，但直接修改 `state.entries` 或 `metadata` 不会发通知；通过会话方法和 `upsert_entry()` 才会让展示器、栈和业务监听者同步更新。

### 4.4 会话复用和 payload

`MenuPage.reuse_session` 设为 `true` 时，页面弹回后再次压入同名普通页面，`MenuPage.create_session()` 直接返回之前缓存的会话，所以焦点和值仍然保留。设为 `false` 时，每次创建全新的状态，原来的会话被替换。

页面初次创建新会话时会发出：

```gdscript
signal session_created(session: MenuSession, payload: Variant)
```

`payload` 是 `MenuResult.push(page_id, payload)` 或 `stack.push_page(page_id, payload)` 传入的值，由页面脚本决定如何使用。例如在页面节点的脚本里：

```gdscript
extends MenuPage


func _ready() -> void:
	session_created.connect(_on_session_created)


func _on_session_created(session: MenuSession, payload: Variant) -> void:
	if payload is Dictionary and payload.has("volume"):
		session.set_entry_value(&"volume", int(payload["volume"]))
```

插件只负责在会话创建后发出信号，不解释 payload，也不会自动写入条目。命中缓存会话时不会再发 `session_created`，新的 payload 会被忽略。每次打开都要重新应用初始化数据时，将该页的 `reuse_session` 设为 `false`。

`MenuPage.invalidate()` 丢弃当前缓存引用，不会从已有的 `MenuStack` 中移除会话；已经压入栈中的会话仍可继续使用。需要清空正在显示的菜单应操作栈。

## 5. 动作与 MenuResult

### 5.1 注册动作

控制器初始化后，所有页面共用 `controller.context`。动作处理器必须是可调用对象，接收两个参数，返回一个 `MenuResult`：

```gdscript
func _handler(context: MenuContext, entry: MenuEntryState) -> MenuResult:
	return MenuResult.none()
```

注册方式：

```gdscript
var context: MenuContext = controller.context
context.register_page_action(&"root", &"settings", _on_open_settings)
context.register_action(&"resume", _on_resume)
```

- `register_page_action(page_id, entry_id, handler)` 只处理指定页面里的指定条目。
- `register_action(action_id, handler)` 是全局动作，参数 `action_id` 按条目 id 匹配。回退顺序是页面专属动作 → 全局动作。因此一个全局 `back` 可以供多页的同名条目使用。
- 同一个键再次注册会覆盖旧处理器并返回 `true`；空 id 或无效 Callable 返回 `false`。
- `unregister_page_action(page_id, entry_id)`、`unregister_action(action_id)` 返回是否确实移除了已注册项。`has_*` 可查询。
- 没有“按条目 kind 注册动作”的接口。要让多种条目共用一套逻辑，在处理器内根据 `entry.kind`、`entry.id` 或 `entry.metadata` 判断即可。

```gdscript
func _on_shared_action(_context: MenuContext, entry: MenuEntryState) -> MenuResult:
	match entry.kind:
		&"toggle":
			return _toggle(entry)
		&"cycle":
			return _next_option(entry)
		_:
			return MenuResult.none()
```

`MenuContext` 还可以存放共享对象，适合音频总线、设置对象或回调集合：

```gdscript
context.set_service(&"audio", audio_service)
var audio: Variant = context.get_service(&"audio")
```

### 5.2 处理器返回什么

`MenuResult` 是纯数据对象，使用静态工厂创建：

| 工厂 | 含义 | 栈的后续动作 |
| --- | --- | --- |
| `MenuResult.none()` | 动作已完成，没有逻辑变化 | 保留当前会话 |
| `MenuResult.push(page_id, payload = null)` | 打开指定页面或场景子菜单 | 创建会话后压栈；失败时拒绝 |
| `MenuResult.replace(page_id, payload = null)` | 用新页面替换当前页面 | 替换栈顶；不保留原页面 |
| `MenuResult.pop(return_value = null)` | 正常结束当前页面 | 当前是子页时弹出并发出返回信号 |
| `MenuResult.cancel_requested(return_value = null)` | 取消当前页面 | 当前是子页时弹出，返回信号的 `cancelled` 为 `true` |
| `MenuResult.rejected(entry_id, reason)` | 表示动作不能执行及原因 | 发出 `action_rejected`，不切页 |
| `MenuResult.focus_moved(from_id, to_id)` | 指示焦点已经移动 | 主要供会话内部产生结果 |
| `MenuResult.submitted(entry_id)` | 指示条目已通过确认检查 | 主要供会话内部派发 |

业务处理器通常只返回 `none`、`push`、`replace`、`pop`、`cancel_requested`，或自己的拒绝结果。`focus_moved` 与 `submitted` 是会话交给栈继续处理的结果类型。

一次动作只能返回一个结果。做保存、改值等业务工作之后返回 `none`；要打开下一页就返回 `push`，不要在处理函数里再调用 `stack.push_page()`。动作处理器执行期间栈处于处理状态，再派发意图或直接修改栈会得到 `BUSY`，所以切换页面统一交给返回值。

```gdscript
func _on_open_settings(_context: MenuContext, _entry: MenuEntryState) -> MenuResult:
	return MenuResult.push(&"settings", {"from": &"root"})


func _on_open_confirm(_context: MenuContext, _entry: MenuEntryState) -> MenuResult:
	return MenuResult.replace(&"confirm", {"danger": true})
```

`push` 或 `replace` 的目标必须已在控制器注册。场景式子菜单还需先由 `MenuSceneHost` 成功登记并创建场景；场景无效时压入失败，原页面保留，详见第 10 节。`replace` 不会为被替换掉的页面发出 `submenu_returned`。若希望子页面返回值，使用 `push`。

### 5.3 pop、取消键和返回值

`pop(value)` 和 `cancel_requested(value)` 都会弹出一个非根会话，但返回信号的 `cancelled` 不同：

- `MenuResult.pop(data)` → `cancelled = false`，`return_value = data`。
- `MenuResult.cancel_requested(data)` → `cancelled = true`，`return_value = data`。
- 按 `cancel` 输入动作时，会话直接生成不带返回值的取消结果。有父页时会弹出，`cancelled = true`，`return_value = null`，不需要为取消键注册处理器。
- 根页没有父级，取消结果不会改变栈。想从根页退出或去标题页，需要自己的处理器。
- `return_value` 可以是任意 Variant，通常用 Dictionary、数组或自定义 RefCounted；不要依赖它被深拷贝。

父级界面统一从共享栈接收返回：

```gdscript
controller.stack.submenu_returned.connect(_on_submenu_returned)


func _on_submenu_returned(
	child_page_id: StringName,
	child_session: MenuSession,
	parent_session: MenuSession,
	return_value: Variant,
	cancelled: bool,
) -> void:
	if child_page_id != &"settings":
		return
	if cancelled:
		return
	if return_value is Dictionary:
		apply_settings(return_value)
```

不管被弹出的是普通 `MenuPage` 还是独立场景子菜单，只要有父会话，这个信号都会发出。信号在弹出后发出，此时父会话已经重新成为活动会话。普通返回和显式取消都会发出；要用 `cancelled` 区分。

### 5.4 栈的信号和直接操作

控制器不另外复制栈的信号。需要监听状态时连接 `controller.stack`：

| MenuStack 信号 | 何时发出 |
| --- | --- |
| `changed()` | 当前会话的通用状态变化，或栈活动状态发生变化 |
| `active_session_changed(previous_session, current_session)` | 压栈、弹栈、替换或清空导致顶层会话改变 |
| `focus_changed(previous_id, current_id)` | 栈顶会话的焦点 id 改变 |
| `action_rejected(entry_id, reason)` | 确认了不可用条目、没有处理器、处理器返回值无效、页面不存在等 |
| `submenu_returned(child_page_id, child_session, parent_session, return_value, cancelled)` | 子页通过 `pop` 或 `cancel_requested` 返回 |

`MenuPresenter` 已经监听这些信号维护视图。额外监听时，保存刷新类工作通常连接 `changed` 或 `active_session_changed`；做错误反馈时连接 `action_rejected`。`stack.dispatch(MenuIntent.confirm())` 返回本次操作的结果，会给出 `REJECTED`、`SUBMITTED` 等具体类型；输入路由器只负责把意图送进栈，不把这个结果作为自身返回值。

`MenuStack` 也提供直接管理方法：`push_session`、`push_page`、`replace_session`、`replace_page`、`pop`、`clear`、`get_active_session`、`get_depth`、`is_empty`、`get_sessions`。业务动作中的切页应返回 `MenuResult`；直接操作栈适合菜单外部流程，例如关闭暂停菜单、从关卡脚本打开背包。直接 `pop()` 会以空返回值正常返回；`clear()` 不会逐个发出 `submenu_returned`。

`stack.get_sessions()` 返回从栈底到栈顶的新数组。`get_depth()` 是会话数量，空栈时 `get_active_session()` 为 `null`。

## 6. 输入、焦点与鼠标

### 6.1 路由器

`MenuInputRouter` 放在场景树中并赋给 `controller.router`。`setup()` 会把新栈赋给路由器，之后它通常只在需要控制菜单时访问 `stack`。

| 属性或方法 | 说明 |
| --- | --- |
| `enabled` | 总开关；设为 `false` 后所有内置入口直接返回 `false` |
| `mouse_input_enabled` | 鼠标入口开关；设为 `false` 时不影响键盘、手柄和程序调用 `route_intent` |
| `confirm_action` / `cancel_action` | 确认、取消的 InputMap 动作名；空 `&""` 表示不绑定 |
| `move_up_action` 等四项 | 四个移动方向的 InputMap 动作名；空 `&""` 表示不绑定 |
| `confirm_key` / `cancel_key` | 确认、取消的逻辑键码；`KEY_NONE` 表示不绑定 |
| `move_up_key` 等四项 | 四个移动方向的逻辑键码；`KEY_NONE` 表示不绑定 |
| `route_event(event)` | 把按下的动作名或直接按键转为意图；释放、回显或不匹配时为 `false` |
| `route_intent(intent)` | 发出 `intent_generated` 并在有栈时派发该意图 |
| `focus_entry(id)` / `activate_entry(id)` | 生成聚焦或激活意图；鼠标关闭时返回 `false` |
| `intent_generated(intent)` | 处理一个意图前发出的信号，可用于调试或业务自定义反馈 |

`route_event()` 和 `route_intent()` 的 `true` 表示“已经生成并处理了这个入口事件”，不表示目标条目存在或业务动作成功。例如没有绑定时发送 `push_page` 失败，或在没有栈时调用 `route_intent()`，仍可能得到 `true`。要检查业务结果，直接调用 `stack.dispatch(intent)` 并检查返回的 `MenuResult`；要接收所有拒绝反馈，监听 `stack.action_rejected`。

路由器在自己的 `_unhandled_input()` 中处理输入。普通键盘事件在菜单场景没有其他 Control 消费时能到达；如果某个没有鼠标穿透的 Control 抢先处理了按键，菜单不会收到。做自定义快捷键时要避免重复处理同一个事件。

### 6.2 只用键盘或手柄

在检查器关闭 `mouse_input_enabled`，或在运行时修改：

```gdscript
func _ready() -> void:
	controller.setup()
	controller.router.mouse_input_enabled = false


func _on_controller_opened() -> void:
	controller.router.mouse_input_enabled = false


func _on_controller_closed() -> void:
	controller.router.mouse_input_enabled = true
```

关闭后，条目视图的 `mouse_entered` 和左键处理都被忽略，`focus_entry()`、`activate_entry()` 也返回 `false`。当前焦点、条目值以及已经生成的键盘或手柄意图不受影响。重新设为 `true` 即可恢复，不需要重绑展示器或重新初始化。共享同一个路由器的场景子菜单也同时受此开关控制。不要把总开关 `enabled` 当作鼠标开关，否则键盘也会停止。

### 6.3 聚焦、确认和自动修复

移动方向必须是长度为一的四方向之一，例如 `Vector2i.UP`。横向线性导航会忽略上下方向，网格和空间导航由自己的策略判断。确认时：

- 没有焦点 → 拒绝原因 `NO_FOCUS`。
- 条目不存在 → `ENTRY_NOT_FOUND`。
- 条目隐藏 → `ENTRY_HIDDEN`。
- 条目不可聚焦 → `ENTRY_NOT_FOCUSABLE`。
- 条目禁用 → `ENTRY_DISABLED`。

禁用条目不参与导航。将策略资源的 `can_focus_disabled` 设为 `true` 时，禁用但仍可聚焦的条目能被选中，确认时会返回 `ENTRY_DISABLED`。这可以用来展示“条件未满足”的选项；正常跳过的不可用条目则直接用 `is_visible = false` 隐藏，或在需要保留可见性时把 `can_focus = false`。

条目的使能、可见性、可聚焦性、焦点或列表发生变化时，会话会自动修复焦点。若当前焦点仍有效则保持；失效时导航策略从原位置寻找下一个可用条目。`session.set_focus()` 只接受当前可聚焦的条目，空 id 表示清空焦点；`session.refresh_focus()` 只在焦点已经失效时才自动查找。

鼠标悬停和左键提交同样经过 `MenuSession` 的聚焦和确认检查，因此禁用条目被点击时会形成 `ENTRY_DISABLED` 反馈，而不是绕过状态直接调用动作。内置提示音已由各条目视图按 [8.12 的规则](#812-原生控件富文本与提示音)播放，业务层无需重复处理。若要附加抖动或闪色等自定义反馈，可监听 `MenuPresenter.feedback_requested`：

```gdscript
controller.presenter.feedback_requested.connect(_on_menu_feedback)


func _on_menu_feedback(_entry_id: StringName, reason: MenuResult.RejectionReason) -> void:
	if reason == MenuResult.RejectionReason.ENTRY_DISABLED:
		$NoticePanel.modulate = Color(1.0, 0.6, 0.6)
```

### 6.4 动作名与直接按键

每个逻辑动作有两个独立的导出槽位：`*_action` 接收 InputMap 动作名，`*_key` 接收逻辑键码。不建立输入映射时，可在检查器或代码里直接填写按键。例如把移动设为 WASD，确认和取消设为回车、Esc：

```gdscript
func _ready() -> void:
	if not controller.setup():
		return
	controller.router.move_up_key = KEY_W
	controller.router.move_down_key = KEY_S
	controller.router.move_left_key = KEY_A
	controller.router.move_right_key = KEY_D
	controller.router.confirm_key = KEY_ENTER
	controller.router.cancel_key = KEY_ESCAPE
```

直接按键只处理键盘事件：要求 `pressed` 为 `true`、`echo` 为 `false`，并精确比较事件的逻辑 `keycode`，不读取 `physical_keycode`，也不检查 Ctrl、Shift、Alt 或 Meta。因此 Shift+A 仍按 A 的逻辑键码处理；不能靠这个槽位区分小写 a、Shift+A 或组合键，也不会按物理键位适配其他键盘布局。手柄方向轴和按钮、触屏或复杂组合键请先映射为工程动作，或由自己的代码调用 `route_intent()`。

六个 `*_action` 属性仍可把逻辑动作接到项目已有的 InputMap 动作：

```gdscript
controller.router.confirm_action = &"ui_accept"
controller.router.cancel_action = &"ui_cancel"
controller.router.move_up_action = &"ui_up"
controller.router.move_down_action = &"ui_down"
controller.router.move_left_action = &"ui_left"
controller.router.move_right_action = &"ui_right"
```

两种槽位可同时填写，也可以只填其中一种。例如下面的路由器既接收工程里的 `ui_accept`，也直接接收回车键：

```gdscript
controller.router.confirm_action = &"ui_accept"
controller.router.confirm_key = KEY_ENTER
```

动作名只有在非空、已经注册到 InputMap 且事件被该动作接受时才命中；未注册或后来被移除的名字会被跳过，不报错。动作名槽位接收 `InputEventAction` 以及映射到该动作的键、手柄事件，具体由 InputMap 决定。直接按键槽位不查询 InputMap，也不会响应 `InputEventAction`。空的动作名或 `KEY_NONE` 表示关闭该槽位，不会回退到工程里的同名动作或任何预设键。

多个槽位同时命中一个事件时，仍只发出一个意图。选择顺序固定为确认、取消、上移、下移、左移、右移，与槽位是动作名还是直接按键无关。例如 `confirm_key` 与 `cancel_action` 都接受同一个事件时只会确认。`enabled = false` 会统一拦截动作名、直接按键和指针入口；`mouse_input_enabled = false` 只关闭指针入口，不影响前两种。把六个键盘槽位全部清空，鼠标悬停、点击及 `focus_entry()` / `activate_entry()` 仍可照常工作。

槽位可以在运行时改绑或清空，新配置从下一事件起生效，无需重建路由器或菜单，也不会改动 InputMap。若手柄左摇杆只改了某个轴的死区，仍需把对应轴事件映射到所选工程动作。以下程序入口与内置输入走同一个路由器和菜单栈，适合长按、组合键或触屏：

```gdscript
controller.router.route_intent(MenuIntent.move(Vector2i.UP))
controller.router.route_intent(MenuIntent.confirm())
controller.router.route_intent(MenuIntent.cancel())
controller.router.route_intent(MenuIntent.focus(&"settings"))
controller.router.route_intent(MenuIntent.activate(&"settings"))
```

## 7. 导航策略

`MenuPage.navigation_policy` 决定上下左右怎样选择条目。留空时页面会话使用 `LayoutNavigationPolicy`，它会读取展示器中的实际控件布局。策略资源可以在检查器创建，也可以由代码赋值；在页面创建会话前设置最直接。运行中的 `session.policy` 也是公开属性，修改它会立即影响该会话后续移动。多个页面共用同一份资源时，改动也会同时生效。

### 7.1 LayoutNavigationPolicy（自动布局）

页面没有显式指定策略时使用它。`MenuPresenter` 把各条目控件的矩形写入 `MenuEntryState.view_rect`，策略据此响应对应方向：

- 横向排布时，左、右键寻找相邻项；纵向排布时，上、下键寻找相邻项。`GridContainer` 按实际行列移动，末行不满也能正确走到同一列或同一行，不会沿条目编号斜跳。
- 两个条目在移动的交叉轴上有重叠关系时，视为同行或同列：横向移动比较纵向中心，纵向移动比较横向中心。允许高度或宽度不同的控件对齐，不只是等尺寸按钮。
- 跳过已禁用、隐藏或不可聚焦的条目，继续沿当前方向寻找。把继承自 `NavigationPolicy` 的 `can_focus_disabled` 设为 `true` 后可以选中禁用项，但隐藏或不可聚焦的条目仍会跳过。
- 将 `wrap_navigation` 设为 `true` 时，方向前方没有候选可以从同一行或同一列的另一端继续查找；可以从同一行或同一列的另一端继续查找，扫描仍然跳过不可用条目；包括起点在内一圈都没有其他可选条目时停在原地，不会把焦点移回自己。设为 `false` 后到达边界即停止。
- 鼠标悬停和左键仍直接作用于指针所在的条目，不走方向扫描；键盘和手柄才按上述规则移动。

尚未展示的会话没有有效的视图矩形，此时退回到按条目顺序的纵向导航：上、下移动，左、右不移动，同样支持跳过不可用条目和可选的越界回绕。这是为了兼容创建后尚未显示时的焦点修复。`LinearNavigationPolicy`、`GridNavigationPolicy` 和 `SpatialNavigationPolicy` 不会切换到这套自动布局规则。

### 7.2 LinearNavigationPolicy

单列或单行菜单用它：

- `layout_axis = LayoutAxis.VERTICAL`：只响应上、下；向上是向前（索引减），向下是向后（索引加）。
- `layout_axis = LayoutAxis.HORIZONTAL`：只响应左、右；向左是向前（索引减），向右是向后（索引加）。
- `wrap_navigation = true` 时到两端后绕到另一端，`false` 时在边界停下。
- 继承自 `NavigationPolicy` 的 `can_focus_disabled` 控制是否允许聚焦禁用但仍可聚焦的条目。

顺序按照页面收集到的条目顺序，不由屏幕坐标决定。横排菜单记得把 `layout_axis` 改为 `HORIZONTAL`，否则左右键不起作用。

### 7.3 GridNavigationPolicy

用于按逻辑坐标组织的菜单。为每个 `MenuEntry` 填 `position`，例如三列两行时使用 `Vector2(0, 0)`、`Vector2(1, 0)`、`Vector2(2, 0)`，第二行 y 为 1。已展示且有有效 `view_rect` 的会话优先按上一节的实际控件矩形移动；下面的坐标规则用于没有有效矩形的数据或自定义场景。

- 水平移动只在 y 坐标差不超过 `alignment_tolerance`的条目里找；容差由 `alignment_tolerance` 配置。
- 竖直移动只在 x 坐标差不超过容差的范围里找。
- 优先选沿按键方向距离最近（正向距离最小）的可聚焦条目。
- `wrap_navigation = true` 时，如果该方向没有正向候选，会在同一行或同一列里取反向最远的位置，形成绕回；`false` 时不绕回。回绕仍会跳过禁用项，没有其他可用条目时停在当前项，不会把焦点移回自己。
- 同一格子或与源坐标完全等距的候选不会被选中；重合格子的行为不应作为布局依赖。

### 7.4 SpatialNavigationPolicy

条目位置不规则时用它。它按“方向锥”和横向偏差评分，不要求严格的行列。

- 候选必须位于方向的前方：位置差在方向上的点积大于 0。
- `cone_slope` 控制方向锥的宽窄：每前进 1 个单位，横向最多偏 `cone_slope` 个单位。设为 `1.0` 时两者相等；设为 `0.0` 时只接受在同一条轴线上完全对齐的候选。不能把斜后方按钮选中。
- `cross_penalty` 是横向偏差的惩罚系数，数值越大越偏好正对按键方向的条目。评分是前进距离加上横向偏差乘该系数，取最小分。
- 没有正向候选时返回 `null`，不绕回。同分时保留页面顺序中较早的条目。

### 7.5 自定义导航策略

继承 `NavigationPolicy`，重写 `find_candidate(p_state, p_from_entry, p_direction)`，返回要聚焦的 `MenuEntryState` 或 `null`。基类已提供方向校验 `is_valid_direction()`、可聚焦性检查 `can_focus_entry()` 和整体检查 `is_valid_move()`。

在编辑器的新建脚本对话框中勾选「使用模板」并选择「自定义导航策略」，可以生成下面的入口。模板只包含这个函数的初始实现 `return null`，适合先让脚本通过解析，再按自己的布局规则补全：

```gdscript
func find_candidate(
	p_state: MenuState,
	p_from_entry: MenuEntryState,
	p_direction: Vector2i,
) -> MenuEntryState:
	return null
```

下面是一个按条目顺序移动、只接受左右方向并自动绕回的自定义策略示例：

```gdscript
@tool
class_name WrapHorizontalPolicy
extends NavigationPolicy


func find_candidate(
	p_state: MenuState,
	p_from_entry: MenuEntryState,
	p_direction: Vector2i,
) -> MenuEntryState:
	if not is_valid_move(p_state, p_from_entry, p_direction):
		return null
	if p_direction.y != 0:
		return null
	var entries: Array[MenuEntryState] = p_state.entries
	var count: int = entries.size()
	var index: int = entries.find(p_from_entry)
	if index < 0 or count == 0:
		return null
	for step: int in range(1, count):
		var candidate: MenuEntryState = entries[posmod(index + p_direction.x * step, count)]
		if can_focus_entry(p_state, candidate):
			return candidate
	return null
```

保存为 `.gd` 后在检查器创建对应的策略资源，赋给 `MenuPage.navigation_policy` 即可。

## 8. 条目外观与自定义视图

条目长什么样，和它值多少、能不能选中是两件事。`MenuSession` 保存数据与焦点，视图只负责把拿到的数据画出来。所以纯文字菜单、换色、换字体、给某个条目换成特殊卡片，都可以不动菜单逻辑。

先按想改的范围选入口：

| 想做的事 | 使用的入口 | 要写脚本吗 |
| --- | --- | --- |
| 给内置条目换底色、字色、字号、间距、焦点标记 | `MenuPresenter.skin` 指向一个 `MenuSkin` | 不用，检查器里配置即可 |
| 所有条目只显示文字，焦点经过时文字变色 | 内置 Deltarune 预设，或自建一份纯文字样式 | 不用 |
| 条目标题或值显示粗体、颜色、内嵌图标等富文本 | `MenuEntryViewDefault.display_mode` 切到 `RICH_TEXT` | 不用 |
| 在菜单里直接操作开关、下拉框、滑条、数值框或文本框 | `MenuEntryViewNative`，用条目的 `kind` 选择控件 | 不用，需要自定义范围或选项时传入参数 |
| 确认、取消或被禁用条目的确认有提示音 | 给命中的 `MenuEntryStyle.sound` 分配 `MenuSound` | 不用 |
| 某一条或某一类条目改成卡片、图标、徽章等不同布局 | 给 `MenuEntry.view_scene` 指定场景，或设置 `entry_view_factory` | 写条目视图脚本 |
| 页面里所有条目都用同一种自制控件 | `MenuPresenter.entry_view_scene` | 写条目视图脚本 |
| 每一条都手动摆节点，做成完全不同的控件 | 直接把控件放在 `view_container` 下，由展示器接管 | 按需 |

`MenuSkin`、`MenuEntryStyle` 只作用于实现了对应方法的视图。内置 `MenuEntryViewDefault` 和继承 `MenuEntryView` 的视图天然支持；只继承普通 `Control` 的视图不会自动换肤，需要自己读取样式或完全自行绘制。


### 8.1 MenuEntryStyle：内置视图的一组外观参数

`MenuEntryStyle` 是资源，可以存成 `.tres`，也可以直接用代码创建。它不影响条目值、动作和焦点规则。资源本身不套用蓝色或 Deltarune 配色：用自定义 `MenuEntryStyle` 时，请按想要的效果填写尺寸、颜色、字号和各状态面板。没有匹配到皮肤样式时，内置通用视图保留自己的中性灰外观。

**尺寸与排版**

| 字段 | 作用 |
| --- | --- |
| `minimum_size` | 条目的最小尺寸；设为 `Vector2.ZERO` 表示不额外设下限 |
| `padding_left` / `padding_right` | 左右内边距 |
| `padding_top` / `padding_bottom` | 上下内边距 |
| `content_separation` | 焦点标记、标题和值之间的间距 |
| `name_alignment` / `value_alignment` | 标题和值文本的水平对齐；需要靠右的值时显式设为 `HORIZONTAL_ALIGNMENT_RIGHT` |

**显示哪些东西**

| 字段 | 作用 |
| --- | --- |
| `show_panel` | 设为 `true` 才绘制底板；设为 `false` 时普通、聚焦、禁用三种底板都不画，只剩文字和标记 |
| `show_value` | 设为 `true` 才在右侧显示值文本；设为 `false` 时即使条目有值文本也保留标题布局、不显示值标签 |
| `focus_marker` | 聚焦时左侧的标记文字；设为空字符串就不创建标记占位，标题从内容区左侧开始 |
| `focus_icon` | 聚焦时左侧的图标，可传单张 `Texture2D` 或 `AtlasTexture`。设置后不再绘制 `focus_marker` 的文字 |
| `focus_icon_size` | 焦点图标的显示尺寸，两个分量都要设为大于零。宽高比保持不变并居中，不修改原资源 |
| `marker_min_width` | 标记占位宽度；不显示文字标记时一并设为 `0.0`，标题可以从最左边开始 |

关闭底板并不会自动隐藏数值或左侧标记。想要“只有标题，没有其他东西”，需要同时配置 `show_panel = false`、`show_value = false`、`focus_marker = ""`。内置的 Deltarune 预设已经把这些配好，并把标记占位宽度设为零、标题和值居中。

`focus_icon` 适合用菱形、星形或图集中的一格标记当前角色。图标设好后，`focus_marker` 的文字不再显示，焦点标记的宽度由 `focus_icon_size` 决定；未聚焦时图标透明但仍占位，所以焦点移动不会让标题左右跳动。只有内置 `MenuEntryViewDefault` 和 `MenuEntryViewNative` 会直接使用它，自定义条目视图需要自行读取样式里的这两个字段。`marker_min_width` 和 `marker_font` 只作用于文字标记，有图标时无需再改它们。

```gdscript
style.focus_icon = preload("res://ui/diamond_focus.svg")
style.focus_icon_size = Vector2(28.0, 28.0)
```

**字体**

`name_font`、`value_font`、`marker_font` 分别设置标题、值、标记的字体。留为 `null` 时移除字体覆盖，使用标签从外层继承的字体；设置了样式时，正的 `name_font_size`、`value_font_size`、`marker_font_size` 会写入字号覆盖项，`0` 则移除覆盖并继承外层主题字号。纯文本控件与富文本普通文字都遵守这一规则。

**文字颜色**

| 部分 | 正常 | 聚焦 | 禁用 |
| --- | --- | --- | --- |
| 标题 | `name_color` | `name_focused_color` | `name_disabled_color` |
| 值文本 | `value_color` | `value_focused_color` | `value_disabled_color` |
| 焦点标记 | `marker_color` | 同左 | `marker_disabled_color` |

禁用颜色优先于聚焦颜色。即使页面策略允许禁用条目获得焦点，它仍然按禁用那一列显示。新建 `MenuEntryStyle` 后请显式设置这些颜色；未赋给视图使用的样式对象不参与绘制。

**面板**

- `normal_panel`：通常状态的底板。
- `focused_panel`：获得焦点时的底板。
- `disabled_panel`：禁用时的底板。

三者都是 `StyleBox`，最常用的是 `StyleBoxFlat`，可以设置背景、边框、圆角和描边。先把 `show_panel` 设为 `true`，再为需要的状态赋面板。某个状态的面板留空时，该状态继续使用内置的中性灰后备面板（普通是深灰底板，焦点是浅灰描边，禁用是暗灰底板）。底板自带的边距和 `padding_*` 是两回事，安排条目空间时优先调后者。

`MenuEntryStyle.new()` 不复制任何内置预设；需要一组随时可用的配色时，可直接加载 `resources/menu_skins/deltarune.tres` 或 `blue.tres`，或复制其中的样式资源再调整。旧版蓝色外观保存在 `blue.tres`：蓝色底板、近白和浅蓝文字、金色焦点标记。它没有绑定声音，向新样式加回声音不会影响它。

### 8.2 MenuSkin：按条目选用不同的 MenuEntryStyle

`MenuSkin` 把若干 `MenuEntryStyle` 组织起来，查找顺序固定为：

1. `id_styles`：按条目 id 精确匹配；
2. `kind_styles`：按条目的 `kind` 匹配；
3. `default_style`：前面的都找不到时使用；
4. 如果连 `default_style` 也为空，就把 `null` 传给视图，通用视图使用自身的中性灰后备外观。

某个 id 没有登记样式时并不会停在那里，而是继续按 kind、`default_style` 往下找。通常只需要写一份通用回退样式，再给少数条目单独配置。

在检查器里操作：

1. 选中带 `MenuPresenter` 的节点。
2. 新建 `MenuSkin` 资源，或加载现成的 `.tres`，赋给 `Skin`。
3. 在 `Default Style` 放一份通用 `MenuEntryStyle`。
4. 需要时在 `Kind Styles` 里添加 `button`、`toggle` 等键，在 `Id Styles` 里添加 `start`、`delete_save` 等键，值都指向样式资源。

`id_styles` 只比较条目 id，不区分页面。两个页面的条目都叫 `back` 时会命中同一项；这是共享配置，不是按页面分别保存的样式表。

运行时代码也可以直接配置：

```gdscript
var skin: MenuSkin = MenuSkin.new()

var plain: MenuEntryStyle = MenuEntryStyle.new()
plain.minimum_size = Vector2(340.0, 44.0)
plain.show_panel = false
plain.show_value = false
plain.focus_marker = ""
plain.marker_min_width = 0.0
plain.name_color = Color("#b8c0d0")
plain.name_focused_color = Color("#fff2b3")
plain.name_disabled_color = Color("#5e6678")
skin.default_style = plain

var danger: MenuEntryStyle = MenuEntryStyle.new()
danger.focus_marker = "!"
danger.name_color = Color("#ff9b9b")
danger.name_focused_color = Color("#ffd166")
skin.kind_styles[&"danger"] = danger

skin.id_styles[&"quit"] = danger
controller.presenter.skin = skin
controller.presenter.refresh()
```

如果 `controller.setup()` 已经执行过，改完 `presenter.skin` 一定要调用 `presenter.refresh()`。只改 `MenuEntryStyle` 的字段也一样：样式资源被读取后并不会猜到你修改了它，重新 `refresh()` 才会把最新字段写入现有条目视图。刷新视图不会清掉条目值、会话或焦点。

想让多份样式共用大部分配置时，不必每份都从零填。`duplicate()` 可以复制资源，再修改差异字段。直接修改一个共享资源会同时影响所有引用它的展示器。


### 8.3 Deltarune 与旧版蓝色预设

插件自带 `addons/menu_box/resources/menu_skins/deltarune.tres`。它把条目做成白色普通项、黄色焦点项和暗灰色禁用项，隐藏面板、右侧值和焦点标记，只留下居中的标题。预设使用 `resources/fonts/determination_mono.otf` 字体，字号为 32，最小尺寸为 `100 × 56`。

最省事的用法是把这份资源直接赋给展示器的 `skin`。检查器里拖入即可；代码里设置后记得刷新：

```gdscript
const DELTARUNE_SKIN: MenuSkin = preload(
	"res://addons/menu_box/resources/menu_skins/deltarune.tres"
)


func _use_deltarune_skin() -> void:
	controller.presenter.skin = DELTARUNE_SKIN
	controller.presenter.refresh()
```

这份预设只有一个 `default_style`。需要按条目 id 或类型突出某一项时，可以在副本上添加 `id_styles` 或 `kind_styles`，让未匹配的条目继续回退到 `default_style`。想换成自己的普通和焦点文字颜色，也可以新建一个 `MenuEntryStyle`，按 8.1 节的字段配置后放进自己的 `MenuSkin.default_style`；或者复制内置资源到项目目录后修改。注意“纯文本外观”仍然由 `MenuSkin` 控制，它不是独立的展示器，也不会关闭鼠标或改变导航策略。

`addons/menu_box/resources/menu_skins/blue.tres` 则保留旧版外观：蓝色焦点面板、近白的普通文字和金色焦点标记。它适合继续沿用已经调好的配色，或作为自定义 `MenuEntryStyle` 的起点。它和 Deltarune 预设都只改变外观；内嵌的原尺寸图标与焦点标记是不同字段，焦点标记仍优先使用 `focus_icon`。

如果只想让某几项变成纯文字，而其他项保留原来的底板，可以在同一个 `MenuSkin` 里把 `default_style` 设为普通条目样式，再把这些条目的 id 或 kind 放进 `id_styles` / `kind_styles`，值指向一份关闭面板的样式。


### 8.4 在代码里做出自己的面板样式

`MenuEntryStyle` 的普通、聚焦、禁用面板可以直接创建 `StyleBoxFlat`。下面给出一套完整的自定义样式，并把它设为展示器的皮肤：

```gdscript
func _install_custom_skin() -> void:
	var style: MenuEntryStyle = MenuEntryStyle.new()
	style.minimum_size = Vector2(360.0, 58.0)
	style.padding_left = 12
	style.padding_right = 20
	style.padding_top = 8
	style.padding_bottom = 8
	style.content_separation = 10
	style.focus_marker = ">"
	style.marker_min_width = 22.0
	style.name_font_size = 24
	style.value_font_size = 20
	style.name_color = Color("#d6def4")
	style.name_focused_color = Color("#84f2d0")
	style.name_disabled_color = Color("#59657d")
	style.value_color = Color("#99a8c8")
	style.value_focused_color = Color("#84f2d0")
	style.value_disabled_color = Color("#4f5b72")
	style.marker_color = Color("#84f2d0")
	style.marker_disabled_color = Color("#4f5b72")

	var normal_panel: StyleBoxFlat = StyleBoxFlat.new()
	normal_panel.bg_color = Color("#151b2a")
	normal_panel.border_color = Color("#303a55")
	normal_panel.set_border_width_all(1)
	normal_panel.set_corner_radius_all(2)
	style.normal_panel = normal_panel

	var focused_panel: StyleBoxFlat = StyleBoxFlat.new()
	focused_panel.bg_color = Color("#1e3a42")
	focused_panel.border_color = Color("#84f2d0")
	focused_panel.set_border_width_all(2)
	focused_panel.set_corner_radius_all(2)
	style.focused_panel = focused_panel

	var disabled_panel: StyleBoxFlat = StyleBoxFlat.new()
	disabled_panel.bg_color = Color("#10141d")
	disabled_panel.border_color = Color("#252c3c")
	disabled_panel.set_border_width_all(1)
	disabled_panel.set_corner_radius_all(2)
	style.disabled_panel = disabled_panel

	var skin: MenuSkin = MenuSkin.new()
	skin.default_style = style
	controller.presenter.skin = skin
	controller.presenter.refresh()
```

面板样式和文字样式相互独立。可以只换底板保留原来的文字，也可以只改字色保留原来的底板。保存成 `.tres` 后，同一份样式能在检查器里预览和复用，不需要每次运行都重新拼一遍。


### 8.5 给某个条目换一种视图场景

改颜色和文字还不够时，可以给条目换一个全新的场景。`MenuEntry.view_scene` 是 `PackedScene`，在检查器中把自制视图场景拖进去即可。页面创建会话时，`MenuEntry.to_state()` 会把这个引用复制到 `MenuEntryState.view_scene`，之后展示器会用该场景实例化这个条目的视图。

展示器新建视图时的顺序是：

1. 容器里与条目 id 匹配的预放视图（8.9）；
2. 条目自己的 `view_scene`；
3. `MenuPresenter.entry_view_factory` 返回的 `Control`；
4. `MenuPresenter.entry_view_scene` 指定的全局场景；
5. 内置通用视图 `MenuEntryViewDefault`。

`entry_view_factory` 是普通 `Callable`，不是导出字段，适合根据 `kind` 或 `metadata` 动态决定。例如同一页里普通选项用通用行，`toggle` 用开关行：

```gdscript
const TOGGLE_VIEW: PackedScene = preload("res://ui/menu_toggle_view.tscn")
const DEFAULT_ROW: PackedScene = preload("res://ui/menu_row.tscn")


func _ready() -> void:
	if not controller.setup():
		return
	controller.presenter.entry_view_factory = _create_entry_view
	controller.presenter.refresh()


func _create_entry_view(entry: MenuEntryState) -> Control:
	if entry.kind == &"toggle":
		return TOGGLE_VIEW.instantiate() as Control
	return DEFAULT_ROW.instantiate() as Control
```

工厂每次被调用都应该返回一个新的 `Control`。返回 `null` 或不是 `Control` 时，展示器会接着尝试全局场景和内置通用视图。`entry_view_scene` 则是最简单的全局替换：把同一个自制视图场景赋给展示器的 `entry_view_scene`，之后所有没有更具体视图的条目都会用它。

条目自己的视图场景也可以在运行时替换。`upsert_entry()` 只负责通知状态变化，已经存在的同一 kind 视图不会仅因为 `view_scene` 改了就被自动重建，所以更新后需要 `presenter.refresh()`：

```gdscript
var entry: MenuEntryState = controller.stack.get_active_session().get_entry(&"volume")
entry.view_scene = preload("res://ui/volume_slider_row.tscn")
controller.stack.get_active_session().upsert_entry(entry)
controller.presenter.refresh()
```

实例化后的根节点必须是 `Control`。如果不是，插件会释放这个实例、在调试器里给出警告，然后按上面的顺序回退。条目 `kind` 改变时，展示器会为新 kind 重新创建视图；仅仅更新值、文本或启用状态则继续复用原节点。`refresh()` 会重新建立动态视图，适合用于换模板，不适合每帧调用；只想更新数据时用会话的方法。


### 8.6 继承 MenuEntryView 写自己的条目视图

推荐用 `MenuEntryView` 做自定义场景。它继承 `PanelContainer`，已经处理这些杂事：

- 从 `MenuEntryState` 生成统一的显示快照；
- 在焦点、可用状态、皮肤变化时重新调用你的绘制函数；
- 支持 `@tool` 下的 `preview_*` 独立预览；
- 保存 `MenuPresenter.skin` 解析出的 `MenuEntryStyle`，供你读取。

你只需要决定怎么画。基类本身不添加面板、图标或 Label；场景里摆什么由你决定。

在编辑器中新建脚本时，勾选「使用模板」并选择「自定义条目视图」，会得到继承 `MenuEntryView` 的 `@tool` 脚本。它只覆写绘制入口，函数体为 `pass`，没有面板节点或布局，直接挂到 `PanelContainer` 场景根节点后还要自行补上绘制逻辑。适合在已有场景布局上起步：

```gdscript
@tool
extends MenuEntryView


##
## 自定义菜单条目视图。
##


## 绘制一个菜单条目，按 [param p_view_state] 更新节点或自绘。
func _render_entry_view(p_view_state: MenuEntryViewState) -> void:
	pass
```

一个可用的场景结构如下，根节点挂脚本并继承 `MenuEntryView`：

```text
MenuCardRow（PanelContainer，挂 menu_card_row.gd）
└── Row（HBoxContainer）
    ├── Title（Label）
    └── Value（Label）
```

把 `Row` 和两个 Label 的 `Mouse Filter` 设为 `Ignore`，让悬停和点击落到根节点上。根节点的 `Mouse Filter` 用基类设置的 `Stop` 就可以接收展示器转来的鼠标操作。

下面的脚本把标题画在左边，值画在右边；聚焦时标题变成金色，禁用时降低透明度：

```gdscript
@tool
class_name MenuCardRow
extends MenuEntryView

@onready var _title: Label = $Row/Title
@onready var _value: Label = $Row/Value


func _ready() -> void:
	if Engine.is_editor_hint():
		show_editor_preview()


func _render_entry_view(view: MenuEntryViewState) -> void:
	if not is_node_ready():
		return
	_title.text = view.label
	_value.text = view.value_text
	_value.visible = not view.value_text.is_empty()
	_title.add_theme_color_override(
		"font_color",
		Color("#ffd166") if view.focused else Color("#e8ecff"),
	)
	_title.modulate.a = 1.0 if view.enabled else 0.4
	_value.modulate.a = _title.modulate.a
```

几个要点：

- `_render_entry_view()` 是可覆写的绘制入口。收到真实状态、切换焦点、调用 `apply_skin_style()` 时都会进来，里面只读 `view` 更新节点即可。
- `@onready` 字段在 `_ready()` 之前可能还没有赋值。编辑器加载场景时，导出的 `preview_*` 属性可能更早触发预览重绘，所以开头保留 `is_node_ready()` 判断，`_ready()` 里再按需 `show_editor_preview()`。
- 如果子类自己要写 `_init()`，先调用 `super()`。基类的构造函数会清掉初始面板、设定根节点 `mouse_filter` 和 `focus_mode`，这些设置省掉会丢输入。
- 基类已经实现了 `apply_state()`、`set_focused()`、`set_enabled()`、`apply_skin_style()`，一般不用重写；它们会更新快照并调用 `_render_entry_view()`。要写自己的初始化逻辑，放在 `_ready()`；要改变外观，放进绘制函数。
- `apply_state()` 会同步 `visible` 和 `entry_id`。绘制时见到的 `enabled = false` 只表示要画禁用外观，真实可用状态由条目和会话决定；视图不要通过改 `MenuEntryState` 或 `MenuSession` 来表示外观变化。

画完形状之后，把这个场景拖到目标 `MenuEntry` 的 `View Scene`，或者赋给展示器的 `entry_view_scene`。如果只想给某一类条目用，放在 `entry_view_factory` 里返回也可以。


### 8.7 绘制时能拿到的数据

`_render_entry_view(view)` 的参数是 `MenuEntryViewState`。每次重绘都会给一份新的快照，不要求视图再去查会话。

| 字段 | 类型 | 内容 |
| --- | --- | --- |
| `entry_id` | `StringName` | 条目在页面内的稳定 id |
| `kind` | `StringName` | 条目的业务类型，如 `toggle`、`danger` |
| `label` | `String` | 已经解析好的标题 |
| `value_text` | `String` | 已经解析好的值文本，空字符串表示不显示值 |
| `value` | `Variant` | 条目的真实业务值，可能是数字、布尔或对象 |
| `position` | `Vector2` | 条目声明的逻辑位置 |
| `can_focus` | `bool` | 条目是否允许获得焦点 |
| `visible` | `bool` | 条目的可见状态 |
| `metadata` | `Dictionary[StringName, Variant]` | 元数据浅拷贝，含 `label`、`value_text` 和自定义字段 |
| `focused` | `bool` | 这一次是否要画焦点外观 |
| `enabled` | `bool` | 这一次是否要画可用状态 |
| `using_preview` | `bool` | 当前是演示或编辑器预览数据，而不是真实会话条目 |

`metadata` 的顶层字典是拷贝，往里面增删键不会影响条目状态；但字典里的数组、子字典或对象仍是原来的引用。需要修改业务数据时，仍然调用 `session.set_entry_value()`、`session.set_entry_enabled()`、`session.upsert_entry()` 等方法。

`label` 和 `value_text` 已按条目的规则解析：优先使用元数据里对应的文本，没有时标题用 id、值用 `str(value)`。因此绝大多数视图直接读这两个字段就够了。想在每一项上放图标或小徽章，可在 `MenuEntry.extra` 中写 `icon`、`badge` 等自己的键，再在视图中读取 `view.metadata[&"icon"]`。

基类还提供了这些常用查询：`get_entry_id()`、`get_label_text()`、`get_value_text()`、`get_view_state()`、`get_skin_style()`、`is_focused()`、`is_enabled()`。其中 `is_focused()` 与 `is_enabled()` 只表示当前画法，不是会话里的真实焦点或业务开关；要以业务值为准时读 `view.value` 或 `session.get_entry(id)`。


### 8.8 让自定义 MenuEntryView 也用上皮肤

`MenuEntryView` 会接收展示器选出的 `MenuEntryStyle`，但不会替你决定怎么画。它把样式对象保存下来，`get_skin_style()` 返回的要么是匹配到的资源，要么是 `null`（没设置皮肤、没匹配到或者皮肤被关掉）。在 `_render_entry_view()` 里按需读取：

```gdscript
func _render_entry_view(view: MenuEntryViewState) -> void:
	if not is_node_ready():
		return
	var style: MenuEntryStyle = get_skin_style()
	var accent: Color = Color("#ffd166")
	if style != null:
		accent = style.name_focused_color
		_title.add_theme_font_size_override("font_size", style.name_font_size)
		_value.visible = not view.value_text.is_empty() and style.show_value
	else:
		_title.remove_theme_font_size_override("font_size")
		_value.visible = not view.value_text.is_empty()
	_title.text = view.label
	_value.text = view.value_text
	_title.add_theme_color_override(
		"font_color",
		accent if view.focused else Color("#e8ecff"),
	)
```

这个示例只用了皮肤里的焦点色、标题字号和 `show_value`，其余字段仍由脚本自己决定。你可以只挑需要的字段，不用照着内置通用视图实现全部外观，也不用把样式对象复制一份。样式为 `null` 时用自定义脚本自己的配色来画，这样把 `presenter.skin` 清空并刷新即可回到该配色。

皮肤在 `apply_state()` 之前到达，所以不要在 `apply_state` 里假设 `get_skin_style()` 还没有值。统一在 `_render_entry_view()` 里同时看快照和 `get_skin_style()`，就不用依赖两个回调的先后顺序。


### 8.9 不继承基类的 Control 与预放视图

自定义视图不必继承 `MenuEntryView`。任何 `Control` 只要实现展示器约定的方法，就能作为条目视图：

- 必须有 `apply_state(entry: MenuEntryState) -> void`。
- 可选 `set_focused(focused: bool) -> void`，没有就表示不需要焦点外观。
- `set_enabled(enabled: bool) -> void` 是基类提供的便捷方法，普通 `Control` 不必实现，展示器也不会单独调用它。条目可用或禁用状态变化时，最新值会通过 `apply_state()` 到达。
- 可选 `apply_skin_style(style: MenuEntryStyle) -> void`，实现了才会收到 `MenuPresenter.skin` 解析出的样式，没有时传 `null`。

最小脚本示例：

```gdscript
@tool
extends HBoxContainer

@export var entry_id: StringName = &"volume"


func get_entry_id() -> StringName:
	return entry_id


func apply_state(entry: MenuEntryState) -> void:
	$Label.text = str(entry.metadata.get(&"label", String(entry.id)))
	visible = entry.is_visible
	modulate.a = 1.0 if entry.is_enabled else 0.45


func set_focused(focused: bool) -> void:
	$Label.modulate = Color("#ffd166") if focused else Color.WHITE
```

这种写法的自由最大，代价是预览、快照和换肤都要自己处理。想让场景设计器里直接看预览，通常还是继承 `MenuEntryView` 更省事。

**预放视图**是直接把自定义控件放进 `MenuPresenter.view_container` 下，由场景负责布局和生命周期。展示器扫描 `view_container` 的直接子节点，要求它是 `Control`、有 `get_entry_id()` 和 `apply_state(entry)`。`get_entry_id()` 返回的 id 要与条目相同；id 为空或重复的节点不会被采用。可选 `get_view_kind()` 返回 `&""` 时匹配任意条目，返回具体 kind 时只匹配同类型。

预放视图的优先级高于 `MenuEntry.view_scene` 和工厂。展示器采用后只负责隐藏、显示、应用样式、状态与焦点，不会释放场景自带的节点。`unbind()` 或从页面移除此条目后，它仍然留在容器中，方便下次再用。要让展示器重新识别新摆放的节点，调用 `refresh()`。

继承 `MenuEntryView` 的节点本来就有 `entry_id` 这个导出字段和 `get_entry_id()`，放到容器下时填好 id 即可；也可以不继承，按上面的最小方法实现。


### 8.10 展示器绑定、刷新和鼠标

`MenuController.setup()` 在 `presenter` 已指定且没有场景宿主接管时，会执行 `presenter.bind(stack, router, view_container)`。手动使用时：

- `bind(stack, router = null, view_container = null)`：跟随栈顶会话，重复调用先清理旧绑定和旧视图。
- `bind_session(stack, session, router = null, view_container = null)`：固定观察指定会话，不要求它位于栈顶或栈内。展示器直接监听目标的状态与焦点变化，所以空闲的常驻预览也能立即刷新。重新绑定会断开旧目标的直连，`unbind()` 也会解除；`stack` 传 `null` 时只保存会话，不建立监听，也不会首次同步。
- `get_presented_session()`：当前实际显示的会话；未固定时通常是栈顶会话。
- `get_pinned_session()` / `is_pinned_to(session)`：查看固定绑定。
- `get_view(entry_id)`：取该条目现在的视图；没有则返回 `null`。
- `refresh()`：重扫预放视图并按当前绑定重新同步。运行时换了 `view_container`、`skin`、`entry_view_scene`、`entry_view_factory`，或者改了已有条目的 `view_scene`，都要调用它。
- `unbind()`：断开栈信号、清掉动态视图并取消固定，但保留容器引用。

刷新只重建展示器拥有的动态视图，菜单会话和条目状态不动。预放视图会先恢复、隐藏，再重新采用；如果它自身有正在播放的动画，`refresh()` 不会替你重置。

自定义视图收到鼠标事件的条件和通用视图相同：根节点要能接收鼠标，子节点不要截走事件。悬停与左键由展示器交给路由器，所以同样受 `router.enabled` 和 `mouse_input_enabled` 控制。操作被会话或栈拒绝时，展示器发 `feedback_requested(entry_id, reason)`，业务层可以据 `reason` 抖动或闪色；样式提示音由视图按 [8.12](#812-原生控件富文本与提示音) 自动处理。展示器不改菜单业务状态，也不控制面板标题、音乐和过场。


### 8.11 怎样组合，出问题先查这里

- **只想看起来不一样**：先配 `MenuSkin`，大多数情况不用写视图脚本。要白字、黄字高亮的纯文字列表，直接放内置的 Deltarune 预设。
- **只想让一个条目特别**：优先给这个条目指定 `view_scene`；想按类型批量替换就用工厂；想让每一条都手摆控件才用预放视图。
- **同一个视图既换皮肤又保留自己的画法**：继承 `MenuEntryView`，在 `_render_entry_view()` 里读取 `get_skin_style()`。只想改通用行的颜色，就直接用内置 `MenuEntryViewDefault` 加 `MenuSkin`。
- **改了外观没反应**：先确认修改后是否调用 `presenter.refresh()`；再确认那个条目实际使用的视图是否读取皮肤。普通 `Control` 没写 `apply_skin_style`，就不会收到 `MenuSkin`。
- **设了 Theme 但内置条目颜色不变**：内置视图把颜色、字号、底板写成了节点级覆盖。要换这些值，用 `MenuEntryStyle`，不要只在外层放 Theme。
- **设了小字号却仍按主题字号显示**：`MenuEntryStyle` 的 `0` 号表示移除该字号覆盖，让标签继承外层主题。需要明确字号时配置正数，并确认皮肤命中到预期样式。
- **更新数据后界面没变**：值变化用 `session.set_entry_value()`；改了标题、值文本或其他 `metadata` 时，从节点重新生成状态并调用 `session.upsert_entry(entry)`。直接写运行时 `MenuEntryState` 的字段或 `metadata` 字典不会自动通知；若节点 `MenuEntry` 已被会话取走，再改节点自身也要手动 `upsert_entry(entry.to_state())`。
- **换了视图后临时动画丢失**：换模板或改皮肤时的 `refresh()` 会重建动态视图，节点内的临时动画会重新开始；这是刷新视图的结果，会话的值与焦点仍保留。日常显示更新不要调用 `refresh()`。
- **自定义视图看不见或收不到鼠标**：检查根节点是不是 `Control`、是否在 `view_container` 下、根节点的 `mouse_filter` 是否被改成了 `Ignore`，以及子控件有没有把事件消费掉。视图没有设 `custom_minimum_size` 时也可能被压缩成看不见的一条。


### 8.12 原生控件、富文本与提示音

这一节的三项能力分别属于条目视图的**编辑方式**、**文字显示**和**操作反馈**，可以单独使用，也可以同时启用。

#### 原生控件条目

`MenuEntryViewNative` 在条目中创建真实的 Godot 控件。菜单焦点到达条目时，它会请求真实控件的键盘焦点；用 `Escape` 退出真实控件的编辑后，方向键和确认键才继续交给菜单。它与 `MenuEntryViewDefault` 是两个视图，不会把一个普通文字行自动变成控件。

| `MenuEntryState.kind` | 实际控件 | 写回的值类型 | 值与说明 |
| --- | --- | --- | --- |
| `check_box` | `CheckBox` | `bool` | `value` 是勾选状态；`label` 同时用作控件文字 |
| `check_button` | `CheckButton` | `bool` | 同上，外观是开关；旧业务名 `toggle` 也会映射到这里 |
| `option_button` | `OptionButton` | `int` | `value` 是选中项索引，不是文本；旧名 `choice` 也映射到这里 |
| `slider` | `HSlider` | `float` | 范围、步长由 `configure()` 的 `minimum`、`maximum`、`step` 配置 |
| `spin_box` | `SpinBox` | `float` | 范围与步长通过 `configure()` 配置；旧名 `counter` 也映射到这里 |
| `progress_bar` | `ProgressBar` | 不写回 | 只读显示，范围与步长通过 `configure()` 配置 |
| `line_edit` | `LineEdit` | `String` | `label` 用作占位提示，初始文本来自 `value` |
| `text_edit` | `TextEdit` | `String` | 多行文本，`label` 用作占位提示，最小高度为 104 |

无法识别的种类会回退为 `check_box`；别名只是便利，新写的类型建议使用表中的正式名称。`progress_bar` 展示当前值，本身不接收输入。

如果所有条目都用原生视图，可在 `controller.setup()` 之后设置全局模板并刷新：

```gdscript
func _ready() -> void:
	if not controller.setup():
		return
	controller.presenter.entry_view_scene = preload(
		"res://addons/menu_box/nodes/views/menu_entry_view_native.tscn"
	)
	controller.presenter.refresh()
```

只想让部分条目使用原生控件时，在 `entry_view_factory` 中按条目创建视图。下面的工厂还说明了如何自定义范围、步长和下拉选项：

```gdscript
const NATIVE_VIEW: PackedScene = preload(
	"res://addons/menu_box/nodes/views/menu_entry_view_native.tscn"
)
const DEFAULT_VIEW: PackedScene = preload(
	"res://addons/menu_box/nodes/views/menu_entry_view_default.tscn"
)


func _make_entry_view(p_entry: MenuEntryState) -> Control:
	if p_entry.kind == &"button":
		return DEFAULT_VIEW.instantiate() as Control
	var view: MenuEntryViewNative = NATIVE_VIEW.instantiate() as MenuEntryViewNative
	if p_entry.kind == &"slider":
		view.configure(&"slider", 0.0, 100.0, 5.0)
	elif p_entry.kind == &"option_button":
		var options: PackedStringArray = PackedStringArray(["标准", "性能", "画质"])
		view.configure(&"option_button", 0.0, 0.0, 1.0, options)
	return view
```

把这个 Callable 赋给 `presenter.entry_view_factory` 再调用 `presenter.refresh()`。工厂在每次创建动态视图时调用并收到对应的 `MenuEntryState`；也可以在已经创建的 `view` 上调用 `configure(kind, minimum = 0.0, maximum = 100.0, step = 1.0, options = PackedStringArray())`，但下一次展示器重建视图后需要重新配置。`configure()` 的 `kind` 应使用正式名称；显式配置过的视图也请避免再把同一个条目切到不同 kind，以免视图重新创建控件并丢弃显式范围。

展示器自动把原生控件的变化写回正在呈现的会话，只需修改 `value`；它不会提交菜单动作，也不播放提示音。写回的值可用 `session.get_entry(id).value` 读取。需要额外监听控件变化时连接 `native_value_changed(value)`；`get_native_value()` 直接读取控件当前值，`get_native_control()` 返回对应控件，`has_native_focus()` 查询真实焦点。若直接把视图挂在普通界面里而不经过展示器，则由调用方自行连接信号和保存值。

`native_focus_requested` 在真实控件获得焦点时发出，展示器据此请求菜单聚焦该条目；用户点击或悬停原生控件时菜单高亮会同步。原生控件继承外层 `Theme`，用常规的主题属性调整它们的字体、颜色和尺寸；`MenuEntryStyle` 的面板、排版和文字字段不绘制原生控件，但其中的 `sound` 仍会传给原生视图。

#### 通用条目的富文本与原尺寸图标

`MenuEntryViewDefault` 的 `display_mode` 决定标题和值如何解释方括号标记。可在检查器中修改，也可在取得视图后设置：

```gdscript
var row: MenuEntryViewDefault = controller.presenter.get_view(
	&"description"
) as MenuEntryViewDefault
if row != null:
	row.display_mode = MenuEntryViewDefault.DisplayMode.RICH_TEXT
```

- `DisplayMode.PLAIN_TEXT`：保留普通文字观感。只识别成对的 `[img]路径[/img]` 并显示为原尺寸图标，其余方括号标记按字面显示，不会被当作颜色或粗体标签。
- `DisplayMode.RICH_TEXT`：把标题和值交给完整 BBCode 解析。粗体、斜体、颜色、对齐、链接、效果以及 `[img]` 都可以使用；省略宽高时图标保持原始像素尺寸。

两种模式都从 `metadata[&"label"]` 和 `metadata[&"value_text"]` 取原始文本，因此可以把内嵌图标直接写进普通条目标题。例如：

```gdscript
var session: MenuSession = controller.stack.get_active_session()
var entry: MenuEntryState = session.get_entry(&"description")
entry.metadata[&"label"] = "恢复 [b]50%[/b] 生命 [img]res://addons/menu_box/icons/menu_box.svg[/img]"
entry.metadata[&"value_text"] = "[color=#ffd166]就绪[/color]"
session.upsert_entry(entry)
```

`[img]` 的路径是传给 Godot 的图片资源路径，建议使用 `res://`。这里的原尺寸指纹理的原始像素大小，不是 `MenuEntryStyle.focus_icon_size` 控制的焦点标记大小；焦点标记仍由样式负责。运行时改 `display_mode` 会立即重绘当前快照，不需要重建会话。`MenuEntryStyle` 的字体、颜色和对齐仍应用到富文本标签；若外层文字设置了 Theme 字体，建议同时保持样式的 `name_font`、`value_font` 为 `null`。

#### 每条目视图的提示音

`MenuSound` 是资源，包含三个 `AudioStreamWAV` 槽位：`confirm_sound` 用于确认或激活成功，`cancel_sound` 用于接受的取消，`disabled_confirm_sound` 用于确认或激活禁用条目被拒绝。槽位保持 `null` 时对应情况静音。插件不附带 WAV 或预设声音资源；请在检查器中保存自建的 `MenuSound` 并放入项目导入的音频，或在代码中装配。`MenuEntryStyle.sound` 保持 `null` 时该样式不发声。

```gdscript
const BLUE_SKIN: MenuSkin = preload(
	"res://addons/menu_box/resources/menu_skins/blue.tres"
)


func _install_sounds() -> void:
	var sound: MenuSound = MenuSound.new()
	sound.confirm_sound = preload("res://ui/sounds/confirm.wav")
	sound.cancel_sound = preload("res://ui/sounds/cancel.wav")
	sound.disabled_confirm_sound = preload("res://ui/sounds/disabled.wav")
	var style: MenuEntryStyle = BLUE_SKIN.default_style.duplicate() as MenuEntryStyle
	style.sound = sound
	var skin: MenuSkin = MenuSkin.new()
	skin.default_style = style
	controller.presenter.skin = skin
	controller.presenter.refresh()
```

命中的样式由 `MenuSkin` 的 `id_styles`、`kind_styles`、`default_style` 顺序决定，因此声音也能按条目或条目类型区分。没有设置皮肤、没有匹配到样式，或者命中的样式没有 `sound`，都不会发声。旧版蓝色外观保存在 `blue.tres` 中，该预设没有配置 `sound`；需要时请复制样式后赋予自己创建的声音资源，勿修改共享预设。

每个继承 `MenuEntryView` 的条目视图都有自己的 `AudioStreamPlayer` 子节点，名称为 `MenuFeedbackPlayer`。`get_feedback_player()` 返回它；`play_feedback_sound(stream)` 从头播放，并覆盖本视图正在播放的上一段提示音；`stop_feedback_sound()` 只停止本视图的声音，其他条目的提示音不受影响。传入 `null` 等价于停止。视图已经离开场景树但仍收到一次提示音时，会在场景根下创建属于 `menu_box_feedback_players` 组的临时播放器，并在播放结束后释放，使页面切换不会截断已经开始的反馈。

由菜单意图触发的提示音由**展示器在动作结束后**交给该次意图的来源视图播放：展示器在派发前记录当前聚焦或指定条目的视图与实际命中的 `MenuEntryStyle`，结果返回后按下表选择。自定义的占位文本不决定声音，声音来自命中的样式。

| 最终结果 | 播放的槽位 |
| --- | --- |
| 确认或激活成功（结果不是 `NONE` 或禁用拒绝） | 来源样式的 `confirm_sound` |
| 确认或激活因 `ENTRY_DISABLED` 被拒绝 | 来源样式的 `disabled_confirm_sound` |
| 撤销被接受并返回 `CANCEL_REQUESTED` | 来源样式的 `cancel_sound` |
| 方向移动、聚焦、空处理器返回 `NONE`、其他拒绝原因 | 静音 |

原生视图也按自己的样式发声，但它操作的键盘事件由真实控件处理，不经过菜单意图：按下非回显键盘时，`Escape` 且原生控件持有真实焦点会播放 `cancel_sound` 并退出编辑；下拉框的方向/确认键、按钮族的确认动作键、数值与范围控件的方向、翻页、首尾键在交给控件处理时会按控件种类触发一次确认反馈，条目不可用时改播 `disabled_confirm_sound`。这是按键种类触发的声音提示，不代表每次控件值改变都会发声；鼠标点击、拖动、文本输入和控件值变化本身不播放提示音。未被原生控件聚焦处理的按键进入菜单路由器时，则按上表的最终结果规则播放。通用文本视图的鼠标提交经过路由器，仍是一条正式菜单意图，与键盘遵循同一张表。

直接调用 `MenuSession` 或 `MenuStack` 不经过路由器，所以展示器不记录来源，也不会自动播放。`MenuPresenter.feedback_requested(entry_id, reason)` 信号仍可用于抖动、闪光或额外自定义反馈。自定义 `MenuEntryView` 子类若要在自己的交互中发声，可调用 `play_feedback_sound(stream)` 或读取 `get_skin_style()`；完全不继承该基类的自定义 `Control` 没有内置提示音能力。


## 9. 编辑器预览与外观

插件脚本带 `@tool`。打开一个包含 `MenuController` 的场景后，控制器会用初始页面的临时预览会话驱动展示器；条目节点上的 `preview_label`、`preview_value_text`、`preview_focused`、`preview_enabled` 决定通用视图在编辑器中的示例外观。检查器里直接切换页面、条目、策略、`MenuPresenter.skin`、`MenuEntry.view_scene` 或 `MenuPresenter.entry_view_scene`，预览会按新配置重画。通过代码在编辑器工具脚本里设置这些字段时，可以调用控制器的 `refresh_editor_preview()`。

预览不会创建真实业务会话，不会执行菜单动作，也不会进入用户的 `MenuStack`。根控制器的 `preview_in_editor = false` 可以关闭这项功能。`MenuPresenter.preview_session(session)` 和 `clear_editor_preview()` 是对应底层的展示器接口，一般只供工具脚本使用；业务代码不要依赖预览会话。

继承 `MenuEntryView` 的 `@tool` 视图可以在 `_ready()` 里调用 `show_editor_preview()`，直接按基类的 `preview_*` 字段显示模拟内容。脱离展示器单独打开这个视图场景也能看效果；不要把 `preview_*` 当成真实业务数据，运行时展示器会用会话中的条目状态覆盖。

内置 `MenuEntryViewDefault` 仍是 `PanelContainer`，普通运行时在未匹配到皮肤样式时使用中性灰后备外观；匹配到 `MenuEntryStyle` 时由该资源决定底板、文字、字号和间距。检查器预览不包含动作结果或页面切换。菜单逻辑不负责窗口动画、过场或暂停树；这些由业务脚本处理，通常监听 `MenuStack.changed`、`focus_changed` 或 `action_rejected`。内置提示音是例外：它由条目视图自己播放，见 [8.12](#812-原生控件富文本与提示音)。

## 10. 独立场景的子菜单

普通 `MenuPage` 适合一页页替换的菜单。多级子菜单适合设置面板、详情页、确认框或常驻装备栏：各层有自己的 `MenuPresenter`，但都使用同一个 `MenuStack` 和 `MenuContext`。子菜单的来源不限于 `.tscn`，也可以是场景里已实例化的节点树，或在需要时由工厂新建的节点树。

### 10.1 父场景

父界面需要：根层 `Control`、根菜单界面所在的 `base_layer`、`MenuSceneHost`、控制器和共享的输入路由器。一个典型排布：

```text
MenuRoot（Control，挂 main_menu.gd，铺满）
├── BaseLayer（Control，根界面全部内容）
├── MenuSceneHost（Control，铺满，盖住 BaseLayer）
├── MenuInputRouter
├── MenuPresenter            view_container = BaseLayer/Entries
└── MenuController           auto_setup = false
                             initial_page_id = root
                             presenter = MenuPresenter
                             router = MenuInputRouter
                             scene_host = MenuSceneHost
    └── Pages
        └── RootPage         MenuPage，page_id = root
            ├── Settings     MenuEntry
            └── Quit         MenuEntry
```

在检查器里把 `MenuSceneHost.base_layer` 指向 `BaseLayer`。宿主负责叠层和输入拦截；这个引用要包含整个根界面，不能只指向条目容器。留空时宿主会退回使用 presenter 的容器，标题、按钮和其他未在其中的控件不会被暂停。`submenus` 可以在检查器添加 `MenuSceneRegistration` 资源；也可以用代码在 `controller.setup()` 前登记，效果相同。

下面的父脚本在运行时登记并打开设置场景：

```gdscript
extends Control

const SETTINGS_SCENE: PackedScene = preload("res://menus/settings.tscn")

@onready var controller: MenuController = $MenuController
@onready var host: MenuSceneHost = $MenuSceneHost


func _ready() -> void:
	host.base_layer = $BaseLayer
	if not host.register_submenu(&"settings", SETTINGS_SCENE):
		return
	if not controller.setup():
		return
	var context: MenuContext = controller.context
	context.register_page_action(&"root", &"settings", _on_open_settings)
	context.register_page_action(&"root", &"quit", _on_quit)
	context.register_page_action(&"settings", &"confirm", _on_confirm_settings)
	context.register_page_action(&"settings", &"cancel", _on_cancel_settings)
	controller.stack.submenu_returned.connect(_on_submenu_returned)


func _on_open_settings(_context: MenuContext, _entry: MenuEntryState) -> MenuResult:
	return MenuResult.push(&"settings", {"from": &"root"})


func _on_confirm_settings(_context: MenuContext, _entry: MenuEntryState) -> MenuResult:
	var session: MenuSession = controller.stack.get_active_session()
	return MenuResult.pop({"volume": int(session.get_entry(&"volume").value)})


func _on_cancel_settings(_context: MenuContext, _entry: MenuEntryState) -> MenuResult:
	return MenuResult.cancel_requested({"saved": false})


func _on_quit(_context: MenuContext, _entry: MenuEntryState) -> MenuResult:
	get_tree().quit()
	return MenuResult.none()


func _on_submenu_returned(
	child_page_id: StringName,
	_child_session: MenuSession,
	_parent_session: MenuSession,
	return_value: Variant,
	cancelled: bool,
) -> void:
	if child_page_id == &"settings":
		print("设置页关闭，取消：", cancelled, "，结果：", return_value)
```

这里所有页面的动作仍然注册在同一个 `context` 上。场景子页的条目处理也由父控制器提供的上下文解析；子场景脚本不需要自己创建 `MenuContext` 或 `MenuStack`。如果子菜单只显示信息而没有业务动作，只需在子场景中提供 `MenuPage`，不需在父脚本注册它的条目动作。

### 10.2 子场景的写法

设置子场景可以这样组织：

```text
SettingsScene（Control，挂 settings_scene.gd）
├── TitleLabel
├── Entries（VBoxContainer）
├── ValueLabel
├── MenuPresenter            view_container = Entries
└── SettingsPage             MenuPage，page_id = settings，reuse_session = true
    ├── Volume               MenuEntry，entry_id = volume，kind = slider，value = 60
    │                        value_text = 60%
    ├── Music                MenuEntry，entry_id = music，kind = toggle，value = true
    ├── Confirm              MenuEntry，entry_id = confirm，label = 保存并返回
    └── Cancel               MenuEntry，entry_id = cancel，label = 取消并返回
```

根节点可以是 `Control` 或任何 Control 子类。整个子场景里必须**恰好有一个** `MenuPage`，其 `page_id` 必须等于登记时的 id；多个页面或 id 不一致都会让压入失败。场景中可以有多个 `MenuPresenter`，宿主会自动收集并分别调用 `bind_session(stack, session, controller.router, presenter.view_container)`；通常每个可见菜单层放一个即可。子场景可以有自己的动画、标签、背景和按钮，这些节点由该场景脚本管理。

用 `session_created` 接收父级 payload：

```gdscript
extends Control

@onready var page: MenuPage = $SettingsPage


func _ready() -> void:
	page.session_created.connect(_on_session_created)


func _on_session_created(session: MenuSession, payload: Variant) -> void:
	if payload is Dictionary and payload.has("volume"):
		var value: int = int(payload["volume"])
		session.set_entry_value(&"volume", value)
		session.get_entry(&"volume").metadata[&"value_text"] = "%d%%" % value
		session.upsert_entry(session.get_entry(&"volume"))
```

示例中的 `upsert_entry` 是为了在值没有变化时也刷新 `value_text`。一般值变化时先改 metadata 再调用 `set_entry_value()` 即可，和普通页面的写法相同。

### 10.3 注册、打开和返回值

推荐在 `controller.setup()` 前登记，或者在宿主的 `submenus` 数组里填 `MenuSceneRegistration`。控制器的 `scene_host` 必须指向宿主，`setup()` 才会让宿主附着并接管页面。三个登记入口分别接收打包场景、固定节点引用和无参工厂：

```gdscript
# 省略第三个参数时完全冻结父层
if not host.register_submenu(&"settings", SETTINGS_SCENE):
	return

# 只禁输入，让背景动画继续运行
if not host.register_submenu(&"pause", PAUSE_SCENE, MenuSceneRegistration.ParentMode.INPUT_ONLY):
	return
```

```gdscript
# 借用已经建好的节点树，并让它成为始终可见的常驻面板
if not host.register_submenu_node(
	&"equipment",
	$EquipmentRoot,
	MenuSceneRegistration.ParentMode.FROZEN,
	MenuSceneRegistration.DisplayMode.PERSISTENT,
):
	return

# 到真正需要新实例时才调用；工厂返回一棵新的 Control 节点树
if not host.register_submenu_factory(&"upgrade", _build_upgrade_panel):
	return
```

登记要求：`page_id` 非空，三种来源至少有一个有效，且不能与控制器里已有的普通页面 id 或其他登记重复。同一固定节点只能登记一次。若一个登记同时提供多种来源，按工厂、固定节点、打包场景的顺序取用，但建议只提供一种。宿主附着到控制器时会把页面登记到上下文里，返回 `MenuResult.push(&"equipment", payload)` 时，栈就能创建或取回对应会话。`MenuContext.create_session()` 对子菜单页面使用宿主提供的工厂，而不是调用普通 `MenuPage.create_session()`。

打包场景在第一次需要时才实例化；工厂也只在需要新实例时调用，必须返回新创建且尚未入树的 `Control`，宿主接管它的归属并在释放时销毁。固定节点由调用方预先实例化，它原本可以在宿主下，也可以在场景树的其他位置；宿主借用而不拥有它，接管时保存原来的父节点、顺序、可见性和处理模式，注销或卸载时完整归还。宿主释放自己创建的实例时不会误删这个预放节点。

不论来源是什么，根下都必须恰好有一个 `MenuPage`，它的 `page_id` 要与登记一致，并且至少有一个可绑定的 `MenuPresenter`。宿主核对结构后创建会话，并把每个展示器固定到自己的会话。根不是 `Control`、来源无效、工厂返回 `null` 或其他节点、页面缺失或 id 不匹配时，这次 `push` 会被拒绝，已经显示的菜单和栈保持不变；宿主自己创建的失败实例会被清理，调试器会输出原因。

`unregister_submenu(page_id)` 在页面没有活动层，也没有空闲的弹出式缓存层时可以注销；仍有活动层时返回 `false`。对于 `PERSISTENT` 页面，空闲预览不算活动层，但注销会结束并归还或释放它，之后再次登记会重新创建预览。`host.detach()` 只在没有子层处于活动状态时成功，卸载后会归还借用的节点并释放托管的弹出式实例。`get_layer_count(page_id)` 返回活动层、弹出式空闲缓存与常驻预览的数量之和。`get_layer_root(session)` 取得某会话对应的 `Control`，`get_layer_session(page_id)` 取得该页当前活动或保留的会话。

### 10.4 层级暂停、隐藏和输入

子菜单可以是全屏场景、居中的弹窗、预放节点树或工厂生成的界面；宿主只处理层级，不规定内部布局。每压入一个托管的子页：

- 新的场景根显示，只有它对应的会话在共享栈顶，方向、确认、取消和鼠标都只作用于它。
- 下方层的视图仍保留，但不可接收输入。宿主会自动放置输入拦截层，不需要自己加遮罩按钮。
- 下层的暂停方式由**最上面的场景子页登记项**的 `parent_mode` 决定，并统一应用于下面的场景层和 `base_layer`：
  - `FROZEN`：下层保持可见，场景根的处理模式设为 `PROCESS_MODE_DISABLED`。动画、`Tween`、计时器以及节点输入都停止；原来的处理模式会在恢复显示时还原。
  - `INPUT_ONLY`：下层保持可见并继续运行原来的处理，但输入由拦截图和栈顶层隔离，不能操作下层菜单。
- 根控制器提供的 `controller.presenter` 会被宿主固定到栈顶最近的普通页面会话（没有场景层时就是普通顶层页面）；当最上面是场景子页时，根展示器会隐藏或清空，避免根视图抢走子层的显示。场景子页自己的展示器固定在自己的会话上。弹回根页后，根展示器重新跟随根会话，原焦点和条目状态还在。

截图、标题、背景等非菜单 `Control` 若不属于 `base_layer`，不会由宿主暂停。将它们放进 `BaseLayer`，或者在自己的业务脚本中监听 `layer_activated` / `layer_deactivated` 处理。宿主提供 `layer_activated(page_id, scene_root, session)`、`layer_deactivated(page_id, scene_root, session)` 和 `layer_released(page_id, scene_root)` 三个信号，可用于切换音乐、显示调试信息等。

子菜单打开时，由宿主的 `parent_dim_opacity` 控制父层黑色遮罩的浓度，设为 `0.0` 时不做暗化，范围是 `0.0` 到 `1.0`：

```gdscript
@onready var host: MenuSceneHost = $MenuSceneHost

func _ready() -> void:
	host.parent_dim_opacity = 0.5
```

`0.0` 完全不显示遮罩，`0.5` 显示半透明黑，`1.0` 为不透明纯黑，也可以在检查器里调整。遮罩只在最上方是场景子页时显示，随弹层、返回和释放自动同步；`FROZEN` 和 `INPUT_ONLY` 两种暂停方式都可以使用。它只影响显示，不改变父层的 `modulate`、暂停状态或输入隔离，运行中修改会立即生效。

### 10.5 保持状态和递归打开

`DisplayMode.POPUP` 像弹层一样在离栈后隐藏，去留由该层 `MenuPage.reuse_session` 决定：

- `reuse_session = true`：弹出后该层隐藏并停止处理，保留在空闲缓存里，`layer_released` 不发出。再次压入同一 id 时，宿主优先取回一个空闲层，复用原场景或节点、原会话与原展示器。焦点、值、动画状态都保持，`session_created` 不会再次触发，新传入的 payload 也不会自动覆盖旧状态。若来源是工厂，缓存命中时不会再次调用它。
- `reuse_session = false`：弹出后隐藏、发出 `layer_released` 并释放该层；下次压入重新实例化场景或调用工厂，重新创建会话和展示器，得到初始状态。借用的固定节点不会被销毁，而是回到空闲状态，下一次压入可继续使用同一节点树。

同一个页面正处于活动状态时再次 `push` 同一个 page_id，不会占用原活动层。宿主会实例化另一个场景和 `MenuPage`，创建独立的 `MenuSession`，因此“设置里再次打开设置”这类递归可以任意继续，每层可分别取消、返回和带不同数据。等各层依次弹出后，空闲层按照后进先出的顺序被下次打开取用。

父页的返回值不要求子层一定自己发；父控制器连接 `stack.submenu_returned` 即可，调用 `MenuResult.pop(data)` 或 `cancel_requested(data)` 的子层会带上自己的结果。注意普通页面也共用这个信号，最好用 `child_page_id` 过滤。

### 10.6 多级可见菜单与常驻预览

角色选择与装备栏是一个“多级可见”的例子：角色页在左，装备栏在右，角色页高亮哪个角色，装备栏就显示谁的装备。在角色页确认后压入装备栏，注意力移到装备栏操作；角色页冻结但仍留在屏幕上。从装备栏返回后，角色页恢复焦点，装备栏继续保持可见，等待下一次选择。

把装备栏做成一个普通的 `MenuPage` 节点树，预放在场景里并指定它的 `page_id`、`initial_focus_id`、条目和独立的 `MenuPresenter`。用 `register_submenu_node()` 登记，并把显示模式设为 `DisplayMode.PERSISTENT`。它不需要是单独的 `.tscn`，也不需要进入栈才会创建展示器：

- `POPUP`：压栈时可见并接收焦点，离栈后按 `reuse_session` 隐藏缓存或释放；未压栈时不计入可见画面。
- `PERSISTENT`：宿主一接入就建立预览并保持可见。空闲时整层冻结、不可交互且不占焦点；压栈成为顶层后才接收输入，离栈又回到空闲预览。它始终保留同一个会话与节点，`reuse_session` 对它不起作用，可以用 `get_layer_session(page_id)` 取得并修改预览数据。

直接观察空闲会话的展示器已由宿主自动绑定，更新后不需要手动 `refresh()`，也不要为了刷新预览而压栈。例如角色焦点的业务回调可以这样同步装备栏：

```gdscript
func _on_party_focus_changed(_previous_id: StringName, p_current_id: StringName) -> void:
	var equipment: MenuSession = host.get_layer_session(&"equipment")
	if equipment == null:
		return
	var weapon_profile: Dictionary = SELECTION_BY_HERO[p_current_id]
	equipment.set_entry_value(&"weapon", weapon_profile["weapon"])
	equipment.set_entry_value(&"armor", weapon_profile["armor"])
```

`SELECTION_BY_HERO` 只是业务数据。`set_entry_value()` 会发出状态变化，常驻装备栏的展示器和焦点显示随之更新。要改标题、标签或其他元数据，按第 4.3 节重新生成状态并调用 `upsert_entry()`。可运行的角色、装备、强化三层示例在 `scenes/examples/menu_persistent_demo/menu_persistent_demo.tscn`，它的脚本展示菱形焦点图标、无焦点的装备栏展示器、固定节点和工厂生成的临时强化面板。

演示的交互流程如下：

1. 启动后角色页在栈顶，装备栏是唯一且可见的常驻层，但整层冻结；焦点在角色页，左右键选人时装备栏数据实时变化。角色页上的高亮用菱形精灵图，不使用文字箭头。
2. 在角色页确认会返回 `MenuResult.push(&"equipment")`。栈中仍是同一个装备栏会话，此时它是活动层，可以上下选择武器、防具、饰品或离开；下方的角色页按 `FROZEN` 暂停，仍可见。
3. 装备栏的离开项返回 `MenuResult.pop()`。装备栏没有被隐藏或释放，而是进入空闲冻结；栈顶回到角色页，角色页原来的焦点、选中标记和值都保留。
4. 在装备栏选择装备强化会返回 `MenuResult.push(&"upgrade", payload)`。强化页由工厂在需要时创建临时节点树，是普通弹出层；这时角色选择和装备栏都在下面暂停，但仍然可见，强化页获得全部焦点。
5. 强化页确认或取消后用 `MenuResult.pop(result)` 或 `cancel_requested(result)` 返回。宿主发出 `submenu_returned`，业务根据结果更新装备值；装备栏继续显示，直到业务更新数据或用户离开装备栏。

`PERSISTENT` 页面也可以直接 `unregister_submenu(page_id)` 注销，即使它处于空闲预览；注销会移除预览，并归还借用的固定节点或释放宿主创建的实例。若它正作为活动层参与栈，就先返回或切换到别的页面再注销。宿主卸载时同样会结束预览。

选择来源时，已经存在于场景树、每次都要使用同一份对象与状态的界面用 `register_submenu_node()`；数量不定、每层需要独立状态的界面用 `register_submenu_factory()`。想让多级界面随场景设计器直接摆放时，节点树方式不需要先打包成场景，也不需要额外的加载步骤。

### 10.7 按键翻页与焦点居中滚动

普通条目也可以只显示列表中的一段，而不切换到另一个 `MenuPage`。`WindowNavigationPolicy` 的两个内置子类读取展示器容器的真实布局，按行优先顺序把一维条目列表分成窗口；`MenuPresenter` 只展示并重排窗口内的条目，原有的控制器、会话、输入路由器和条目视图都不需要更换。把策略资源赋给 `MenuPage.navigation_policy` 后，页面初次呈现会自动使用它；`page_size` 是窗口最多容纳的条目数，小于 1 时按 1 处理。

`PagedNavigationPolicy` 是按键翻页。它把条目按 `page_size` 分页，每次只显示焦点所在的一页，窗口内从左上角重新排列，并保留原布局的列数。在页内用方向键按实际行列移动；只有焦点位于页的可前进末尾时，继续按正向方向键才翻到下一页并聚焦新页第一项；位于页首时按反向方向键才翻到上一页并聚焦末项。没有相邻页时保持不动，不回绕。最后一页不足一页时按实际条目显示。水平单行、垂直单列和多列网格都读取原始布局；网格中某个方向没有邻居只会停下，不会为了方便换行而自动跳到另一个方向。

`ScrollingNavigationPolicy` 是焦点居中滚动。窗口是包含焦点的连续一段（最多 `page_size` 项），正常移动时焦点在窗口中的位置（从 1 数）为 `ceil(page_size / 2)`。例如每屏 9 项时焦点保持在中间第 5 项，每屏 4 项时在第 2 项。焦点接近开头时窗口贴住开头，接近结尾时窗口贴住结尾，焦点不再固定在中间，但条目仍连续变化。它先用完整原始布局找上下左右邻居，再把新的窗口按原来的列数重排；因此多列网格的移动不乱行，也不会因为重排后的临时坐标而跳过条目。窗口立即更新，不含动画补间。

两种策略都只改变展示的窗口，不改变条目状态或焦点以外的会话数据。隐藏项不会出现在窗口中；禁用或不可聚焦项仍占据布局位置，方向移动会跳过它们。翻页和滚动都复用已经创建的原生条目视图。需要判断窗口而不渲染时，可以读取策略的 `get_presented_entry_ids()`、`get_window_start()`；翻页策略还提供 `get_page_count()` 和 `get_page_index()`。下面的代码为已经排成两列网格的页面创建一个每页最多 4 项的按键翻页策略，并赋给页面：

```gdscript
var paged_grid := PagedNavigationPolicy.new()
paged_grid.page_size = 4
page.navigation_policy = paged_grid
controller.refresh()
```

在检查器中也可以新建 `PagedNavigationPolicy` 或 `ScrollingNavigationPolicy` 资源，设置 `page_size` 后赋给页面的 `navigation_policy`。更换策略后调用 `controller.refresh()`，展示器会重新读取布局和展示窗口。

## 11. 内置示例和测试

`scenes/examples/menu_box_test/menu_box_test.tscn` 是一个普通菜单示例，包含多种条目和页面切换；`scenes/examples/menu_scene_stack_test/menu_scene_stack_test.tscn` 展示场景式子菜单：根页 → 设置/档案 → 高级选项，包含返回数据、取消、递归、子页 `reuse_session = false`、背景动画继续的 `INPUT_ONLY` 模式和鼠标开关。`scenes/examples/menu_persistent_demo/menu_persistent_demo.tscn` 展示多级可见式菜单：角色页的菱形焦点图标、预放的常驻装备栏、无焦点的装备栏展示器，以及每次从工厂新建的强化弹层。三个场景都可以在 Godot 中打开后按 F6 运行，也可以用主场景运行。

在项目根目录执行无头测试：

```powershell
godot --headless --path . --script res://tests/run_tests.gd
```

如果 `godot` 不在 PATH 中，把命令开头的 `godot` 换成编辑器可执行文件的完整路径。测试覆盖状态与会话、动作结果、四种导航策略、展示器、输入路由、普通菜单集成、场景子菜单的冻结/返回值/递归/释放/鼠标恢复、父层暗化遮罩和键盘模式，也覆盖 `MenuSkin` 查找、Deltarune 预设、`MenuEntryStyle` 面板与文字覆盖、精灵图焦点、固定节点借用与工厂生成、常驻预览刷新和演示场景。新增功能时优先在 `tests/cases/` 添加对应测试，确保该命令仍以退出码 0 完成。

## 12. 排查问题

| 现象 | 检查位置 |
| --- | --- |
| 菜单没有条目视图 | `controller.presenter`、`MenuPresenter.view_container` 是否已指定；`setup()` 是否成功；`initial_page_id` 是否指向已注册页面；条目 `entry_id` 是否为空或重复。 |
| 焦点不显示 | 焦点条目是否存在且可聚焦；自定义视图是否实现 `set_focused`；预放视图是否放在 `view_container` 的直接子节点。 |
| 确认没有反应 | 确认动作是否绑定到 InputMap；该条目的页面专属或全局处理器是否注册；处理器是否返回了 `MenuResult` 而不是 `null`；监听 `stack.action_rejected` 查看原因。 |
| 出现 `BUSY` | 在动作处理器或会话派发过程中又修改栈/再次派发。把切页写成返回的 `MenuResult.push/pop/replace`，下次输入再操作。 |
| 出现 `PAGE_NOT_FOUND` 或 `INVALID_ACTION_RESULT` | 前者表示页面未注册、工厂失败或场景子页结构无效；后者表示处理器返回的不是 `MenuResult`。前者还要求普通页面有非空 id。 |
| 推入场景子菜单失败 | 子场景根是否为 `Control`；是否恰好有一个 `MenuPage`；页面 id 是否与登记一致；`host` 是否真的已附着到已初始化的控制器；`submenus` 是否重复或冲突。查看调试器里的 `push_error`。 |
| 返回键在根页没效果 | 根页没有父页可弹出。按取消键只会得到不弹栈的取消结果；要退出游戏或回标题，请给根页条目注册动作。 |
| 子菜单返回后父页值是旧的 | `reuse_session` 为 `true` 时分隔状态恢复原状是预期行为；若想每次全新，把子页或普通页的复用关掉。父页收到返回值后主动应用它。 |
| 再次打开子页时 payload 没生效 | 该层是从空闲缓存取回的，`session_created` 不会重发；设置 `reuse_session = false`，或在每次打开后的流程中自行应用新数据。 |
| 鼠标点击没有反应但键盘正常 | `router.enabled` 与 `enabled` 总开关是否为 `true`，`mouse_input_enabled` 是否为 `true`，展示器是否与当前顶层会话绑定；`Input` 是否被上层其他 Control 消费。只用键盘时关闭 `mouse_input_enabled` 即可。 |
| 改了条目显示文本但界面不刷新 | 值变化用 `session.set_entry_value()`。改标题、值文本或其他 `metadata` 时，从节点调用 `to_state()` 生成新状态，再交给 `session.upsert_entry(entry)`；直接写运行时 `MenuEntryState` 的字段或 `metadata` 字典不会自动通知。 |
| 给了 `MenuSkin` 但外观没变 | 赋值或修改样式字段后是否调用 `presenter.refresh()`；条目当前使用的视图是否实现了 `apply_skin_style`；是否把样式放错了 `id_styles`、`kind_styles` 或 `default_style`。内置条目直接用 `MenuSkin`，继承基类的自定义视图要自己读取 `get_skin_style()`。 |
| 设置了 `focus_icon` 却没有菱形或图标 | 确认样式实际被条目采用，赋的是有效 `Texture2D`；再把 `focus_icon_size` 的两维设得大于零。内置通用视图会绘制图标，自定义视图需要自己读取该字段；此时文字标记被图标取代是预期行为。 |
| 常驻装备栏不出现、不刷新或抢走了焦点 | 确认登记时选择了 `DisplayMode.PERSISTENT`，页面内有且仅有一个匹配的 `MenuPage` 和一个负责装备内容的展示器。它在栈外只预览、不接收输入；更新时用 `get_layer_session(page_id)` 修改该预览会话，直接监听已由宿主绑定。不要靠压栈来刷新它。 |
| 工厂在第二次打开时又被调用，或固定节点在返回后消失 | 前者是 `reuse_session = true` 时缓存未命中或页面设为了 `false`；要复用实例就保留 `true` 并等弹出层离栈。后者先确认来源是借用节点而不是工厂创建的临时实例，再确认它没有被业务手工释放；常驻层空闲时仍应可见。 |
| 自定义视图是空白、没有焦点效果或点不动 | 根节点是否为 `Control` 且已挂到展示器的 `view_container`；`_render_entry_view()` 是否在 `is_node_ready()` 后更新了节点；根节点 `mouse_filter` 是否允许鼠标；子控件是否把事件截走。继承 `MenuEntryView` 时如果重写了 `_init()`，先调用 `super()`。 |
| 禁用条目仍能被选中 | 策略资源里的 `can_focus_disabled` 是否为 `true`；想完全跳过则设条目的 `can_focus = false` 或 `is_visible = false`。 |
| `MouseButton` 或方向键没反应 | 线性策略只响应它的轴；`LayoutNavigationPolicy` 在条目展示后按实际控件位置移动，不要求填写 `position`。显式使用网格且没有有效视图矩形时需要 `position`，空间策略始终依赖逻辑坐标。确认 `navigation_policy` 设在了正确页面。另检查是否有其他 Control 在 `_unhandled_input` 前消耗了按键。 |
| 禁用项挡住方向键，或到边缘不绕回 | 布局和网格策略沿方向扫描时会跳过禁用项；将 `wrap_navigation` 设为 `true` 可在方向前方没有候选时从同一行或列的另一端继续查找，设为 `false` 则在边界停住。要允许焦点落在禁用项上，再开启 `can_focus_disabled`。鼠标仍直接操作指针所在的条目。 |

`MenuResult.RejectionReason` 的取值有：`NONE`、`NO_FOCUS`、`ENTRY_NOT_FOUND`、`ENTRY_HIDDEN`、`ENTRY_NOT_FOCUSABLE`、`ENTRY_DISABLED`、`INVALID_DIRECTION`、`PAGE_NOT_FOUND`、`BUSY`、`ACTION_NOT_FOUND`、`INVALID_ACTION_RESULT`。在拒绝信号里打印原因通常比只看界面更快定位问题。

## 13. API 速查

### 13.1 控制器与页面

```gdscript
class MenuController
    @export var initial_page_id: StringName
    @export var auto_setup: bool
    @export var router: MenuInputRouter
    @export var presenter: MenuPresenter
    @export var scene_host: MenuSceneHost
    @export var preview_in_editor: bool
    signal setup_completed
    func setup() -> bool
    func is_setup() -> bool
    func get_page(page_id: StringName) -> MenuPage
    func refresh_editor_preview() -> void
    # 初始化后可用
    var context: MenuContext
    var stack: MenuStack
    var pages: Dictionary  # 页面 id 到 MenuPage 的映射
```

```gdscript
class MenuPage
    @export var page_id: StringName
    @export var initial_focus_id: StringName
    @export var navigation_policy: NavigationPolicy
    @export var reuse_session: bool
    signal session_created(session: MenuSession, payload: Variant)
    func create_session(context: MenuContext, payload: Variant = null) -> MenuSession
    func get_cached_session() -> MenuSession
    func invalidate() -> void
```

`MenuEntry`：`entry_id`、`kind`、`view_scene: PackedScene`、`value`、`label`、`value_text`、`is_enabled`、`is_visible`、`can_focus`、`position`、`extra: Dictionary[Variant, Variant]`，以及 `to_state() -> MenuEntryState`。`view_scene` 留空表示使用展示器的通用视图；填入场景时只影响这一条。

`MenuEntryState`：字段 `id`、`kind`、`is_enabled`、`is_visible`、`can_focus`、`value`、`position`、`view_scene: PackedScene`、`metadata: Dictionary[StringName, Variant]`。构造 `MenuEntryState.new(id = &"", kind = &"button", value = null)`。

### 13.2 上下文、会话、状态

```gdscript
class MenuContext
    func register_page(page_id: StringName, factory: Callable) -> bool
    func unregister_page(page_id: StringName) -> bool
    func has_page(page_id: StringName) -> bool
    func create_session(page_id: StringName, payload: Variant = null) -> MenuSession

    func register_action(action_id: StringName, handler: Callable) -> bool
    func unregister_action(action_id: StringName) -> bool
    func has_action(action_id: StringName) -> bool

    func register_page_action(page_id: StringName, entry_id: StringName, handler: Callable) -> bool
    func unregister_page_action(page_id: StringName, entry_id: StringName) -> bool
    func has_page_action(page_id: StringName, entry_id: StringName) -> bool
    func resolve_action(page_id: StringName, entry_id: StringName) -> Callable

    func set_service(service_id: StringName, service: Variant) -> bool
    func unregister_service(service_id: StringName) -> bool
    func has_service(service_id: StringName) -> bool
    func get_service(service_id: StringName) -> Variant
```

```gdscript
class MenuSession
    var state: MenuState
    var policy: NavigationPolicy
    signal changed
    signal focus_changed(previous_id: StringName, current_id: StringName)
    signal action_rejected(entry_id: StringName, reason: MenuResult.RejectionReason)

    func handle_intent(intent: MenuIntent) -> MenuResult
    func get_entry(entry_id: StringName) -> MenuEntryState
    func get_focused_entry() -> MenuEntryState
    func set_entry_enabled(entry_id: StringName, enabled: bool) -> bool
    func set_entry_visible(entry_id: StringName, visible: bool) -> bool
    func set_entry_focusable(entry_id: StringName, focusable: bool) -> bool
    func set_entry_value(entry_id: StringName, value: Variant) -> bool
    func set_entry_position(entry_id: StringName, position: Vector2) -> bool
    func replace_entries(entries: Array[MenuEntryState]) -> bool
    func upsert_entry(entry: MenuEntryState) -> bool
    func remove_entry(entry_id: StringName) -> bool
    func set_focus(entry_id: StringName) -> bool
    func refresh_focus() -> void
```

`MenuEntryState` 的 `view_rect: Rect2` 是展示器自动写入的实际视图矩形，用于按实际控件布局导航；没有展示或视图未绑定时为空。它不属于业务值，业务代码不必手动设置。`MenuState` 字段包括 `page_id`、`entries: Array[MenuEntryState]`、`focus_id`；常用方法为 `find_entry(id)`、`get_entry_ids()`、`get_focused_entry()`、`can_focus_entry(entry, allow_disabled_focus = false)`、`set_focus(id, allow_disabled_focus = false)`、`ensure_valid_focus(anchor_index = -1, allow_disabled_focus = false)`、`replace_entries(entries, allow_disabled_focus = false)`、`upsert_entry(entry, allow_disabled_focus = false)`、`remove_entry(id, allow_disabled_focus = false)`。业务代码优先调用会话的对应方法，让通知和焦点修复一起完成。

```gdscript
class MenuStack
    signal changed
    signal active_session_changed(previous_session: MenuSession, current_session: MenuSession)
    signal focus_changed(previous_id: StringName, current_id: StringName)
    signal action_rejected(entry_id: StringName, reason: MenuResult.RejectionReason)
    signal submenu_returned(
        child_page_id: StringName,
        child_session: MenuSession,
        parent_session: MenuSession,
        return_value: Variant,
        cancelled: bool,
    )

    func dispatch(intent: MenuIntent) -> MenuResult
    func push_session(session: MenuSession) -> bool
    func pop() -> bool
    func replace_session(session: MenuSession) -> bool
    func clear() -> bool
    func push_page(page_id: StringName, payload: Variant = null) -> bool
    func replace_page(page_id: StringName, payload: Variant = null) -> bool
    func get_active_session() -> MenuSession
    func get_depth() -> int
    func is_empty() -> bool
    func get_sessions() -> Array[MenuSession]
```

### 13.3 动作结果

`MenuResult.Kind`：`NONE`、`FOCUS_MOVED`、`SUBMITTED`、`CANCEL_REQUESTED`、`PUSH`、`POP`、`REPLACE`、`REJECTED`。

`MenuResult.RejectionReason`：`NONE`、`NO_FOCUS`、`ENTRY_NOT_FOUND`、`ENTRY_HIDDEN`、`ENTRY_NOT_FOCUSABLE`、`ENTRY_DISABLED`、`INVALID_DIRECTION`、`PAGE_NOT_FOUND`、`BUSY`、`ACTION_NOT_FOUND`、`INVALID_ACTION_RESULT`。

工厂：`none()`、`focus_moved(from_id, to_id)`、`submitted(entry_id)`、`cancel_requested(return_value = null)`、`push(page_id, payload = null)`、`pop(return_value = null)`、`replace(page_id, payload = null)`、`rejected(entry_id, reason)`。

字段：`kind`、`from_id`、`entry_id`、`page_id`、`payload`、`return_value`、`reason`。

`MenuIntent`：`move(direction: Vector2i)`、`focus(entry_id)`、`confirm()`、`activate(entry_id)`、`cancel()`。`handle_intent` 处理的意图类型有 `MOVE`、`FOCUS`、`CONFIRM`、`ACTIVATE`、`CANCEL`。

### 13.4 输入、展示器、导航、场景宿主

```gdscript
class MenuInputRouter
    signal intent_generated(intent: MenuIntent)
    @export var enabled: bool
    @export var mouse_input_enabled: bool
    @export var confirm_action: StringName
    @export var cancel_action: StringName
    @export var move_up_action: StringName
    @export var move_down_action: StringName
    @export var move_left_action: StringName
    @export var move_right_action: StringName
    @export var confirm_key: Key
    @export var cancel_key: Key
    @export var move_up_key: Key
    @export var move_down_key: Key
    @export var move_left_key: Key
    @export var move_right_key: Key
    var stack: MenuStack
    func route_event(event: InputEvent) -> bool
    func route_intent(intent: MenuIntent) -> bool
    func focus_entry(entry_id: StringName) -> bool
    func activate_entry(entry_id: StringName) -> bool
```

```gdscript
class MenuPresenter
    signal feedback_requested(entry_id: StringName, reason: MenuResult.RejectionReason)
    @export var view_container: Control
    @export var entry_view_scene: PackedScene
    @export var skin: MenuSkin
    var entry_view_factory: Callable
    var stack: MenuStack
    var router: MenuInputRouter
    func bind(stack: MenuStack, router: MenuInputRouter = null, container: Control = null) -> void
    func bind_session(stack: MenuStack, session: MenuSession, router: MenuInputRouter = null, container: Control = null) -> void
    func unbind() -> void
    func refresh() -> void
    func get_view(entry_id: StringName) -> Control
    func get_presented_session() -> MenuSession
    func get_pinned_session() -> MenuSession
    func is_pinned_to(session: MenuSession) -> bool
    func preview_session(session: MenuSession) -> void
    func clear_editor_preview() -> void
```

`MenuEntryViewDefault` 是内置视图，继承 `MenuEntryView`。常用方法：`apply_state(entry)`、`set_focused(focused)`、`set_enabled(enabled)`、`apply_skin_style(style)`、`get_entry_id()`、`get_view_kind()`、`get_label_text()`、`get_value_text()`。`get_view_kind()` 返回空时表示通配。

```gdscript
class MenuEntryStyle extends Resource
    @export var minimum_size: Vector2
    @export var padding_left: int
    @export var padding_right: int
    @export var padding_top: int
    @export var padding_bottom: int
    @export var content_separation: int
    @export var show_panel: bool
    @export var show_value: bool
    @export var focus_marker: String
    @export var focus_icon: Texture2D
    @export var focus_icon_size: Vector2
    @export var marker_min_width: float
    @export var name_alignment: HorizontalAlignment
    @export var value_alignment: HorizontalAlignment
    @export var name_font: Font
    @export var value_font: Font
    @export var marker_font: Font
    @export var name_font_size: int
    @export var value_font_size: int
    @export var marker_font_size: int
    @export var name_color: Color
    @export var name_focused_color: Color
    @export var name_disabled_color: Color
    @export var value_color: Color
    @export var value_focused_color: Color
    @export var value_disabled_color: Color
    @export var marker_color: Color
    @export var marker_disabled_color: Color
    @export var normal_panel: StyleBox
    @export var focused_panel: StyleBox
    @export var disabled_panel: StyleBox

class MenuSkin extends Resource
    @export var default_style: MenuEntryStyle
    @export var kind_styles: Dictionary[StringName, MenuEntryStyle]
    @export var id_styles: Dictionary[StringName, MenuEntryStyle]
    func get_style_for(entry: MenuEntryState) -> MenuEntryStyle
```

`MenuSkin.get_style_for()` 的顺序是 `id_styles[id]`、`kind_styles[kind]`、`default_style`；没有命中的层继续往下找。`normal_panel`、`focused_panel`、`disabled_panel` 任一为空时，对应状态继续使用内置面板。`name_font`、`value_font`、`marker_font` 为空时保留内置字体。

```gdscript
class MenuEntryViewState extends RefCounted
    var entry_id: StringName
    var kind: StringName
    var label: String
    var value_text: String
    var value: Variant
    var position: Vector2
    var can_focus: bool
    var visible: bool
    var focused: bool
    var enabled: bool
    var using_preview: bool
    var metadata: Dictionary[StringName, Variant]

class MenuEntryView extends PanelContainer
    @export var entry_id: StringName
    @export var preview_label: String
    @export var preview_value_text: String
    @export var preview_focused: bool
    @export var preview_enabled: bool
    func apply_state(entry: MenuEntryState) -> void
    func set_focused(focused: bool) -> void
    func set_enabled(enabled: bool) -> void
    func apply_skin_style(style: MenuEntryStyle) -> void
    func show_editor_preview() -> void
    func get_entry_id() -> StringName
    func get_view_kind() -> StringName
    func get_label_text() -> String
    func get_value_text() -> String
    func is_focused() -> bool
    func is_enabled() -> bool
    func get_view_state() -> MenuEntryViewState
    func get_skin_style() -> MenuEntryStyle
    func _render_entry_view(_view: MenuEntryViewState) -> void
```

`MenuEntryView` 已设置占位用的空面板样式和鼠标过滤；子类只负责内容节点和 `_render_entry_view()`。需要新的基础布局则覆写 `_init()` 并先调用 `super()`。截图或自动测试里可以调用 `show_editor_preview()`，用节点检查器里的 `preview_label`、`preview_value_text`、`preview_focused`、`preview_enabled` 画出示例状态。

```gdscript
class NavigationPolicy
    @export var can_focus_disabled: bool
    func find_candidate(state: MenuState, from_entry: MenuEntryState, direction: Vector2i) -> MenuEntryState
    func is_valid_direction(direction: Vector2i) -> bool
    func can_focus_entry(state: MenuState, entry: MenuEntryState) -> bool
    func is_valid_move(state: MenuState, from_entry: MenuEntryState, direction: Vector2i) -> bool

class LayoutNavigationPolicy extends GridNavigationPolicy
    # 自动布局策略；复用 wrap_navigation 和 can_focus_disabled，无新增导出属性。

class LinearNavigationPolicy
    enum LayoutAxis { HORIZONTAL, VERTICAL }
    @export var layout_axis: LayoutAxis
    @export var wrap_navigation: bool

class GridNavigationPolicy
    @export var wrap_navigation: bool
    @export var alignment_tolerance: float

class SpatialNavigationPolicy
    @export var cone_slope: float
    @export var cross_penalty: float

class WindowNavigationPolicy extends NavigationPolicy
    @export var page_size: int
    func get_presented_entry_ids(state: MenuState) -> Array[StringName]
    func get_window_start(state: MenuState) -> int

class PagedNavigationPolicy extends WindowNavigationPolicy
    func get_page_count(state: MenuState) -> int
    func get_page_index(state: MenuState) -> int

class ScrollingNavigationPolicy extends WindowNavigationPolicy
```

上述策略都继承 `NavigationPolicy`，都支持 `can_focus_disabled`。`LayoutNavigationPolicy` 继承 `GridNavigationPolicy`，是页面未显式指定策略时采用的导航方式：有实际 `view_rect` 时四方向按布局移动，没有时只按条目顺序上下移动。`LinearNavigationPolicy` 通过 `layout_axis` 显式选择固定轴向，可用 `LayoutAxis.VERTICAL` 或 `LayoutAxis.HORIZONTAL`。显式 `GridNavigationPolicy` 在没有有效矩形的数据中使用 `position` 和 `alignment_tolerance`；`SpatialNavigationPolicy` 始终按逻辑坐标工作。

`WindowNavigationPolicy` 的两个具体子类都返回当前展示的条目 id 和窗口起始下标，并重写 `find_candidate()`；它们属于 `addons/menu_box/resources/window_navigation_policies/`。`PagedNavigationPolicy` 按页替换窗口，`ScrollingNavigationPolicy` 让连续窗口跟随焦点，二者都由 `MenuPresenter` 直接展示，不需要额外的翻页容器。

```gdscript
class MenuSceneHost
    signal layer_activated(page_id: StringName, scene_root: Control, session: MenuSession)
    signal layer_deactivated(page_id: StringName, scene_root: Control, session: MenuSession)
    signal layer_released(page_id: StringName, scene_root: Control)
    @export var submenus: Array[MenuSceneRegistration]
    @export var base_layer: Control
    @export var parent_dim_opacity: float
    func attach(controller: MenuController) -> bool
    func detach() -> bool
    func is_attached() -> bool
    func register_submenu(
        page_id: StringName,
        scene: PackedScene,
        parent_mode: MenuSceneRegistration.ParentMode = MenuSceneRegistration.ParentMode.FROZEN,
        display_mode: MenuSceneRegistration.DisplayMode = MenuSceneRegistration.DisplayMode.POPUP,
    ) -> bool
    func register_submenu_node(
        page_id: StringName,
        instance: Control,
        parent_mode: MenuSceneRegistration.ParentMode = MenuSceneRegistration.ParentMode.FROZEN,
        display_mode: MenuSceneRegistration.DisplayMode = MenuSceneRegistration.DisplayMode.POPUP,
    ) -> bool
    func register_submenu_factory(
        page_id: StringName,
        factory: Callable,
        parent_mode: MenuSceneRegistration.ParentMode = MenuSceneRegistration.ParentMode.FROZEN,
        display_mode: MenuSceneRegistration.DisplayMode = MenuSceneRegistration.DisplayMode.POPUP,
    ) -> bool
    func unregister_submenu(page_id: StringName) -> bool
    func get_layer_root(session: MenuSession) -> Control
    func get_layer_session(page_id: StringName) -> MenuSession
    func get_layer_count(page_id: StringName) -> int
    func get_input_blocker() -> Control

class MenuSceneRegistration
    enum ParentMode { FROZEN, INPUT_ONLY }
    enum DisplayMode { POPUP, PERSISTENT }
    @export var page_id: StringName
    @export var scene: PackedScene
    @export var parent_mode: ParentMode
    @export var display_mode: DisplayMode
    var instance: Control
    var factory: Callable
    static func create(page_id: StringName, scene: PackedScene, parent_mode: ParentMode = ParentMode.FROZEN, display_mode: DisplayMode = DisplayMode.POPUP) -> MenuSceneRegistration
    static func create_from_node(page_id: StringName, instance: Control, parent_mode: ParentMode = ParentMode.FROZEN, display_mode: DisplayMode = DisplayMode.POPUP) -> MenuSceneRegistration
    static func create_from_factory(page_id: StringName, factory: Callable, parent_mode: ParentMode = ParentMode.FROZEN, display_mode: DisplayMode = DisplayMode.POPUP) -> MenuSceneRegistration
```

宿主附着后也可以继续调用三个 `register_submenu*` 入口，新登记会立即写入当前上下文；`PERSISTENT` 页面还会马上建立预览。仍存在活动层时不能注销该页面。`attach()` 通常不用手动调用，给控制器设置 `scene_host` 后 `setup()` 会完成附着。`scene`、`instance`、`factory` 至少一个有效，同时存在时按工厂、节点、场景的优先级使用。`factory` 必须是无参 `Callable`，返回宿主可接管的新 `Control`；`instance` 是调用方所有、由宿主借用的固定节点。`get_layer_session(page_id)` 返回当前活动或保留的会话，`PERSISTENT` 在空闲时也能取得。`parent_dim_opacity` 控制黑色遮罩浓度，范围是 `0.0` 到 `1.0`；设为 `0.0` 不显示遮罩。遮罩只在最上方是托管子页时生效，例如常驻装备栏或强化弹层获得焦点时；它只影响显示。

### 13.5 插件文件

| 路径 | 内容 |
| --- | --- |
| `addons/menu_box/menu_box.gd` | 编辑器插件入口：向项目补装脚本模板 |
| `addons/menu_box/templates/MenuEntryView/menu_entry_view.gd` | 继承条目视图基类的起步模板 |
| `addons/menu_box/templates/NavigationPolicy/navigation_policy.gd` | 继承导航策略基类的起步模板 |
| `script_templates/` | 本项目的两份模板安装副本 |
| `addons/menu_box/refcounted/core/menu_entry_state.gd` | 条目运行时数据 |
| `addons/menu_box/refcounted/core/menu_state.gd` | 一页条目集合与焦点维护 |
| `addons/menu_box/refcounted/core/menu_session.gd` | 会话意图、条目操作和通知 |
| `addons/menu_box/refcounted/core/menu_stack.gd` | 会话栈、结果应用、子菜单返回 |
| `addons/menu_box/refcounted/core/menu_context.gd` | 页面、动作、服务注册表 |
| `addons/menu_box/refcounted/core/menu_intent.gd` | 输入意图 |
| `addons/menu_box/refcounted/core/menu_result.gd` | 动作结果与拒绝原因 |
| `addons/menu_box/nodes/components/menu_entry.gd` | 条目检查器节点 |
| `addons/menu_box/nodes/components/menu_page.gd` | 页面节点和会话缓存 |
| `addons/menu_box/nodes/components/menu_controller.gd` | 控制器 |
| `addons/menu_box/nodes/components/menu_input_router.gd` | 输入路由器 |
| `addons/menu_box/nodes/components/menu_scene_host.gd` | 场景子菜单宿主 |
| `addons/menu_box/resources/menu_scene_registrations/menu_scene_registration.gd` | 子菜单登记资源 |
| `addons/menu_box/resources/layout_navigation_policies/layout_navigation_policy.gd` | 自动布局策略：按实际布局或条目顺序导航 |
| `addons/menu_box/resources/linear_navigation_policies/linear_navigation_policy.gd` | 固定单轴的线性策略 |
| `addons/menu_box/resources/grid_navigation_policies/grid_navigation_policy.gd` | 实际矩形或逻辑坐标网格策略 |
| `addons/menu_box/resources/spatial_navigation_policies/spatial_navigation_policy.gd` | 自由布局方向评分策略 |
| `addons/menu_box/resources/navigation_policies/navigation_policy.gd` | 导航策略基类 |
| `addons/menu_box/resources/window_navigation_policies/window_navigation_policy.gd` | 按实际布局分页或滚动的策略基类 |
| `addons/menu_box/resources/window_navigation_policies/paged_navigation_policy.gd` | 到末端按键翻页的策略 |
| `addons/menu_box/resources/window_navigation_policies/scrolling_navigation_policy.gd` | 焦点居中、连续滚动的策略 |
| `addons/menu_box/nodes/views/menu_presenter.gd` | 展示器 |
| `addons/menu_box/nodes/views/menu_entry_view_default.gd` | 通用条目视图（支持纯文本、富文本与内嵌图标） |
| `addons/menu_box/nodes/views/menu_entry_view.gd` | 自定义条目视图基类 |
| `addons/menu_box/refcounted/views/menu_entry_view_state.gd` | 每次绘制收到的只读快照 |
| `addons/menu_box/resources/menu_entry_styles/menu_entry_style.gd` | 内置条目的外观参数 |
| `addons/menu_box/resources/menu_skins/menu_skin.gd` | 按 id、类型和回退样式分配样式 |
| `addons/menu_box/resources/menu_skins/deltarune.tres` | 白字、黄色焦点字的 Deltarune 预设 |
| `addons/menu_box/resources/fonts/determination_mono.otf` | Deltarune 预设使用的字体 |
| `tests/cases/` | 单元与集成测试 |
| `addons/menu_box/nodes/views/menu_entry_view_native.gd` | 嵌入真实输入控件的条目视图 |
| `addons/menu_box/resources/menu_skins/blue.tres` | 旧版蓝色外观预设 |
| `addons/menu_box/resources/menu_sounds/menu_sound.gd` | 确认、取消、禁用确认三个提示音槽位 |
| `scenes/examples/` | 可操作的示例场景，每个示例位于同名子目录 |

插件入口提供静态安装方法，一般由 Godot 在启用插件、进入编辑器时自动调用。工具脚本需要手动补装或检查时：

```gdscript
const MENU_BOX_PLUGIN: GDScript = preload("res://addons/menu_box/menu_box.gd")

var installed: bool = MENU_BOX_PLUGIN.install_script_templates()
```

`install_script_templates(source_root, destination_root)` 的两个参数都可省略；省略时分别使用 `TEMPLATE_SOURCE_ROOT` 和 `TEMPLATE_DESTINATION_ROOT`，也接受 `res://`、`user://` 或文件系统路径。两份模板都存在或复制成功时返回 `true`；某一项读取源文件、建目录或写入失败时会发出警告并返回 `false`，已经复制的文件不回滚。无论成功与否，目标位置已有的文件都不会被覆盖。`TEMPLATE_FILES` 列出随插件分发的相对模板路径。
