# MenuBox

MenuBox 是一个 Godot 4.8 菜单插件。页面和条目可以用场景节点搭建，焦点、值、启用状态与页面栈由插件管理。需要独立 `.tscn`、预放的节点树或工厂生成的节点树作为子菜单时，都可以压入同一个栈，让下方的界面保留原状。子菜单既能作为弹层，也能作为始终可见的常驻面板。条目外观既可以配置皮肤，也可以换成自己的场景或控件。

它可用于主菜单、设置、暂停界面、角色创建或多层确认框。插件提供中性的通用条目视图，以及可显式选用的 Deltarune、旧版蓝色预设；不包含整套界面美术或预置声音文件，也不依赖 autoload，菜单场景也不必继承某个基类。

在线文档：[MenuBox 使用手册](https://merrick2010.github.io/menu-box/)

![MenuBox 图标总览](docs/icons-preview.png)

## 安装

1. 将仓库里的 `addons/menu_box/` 复制到项目中。
2. 打开「项目设置 → 插件」，启用 MenuBox。插件会把两份起步模板补到项目的 `res://script_templates/`，已有文件不覆盖；本仓库已经带有这两个模板，可直接使用。
3. 为 `MenuInputRouter` 配置输入。可以直接设 `confirm_key = KEY_ENTER`、`cancel_key = KEY_ESCAPE`、`move_up_key = KEY_W` 等逻辑键码，不必建立输入映射；也可以在「项目设置 → 输入映射」中建立工程动作，再把动作名填入 `confirm_action`、`cancel_action`、`move_up_action` 等槽位。

动作名和直接按键都支持留空；留空时不绑定输入，插件不预设 `confirm` 或 `ui_accept` 等绑定。两种配置可以混用，同一事件只生成一个意图。键盘、手柄、鼠标和输入动作都经过同一个输入路由器。整条菜单鼠标链路默认关闭：`MenuInputRouter.mouse_input_enabled` 默认为 `false`，此时悬停不会移动焦点，左键不会激活条目，菜单里的原生控件也不响应鼠标；键盘和手柄不受影响。需要鼠标操作时，把 `mouse_input_enabled` 设为 `true`，条目悬停、点击和原生控件的鼠标交互都会恢复。详见[输入、焦点与鼠标](docs/manual/input.html#mouse)。

新建继承 `MenuEntryView` 或 `NavigationPolicy` 的脚本时，在新建脚本对话框中勾选「使用模板」，再选「自定义条目视图」或「自定义导航策略」。模板只含对应覆写方法的空实现和简短注释。插件停用后，已经安装的模板仍然保留，方便继续编辑。

## 一个普通菜单

`MenuPage` 规定页面有哪些条目，`MenuEntry` 保存初始数据。运行时修改的是 `MenuSession` 中的 `MenuEntryState`，`MenuPresenter` 根据这些状态生成视图并标出当前焦点。

```text
Main（Control，菜单业务脚本）
├── Entries（VBoxContainer）
├── MenuInputRouter
├── MenuPresenter            view_container = Entries
└── MenuController           initial_page_id = root
    └── Pages
        ├── RootPage         MenuPage，page_id = root
        │   ├── Settings     MenuEntry，entry_id = settings
        │   └── Quit         MenuEntry，entry_id = quit
        └── SettingsPage     MenuPage，page_id = settings
            └── Back         MenuEntry，entry_id = back
```

在检查器里为 `MenuController` 指定 `MenuPresenter` 和 `MenuInputRouter`。关闭控制器的 `auto_setup`，然后在业务脚本的 `_ready()` 中初始化：

```gdscript
extends Control

@onready var controller: MenuController = $MenuController


func _ready() -> void:
	if not controller.setup():
		return
	controller.context.register_page_action(&"root", &"settings", _on_open_settings)
	controller.context.register_page_action(&"root", &"quit", _on_quit)
	controller.context.register_page_action(&"settings", &"back", _on_back)


func _on_open_settings(_context: MenuContext, _entry: MenuEntryState) -> MenuResult:
	return MenuResult.push(&"settings")


func _on_back(_context: MenuContext, _entry: MenuEntryState) -> MenuResult:
	return MenuResult.pop()


func _on_quit(_context: MenuContext, _entry: MenuEntryState) -> MenuResult:
	get_tree().quit()
	return MenuResult.none()
```

方向键移动焦点，确认键提交当前条目，取消键请求返回。鼠标默认不参与：把路由器的 `mouse_input_enabled` 设为 `true` 之后，悬停才聚焦条目，左键按下才提交，原生控件也才接受鼠标。动作处理器返回 `MenuResult`：`none()` 留在原页，`push()` 打开另一页，`replace()` 替换当前页，`pop()` 和 `cancel_requested()` 返回上一层。业务结果还可以携带返回值，见手册中的[动作与返回结果](docs/manual/actions.html)。

改变条目的显示文本和值时，先改运行时的 `metadata`，再通过会话写入新值：

```gdscript
func _on_volume(_context: MenuContext, entry: MenuEntryState) -> MenuResult:
	var session: MenuSession = controller.stack.get_active_session()
	var next_value: int = (int(entry.value) + 10) % 110
	entry.metadata[&"value_text"] = "%d%%" % next_value
	session.set_entry_value(entry.id, next_value)
	return MenuResult.none()
```

通用视图读取 `metadata[&"label"]` 和 `metadata[&"value_text"]`。`MenuPage.reuse_session` 为 `true` 时，普通页面弹出后再进入会拿回原来的会话和焦点；需要每次创建新会话时，将它设为 `false`。

## 独立场景的子菜单

设置、背包或确认框也可以各自做成 `.tscn`，或使用已经实例化的节点树与工厂。把 `MenuSceneHost` 放在根界面上方，在它的 `submenus` 中登记页面标识和来源，并将 `base_layer` 指定为根菜单所在的 `Control`。控制器仍然只有一个 `MenuStack`；宿主为每层绑定各自的 `MenuPresenter`，压入时暂停或隔离父层，弹出后按设置隐藏、保留或释放子层。

```text
MenuRoot（Control，全屏）
├── BaseLayer（Control，根菜单界面）
├── MenuSceneHost（Control，全屏）
├── MenuInputRouter
├── MenuPresenter
└── MenuController
    └── Pages
        └── RootPage（MenuPage）
```

子场景根节点必须是 `Control`，场景中恰好有一个 `MenuPage`，其 `page_id` 与登记标识相同。子场景自带 `MenuPresenter`，运行时会由宿主接管绑定。父页照常返回 `MenuResult.push(&"settings", payload)`；子页用 `MenuResult.pop(return_value)` 或 `MenuResult.cancel_requested(return_value)` 返回。共享栈会发出 `submenu_returned(child_page_id, child_session, parent_session, return_value, cancelled)`，父界面据此刷新显示。

宿主在 `ParentMode.FROZEN` 下完全冻结下方场景；登记时选择 `ParentMode.INPUT_ONLY`，则只挡输入，下方动画和计时器继续运行。同一子菜单正在显示时再次 `push` 会创建另一个场景实例和会话，因此页面递归打开不需要额外控制器。每次返回后是保留状态还是销毁重建，由该子页的 `MenuPage.reuse_session` 决定。

子菜单打开时是否压暗父层由宿主的 `parent_dim_opacity` 控制。它接受 `0.0` 到 `1.0` 的黑色遮罩浓度，默认 `0.0` 即不压暗，父层保持可见；只有显式设为 `0.5` 这类值才会半透明暗化，`1.0` 为纯黑。它只影响显示，在 `FROZEN` 和 `INPUT_ONLY` 两种模式下都生效。手册里的子菜单演示保持父菜单可见且不压暗；若你想弱化背景，可由自己的界面显式设置，而不是为了显示子菜单必须遮挡。

完整的登记方式、子场景脚本、返回值处理和层级行为见[独立场景的子菜单](docs/manual/submenus.html)。需要弹层之外的常驻面板时，接着读[常驻面板与递归子菜单](docs/manual/persistent.html)。

## 多级可见菜单与图标焦点

角色选择和装备栏可以同时留在屏幕上，只有持有焦点的层接收输入。把装备栏节点预放在场景树中，用 `register_submenu_node()` 借用它并选择 `DisplayMode.PERSISTENT`。在角色页压入装备栏后，角色选择暂停但继续显示；装备栏弹出返回角色页后仍留在屏幕上，可继续展示最近高亮的角色所对应的装备。

```gdscript
if not controller.setup():
	return
host.register_submenu_node(
	&"equipment",
	$EquipmentRoot,
	MenuSceneRegistration.ParentMode.FROZEN,
	MenuSceneRegistration.DisplayMode.PERSISTENT,
)
```

常驻层在宿主接入时就会建立预览，不需要先压栈；空闲时不占焦点，也不遮挡角色页的输入。角色焦点变化时，可以用 `session.set_entry_value()` 更新装备栏的值与文本，它的展示器会立即刷新。节点由调用方所有，注销或卸载宿主时归还；弹出式层仍可使用独立 `.tscn` 或 `register_submenu_factory()`，每次需要新实例时再创建节点树。

内置通用条目视图与普通控件适配器的标记来源优先级为：文字 → `Texture2D` 贴图 → 单个已有节点 → `PackedScene` → 已有子树根，后者覆盖前者。`MenuEntryStyle.focus_icon` 接收单张图片或 `AtlasTexture`，`focus_icon_size` 控制显示尺寸。更复杂的标记可把 `Sprite2D`、`AnimatedSprite2D` 或控件子树预放到视图中，用 `MenuEntryViewDefault.focus_marker_node_path` 指向它；也可把独立场景赋给 `MenuEntryStyle.focus_marker_scene`。场景首次聚焦才实例化，同一视图失焦只隐藏并复用，视图销毁时释放；已有节点归原场景所有，只切换可见性，不重置动画或变换。

`MenuEntryStyle.focus_marker_rect` 可把标记固定在相对视图左上角的任意像素矩形内，文字、贴图、已有节点和场景标记都适用；`MenuPlacementLayout` 的具名摆放项可逐条覆盖它。仍想沿用行内左侧标记时，用 `marker_max_distance_left`、`marker_max_distance_right` 独立限制标记到标题左右可见范围的最大距离（超过才推近，`0` 不限）。完整规则与示例见[皮肤与条目样式](docs/manual/skins.html#focus-marker-custom)；常驻面板中的用法见[常驻面板与递归子菜单](docs/manual/persistent.html#idea)。

## 原生控件、富文本与提示音

`MenuEntryViewNative` 把真实 Godot 输入控件嵌入菜单，而不是画一个看起来像开关的图标。用 `MenuEntry.kind` 选择 `check_box`、`check_button`、`option_button`、`slider`、`spin_box`、`progress_bar`、`line_edit` 或 `text_edit`，再把原生视图赋给展示器：

```gdscript
func _ready() -> void:
	if not controller.setup():
		return
	controller.presenter.entry_view_scene = preload(
		"res://addons/menu_box/nodes/views/menu_entry_view_native.tscn"
	)
	controller.presenter.refresh()
```

菜单焦点到达已启用且在场景树里的原生条目时，视图会在就绪后把真实键盘焦点交给控件；控件已聚焦且条目可用时才响应键盘编辑，按 Escape 先退出编辑，之后的确认键和取消键才重新交给菜单。用户改变开关、选项、滑条、数值、进度或文本后，值写回当前条目会话。其中 `progress_bar` 外观仍是带百分比的 `ProgressBar`，但在菜单里被有意当作可编辑的数值设置：聚焦后方向键按步长调节，PageUp/PageDown 调十倍步长，Home/End 到两端；开启鼠标并聚焦后也可点击轨道、拖动或滚轮调值，禁用时不编辑。内置配置没有默认开启的 Tab 预选，Tab 只保留普通控件行为。原生控件同样受鼠标总开关控制，`mouse_input_enabled` 为 `false` 时只能改用键盘或手柄操作。需要自定义范围、步长或下拉选项时，可以预放原生视图或在 `entry_view_factory` 中创建并调用 `configure()`，细节见[原生控件、富文本与提示音](docs/manual/native.html)。

通用条目视图仍使用 `MenuEntryViewDefault`。将它的 `display_mode` 设为 `DisplayMode.RICH_TEXT` 即可显示完整 BBCode；使用 `DisplayMode.PLAIN_TEXT` 时，只有 `[img]res://路径[/img]` 会被当作内嵌图标，其余标签按字面显示。标题与值都支持图标，省略宽高时按纹理原始尺寸显示。例如：`"恢复 [b]50%[/b] 生命 [img]res://addons/menu_box/icons/menu_box.svg[/img]"`。

提示音由每个条目视图自己播放。`MenuEntryStyle.sound` 指向一个含确认、取消、禁用确认、移动四个 WAV 槽位的 `MenuSound`；赋给 `MenuSkin` 的 `default_style`、`kind_styles` 或 `id_styles` 后，展示器在确认或激活成功、取消被接受时通知对应视图播放；确认或激活的处理器成功返回 `MenuResult.none()` 留在本页也算成功，会播放确认音，处理器没有返回值而被拒绝时不播放。确认、取消和禁用确认按来源条目的样式选择声音；焦点从 A 移到 B 时，移动音按新焦点 B 的样式选择 `move_sound`，并由 B 的视图播放。边界的移动、被拒绝或没有改变焦点的操作以及显式聚焦保持静音。鼠标悬停移动焦点默认不响；若希望某个目标也发声，把目标命中样式里的 `MenuSound.play_move_sound_on_hover` 设为 `true` 并填入 `move_sound`。视图之间各有播放器，不会相互停止；没有配置样式或对应槽位为空时静音。插件不自带音频文件：创建 `MenuSound`，把自行导入的 `AudioStreamWAV` 赋给所需槽位，再设为样式的 `sound`。例如 `var sound := MenuSound.new()`、`sound.confirm_sound = preload("res://ui/sounds/confirm.wav")`、`sound.move_sound = preload("res://ui/sounds/move.wav")`、`style.sound = sound`。完整规则见[每条目视图的提示音](docs/manual/native.html#sound)与[什么时候响](docs/manual/native.html#sound-when)。

## 换外观

只想把通用条目变成“纯文本选项、选中项高亮”，不需要写视图脚本。把内置的 Deltarune 皮肤赋给 `MenuPresenter.skin` 即可：

```gdscript
func _ready() -> void:
	if not controller.setup():
		return
	controller.presenter.skin = preload(
		"res://addons/menu_box/resources/menu_skins/deltarune.tres"
	)
	controller.presenter.refresh()
```

这份预设去掉底板、右侧值和 `>` 标记，只显示居中的标题，使用 32 号 Determination Mono 字体；普通项是白色，焦点所在项是黄色，禁用项为暗灰色。颜色、字号、字体、间距、内边距、对齐、焦点标记和三种状态的面板都能通过 `MenuEntryStyle` 修改，再用 `MenuSkin` 的 `default_style`、`kind_styles`、`id_styles` 按未命中时的回退项、条目类型或条目 id 分配。样式可以存成 `.tres`，直接在检查器里调。

条目外框最小尺寸与内容自然尺寸彼此独立：`get_natural_size()` 报告完整标题、值、标记、内边距和面板所需的尺寸，自动布局仍可用它预留空间；但显式设置更小的 `size`、`minimum_size`、`control_min_size` 或摆放项尺寸时，不会再被长文本或普通 `Button` 的自然尺寸撑回。超出外框的内容只在视图边界裁剪，不会自动缩字或改动原始控件；恢复足够大的外框后内容重新完整显示，普通控件适配器也会重新铺满可用区域。详见[外框尺寸、自然尺寸与裁剪](docs/manual/skins.html#style-sizing-behavior)。

需要完全不同的布局时，新建继承 `MenuEntryView` 的条目场景，把绘制写在 `_render_entry_view(p_view_state)` 里，再赋给 `MenuEntry.view_scene`。编辑器的「自定义条目视图」模板可以生成起步脚本。基类已经处理状态接收、焦点、禁用、预览和皮肤传递，绘制时读统一的 `MenuEntryViewState`。`MenuPresenter.entry_view_scene` 和 `entry_view_factory` 仍然可以批量换视图。具体做法和完整脚本见手册的[自定义条目视图](docs/manual/views.html)和[皮肤与条目样式](docs/manual/skins.html)。

## 内嵌子场景菜单

想让一条菜单选项直接显示一块真实、可交互的 Godot `Control` 场景——例如带滑块和按钮的音量面板，或者一套自带 `MenuController` 的小菜单——给这条选项配置 `MenuEmbeddedConfig` 即可。展示器会自动选用内置的 `MenuEntryViewEmbedded` 来承载它，不需要另写视图脚本；内嵌界面显示在外层选项的位置，外层其他选项仍然留在屏幕上。

```gdscript
var embedded := MenuEmbeddedConfig.new()
embedded.scene = preload("res://ui/audio_menu.tscn")
embedded.dim_outer = 0.35
# 必须在 controller.setup() 之前赋值；这里只改 Audio 这一条，其他条目仍是普通视图。
var audio := $Controller/Pages/RootPage/Audio as MenuEntry
audio.embedded_config = embedded
```

配置从通用到具体分为三层：项目设置 `menu_box/embedded/default_config` 指向的全局资源、`MenuPage.embedded_config` 指定的页面配置、以及 `MenuEntry.embedded_config` 指定的条目配置。每个字段分别向上继承最近一层真正给出的值；带 `override_` 开关的字段要先在该层把开关设为 `true`，这一层的值才会生效，否则继续向上查找。另可按条目赋 `MenuEntry.embedded_source`：它把已有 `Control` 节点按次复制成内嵌实例，优先于三层配置中的 `scene`，但不是额外的配置层。只统一外观时，不要把具体场景塞进全局层，否则没有被更具体层换掉的条目都会内嵌它。

外层浏览时，焦点落到槽位只表示“正在考虑这一项”，不会创建内层控件，方向键仍可切换同一页的其他槽位。按确认键（默认 Enter），或用鼠标点击当前条目，才开始这次内嵌交互。`activation_mode` 默认为 `ActivationMode.ON_CONFIRM`；想要以前“焦点一到就展开编辑器”的行为，请在相应配置层设置 `override_activation_mode = true` 和 `activation_mode = ActivationMode.ON_FOCUS`，仍可逐层覆盖。场景若带自己的 `MenuController`，进入后方向键、确认和取消交给内层，移动不会穿透去改外层槽位。内层在根页返回（`POP` 或取消）时收起嵌入并发出视图的 `embedded_returned(entry_id, return_value, cancelled)` 信号——外层页面和页面栈不动，焦点留在原槽位，也**不会自动再弹外层**；需要退出外层时由你的业务逻辑显式处理。内层根页正常返回时 `cancelled` 为 `false`，取消请求时为 `true`。如果场景根只是普通 `Control`、没有内层控制器，它不进入键盘接管；方向键仍归外层。

内层活动时，默认外观会自动分层：父槽位仍保留低对比的通用弱描边，清楚标记“当前属于哪个槽位”，真正的焦点强调移到内层当前控件上（使用当前皮肤的高亮面板，皮肤没有时回退到通用强调）。`active_outer_style` 与 `inner_focus_style` 可分别传入 `StyleBox` 定制这两层，显式样式优先；默认的 `ON_CONFIRM` 不需要先设置任何样式就有效。若改用兼容的 `ON_FOCUS`，两个样式都留空时仍是旧的整项高亮，显式填写任意一个才会启用分层。返回外层待机后恢复普通条目高亮。`pause_outer` 默认 `true`（是否由内层接管外层按键）；`recreate_on_enter` 默认 `true`（每次进入重建实例）；`dim_outer` 每层默认 `-1`，表示继承上一层，所有层都留继承时最终为 `0.0`（完全不压暗）；显式设为 `0.0`～`1.0` 才按该浓度在激活时压暗外层同级选项。禁用外层条目时默认应用禁用外观；没有显式覆盖时禁用颜色取自匹配的条目样式，没有样式才回退到白色，可用同层的 `override_disabled_modulate = true` 加 `disabled_modulate` 自定义，用 `disabled_appearance = false` 关闭。关闭重建或暂停时，分别设置同层的 `override_recreate_on_enter`、`override_pause_outer` 等开关。

**鼠标默认是关的。** 需要鼠标时，在外层路由器设置 `router.mouse_input_enabled = true`；内层带控制器时激活会把外层这个开关同步给内层，只改内层而外层保持 `false` 不会生效。静态控件还要保证控件和祖先未被设为忽略鼠标事件。字段含义、继承表、带 `MenuController` 和不带控制器的完整节点树与脚本，见手册的[内嵌子场景菜单](docs/manual/views.html#embedded)；内层如何监听自身意图并返回，见[独立场景的子菜单](docs/manual/submenus.html)及 [`embedded_returned`](docs/classes/menuentryviewembedded.html#signal-embedded_returned)。

## 其他功能

- **导航预设（推荐）**：在 `MenuPage.navigation_preset` 选择 `MenuNavigationPreset`。随插件提供的中文命名预设（`addons/menu_box/resources/navigations/navigation_presets/`）覆盖自动布局、横/竖列表、网格、自由空间、一维/二维分页、一维/二维居中滚动。日常使用只需选预设、按需改每屏数量或二维行列数，不必先记住策略类；详见[先选预设](docs/manual/window-navigation.html#preset)。
- **导航回绕默认关闭**：`wrap_navigation` 默认为 `false`，到边界就停；九份随附预设中只有 `wrapping_grid.tres` 将 `wrap_navigation` 设为 `true`。需要回绕的其他布局请显式在自己的策略或预设中开启；Paged、Scrolling 到总区域末尾本来就不回绕，Spatial 也不使用该字段。
- **二维分页与摄像机滚动**：预设或 `WindowNavigationPolicy` 的 `viewport_rows`、`viewport_columns` 同时大于 0 就启用二维显示区。Paged 越过显示区边界进入相邻区块并保持相对位置，区域外不回绕；Scrolling 的奇偶行列中点分别取居中、左中/上中，焦点越过中点后逐行或逐列滚动，到首尾解除固定。两种窗口都按完整原始网格响应方向键，溢出部分不显示。直接写策略类时，`LayoutNavigationPolicy` 按实际布局响应方向键；`LinearNavigationPolicy` 用于单行/单列，`GridNavigationPolicy` 按逻辑坐标排网格，`SpatialNavigationPolicy` 用于自由布局。高级自定义可从「自定义导航策略」模板开始。
- **自定义条目视图**：可以继承 `MenuEntryView` 快速做自己的卡片、图标、开关或徽章，读 `MenuEntryViewState` 即可绘制。只继承普通 `Control` 的旧写法仍然支持，只要实现 `apply_state(entry)`，需要焦点外观时再实现 `set_focused(focused)`。
- **预先摆放的视图**：容器里已有带 `entry_id` 的控件时，展示器会优先采用它，不释放场景手动添加的节点。
- **编辑器预览**：在检查器里修改页面、条目、策略、皮肤或视图模板，编辑器内可看到对应状态；继承基类的自制视图也有预览。预览不执行动作，也不创建真实业务栈。
- **鼠标开关**：`mouse_input_enabled` 默认是 `false`，整条菜单鼠标链路都关着，包括条目的悬停和左键、展示器转交的指针事件以及原生菜单子控件的鼠标操作。要支持鼠标，把 `MenuInputRouter` 的 `mouse_input_enabled` 设为 `true`；键盘和手柄无论开关如何都不受影响，`enabled` 则是更高一层的总开关。关闭鼠标时 `focus_entry()` 和 `activate_entry()` 也返回 `false`。
- **检查器分组**：全部含导出属性的节点与资源类按职责使用英文 Title Case 的 `@export_group`，例如 `Focus Marker`、`Surfaces`、`Size Limits`、`Focus Rules`；只是编辑器折叠分区，不改变默认值和序列化名称。
- **常见问题**：鼠标默认关闭、确认无反应、标记选源和距离限制、尺寸裁剪、运行时值为何不改场景等，集中列在[常见问题（FAQ）](docs/manual/troubleshooting.html#faq)。

## 使用手册与示例

完整手册提供[在线版](https://merrick2010.github.io/menu-box/)和 [docs/index.html](docs/index.html) 离线版：离线版可直接双击首页，不需要构建或联网。手册含 18 章，覆盖概念、从零搭建、页面与会话、动作与返回值、输入与鼠标开关、导航与翻页滚动、皮肤与自定义视图、原生控件/富文本/提示音、编辑器预览、场景子菜单、常驻面板、示例排障、API 速查和逐类参考；每页有本页目录和上一页/下一页，顶部支持站内搜索（需要启用 JavaScript，正文不依赖脚本）。

需要查某个类有哪些属性、方法、信号或枚举时，从 [逐类参考](docs/manual/classes.html) 进入。这里按 Godot 类手册的习惯列出 36 个公开类，每个成员都能单独定位与搜索；[API 速查](docs/manual/api.html) 则按使用场景提供紧凑对照，两处配合阅读。类页由插件脚本顶部的文档注释生成，修改公开 API 后运行 `python docs/assets/tools/build_class_reference.py` 与 `python docs/assets/tools/build_search_index.py` 即可同步页面和离线索引。

不想从零搭时，先运行总入口 `res://scenes/examples/menu_demo_hub/menu_demo_hub.tscn`，它会在各演示之间带路；九个独立演示也可以单独打开，编辑器里可直接打开它们的 `.tscn` 在场景树和检查器里改页面、条目与样式，界面全部由静态节点声明，脚本只负责绑定与更新：

| 演示 | 看什么 |
| --- | --- |
| `res://scenes/examples/menu_input_demo/menu_input_demo.tscn` | 输入绑定与鼠标总开关 |
| `res://scenes/examples/menu_navigation_demo/menu_navigation_demo.tscn` | 导航策略、翻页与滚动 |
| `res://scenes/examples/menu_native_demo/menu_native_demo.tscn` | 原生控件、富文本、图标与提示音 |
| `res://scenes/examples/menu_skin_demo/menu_skin_demo.tscn` | 皮肤、自定义条目视图与预放视图 |
| `res://scenes/examples/menu_nested_demo/menu_nested_demo.tscn` | 多级嵌套、暂停策略与常驻面板 |
| `res://scenes/examples/menu_complete_demo/menu_complete_demo.tscn` | 综合的业务菜单 |
| `res://scenes/examples/menu_embedded_demo/menu_embedded_demo.tscn` | 内嵌子场景菜单：PackedScene 与已有节点树两种来源、多层确认/取消、外层保持可见 |
| `res://scenes/examples/menu_save_slots_demo/menu_save_slots_demo.tscn` | 存档槽位：三个槽位直接展示完整摘要；选中当前槽位才展开确认／取消，确认后在右侧显示已进入的槽位，取消或 Esc 留在列表，分层高亮且父槽位保持可见 |
| `res://scenes/examples/menu_free_placement_demo/menu_free_placement_demo.tscn` | 自由摆放与真实几何导航：八张普通原生 `Button` 由 `MenuPlacementLayout` 按独立像素坐标或稀疏整数网格摆放，方向键读取实际矩形；支持 L 切换布局、M 切换鼠标、确认回写真实按钮，并在基准窗口自动切换紧凑双列坐标 |

旧的三组示例仍在：`scenes/examples/menu_box_test/menu_box_test.tscn` 演示普通菜单、多种条目和页面切换；`scenes/examples/menu_scene_stack_test/menu_scene_stack_test.tscn` 演示独立场景叠加、层级冻结、递归、返回值与复用；`scenes/examples/menu_persistent_demo/menu_persistent_demo.tscn` 演示角色选择与固定装备栏、菱形焦点图标、工厂创建的强化临时层以及返回结果。在 Godot 中打开场景后按 F6 运行。原生控件、富文本和提示音由 `tests/cases/test_menu_entry_view_native.gd`、`tests/cases/test_menu_entry_view_rich_text.gd` 和 `tests/cases/test_menu_sound_styles.gd` 等自动化用例验证。

无头测试命令：

```powershell
godot --headless --path . --script res://tests/run_tests.gd
```
