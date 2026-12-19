# MenuBox 使用手册

本文档面向第一次接入 MenuBox 的 Godot 4.8 使用者，先说明怎样做出一个能运行的菜单，再说明所有组件、运行时接口和场景式多层菜单。文中的 `res://addons/menu_box/` 是插件目录，实际节点名可以按项目习惯修改。

## 1. 它能做什么

MenuBox 把菜单分成五层：

| 层 | 代表类型 | 职责 |
|:--|:--|:--|
| 声明 | `MenuEntry`、`MenuPage` | 在场景中写条目初始值、启用状态和页面配置 |
| 状态 | `MenuEntryState`、`MenuState` | 保存当前条目、焦点和值，不持有节点 |
| 会话 | `MenuSession` | 对一次逻辑页面交互处理意图、移动焦点、修改条目 |
| 流程 | `MenuStack`、`MenuContext` | 一个共享栈管理页面叠放；上下文注册动作、页面和服务 |
| 显示与输入 | `MenuInputRouter`、`MenuPresenter` | 输入转成意图；会话状态驱动视图 |

默认的页面切换发生在同一个 `MenuStack` 中：压栈保留下层会话，弹栈恢复原来的焦点和值。需要“每个子菜单是一份独立 `.tscn`、下层留着可见但不响应”的界面时，再加上 `MenuSceneHost`。它不创建第二套栈，而是让每个场景层拥有自己的隔离展示器并共享同一个栈。

## 2. 安装与目录

1. 把 `addons/menu_box/` 整个复制到目标项目的 `addons/` 下。
2. 在「项目 → 项目设置 → 插件」中启用 **MenuBox**。插件不注册 autoload，也不自动写入输入映射。
3. 在项目设置的 Input Map 中准备六个动作，或修改路由器的动作名来匹配已有动作：`confirm`、`cancel`、`move_up`、`move_down`、`move_left`、`move_right`。示例项目使用方向键移动、`Z` 或 `Enter` 确认、`X` 或 `Escape` 取消。

目录说明：

- `addons/menu_box/components/`：场景组件、控制器、场景宿主和登记资源。
- `addons/menu_box/core/`：数据、会话、栈、上下文、意图和结果。
- `addons/menu_box/navigation/`：线性、网格、自由空间导航策略。
- `addons/menu_box/views/`：展示器和默认条目视图。
- `addons/menu_box/icons/`：20 枚与脚本绑定的 SVG 图标。
- `tests/scenes/menu_box_test.tscn`：基础功能演示，也是本仓库主场景。
- `tests/scenes/menu_scene_stack_test.tscn`：场景式子菜单演示和综合验证入口。

## 3. 最小可运行菜单

### 3.1 场景结构

在 `Control` 或任意包含界面的场景中放以下节点。`MenuPage` 和 `MenuEntry` 是普通 `Node`，不是绘制控件；真正的按钮外观由 `MenuPresenter` 创建或采用。

```text
Main (Control，挂业务脚本)
├── Background (Control，可选：整个基础界面壳层)
├── MenuPages (Node，仅用于分组)
│   └── Root (Node，脚本 MenuPage)
│       ├── PlayEntry (Node，脚本 MenuEntry)
│       └── QuitEntry (Node，脚本 MenuEntry)
├── MenuInputRouter (Node，脚本 MenuInputRouter)
├── MenuPresenter (Node，脚本 MenuPresenter)
└── MenuController (Node，脚本 MenuController)
```

推荐给每个 `MenuEntry` 一个可读节点名，并设置唯一 `entry_id`。节点名与 `entry_id` 不是同一个东西：动作登记、视图对应和焦点保存都使用 `entry_id`。

### 3.2 配置节点

`Main` 根节点可以是 `Control`，也可以单纯是业务 `Node`；下面以 `Control` 表示根业务节点。

| 节点 | 关键属性 | 示例 |
|:--|:--|:--|
| `MenuController` | `initial_page_id` | `root` |
|  | `router`、`presenter` | 指向同级的路由器、展示器；留空时只查找控制器后代 |
| `MenuPresenter` | `view_container` | 条目视图容器，例如一个 `VBoxContainer` |
|  | `entry_view_scene` | 可选的自定义视图场景；留空时使用默认 `MenuEntryView` |
| `MenuInputRouter` | 六个动作名 | 与 Input Map 一致 |
| `MenuPage` | `page_id` | `root`，与 `initial_page_id` 一致 |
|  | `initial_focus_id` | 首次进入聚焦的 `entry_id`，空时取第一个可聚焦条目 |
|  | `navigation_policy` | 留空为默认纵向线性导航 |
| `MenuEntry` | `entry_id` | 页面内唯一，例如 `play` |
|  | `label`、`value_text` | 显示文字与右值文字 |
|  | `kind` | 业务视图类型，默认 `button` |
|  | `value` | 任意类型的初始值 |
|  | `is_enabled`、`is_visible`、`can_focus` | 初始可确认、可见、可聚焦状态 |
|  | `position` | 网格/空间导航使用的逻辑坐标 |
|  | `extra` | 额外元数据，空键和空值忽略 |

`MenuController` 默认 `auto_setup = true`：子节点先完成 `_ready`，然后控制器的 `_ready` 调用 `setup()`。`setup()` 会：

1. 创建 `MenuContext` 与唯一 `MenuStack`；
2. 递归收集控制器子树里的 `MenuPage`，注册各自的 `page_id`；
3. 把栈交给路由器；
4. 若配置了 `MenuSceneHost` 则先让宿主接入；
5. 压入 `initial_page_id`，发出 `setup_completed`。

`setup()` 是幂等的，重复调用不会重新建栈。需要自己控制顺序时（尤其是使用场景宿主时），把 `auto_setup` 设为 `false`，在父节点 `_ready()` 中显式调用。

### 3.3 登记动作

业务动作签名固定为：

```gdscript
func _on_entry(context: MenuContext, entry: MenuEntryState) -> MenuResult:
	return MenuResult.none()
```

在 `MenuContext` 中按页面和条目登记，或作为全局动作回退：

```gdscript
extends Control


const PAGE_ROOT: StringName = &"root"


func _ready() -> void:
	var controller: MenuController = $MenuController as MenuController
	if not controller.setup():
		return
	controller.context.register_page_action(PAGE_ROOT, &"play", _on_play)
	controller.context.register_page_action(PAGE_ROOT, &"quit", _on_quit)


func _on_play(_context: MenuContext, _entry: MenuEntryState) -> MenuResult:
	return MenuResult.push(&"settings", {"tab": &"audio"})


func _on_quit(_context: MenuContext, _entry: MenuEntryState) -> MenuResult:
	get_tree().quit()
	return MenuResult.none()
```

`register_page_action(page_id, entry_id, callable)` 优先于 `register_action(action_id, callable)`。后者把条目的 `entry_id` 当作全局动作名，适合多个页面共用的行为。还可以用 `register_service(id, object)` / `get_service(id)` 把存档、音频等对象挂在共享上下文，避免业务动作访问全局单例。`unregister_page_action`、`unregister_action`、`unregister_service` 负责移除。

## 4. 输入、焦点与鼠标

`MenuInputRouter` 只读取 `_unhandled_input` 中按下的动作，不读取状态也不切页。默认映射为：

| 动作 | 意图 |
|:--|:--|
| `confirm` | `MenuIntent.confirm()`，确认当前焦点 |
| `cancel` | `MenuIntent.cancel()`，请求返回 |
| `move_up/down/left/right` | 对应方向的 `MenuIntent.move()` |

也可以关闭 `enabled`，或直接调用 `route_intent(MenuIntent...)`、`focus_entry(entry_id)`、`activate_entry(entry_id)`。`intent_generated` 会在交给栈前发出，适合做输入记录或音效。

`MenuPresenter` 在绑定时取得路由器。它把鼠标悬停转成 `focus` 意图，把鼠标左键点击转成 `activate` 意图。没有可用焦点、目标隐藏/不可聚焦/禁用、动作未登记或动作返回值非法时会发出 `feedback_requested(entry_id, reason)`；可以在业务节点上连接它来播放拒绝音效或抖动。

### 4.1 仅键盘操作：关闭鼠标

只需要键盘（或手柄等已映射到同一 InputMap 动作的输入）操作菜单时，把路由器的
`mouse_input_enabled` 设为 `false`。该属性默认是 `true`，可在 Inspector 中修改，也可以在运行时切换：

```gdscript
@onready var router: MenuInputRouter = $MenuInputRouter


func enable_keyboard_only() -> void:
	router.mouse_input_enabled = false


func restore_mouse() -> void:
	router.mouse_input_enabled = true
```

- 关闭后，展示器不把条目视图的 `mouse_entered` 和左键 `gui_input` 转成 `MenuIntent`；
  `focus_entry(entry_id)` 与 `activate_entry(entry_id)` 也会直接返回 `false`，不发出 `intent_generated`。
- `route_event()`、`route_intent()`、键盘和手柄输入以及菜单栈、会话、导航策略均不受影响。
  `enabled` 仍是总开关；需要“只用键盘”时保留 `enabled = true`，只关闭 `mouse_input_enabled`。
- 关闭鼠标不会清除当前焦点，也不会改动页面、条目值、视图或菜单栈。重新打开后不需要重新绑定，
  后续指针操作即可恢复。
- 该开关只影响 MenuBox 对指针意图的处理，不会隐藏系统鼠标指针，也不会修改视图的 `mouse_filter`。
  它不需要逐页配置：场景式子菜单共用同一个 `MenuInputRouter`，所以关闭一次即对根页与全部叠加层生效；
  需要局部限制时，应在业务层自行决定何时切换该属性。
- 若要彻底停用输入路由（键盘、鼠标和直接意图全部停止），才使用 `enabled = false`。

对“禁用但允许被聚焦”的条目，在导航策略上设置 `can_focus_disabled = true`。禁用条目能获得焦点却不能确认，确认会被拒绝为 `ENTRY_DISABLED`。

## 5. 动作结果与页面切换

动作必须返回 `MenuResult`。常用工厂：

| 工厂 | 含义 |
|:--|:--|
| `MenuResult.none()` | 操作完成但不切换页面；例如滑条改值、开关翻转 |
| `MenuResult.push(page_id, payload = null)` | 把新页面压到栈顶；下层保留 |
| `MenuResult.pop(return_value = null)` | 弹出当前页并把可选返回值交给父页；根页不会真的弹出 |
| `MenuResult.cancel_requested(return_value = null)` | 请求取消并返回；在子页同样弹出，但通知中的 `cancelled` 为 `true` |
| `MenuResult.replace(page_id, payload = null)` | 用新页面替换当前顶层，下层不受影响 |
| `MenuResult.rejected(entry_id, reason)` | 明确拒绝；发出拒绝通知 |

`payload` 是压入或替换页面时传入页面的数据，放在结果的 `payload`；`return_value` 是返回上一层时交给父页的数据，放在 `return_value`，两者都是 `Variant`，可用字典、数组、资源或自定义对象。动作只在同步回调中执行；`MenuStack.dispatch()` 处理期间不能从业务回调直接再次修改栈，否则会得到 `BUSY` 或失败。要改变页面，应返回 `MenuResult`，不要直接调用 `stack.pop()`。

`PUSH` 的目标不存在时会被拒绝为 `PAGE_NOT_FOUND`；动作返回的不是 `MenuResult` 时是 `INVALID_ACTION_RESULT`；没有登记处理器的提交是 `ACTION_NOT_FOUND`。其他拒绝原因包括 `NO_FOCUS`、`INVALID_DIRECTION`、`ENTRY_NOT_FOUND`、`ENTRY_HIDDEN`、`ENTRY_NOT_FOCUSABLE`、`ENTRY_DISABLED`。

## 6. 会话状态与动态条目

每个活动页面都有一个 `MenuSession`。业务动作通常先取当前栈顶：

```gdscript
var session: MenuSession = controller.stack.get_active_session()
var entry: MenuEntryState = session.get_entry(&"volume")
session.set_entry_value(&"volume", 80)
entry.metadata[&"value_text"] = "80%"
session.set_entry_value(&"volume", 80)
```

最后一条调用在元数据更新后发出状态变更，展示器随即读取最新的 `metadata[&"value_text"]`。更一般地，推荐先改 `entry.metadata`（例如 `label`、`value_text`），再用会话 setter 触发同步和焦点修复。

`MenuSession` 的公开方法：

| 方法 | 作用 |
|:--|:--|
| `get_entry(id)` / `get_focused_entry()` | 取得运行时条目或当前焦点条目 |
| `set_focus(id)` | 聚焦可用条目，空 id 清除焦点 |
| `set_entry_value(id, value)` | 修改值 |
| `set_entry_enabled(id, bool)` | 禁用/启用，焦点失效时自动修复 |
| `set_entry_visible(id, bool)` | 显示/隐藏，隐藏项不能被聚焦 |
| `set_entry_focusable(id, bool)` | 单独控制能否获得焦点 |
| `set_entry_position(id, Vector2)` | 更新逻辑位置，供网格/空间导航使用 |
| `refresh_focus()` | 当前焦点失效时重新选择最近可用条目 |
| `replace_entries(entries)`、`upsert_entry(entry)`、`remove_entry(id)` | 批量替换、增改、移除条目 |

`MenuState` 是背后的纯数据对象，`session.state.find_entry(id)`、`session.state.entries`、`session.state.focus_id` 可读取；直接读写 `entry` 的对象属性不会自动发信号，运行时修改请优先使用会话方法。

### 6.1 页面缓存

`MenuPage` 的 `reuse_session` 默认为 `true`，每个页面对象会缓存它的首个运行时会话。普通流程中返回时页面从栈中弹出，旧会话仍被页面缓存；再次压入时 `MenuPage.create_session` 返回同一对象，所以原焦点、值、禁用状态都在。调用 `page.invalidate()` 丢弃缓存，下一次进入重新读取初始 `MenuEntry` 声明。`reuse_session = false` 时每次进入都创建新会话。

新会话创建后、入栈前，`MenuPage.session_created(session, payload)` 发出。可以在子菜单场景脚本中监听它，用载荷修改标题、初始焦点或条目：

```gdscript
func _ready() -> void:
	($MenuPage as MenuPage).session_created.connect(_on_session_created)


func _on_session_created(session: MenuSession, payload: Variant) -> void:
	if payload is Dictionary and payload.has("focus"):
		session.set_focus(StringName(str(payload["focus"])))
```

注意 `payload` 只在创建新会话时送达；缓存复用不会再次发出 `session_created`。如果业务必须每次进入根据载荷改变状态，使用 `reuse_session = false` 或在压入前主动修改要复用的会话。

## 7. 导航策略

`MenuPage.navigation_policy` 是 `NavigationPolicy` 资源，可共享。留空时 `MenuSession` 创建 `LinearNavigationPolicy`，默认纵向、首尾回绕、不聚焦禁用项。

| 策略 | 可配置属性 | 行为 |
|:--|:--|:--|
| `LinearNavigationPolicy` | `layout_axis`：`HORIZONTAL` / `VERTICAL`；`wrap_navigation` | 按状态列表顺序，只响应同轴方向；越界且不回绕时无候选 |
| `GridNavigationPolicy` | `wrap_navigation`、`alignment_tolerance`（默认 1.0） | 按条目 `position`：横向只匹配同一行，纵向只匹配同一列；先找最近，无候选时若开启回绕则从同行/列另一端找 |
| `SpatialNavigationPolicy` | `cone_slope`（默认 1.0）、`cross_penalty`（默认 2.0） | 自由布局：从方向锥形范围选前向距离和横向偏移综合评分最低项；不回绕 |

所有策略继承 `NavigationPolicy`，拥有 `can_focus_disabled`。隐藏、不可聚焦、以及（默认）禁用的条目会被跳过。可以向 `MenuSession.new(state, policy)` 传入自定义策略；实现新布局时继承 `NavigationPolicy` 并覆写 `find_candidate(state, from_entry, direction)`。

## 8. 展示器与自定义视图

`MenuPresenter` 的连接方式：

```gdscript
presenter.bind(stack, router, view_container)
presenter.bind_session(stack, session, router, view_container)
presenter.unbind()
```

- `bind` 跟随栈顶会话，是普通单层菜单的默认方式。
- `bind_session` 固定观察一个会话，忽略栈顶切换；这是宿主为每个场景层设置隔离展示器时使用的方式。未连接宿主时可以手动使用它做预览或分屏。
- `get_view(entry_id)` 返回当前视图控件；`get_presented_session()` 返回实际展示的会话。`refresh()` 在更换容器或工厂后重建视图。
- `entry_view_factory: Callable` 接收 `MenuEntryState` 并返回 `Control`，优先级高于 `entry_view_scene`，再高于默认 `MenuEntryView`。
- 视图容器里预先放好的控件若实现 `get_entry_id()` 和 `apply_state(entry)`（以及可选 `get_view_kind()`），会被展示器采用而不重复创建；采用后由场景负责其生命周期。普通按钮节点不具备这些协议，不会自动被识别。

默认 `MenuEntryView` 从 `MenuEntryState.metadata` 读取 `label` 与 `value_text`，缺省显示 `id` 与 `value`；具有 `apply_state(entry)`、`set_focused(bool)`、`set_enabled(bool)`、`get_entry_id()`、`get_label_text()`、`get_value_text()`、`is_focused()`、`is_enabled()` 等接口。自定义视图只需实现 `apply_state(entry)`，聚焦要响应的另实现 `set_focused(bool)`。可在 `MenuEntry.extra` 或动作里设置元数据：

```gdscript
entry.metadata[&"label"] = "主音量"
entry.metadata[&"value_text"] = "80%"
```

`MenuEntry.kind` 用于区分业务视图种类；同一个 id 的视图若 kind 改变，展示器会按新种类重建。

## 9. 场景式子菜单：`MenuSceneHost`

这一节是“独立 `.tscn` 子菜单”的完整说明。核心规则：**共享逻辑栈，每层独立展示；父层保留，顶层独占输入。**

### 9.1 场景布局

推荐把宿主放在与基础层同级的全屏位置，且宿主本身不参与基础层的冻结：

```text
MenuRoot (Control，全屏)
├── BaseLayer (Control，整个根菜单界面)
├── MenuSceneHost (Control，全屏叠加层，脚本 MenuSceneHost)
├── MenuInputRouter
├── MenuPresenter (根展示器)
└── MenuController
```

在 `MenuController` 上设置 `scene_host = NodePath("../MenuSceneHost")`（或在脚本里赋对象），并设 `auto_setup = false`。推荐在根 `_ready()` 中按顺序登记、`setup()`、登记动作、连接信号。也可以把登记直接写进 `MenuSceneHost.submenus`，让控制器的 `setup()` 自动注册；手动登记必须在 `setup()`/`attach()` 之前完成。

`MenuSceneHost` 是 `Control`。建议让它全屏、`mouse_filter = MOUSE_FILTER_IGNORE` 或按需要处理，`base_layer` 显式指向 `BaseLayer`。不设置 `base_layer` 时回退固定根展示器的 `view_container`，只覆盖条目容器，其他基础界面控件仍会继续处理；如果不希望如此，请显式给出整个基础菜单壳层。`base_layer` 不能是宿主自身、祖先或后代，否则冻结会被跳过并告警。

### 9.2 登记子菜单

可以用导出数组在检查器登记，也可以运行时用资源工厂：

```gdscript
@export var submenus: Array[MenuSceneRegistration] = []
```

每个 `MenuSceneRegistration` 有：

- `page_id: StringName`：与子场景内 `MenuPage.page_id` 必须完全相同，不能与基础页面冲突。
- `scene: PackedScene`：子场景，根必须是 `Control`。
- `parent_mode`：`FROZEN`（默认）或 `INPUT_ONLY`。

运行时登记：

```gdscript
host.base_layer = $BaseLayer
if not host.register_submenu(&"settings", preload("res://menus/settings.tscn")):
	return
if not host.register_submenu(
	&"profile",
	preload("res://menus/profile.tscn"),
	MenuSceneRegistration.ParentMode.INPUT_ONLY,
):
	return
if not controller.setup():
	return
```

`register_submenu(page_id, scene, parent_mode = FROZEN) -> bool` 要求 id 非空、场景非空且没有重复。已连接时立即验证并注册上下文页面工厂，失败不会污染原登记。未连接时先保存登记，等 `attach(controller)`/控制器 `setup()` 时统一验证。`unregister_submenu(page_id)` 在该页仍有活动层时拒绝；否则移除登记、释放空闲层并注销页面工厂。重复登记同名页面是错误。

### 9.3 子场景必须满足的约束

宿主实例化场景后放在自己下面。子场景根节点必须是 `Control`，其中必须**恰好包含一个** `MenuPage`（可以在根、子节点或更深层），其 `page_id` 与登记值一致；缺少/多个页面或 id 不一致时创建失败，宿主会释放新场景并拒绝压入。

每个子场景里的 `MenuPresenter` 由宿主自动收集并用 `bind_session(stack, 本层session, controller.router, presenter.view_container)` 固定绑定，无需手动绑定。场景里可以有多个展示器，但都固定看同一个本层会话。动作仍注册在根控制器的共享 `context` 上。

```text
settings.tscn（根 Control）
├── Dimmer (ColorRect，可选遮罩)
├── Panel
│   ├── Title
│   └── Entries (VBoxContainer)
├── MenuPresenter（view_container = Entries）
└── MenuPage（page_id = settings，reuse_session = true）
    ├── Volume (MenuEntry，kind = slider)
    ├── Music (MenuEntry，kind = toggle)
    ├── Confirm (MenuEntry)
    └── Cancel (MenuEntry)
```

这就是仓库里 `tests/scenes/menu_stack_settings.tscn` 的结构。`Dimmer.mouse_filter` 可设为忽略，保证顶层区域仍能接收需要的鼠标；宿主另有一个位于顶层场景下方、覆盖全宿主区域的输入拦截层，负责挡住父层点击。

### 9.4 运行流程：打开、冻结、返回

1. 父页某个动作返回 `MenuResult.push(&"settings", {"focus": "volume"})`。
2. 共享栈向上下文请求创建 `settings`。若该页有空闲且复用的层，直接取回；否则宿主实例化已登记场景、创建该页面的 `MenuSession`，把层挂在宿主下并压入同一个栈。
3. 宿主同步层状态：顶层场景显示并恢复其原始 `process_mode`；下层仍保持可见。顶层登记为 `FROZEN` 时，下层场景和 `base_layer` 都被设为 `PROCESS_MODE_DISABLED`；`INPUT_ONLY` 时它们保持原处理模式，只靠输入拦截层和栈顶派发隔离输入。
4. 子页动作返回 `MenuResult.pop(return_value)`，或 `MenuResult.cancel_requested(return_value)`。栈弹出子会话、恢复父会话，宿主隐藏或释放子层并解除冻结。
5. 栈发出 `submenu_returned`，父业务脚本读取返回值。

父层没有被销毁或切换；根展示器不会被清空，它只固定展示栈内最上面的非场景页面。子场景各自的展示器展示各自层，所以栈顶变化不会让下层视图消失。

父层“冻结”的范围：

- `FROZEN`：整层 `base_layer` 和所有下方场景根的节点处理（`_process`、输入、计时器、动画、Tween 等）暂停，仍可见。
- `INPUT_ONLY`：仅禁止下层菜单输入；下层和基础层动画等处理继续。
- 两种模式都只有顶层能收到共享栈的有效输入；宿主内部输入拦截层位于顶层场景下方，防止点击穿透。键盘由共享路由器派发到栈顶会话。
- 顶层自身保持 `process_mode` 的原始设置。宿主场景层由活跃层同步驱动；请在退出前正常 `detach()` 或让节点随场景树释放。

### 9.5 返回值与信号

`MenuResult` 的 `pop(return_value)` 与 `cancel_requested(return_value)` 都会把 `return_value` 原样放进 `MenuStack.submenu_returned`：

```gdscript
signal submenu_returned(
	child_page_id: StringName,
	child_session: MenuSession,
	parent_session: MenuSession,
	return_value: Variant,
	cancelled: bool,
)
```

- `child_page_id` 是刚弹出的子页面 id；`child_session` 是旧的子会话；`parent_session` 是重新成为栈顶的父会话。
- 正常 `pop` → `cancelled = false`；`cancel_requested` → `cancelled = true`；两者都可携带任意数据。
- 父会话及其焦点、条目值本来就是栈里保存的对象，弹出后自然恢复。
- 栈从深度 1 直接 `pop()`、`replace()`、`clear()` 或替换普通页面不发这个返回通知；只有存在父会话、子会话被弹出时才发。根页动作返回 `pop`/`cancel_requested` 不会弹出根也不会通知父页（因为没有父页）。
- 接收时可按 `child_page_id` 区分来源，即使同一页面递归嵌套，会话对象也能区分具体哪一层。

```gdscript
func _ready() -> void:
	controller.stack.submenu_returned.connect(_on_submenu_returned)


func _on_submenu_returned(
	child_page_id: StringName,
	_child_session: MenuSession,
	_parent_session: MenuSession,
	return_value: Variant,
	cancelled: bool,
) -> void:
	if child_page_id == &"settings" and not cancelled and return_value is Dictionary:
		apply_settings(return_value)
```

子菜单代码只需要“确认/取消”处理器：

```gdscript
func _on_confirm(_context: MenuContext, _entry: MenuEntryState) -> MenuResult:
	var session: MenuSession = controller.stack.get_active_session()
	return MenuResult.pop({"saved": true, "volume": session.get_entry(&"volume").value})


func _on_cancel(_context: MenuContext, _entry: MenuEntryState) -> MenuResult:
	return MenuResult.cancel_requested({"saved": false})
```

### 9.6 会话复用、递归打开与销毁

宿主按“一个场景实例 + 一个会话”为一层管理，不按页面 id 共享唯一实例。

- `MenuPage.reuse_session = true`：该层弹出后，根节点隐藏并 `process_mode = DISABLED`，会话和节点一起放进该页面的空闲缓存。下次打开同页优先取最近归还的实例，原页面状态、输入框内容、控件状态都在。`session_created` 不会重发；`payload` 也不会自动重新应用。
- `reuse_session = false`：弹出后隐藏节点并 `layer_released`，随后从宿主移除并 `queue_free`；下次打开是全新场景、全新会话和初始值。
- 同一页面已经有一层在活动中时再次 `push` 同 id：不能复用正在使用的那层，所以会实例化第二个场景和会话。因此 `设置 → 设置 → 设置` 递归可以工作；每层返回各自恢复。
- 缓存池取最近归还的那层；若需要确保“每次全新”，设页面的 `reuse_session = false`。
- 控制器销毁或 `detach()` 时，宿主断开信号、释放所有场景层、恢复基础层原处理模式并注销页面工厂。

宿主公开 API：

| 方法与属性 | 说明 |
|:--|:--|
| `submenus: Array[MenuSceneRegistration]` | 检查器登记列表 |
| `base_layer: Control` | 被暂停/恢复的基础整层根节点 |
| `controller: MenuController` | attach 成功后的共享控制器 |
| `attach(controller) -> bool` | 连接已 `setup` 的控制器；失败整体回滚。重复连接同一控制器幂等 |
| `detach() -> bool` | 断开并释放全部层；仍有活动场景层时拒绝返回 false |
| `is_attached() -> bool` | 是否已接入 |
| `register_submenu(page_id, scene, parent_mode = FROZEN) -> bool` | 运行时登记 |
| `unregister_submenu(page_id) -> bool` | 活动层存在时拒绝，否则移除 |
| `get_layer_root(session) -> Control` | 取活动或空闲会话对应的场景根，已释放或不存在返回 null |
| `get_layer_count(page_id) -> int` | 该页当前保留的层数，包含活动层与空闲缓存 |
| `get_input_blocker() -> Control` | 内部输入拦截控件，只有顶层场景存在时可见 |

宿主信号：

- `layer_activated(page_id, scene_root, session)`：某场景层成为活动顶层时发出。
- `layer_deactivated(page_id, scene_root, session)`：原本活动的层被上方新层覆盖或被回收时发出。
- `layer_released(page_id, scene_root)`：不缓存的层被真正释放前发出；不要在处理器里继续保存即将释放的节点引用。

### 9.7 常见配置错误

| 症状 | 检查 |
|:--|:--|
| `MenuController 无法连接场景式子菜单宿主` | 宿主登记缺少 id/scene、id 重复或与基础页冲突；确保 `base_layer` 正确并在 `setup` 前登记 |
| 压入报 `PAGE_NOT_FOUND` | 登记在 `attach/setup` 之后才加、页面 id 拼错或工厂返回 null |
| 子场景报“必须恰好包含一个 MenuPage” | 根不是 Control、没有 MenuPage 或有多于一个；`MenuPage.page_id` 是否等于登记值 |
| 子界面不显示/两层都可见 | 子场景需要有自己的 `MenuPresenter` 与正确 `view_container`；不要手动把宿主收集的展示器再 `bind` 成跟栈顶 |
| 返回后值或焦点丢了 | 是否把 `MenuPage.reuse_session` 设为 false；是否正确返回 `MenuResult.pop` 而非在回调里直接 `stack.pop` |
| 父层还在动 | 当前顶层登记的 `parent_mode` 是 `INPUT_ONLY`；要完全冻结改 `FROZEN` |
| 点击穿透 | 宿主应覆盖整个屏幕并处于顶层场景分支；`base_layer` 不应包含宿主或与宿主重叠；确保顶层遮罩不错误地拦截到别处 |
| 每次进入不刷新载荷 | 缓存复用不会再发 `session_created`；设 `reuse_session = false` 或主动更新复用会话 |

## 10. 编辑器预览与运行时测试

所有菜单脚本是 `@tool`，在编辑器里即可看到 `MenuEntryView` 的独立预览。`MenuController.preview_in_editor` 默认开启：它按 `initial_page_id`（为空则取第一个页面）创建只用于预览的独立会话，填入展示器；不会调用 `setup()`、不会创建运行时栈，也不会发出 `session_created`。运行后展示器由真实栈接管，编辑器预览不再干扰运行时。

要验证基础菜单：

```powershell
godot --path . --editor res://tests/scenes/menu_box_test.tscn
# 在编辑器中按 F6 运行当前场景；主场景直接按 F5
```

`tests/scenes/menu_box_test.tscn` 演示声明式页面、线性/网格/空间导航、会话缓存、禁用条目、拒绝反馈、鼠标聚焦与激活、加载页替换返回等。界面右下有输入日志。

要验证场景式子菜单：

```powershell
godot --path . res://tests/scenes/menu_scene_stack_test.tscn
```

更简单的做法是在编辑器中打开 `tests/scenes/menu_scene_stack_test.tscn` 后按 F6。该场景的操作：

- 方向键或鼠标悬停移动焦点；`Z` / `Enter` 或左键确认；`X` / `Escape` 请求取消。
- 选中场景中的 `MenuInputRouter` 并关闭 `mouse_input_enabled` 后，悬停和左键不再操作菜单，方向键、确认和取消仍可跨层使用；重新勾选即可恢复鼠标。
- 根页「设置」打开缓存实例；在设置中切换 `VOLUME`、`MUSIC`、`REDUCE MOTION` 后确认/取消，右侧「最近返回值」显示载荷与来源，回到根页后再次打开设置可观察值保留。
- 根页「档案」使用 `reuse_session = false`，返回会释放；从档案打开高级选项得到三层叠加，再逐层返回观察下层保留。
- 设置/档案里的“递归打开同一场景”会创建新的实例和会话，用于检验不会覆盖正在活动的那层。
- 右侧实时栈面板列出活动层与空闲缓存数；可在浏览器或输出面板查看 `submenu_returned`、`layer_activated/deactivated/released` 的顺序。

## 11. 自动化测试与故障排查

使用 Godot 4.8 命令行运行全部无头测试：

```powershell
godot --headless --path . --script res://tests/run_tests.gd
```

当前基线为 156 个用例、2608 个断言。测试覆盖：

- 状态、会话、栈、上下文、意图/结果、路由、三种导航、节点声明、展示器与编辑器预览；
- 基础菜单真实场景的键盘/鼠标集成流程；
- 场景宿主的字段校验、接入回滚、缓存与非缓存、递归同页、父层冻结/仅输入隔离、正常/取消返回值及多个层级；
- `menu_scene_stack_test.tscn` 八个集成用例，确认真实演示场景的打开、值修改、取消、复用、层级和返回通知，
  并验证仅键盘模式对根页与全部场景层统一生效、键盘可跨层操作、恢复鼠标后指针操作正常。

排查建议：

1. 先看 Godot 输出的 `push_error`：登记、重复 id、场景根节点类型、唯一 `MenuPage`、动作未注册都会给出明确文字。
2. 打印 `controller.is_setup()`、`controller.stack.get_depth()`、`controller.stack.get_sessions()` 和 `host.get_layer_count(id)`，确认逻辑栈与场景层是否同步。
3. 检查 `MenuPage.page_id` / `MenuEntry.entry_id` 是否有重复或空；节点设置了错误脚本类型也不会被收集为 `MenuEntry`。
4. 输入没反应时检查 Input Map 的六个动作名、路由器 `enabled`、控制器是否 `setup()`、展示器/路由器是否绑定；`feedback_requested` 和 `stack.action_rejected` 可定位拒绝。
   如果只有鼠标没反应，再检查 `mouse_input_enabled` 是否为 `true`。
5. 场景宿主的“隐藏了但动画没停/或完全冻结”由 `MenuSceneRegistration.ParentMode` 决定；不缓存则由 `MenuPage.reuse_session` 决定，不要混淆两者。
6. 运行 `godot --headless --path . --script res://tests/run_tests.gd`，再对照 `tests/cases/test_menu_scene_host.gd` 验证边界条件。

## 12. API 速查

### 核心入口

- `MenuController`：`setup()`、`is_setup()`、`get_page(id)`、`pages`、`context`、`stack`、`scene_host`、`setup_completed`。
- `MenuStack`：`get_active_session()`、`get_depth()`、`is_empty()`、`get_sessions()`、`push_page(id, payload)`、`replace_page(id, payload)`、`pop()`、`clear()`、`dispatch(MenuIntent)`；信号 `changed`、`active_session_changed`、`focus_changed`、`action_rejected`、`submenu_returned`。
- `MenuContext`：页面/动作/服务注册查询、`create_session`、`resolve_action`。
- `MenuIntent`：`move(direction)`、`focus(entry_id)`、`confirm()`、`activate(entry_id)`、`cancel()`。
- `MenuResult`：`none()`、`focus_moved(from, to)`、`submitted(entry_id)`、`push(page_id, payload = null)`、`replace(page_id, payload = null)`、`pop(return_value = null)`、`cancel_requested(return_value = null)`、`rejected(entry_id, reason)`；字段 `kind`、`entry_id`、`page_id`、`payload`、`return_value`、`reason`。
- `MenuInputRouter`：`enabled`、`mouse_input_enabled`、六个动作名属性、`route_event(event)`、`route_intent(intent)`、`focus_entry(entry_id)`、`activate_entry(entry_id)`、`stack`；信号 `intent_generated`。关闭鼠标时使用 `mouse_input_enabled = false`，不要关闭总开关 `enabled`。
- `MenuPresenter`：`bind(stack, router, view_container)`、`bind_session(stack, session, router, view_container)`、`unbind()`、`get_view(entry_id)`、`get_presented_session()`、`is_pinned_to(session)`、`refresh()`；绑定共享路由器后，悬停与左键入口均受 `mouse_input_enabled` 门控。
- `MenuSceneHost` / `MenuSceneRegistration`：见第 9 节；`MenuSceneRegistration.create(page_id, scene, parent_mode = FROZEN)` 可代替 `new()` 后逐项赋值。

### 参考文件

- 声明式基础演示：`tests/scenes/menu_box_test.tscn` / `.gd`
- 场景式子菜单演示：`tests/scenes/menu_scene_stack_test.tscn` / `.gd`
- 子场景：`tests/scenes/menu_stack_settings.tscn`、`menu_stack_profile.tscn`、`menu_stack_advanced.tscn`
- 宿主测试：`tests/cases/test_menu_scene_host.gd`
- 演示场景集成测试：`tests/cases/test_menu_scene_stack_demo.gd`
- 图标总览：`docs/icons-preview.png`
