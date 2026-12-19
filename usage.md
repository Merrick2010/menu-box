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
8. [条目视图与展示器](#8-条目视图与展示器)
9. [编辑器预览与外观](#9-编辑器预览与外观)
10. [独立场景的子菜单](#10-独立场景的子菜单)
11. [内置示例和测试](#11-内置示例和测试)
12. [排查问题](#12-排查问题)
13. [API 速查](#13-api-速查)

## 1. 安装与目录

把 `addons/menu_box/` 复制到项目，然后在「项目设置 → 插件」中启用 MenuBox。插件没有外部依赖，不需要添加 autoload；`addons/menu_box/menu_box.gd` 只是编辑器插件入口，不用挂到菜单节点上。

在「项目设置 → 输入映射」中建立以下动作，或把 `MenuInputRouter` 的六个动作名改成项目已有的动作：

| 默认动作名 | 用途 |
| --- | --- |
| `confirm` | 确认当前条目 |
| `cancel` | 请求返回上一页 |
| `move_up` / `move_down` / `move_left` / `move_right` | 移动焦点 |

一个键可以绑定到多个动作，手柄按钮和方向轴也一样。鼠标不需要单独映射。

插件文件按职责分开：

```text
addons/menu_box/
├── core/          状态、会话、上下文、动作结果、栈
├── components/    页面、条目、控制器、输入路由器、场景宿主
├── navigation/    线性、网格、空间导航策略
├── views/         条目展示器和默认条目视图
├── icons/         所有脚本的编辑器图标
└── menu_box.gd    编辑器插件入口
```

## 2. 先理解这些对象

MenuBox 把“配置”“运行时数据”和“显示”分开。场景节点只提供初始配置，菜单运行后修改的是页面会话中的状态对象。

| 对象 | 负责什么 | 什么时候创建 |
| --- | --- | --- |
| `MenuEntry` | 在检查器里填写一个条目的初始 id、类型、值、标签和状态 | 场景编辑时 |
| `MenuEntryState` | 条目的运行时数据：值、是否可用、是否可见、能否聚焦、位置、自定义数据 | 页面创建会话时从 `MenuEntry` 转换 |
| `MenuState` | 一页的全部 `MenuEntryState` 和当前焦点 id | 随 `MenuSession` 创建 |
| `MenuPage` | 声明页面 id、条目、默认焦点、导航策略，并创建或复用会话 | 场景中的普通节点 |
| `MenuContext` | 保存页面工厂、动作处理器和共享服务 | `MenuController.setup()` 创建 |
| `MenuSession` | 对一页执行移动、聚焦、确认、取消，以及修改条目数据 | 压入页面时由 `MenuPage` 创建 |
| `MenuStack` | 保存会话栈。哪个会话在顶层，就由它接收输入和切换页面 | 控制器初始化时创建，整个菜单只有一个 |
| `MenuInputRouter` | 把输入事件换成移动、聚焦、确认、取消意图 | 场景节点 |
| `MenuPresenter` | 按条目状态创建和更新视图，显示焦点，处理条目上的鼠标操作 | 场景节点 |
| `MenuController` | 找到并连接页面、栈、路由器、展示器和场景宿主 | 场景节点，通常只有一个 |
| `MenuSceneHost` | 给场景式子菜单创建独立层，控制层级、暂停、隐藏和释放 | 只有使用独立场景子菜单时需要 |

一次确认的流程如下：

1. `MenuInputRouter` 收到确认动作，生成 `MenuIntent.confirm()`，交给 `MenuStack.dispatch()`。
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

- `MenuPresenter.view_container` 指向 `Entries`，展示器会把条目视图放在这个容器中。不要手动向容器里添加默认条目视图。
- `MenuInputRouter` 和 `MenuPresenter` 是控制器的兄弟节点，因此需要在 `MenuController` 上显式指定这两个引用。`auto_setup` 自动查找时只检查控制器自己的子节点。
- 每个 `MenuEntry.entry_id` 在所属页面内唯一，`MenuPage.page_id` 在控制器内唯一。
- `MenuEntry.label` 留空时，默认视图显示 `entry_id`。`value_text` 是数值或状态右侧的显示文字。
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
| `kind` | `MenuEntryState.kind` | 业务类型，默认 `button` |
| `value` | `MenuEntryState.value` | 任意类型，例如布尔、整数或枚举 |
| `label` | `metadata[&"label"]` | 非空时写入自定义数据 |
| `value_text` | `metadata[&"value_text"]` | 非空时写入自定义数据 |
| `is_enabled` | `MenuEntryState.is_enabled` | 是否允许确认 |
| `is_visible` | `MenuEntryState.is_visible` | 是否显示；隐藏条目不能获得焦点 |
| `can_focus` | `MenuEntryState.can_focus` | 关闭后不能用方向键或焦点操作选中 |
| `position` | `MenuEntryState.position` | 网格和空间导航使用的逻辑坐标 |
| `extra` | `MenuEntryState.metadata` | 非空字典合并进 metadata，键会转成 `StringName` |

运行时的 `MenuEntryState` 不会反向修改原 `MenuEntry`。场景里的 `MenuEntry` 只是新会话的模板；恢复默认值、重新开始等需求可以重建会话或自己重置状态。

`MenuEntryState` 的字段是 `id`、`kind`、`is_enabled`、`is_visible`、`can_focus`、`value`、`position` 和 `metadata: Dictionary[StringName, Variant]`。默认视图只约定使用 `metadata[&"label"]` 和 `metadata[&"value_text"]`，其余键可以自由使用。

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

`MenuPage.reuse_session` 默认为 `true`。页面弹回后再次压入同名普通页面，`MenuPage.create_session()` 直接返回之前缓存的会话，所以焦点和值仍然保留。设为 `false` 时，每次创建全新的状态，原来的会话被替换。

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
| `enabled` | 总开关，默认 `true`。关闭后所有内置入口直接返回 `false` |
| `mouse_input_enabled` | 鼠标入口开关，默认 `true`。关闭时不影响键盘、手柄和程序调用 `route_intent` |
| `confirm_action` / `cancel_action` | 确认和取消的 InputMap 动作名，默认 `confirm` / `cancel` |
| `move_up_action` 等四项 | 四个移动方向的 InputMap 动作名，默认与属性同名 |
| `route_event(event)` | 把按下的动作转为意图；释放、回显或不匹配时为 `false` |
| `route_intent(intent)` | 发出 `intent_generated` 并在有栈时派发该意图 |
| `focus_entry(id)` / `activate_entry(id)` | 生成聚焦或激活意图；鼠标关闭时返回 `false` |
| `intent_generated(intent)` | 处理一个意图前发出的信号，可用于提示音或调试 |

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

默认情况下，禁用条目也不参与导航。将策略资源继承自带的 `can_focus_disabled` 设为 `true` 时，禁用但仍可聚焦的条目能被选中，确认时会返回 `ENTRY_DISABLED`。这可以用来展示“条件未满足”的选项；正常跳过的不可用条目则直接用 `is_visible = false` 隐藏，或在需要保留可见性时把 `can_focus = false`。

条目的使能、可见性、可聚焦性、焦点或列表发生变化时，会话会自动修复焦点。若当前焦点仍有效则保持；失效时导航策略从原位置寻找下一个可用条目。`session.set_focus()` 只接受当前可聚焦的条目，空 id 表示清空焦点；`session.refresh_focus()` 只在焦点已经失效时才自动查找。

鼠标悬停和左键提交同样经过 `MenuSession` 的聚焦和确认检查，因此禁用条目被点击时会形成 `ENTRY_DISABLED` 反馈，而不是绕过状态直接调用动作。`MenuPresenter.feedback_requested` 会把栈的拒绝原因交给界面层，可用来播放提示音：

```gdscript
controller.presenter.feedback_requested.connect(_on_menu_feedback)


func _on_menu_feedback(_entry_id: StringName, reason: MenuResult.RejectionReason) -> void:
	if reason == MenuResult.RejectionReason.ENTRY_DISABLED:
		$ErrorSound.play()
```

### 6.4 自定义动作名

`MenuInputRouter` 的六个 `*_action` 属性直接把意图映射到 InputMap：

```gdscript
controller.router.confirm_action = &"ui_accept"
controller.router.cancel_action = &"ui_cancel"
controller.router.move_up_action = &"ui_up"
controller.router.move_down_action = &"ui_down"
controller.router.move_left_action = &"ui_left"
controller.router.move_right_action = &"ui_right"
```

如果手柄左摇杆只改了某个轴的死区，仍需把对应轴事件映射到这些动作。需要处理长按、组合键或触屏时，可以由自己的代码调用 `route_intent(MenuIntent.move(direction))`、`MenuIntent.confirm()`、`MenuIntent.cancel()`、`MenuIntent.focus(id)` 或 `MenuIntent.activate(id)`；这些入口与内置按键走同一个路由器和同一个菜单栈。

## 7. 导航策略

`MenuPage.navigation_policy` 决定上下左右怎样选择条目。留空时页面会话使用默认的纵向线性策略 `LinearNavigationPolicy`。策略资源可以在检查器创建，也可以由代码赋值；在页面创建会话前设置最直接。运行中的 `session.policy` 也是公开属性，修改它会立即影响该会话后续移动。多个页面共用同一份资源时，改动也会同时生效。

### 7.1 LinearNavigationPolicy

单列或单行菜单用它：

- `layout_axis = LayoutAxis.VERTICAL`：只响应上、下；向上是向前（索引减），向下是向后（索引加）。
- `layout_axis = LayoutAxis.HORIZONTAL`：只响应左、右；向左是向前（索引减），向右是向后（索引加）。
- `wrap_navigation = true` 时到两端后绕到另一端，`false` 时在边界停下。
- 继承自 `NavigationPolicy` 的 `can_focus_disabled` 控制是否允许聚焦禁用但仍可聚焦的条目。

顺序按照页面收集到的条目顺序，不由屏幕坐标决定。横排菜单记得把 `layout_axis` 改为 `HORIZONTAL`，否则左右键不起作用。

### 7.2 GridNavigationPolicy

用于行列对齐的按钮。为每个 `MenuEntry` 填 `position`，例如三列两行时使用 `Vector2(0, 0)`、`Vector2(1, 0)`、`Vector2(2, 0)`，第二行 y 为 1。坐标是比较用的逻辑坐标，不要求等于实际像素位置。

- 水平移动只在 y 坐标差不超过 `alignment_tolerance`（默认 1.0）的条目里找。
- 竖直移动只在 x 坐标差不超过容差的范围里找。
- 优先选沿按键方向距离最近（正向距离最小）的可聚焦条目。
- `wrap_navigation = true` 时，如果该方向没有正向候选，会在同一行或同一列里取反向最远的位置，形成绕回；`false` 时不绕回。
- 同一格子或与源坐标完全等距的候选不会被选中；重合格子的行为不应作为布局依赖。

### 7.3 SpatialNavigationPolicy

条目位置不规则时用它。它按“方向锥”和横向偏差评分，不要求严格的行列。

- 候选必须位于方向的前方：位置差在方向上的点积大于 0。
- `cone_slope` 默认 1.0，表示每前进 1 个单位，横向最多偏 1 个单位；设为 0 时只接受在同一条轴线上完全对齐的候选。不能把斜后方按钮选中。
- `cross_penalty` 默认 2.0，数值越大越偏好正对按键方向的条目。评分是前进距离加上横向偏差乘该系数，取最小分。
- 没有正向候选时返回 `null`，不绕回。同分时保留页面顺序中较早的条目。

### 7.4 自定义导航策略

继承 `NavigationPolicy`，重写 `find_candidate(p_state, p_from_entry, p_direction)`，返回要聚焦的 `MenuEntryState` 或 `null`。基类已提供方向校验 `is_valid_direction()`、可聚焦性检查 `can_focus_entry()` 和整体检查 `is_valid_move()`。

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

## 8. 条目视图与展示器

### 8.1 默认视图

`MenuEntryView` 是默认的条目节点，继承 `PanelContainer`。`MenuPresenter` 会按会话中的条目创建它，放进 `view_container`，按顺序调用 `apply_state(entry)` 和 `set_focused(focused)`。默认视图支持这些初始外观属性：`preview_label`、`preview_value_text`、`preview_focused`、`preview_enabled`。它们在未绑定栈的编辑器预览中展示效果；运行时显示内容来自条目状态。

默认视图没有为每个条目开放颜色和字体属性。它又在脚本里直接加了 `StyleBox` 和文字颜色的 Theme 覆盖项，所以把 Godot `Theme` 放在菜单上层，并不会改变默认条目的底色、边框、文字颜色或字号。要统一换肤，请使用下面的自定义视图，或复制 `menu_entry_view.gd` 后修改；外围面板、标题和背景仍然可以正常使用 Theme。单个条目的动态内容用 `metadata` 或自己的视图脚本处理。

### 8.2 绑定展示器

`MenuController.setup()` 在 `presenter` 已指定且没有可用的场景宿主接管时调用：

```gdscript
presenter.bind(stack, router, view_container)
```

也可以手动管理：

- `bind(stack, router = null, view_container = null)`：展示器跟随栈顶会话。重复调用会先断开旧绑定并清理旧视图。
- `bind_session(stack, session, router = null, view_container = null)`：把展示器固定到一个指定会话。会话成为栈顶时正常显示，其他会话在栈顶时保持当前状态不响应输入。这是场景子菜单每层各自显示自己的机制。
- `get_presented_session()`：当前真正观察的会话；未固定时通常等于栈顶会话。
- `get_pinned_session()` / `is_pinned_to(session)`：检查固定绑定。
- `get_view(entry_id)`：返回该条目当前的视图控件。
- `refresh()`：按当前会话和容器重新扫描、创建、排序视图。运行时换了 `view_container` 或 `entry_view_factory` 后调用。
- `unbind()`：从栈断开信号、清掉自己的动态视图并取消固定；保留容器引用。

展示器不改变菜单业务状态。鼠标事件交给路由器，业务动作仍由菜单动作处理器完成。

### 8.3 替换条目外观

有三种方式，优先级如下：

1. 容器中已经摆好的预放视图；
2. `MenuPresenter.entry_view_factory` 返回的新控件；
3. `MenuPresenter.entry_view_scene` 指定的场景；
4. 以上都没有时回退到默认 `MenuEntryView`。

`entry_view_scene` 是 `PackedScene`，每个条目实例化一份。`entry_view_factory` 是普通 Callable（不是导出属性），接收一个 `MenuEntryState`，返回新的 `Control`；返回 `null` 或非 Control 时展示器回退到 `entry_view_scene` 或默认视图。按类型选用场景时可以这样写：

```gdscript
const TOGGLE_VIEW: PackedScene = preload("res://ui/menu_toggle_view.tscn")
const VALUE_VIEW: PackedScene = preload("res://ui/menu_value_view.tscn")


func _ready() -> void:
	# 先完成其他初始化，再设置工厂
	controller.setup()
	controller.presenter.entry_view_factory = _create_entry_view
	controller.presenter.refresh()


func _create_entry_view(entry: MenuEntryState) -> Control:
	if entry.kind == &"toggle":
		return TOGGLE_VIEW.instantiate() as Control
	return VALUE_VIEW.instantiate() as Control
```

自定义条目继承 `Control` 或其他 Control 子类即可，不需要继承 `MenuEntryView`。展示器会先调用 `apply_state(entry)`；实现了 `set_focused(focused: bool)` 时还会在焦点变化时调用它。缺少 `set_focused` 不会报错，只是没有焦点外观。有焦点样式时应在 `@tool` 脚本中同时支持编辑器预览。

下面的脚本假设视图场景结构为 `PanelContainer`（挂脚本）→ `HBoxContainer`（命名为 `Row`）→ `Label`（命名为 `Label`）和 `Label`（命名为 `Value`）。根节点保留 `Mouse Filter = Stop`，内部的容器和 Label 设为 `Ignore`，这样悬停和左键仍会落到根节点上。

一个最小的自定义视图脚本：

```gdscript
@tool
class_name MenuValueRow
extends PanelContainer

@export var focused_color: Color = Color("#ffd166")

@onready var _label: Label = $Row/Label
@onready var _value: Label = $Row/Value


func apply_state(entry: MenuEntryState) -> void:
	_label.text = str(entry.metadata.get(&"label", String(entry.id)))
	var value_text: Variant = entry.metadata.get(&"value_text", entry.value)
	_value.text = "" if value_text == null else str(value_text)
	visible = entry.is_visible
	modulate.a = 1.0 if entry.is_enabled else 0.45


func set_focused(focused: bool) -> void:
	self_modulate = focused_color if focused else Color.WHITE
```

脚本的 `@onready` 节点在场景首次进入树后可用，展示器之后才把条目状态交给视图。动态内容可用 `entry.metadata` 中自己的键，例如 `metadata[&"icon"]` 或 `metadata[&"subtitle"]`。

#### 8.3.1 在代码里画底框和焦点色

如果要像默认条目那样有圆角底板、边框和明确的焦点色，可以让视图自己创建 `StyleBoxFlat`。导出颜色后，同一种场景可以在 Inspector 里换一套配色：

```gdscript
@tool
extends PanelContainer

@export var background_color: Color = Color("#141826")
@export var focused_background_color: Color = Color("#303a63")
@export var text_color: Color = Color("#eef2ff")
@export var focused_text_color: Color = Color("#ffe5a3")
@export var accent_color: Color = Color("#ffd166")
@export var corner_radius: int = 12


@onready var _label: Label = $Row/Label
@onready var _value: Label = $Row/Value

var _is_focused: bool = false
var _is_enabled: bool = true


func apply_state(entry: MenuEntryState) -> void:
	_is_enabled = entry.is_enabled
	visible = entry.is_visible
	_label.text = str(entry.metadata.get(&"label", String(entry.id)))
	var value_text: Variant = entry.metadata.get(&"value_text", entry.value)
	_value.text = "" if value_text == null else str(value_text)
	_apply_style()


func set_focused(focused: bool) -> void:
	_is_focused = focused
	_apply_style()


func _apply_style() -> void:
	if not is_node_ready():
		return
	var style: StyleBoxFlat = StyleBoxFlat.new()
	if _is_focused:
		style.bg_color = focused_background_color
		style.border_color = accent_color
		style.set_border_width_all(3)
	else:
		style.bg_color = background_color
		style.border_color = accent_color.darkened(0.65)
		style.set_border_width_all(2)
	style.set_corner_radius_all(corner_radius)
	add_theme_stylebox_override("panel", style)
	var current_text_color: Color = focused_text_color if _is_focused else text_color
	_label.add_theme_color_override("font_color", current_text_color)
	_value.add_theme_color_override("font_color", current_text_color)
	modulate.a = 1.0 if _is_enabled else 0.45
```

把该视图换成 `entry_view_scene`，或作为工厂返回的控件即可：

```gdscript
const MY_ROW: PackedScene = preload("res://ui/my_menu_row.tscn")


func _ready() -> void:
	controller.setup()
	controller.presenter.entry_view_scene = MY_ROW
	controller.presenter.refresh()
```

这个例子把底板和文字颜色都放在 `_apply_style()` 里更新。`apply_state()` 和 `set_focused()` 可能先后到达，统一从这里刷新，外观就不会依赖两个回调的调用顺序。

### 8.4 场景里预先摆好的视图

如果希望每个条目完全由场景设计，直接在 `MenuPresenter.view_container` 下摆好自定义控件（例如固定的下拉框、专用开关或带特效的卡片）。这些控件需要实现：

```gdscript
@tool
extends Control

@export var entry_id: StringName = &"volume"


func get_entry_id() -> StringName:
	return entry_id


func get_view_kind() -> StringName:
	return &""  # 空表示匹配任意 kind；返回具体 kind 时只匹配同类型条目


func apply_state(entry: MenuEntryState) -> void:
	# 按 entry.value、metadata、is_enabled、is_visible 更新界面
	pass


func set_focused(focused: bool) -> void:
	# 可选：实现焦点外观
	pass
```

展示器只扫描 `view_container` 的直接子节点，而且节点必须是 `Control`，有 `get_entry_id()` 和 `apply_state(entry)`。id 为空或重复的预放视图会被忽略。可选 `get_view_kind()` 与条目 kind 不同则不会被采用。预放视图由场景拥有，展示器只采用、显示、隐藏它并更新焦点，不会释放它；`unbind()` 或移除条目后它仍留在容器中，保留原脚本的其他逻辑。用 `refresh()` 可以在改完场景后重新识别这些视图。

同一容器里预放视图和动态创建可以混用：找到匹配 id 的预放视图时优先用它，其余条目再走工厂、场景或默认视图。

### 8.5 展示器反馈

`MenuPresenter` 只有 `feedback_requested(entry_id, reason)` 一个信号。它来自栈的 `action_rejected`，用于界面反馈。视图的悬停和左键操作也经过路由器；关闭 `mouse_input_enabled` 后这两类操作都不会发出。若业务还需要更细的输入观察，连接 `router.intent_generated`；若需要程序化派发结果，直接调用 `stack.dispatch()`。

### 8.6 如何自定义整个菜单的外观

先分清要改的是容器还是条目：

- **页面背景、标题、边框、排版**：直接在你的菜单场景里放 `PanelContainer`、`TextureRect`、`Label` 等普通节点。`MenuPresenter.view_container` 只是放条目的容器，外面长什么样由你的场景决定。这些外围节点可以照常套 Godot Theme、写动画或接自己的脚本。
- **条目的底板、字体、图标、焦点动画**：用 8.3 的自定义 `Control`，或按 Entry ID 预放每项独立设计的控件（8.4）。`entry.kind` 适合按“开关、滑条、按钮”区分；同一个 kind 的不同项目要在 `metadata` 里传 `icon`、`accent` 等字段，再由视图读取。
- **只改默认视图的配色**：`menu_entry_view.gd` 的 `_build_style()` 里放着正常、焦点和禁用三种底板，`_refresh_visuals()` 里放着箭头和文字颜色，`_init()` 里放着字号。可以把脚本复制到自己的目录并改名，再改这些值；直接改 `addons/menu_box/` 里的文件会在插件升级时被覆盖。
- **只在获得焦点时动一下**：在自定义视图的 `set_focused(focused)` 里做 `Tween` 或 `AnimationPlayer` 切换。展示器只负责通知焦点是否到来，不规定动画时长和样式。

换肤时不要只给外层节点设置 `theme` 就期待默认条目变化：默认视图自己用 `add_theme_*_override()` 覆盖了底板、文字色和字号。要么用自定义视图接管这些外观，要么直接改复制的默认视图脚本。

## 9. 编辑器预览与外观

插件脚本带 `@tool`。打开一个包含 `MenuController` 的场景后，控制器会用初始页面的临时预览会话驱动展示器；条目节点上的 `preview_label`、`preview_value_text`、`preview_focused`、`preview_enabled` 决定默认视图在编辑器中的示例外观。编辑页面、条目、策略属性后，控制器会在编辑器中刷新预览。

预览不会创建真实业务会话，不会执行菜单动作，也不会进入用户的 `MenuStack`。根控制器的 `preview_in_editor = false` 可以关闭这项功能。`MenuPresenter.preview_session(session)` 和 `clear_editor_preview()` 是对应底层的展示器接口，一般只供工具脚本使用；业务代码不要依赖预览会话。

默认条目外观是 `PanelContainer`，它的底色、边框、文字颜色和字号由 `MenuEntryView` 脚本直接设置 Theme 覆盖项，不会跟随上层 `Theme` 改变。换肤方法见 8.3 和 8.6。菜单逻辑不负责窗口动画、过场、音效或暂停树；这些由业务脚本处理，通常监听 `MenuStack.changed`、`focus_changed` 或 `action_rejected`。

## 10. 独立场景的子菜单

普通 `MenuPage` 适合一页页替换的菜单。独立场景子菜单适合设置面板、详情页或确认框：每一层是一个自己的 `.tscn`，父界面还在下面显示，各层有自己的 `MenuPresenter`，但都使用同一个 `MenuStack` 和 `MenuContext`。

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

推荐在 `controller.setup()` 前调用 `host.register_submenu()`，或者在宿主的 `submenus` 数组里填 `MenuSceneRegistration`。控制器的 `scene_host` 必须指向宿主，`setup()` 才会让宿主附着并接管页面。

```gdscript
# 第三个参数可省略，默认完全冻结父层
if not host.register_submenu(&"settings", SETTINGS_SCENE):
	return

# 只禁输入，让背景动画继续运行
if not host.register_submenu(&"pause", PAUSE_SCENE, MenuSceneRegistration.ParentMode.INPUT_ONLY):
	return
```

登记要求：`page_id` 非空、场景非空、不能与控制器里已有的普通页面 id 或其他登记重复。宿主附着到控制器时还会在上下文中登记这个页面，所以返回 `MenuResult.push(&"settings", payload)` 时，栈就能创建子会话。`MenuContext.create_session()` 对场景页面使用宿主提供的工厂，而不是调用普通 `MenuPage.create_session()`。

场景在第一次需要时才实例化并加入宿主。实例化后，宿主先查找那一个 `MenuPage` 并核对 id，再收集展示器，然后调用 `MenuPage.create_session(context, payload)`。如果根不是 `Control`、缺少页面、页面 id 不匹配或创建会话失败，本次 `push` 会被拒绝，已显示的菜单和栈保持不变；错误会输出到 Godot 调试器。可以在开发阶段直接运行场景查看节点结构，但只有在宿主中压入时才会得到业务上下文。

`unregister_submenu(page_id)` 在页面没有任何活动层或空闲缓存层时可以注销；仍有活动层时返回 `false`。`host.detach()` 在所有场景子层都退出后才能成功。`MenuSceneHost.get_layer_count(page_id)` 返回该页正在活动的层与空闲缓存层之和，`get_layer_root(session)` 可以取得某会话对应的 `Control`。

### 10.4 层级暂停、隐藏和输入

场景子页可以全屏，也可以是居中的弹窗；宿主只处理层级，不规定子场景的内部布局。每压入一个场景子页：

- 新的场景根显示，只有它对应的会话在共享栈顶，方向、确认、取消和鼠标都只作用于它。
- 下方层的视图仍保留，但不可接收输入。宿主会自动放置输入拦截层，不需要自己加遮罩按钮。
- 下层的暂停方式由**最上面的场景子页登记项**的 `parent_mode` 决定，并统一应用于下面的场景层和 `base_layer`：
  - `FROZEN`（默认）：下层保持可见，场景根的处理模式设为 `PROCESS_MODE_DISABLED`。动画、`Tween`、计时器以及节点输入都停止；原来的处理模式会在恢复显示时还原。
  - `INPUT_ONLY`：下层保持可见并继续运行原来的处理，但输入由拦截图和栈顶层隔离，不能操作下层菜单。
- 根控制器提供的 `controller.presenter` 会被宿主固定到栈顶最近的普通页面会话（没有场景层时就是普通顶层页面）；当最上面是场景子页时，根展示器会隐藏或清空，避免根视图抢走子层的显示。场景子页自己的展示器固定在自己的会话上。弹回根页后，根展示器重新跟随根会话，原焦点和条目状态还在。

截图、标题、背景等非菜单 `Control` 若不属于 `base_layer`，不会由宿主暂停。将它们放进 `BaseLayer`，或者在自己的业务脚本中监听 `layer_activated` / `layer_deactivated` 处理。宿主提供 `layer_activated(page_id, scene_root, session)`、`layer_deactivated(page_id, scene_root, session)` 和 `layer_released(page_id, scene_root)` 三个信号，可用于切换音乐、显示调试信息等。

### 10.5 保持状态和递归打开

返回后子场景的去留由子场景 `MenuPage.reuse_session` 决定：

- `reuse_session = true`（默认）：弹出后该层隐藏并停止处理，保留在空闲缓存里，`layer_released` 不发出。再次压入同一 id 时，宿主优先取回一个空闲层，复用原场景、原会话与原展示器。焦点、值、动画状态都保持，`session_created` 不会再次触发，新传入的 payload 也不会自动覆盖旧状态。
- `reuse_session = false`：弹出后隐藏、发出 `layer_released` 并释放场景；下次压入重新实例化，重新创建会话和展示器，得到初始状态。

同一个页面正处于活动状态时再次 `push` 同一个 page_id，不会占用原活动层。宿主会实例化另一个场景和 `MenuPage`，创建独立的 `MenuSession`，因此“设置里再次打开设置”这类递归可以任意继续，每层可分别取消、返回和带不同数据。等各层依次弹出后，空闲层按照后进先出的顺序被下次打开取用。

父页的返回值不要求子层一定自己发；父控制器连接 `stack.submenu_returned` 即可，调用 `MenuResult.pop(data)` 或 `cancel_requested(data)` 的子层会带上自己的结果。注意普通页面也共用这个信号，最好用 `child_page_id` 过滤。

## 11. 内置示例和测试

`tests/scenes/menu_box_test.tscn` 是一个普通菜单示例，包含多种条目和页面切换；`tests/scenes/menu_scene_stack_test.tscn` 展示场景式子菜单：根页 → 设置/档案 → 高级选项，包含返回数据、取消、递归、子页 `reuse_session = false`、背景动画继续的 `INPUT_ONLY` 模式和鼠标开关。两个场景都可以在 Godot 中打开后按 F6 运行，也可以用主场景运行。

在项目根目录执行无头测试：

```powershell
godot --headless --path . --script res://tests/run_tests.gd
```

如果 `godot` 不在 PATH 中，把命令开头的 `godot` 换成编辑器可执行文件的完整路径。测试覆盖状态与会话、动作结果、三种导航策略、展示器、输入路由、普通菜单集成、场景子菜单的冻结/返回值/递归/释放/鼠标恢复和键盘模式。新增功能时优先在 `tests/cases/` 添加对应测试，确保该命令仍以退出码 0 完成。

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
| 改了 `entry.metadata` 但界面不刷新 | 值变化用 `session.set_entry_value()`；只改显示数据后调用 `session.upsert_entry(entry)`。直接改 `state.entries` 或写字段不会自动通知。 |
| 禁用条目仍能被选中 | 策略资源里的 `can_focus_disabled` 是否为 `true`；想完全跳过则设条目的 `can_focus = false` 或 `is_visible = false`。 |
| `MouseButton` 或方向键没反应 | 线性纵向策略不响应左右；线性横向策略不响应上下；网格/空间策略依赖 `position`。确认 `navigation_policy` 设在了正确页面。另检查是否有其他 Control 在 `_unhandled_input` 前消耗了按键。 |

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

`MenuEntry`：`entry_id`、`kind`、`value`、`label`、`value_text`、`is_enabled`、`is_visible`、`can_focus`、`position`、`extra`，以及 `to_state() -> MenuEntryState`。

`MenuEntryState`：字段 `id`、`kind`、`is_enabled`、`is_visible`、`can_focus`、`value`、`position`、`metadata`。构造 `MenuEntryState.new(id = &"", kind = &"button", value = null)`。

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

`MenuState` 字段包括 `page_id`、`entries: Array[MenuEntryState]`、`focus_id`；常用方法为 `find_entry(id)`、`get_entry_ids()`、`get_focused_entry()`、`can_focus_entry(entry, allow_disabled_focus = false)`、`set_focus(id, allow_disabled_focus = false)`、`ensure_valid_focus(anchor_index = -1, allow_disabled_focus = false)`、`replace_entries(entries, allow_disabled_focus = false)`、`upsert_entry(entry, allow_disabled_focus = false)`、`remove_entry(id, allow_disabled_focus = false)`。业务代码优先调用会话的对应方法，让通知和焦点修复一起完成。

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

`MenuEntryView` 的常用方法：`apply_state(entry)`、`set_focused(focused)`、`set_enabled(enabled)`、`get_entry_id()`、`get_view_kind()`、`get_label_text()`、`get_value_text()`。默认 `get_view_kind()` 为空，表示通配。

```gdscript
class NavigationPolicy
    @export var can_focus_disabled: bool
    func find_candidate(state: MenuState, from_entry: MenuEntryState, direction: Vector2i) -> MenuEntryState
    func is_valid_direction(direction: Vector2i) -> bool
    func can_focus_entry(state: MenuState, entry: MenuEntryState) -> bool
    func is_valid_move(state: MenuState, from_entry: MenuEntryState, direction: Vector2i) -> bool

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
```

前三者都继承 `NavigationPolicy`，都支持 `can_focus_disabled`。`LinearNavigationPolicy` 默认纵向，另外两种必须为条目设置有意义的 `position`。

```gdscript
class MenuSceneHost
    signal layer_activated(page_id: StringName, scene_root: Control, session: MenuSession)
    signal layer_deactivated(page_id: StringName, scene_root: Control, session: MenuSession)
    signal layer_released(page_id: StringName, scene_root: Control)
    @export var submenus: Array[MenuSceneRegistration]
    @export var base_layer: Control
    func attach(controller: MenuController) -> bool
    func detach() -> bool
    func is_attached() -> bool
    func register_submenu(
        page_id: StringName,
        scene: PackedScene,
        parent_mode: MenuSceneRegistration.ParentMode = MenuSceneRegistration.ParentMode.FROZEN,
    ) -> bool
    func unregister_submenu(page_id: StringName) -> bool
    func get_layer_root(session: MenuSession) -> Control
    func get_layer_count(page_id: StringName) -> int
    func get_input_blocker() -> Control

class MenuSceneRegistration
    enum ParentMode { FROZEN, INPUT_ONLY }
    @export var page_id: StringName
    @export var scene: PackedScene
    @export var parent_mode: ParentMode
    static func create(page_id: StringName, scene: PackedScene, parent_mode: ParentMode = ParentMode.FROZEN) -> MenuSceneRegistration
```

宿主附着后也可以继续调用 `register_submenu`，新登记会立即写入当前上下文；但正在存在活动层时不能注销该子页。`attach()` 通常不用手动调用，给控制器设置 `scene_host` 后 `setup()` 会完成附着。

### 13.5 插件文件

| 路径 | 内容 |
| --- | --- |
| `addons/menu_box/core/menu_entry_state.gd` | 条目运行时数据 |
| `addons/menu_box/core/menu_state.gd` | 一页条目集合与焦点维护 |
| `addons/menu_box/core/menu_session.gd` | 会话意图、条目操作和通知 |
| `addons/menu_box/core/menu_stack.gd` | 会话栈、结果应用、子菜单返回 |
| `addons/menu_box/core/menu_context.gd` | 页面、动作、服务注册表 |
| `addons/menu_box/core/menu_intent.gd` | 输入意图 |
| `addons/menu_box/core/menu_result.gd` | 动作结果与拒绝原因 |
| `addons/menu_box/components/menu_entry.gd` | 条目检查器节点 |
| `addons/menu_box/components/menu_page.gd` | 页面节点和会话缓存 |
| `addons/menu_box/components/menu_controller.gd` | 控制器 |
| `addons/menu_box/components/menu_input_router.gd` | 输入路由器 |
| `addons/menu_box/components/menu_scene_host.gd` | 场景子菜单宿主 |
| `addons/menu_box/components/menu_scene_registration.gd` | 子菜单登记资源 |
| `addons/menu_box/navigation/` | 导航策略基类与三种内置策略 |
| `addons/menu_box/views/menu_presenter.gd` | 展示器 |
| `addons/menu_box/views/menu_entry_view.gd` | 默认条目视图 |
| `tests/cases/` | 单元与集成测试 |
| `tests/scenes/` | 可操作的示例场景 |
