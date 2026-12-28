extends MenuTestCase


##
## 存档槽位示例的回归测试。
##
## 真实挂载示例场景，通过根窗口注入键盘与鼠标事件：[br]
## 验证三个槽位初始就显示完整摘要、画面内没有确认控件、方向键与悬停只移动高亮、[br]
## Enter（含小键盘）/左键选中后才出现确认区、前两帧透明排版后尺寸稳定、[br]
## 确认/取消/Esc 的真实返回文案、父槽位与内层焦点分层样式，以及重新进入时重建实例。
##


## 存档槽位演示场景路径。
const DEMO_PATH: String = "res://scenes/examples/menu_save_slots_demo/menu_save_slots_demo.tscn"

## 总入口场景路径。
const HUB_PATH: String = "res://scenes/examples/menu_demo_hub/menu_demo_hub.tscn"

## 演示测试使用的桌面窗口尺寸。
const TEST_WINDOW_SIZE: Vector2i = Vector2i(1280, 960)

## 外层三个槽位的条目 id。
const SLOT_IDS: Array[StringName] = [&"slot_1", &"slot_2", &"slot_3"]

## 外层三个槽位的标签。
const SLOT_LABELS: Array[String] = [
	"槽位 01 · 星港旅人",
	"槽位 02 · 潮汐灯塔",
	"槽位 03 · 未启程的旅人",
]

## 三个槽位始终展示的完整存档摘要。
const SLOT_SUMMARIES: Array[String] = [
	"第 14 章 · 星港码头 · 游玩 12 小时 40 分",
	"第 06 章 · 灯塔顶层 · 游玩 05 小时 12 分",
	"空存档 · 从序章开始新的冒险",
]

## 确认区中确认进入条目的 id。
const CONFIRM_ID: StringName = &"confirm_enter"

## 确认区中取消并收起条目的 id。
const CANCEL_ID: StringName = &"cancel_enter"

## 确认场景的页面 id。
const INNER_PAGE_ID: StringName = &"slot_confirm"

## 确认进入条目在场景中实际显示的两段文字。
const CONFIRM_TEXTS: Array[String] = ["确认进入", "进入此存档"]

## 取消条目在场景中实际显示的两段文字。
const CANCEL_TEXTS: Array[String] = ["取消", "留在槽位列表"]

## 插件绘制内层强高亮的动态 Panel 名称。
const INNER_OVERLAY_NAME: String = "MenuEmbeddedInnerFocusOverlay"

## 右侧结果面板中状态标题的节点路径。
const RESULT_HEADLINE_PATH: String = (
	"PageMargin/PageColumn/BodyRow/ResultPanel/ResultColumn/"
	+ "ResultHeadline"
)

## 右侧结果面板中状态明细的节点路径。
const RESULT_DETAIL_PATH: String = (
	"PageMargin/PageColumn/BodyRow/ResultPanel/ResultColumn/"
	+ "ResultDetail"
)

## 右侧结果面板中焦点状态标签的节点路径。
const FOCUS_STATUS_PATH: String = (
	"PageMargin/PageColumn/BodyRow/ResultPanel/ResultColumn/"
	+ "FocusStatusLabel"
)

## 三个槽位待机时卡片应有的固定高度。
const IDLE_HEIGHT: float = 112.0

## 当前槽位展开确认区后应有的固定高度。
const ACTIVE_HEIGHT: float = 304.0

## 尚未选择槽位时右侧状态标题。
const INITIAL_HEADLINE: String = "请选择存档槽位"

## 确认进入后右侧状态标题的前缀，后面接槽位展示名称。
const ENTERED_HEADLINE: String = "已进入存档 · "

## 点击取消或在确认区按 Esc 后右侧状态标题。
const CANCELLED_HEADLINE: String = "已取消 · 留在槽位列表"


## 等待指定数量的进程帧，让布局、焦点、样式刷新与延迟释放完成。
func _wait_frames(p_tree: SceneTree, p_count: int) -> void:
	for _index: int in range(p_count):
		await p_tree.process_frame


## 加载场景、挂到真实根窗口并等待就绪。
func _mount_scene(p_path: String) -> Control:
	var packed: PackedScene = load(p_path) as PackedScene
	if packed == null:
		return null
	var instance: Control = packed.instantiate() as Control
	if instance == null:
		return null
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	tree.root.add_child(instance)
	await _wait_frames(tree, 5)
	return instance


## 从根窗口移除并立即释放指定节点。
func _unmount_scene(p_scene: Node) -> void:
	if p_scene == null or not is_instance_valid(p_scene):
		return
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree.current_scene == p_scene:
		tree.current_scene = null
	if p_scene.get_parent() == tree.root:
		tree.root.remove_child(p_scene)
	p_scene.free()


## 构造真实键盘按下或释放事件。
func _key_event(p_key: int, p_pressed: bool) -> InputEventKey:
	var event: InputEventKey = InputEventKey.new()
	event.keycode = p_key as Key
	event.physical_keycode = p_key as Key
	event.pressed = p_pressed
	event.echo = false
	return event


## 向真实根窗口注入一次完整按键并等待两帧。
func _tap_key(p_tree: SceneTree, p_key: int) -> void:
	p_tree.root.push_input(_key_event(p_key, true))
	await p_tree.process_frame
	p_tree.root.push_input(_key_event(p_key, false))
	await _wait_frames(p_tree, 2)


## 向真实根窗口注入一次绝对坐标鼠标移动。
func _mouse_move(p_tree: SceneTree, p_position: Vector2) -> void:
	var event: InputEventMouseMotion = InputEventMouseMotion.new()
	event.position = p_position
	event.global_position = p_position
	p_tree.root.push_input(event)
	await p_tree.process_frame


## 在真实根窗口的指定全局坐标完成移动、左键按下与左键释放。
func _click_at(p_tree: SceneTree, p_position: Vector2) -> void:
	await _mouse_move(p_tree, p_position)
	var down: InputEventMouseButton = InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.button_mask = MOUSE_BUTTON_MASK_LEFT
	down.pressed = true
	down.position = p_position
	down.global_position = p_position
	p_tree.root.push_input(down)
	await p_tree.process_frame
	var up: InputEventMouseButton = InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.button_mask = 0
	up.pressed = false
	up.position = p_position
	up.global_position = p_position
	p_tree.root.push_input(up)
	await _wait_frames(p_tree, 2)


## 返回菜单栈顶层活动会话当前的焦点条目 id。
func _active_focus(p_stack: MenuStack) -> StringName:
	if p_stack == null:
		return &"<none>"
	var session: MenuSession = p_stack.get_active_session()
	if session == null or session.state == null:
		return &"<none>"
	return session.state.focus_id


## 返回菜单栈顶层活动会话当前的页面 id。
func _active_page_id(p_stack: MenuStack) -> StringName:
	if p_stack == null:
		return &"<none>"
	var session: MenuSession = p_stack.get_active_session()
	if session == null or session.state == null:
		return &"<none>"
	return session.state.page_id


## 从运行中的外层条目元数据读取内嵌配置。
func _entry_config(p_stack: MenuStack, p_entry_id: StringName) -> MenuEmbeddedConfig:
	if p_stack == null:
		return null
	var session: MenuSession = p_stack.get_active_session()
	if session == null:
		return null
	var entry: MenuEntryState = session.get_entry(p_entry_id)
	if entry == null:
		return null
	return entry.metadata.get(&"embedded_config") as MenuEmbeddedConfig


## 取出三个外层槽位的静态视图。
func _slot_views(p_presenter: MenuPresenter) -> Array[MenuEntryViewEmbedded]:
	var views: Array[MenuEntryViewEmbedded] = []
	for slot_id: StringName in SLOT_IDS:
		views.append(p_presenter.get_view(slot_id) as MenuEntryViewEmbedded)
	return views


## 读取控件当前真实解析到的 panel 样式。
func _panel_style(p_view: Control) -> StyleBox:
	if p_view == null or not is_instance_valid(p_view):
		return null
	return p_view.get_theme_stylebox("panel")


## 断言外层视图当前实际应用的 panel 样式就是配置里指定的 StyleBox。
func _expect_panel_style(p_view: Control, p_expected: StyleBox, p_tag: String) -> void:
	var applied: StyleBox = _panel_style(p_view)
	expect_not_null(p_expected, "%s：配置应提供非空 StyleBox。" % p_tag)
	expect_not_null(applied, "%s：视图应解析出 panel 样式。" % p_tag)
	expect_true(applied != null and applied == p_expected, "%s：应应用配置指定的 StyleBox。" % p_tag)


## 断言外层视图没有套用任何配置的高亮样式（仍是主题的普通待机外观）。
func _expect_no_configured_highlight(
	p_view: Control, p_config: MenuEmbeddedConfig, p_tag: String,
) -> void:
	var applied: StyleBox = _panel_style(p_view)
	expect_not_null(applied, "%s：普通外层槽位仍应有主题自带的 panel 样式。" % p_tag)
	if p_config == null:
		return
	expect_true(
		applied != p_config.focus_style and applied != p_config.active_outer_style
		and applied != p_config.inner_focus_style,
		"%s：未获焦的外层槽位不应套用 focus/active_outer/inner_focus 任一高亮样式。" % p_tag,
	)


## 断言内层当前焦点视图上叠加了配置的强高亮，且强调层不接收输入。
func _expect_inner_overlay(
	p_inner_view: Control, p_config: MenuEmbeddedConfig, p_tag: String,
) -> void:
	if p_inner_view == null or not is_instance_valid(p_inner_view):
		expect_not_null(p_inner_view, "%s：内层焦点视图应存在。" % p_tag)
		return
	var overlay: Panel = p_inner_view.get_node_or_null(INNER_OVERLAY_NAME) as Panel
	expect_not_null(overlay, "%s：内层当前焦点应有独立的强高亮强调层。" % p_tag)
	if overlay == null:
		return
	expect_true(overlay.is_visible_in_tree(), "%s：内层强高亮强调层应可见。" % p_tag)
	expect_eq(overlay.mouse_filter, Control.MOUSE_FILTER_IGNORE, "%s：强调层不应拦截鼠标。" % p_tag)
	expect_eq(overlay.focus_mode, Control.FOCUS_NONE, "%s：强调层不应抢占焦点。" % p_tag)
	_expect_panel_style(overlay, p_config.inner_focus_style, "%s 的强调层" % p_tag)
	expect_true(overlay.size.x > 0.0 and overlay.size.y > 0.0, "%s：强调层应覆盖真实的内层焦点区域。" % p_tag)


## 断言指定内层视图上没有任何强高亮强调层。
func _expect_no_inner_overlay(p_inner_view: Control, p_tag: String) -> void:
	if p_inner_view == null or not is_instance_valid(p_inner_view):
		return
	expect_null(p_inner_view.get_node_or_null(INNER_OVERLAY_NAME), "%s：非焦点的内层选项不应保留强调层。" % p_tag)


## 断言指定的一个槽位待机：没有内层实例、没有淡出和遮暗。
func _expect_slot_idle(p_view: MenuEntryViewEmbedded, p_tag: String) -> void:
	expect_not_null(p_view, "%s：槽位视图应存在。" % p_tag)
	if p_view == null:
		return
	expect_false(p_view.is_embedded_active(), "%s：不应处于确认中。" % p_tag)
	expect_null(p_view.get_inner_controller(), "%s：不应创建内层控制器。" % p_tag)
	expect_null(p_view.get_embedded_root(), "%s：不应创建内层内容实例。" % p_tag)
	expect_eq(p_view.modulate, Color.WHITE, "%s：槽位不应被淡出。" % p_tag)
	expect_eq(p_view.self_modulate, Color.WHITE, "%s：槽位自身应保持完全不透明。" % p_tag)


## 断言三个槽位全部待机，且卡片高度、完整摘要和静态标题始终可见。
func _expect_all_slots_idle(p_views: Array[MenuEntryViewEmbedded], p_tag: String) -> void:
	for index: int in range(p_views.size()):
		var view: MenuEntryViewEmbedded = p_views[index]
		_expect_slot_idle(view, "%s：槽位 %d" % [p_tag, index + 1])
		if view == null:
			continue
		expect_true(
			is_equal_approx(view.size.y, IDLE_HEIGHT),
			"%s：槽位 %d 待机高度应为 %.0f。" % [p_tag, index + 1, IDLE_HEIGHT],
		)
		var title: Label = view.get_node("SlotHeader/SlotText/SlotTitle") as Label
		var summary: Label = view.get_node("SlotHeader/SlotText/SlotSummary") as Label
		expect_eq(title.text, SLOT_LABELS[index], "%s：槽位 %d 标题应始终保留。" % [p_tag, index + 1])
		expect_true(summary.is_visible_in_tree(), "%s：槽位 %d 待机摘要必须可见。" % [p_tag, index + 1])
		expect_eq(summary.text, SLOT_SUMMARIES[index], "%s：槽位 %d 应显示完整摘要。" % [p_tag, index + 1])
		expect_true(summary.get_global_rect().has_area(), "%s：槽位 %d 摘要应有真实可见区域。" % [p_tag, index + 1])
		var badge: Label = view.get_node("SlotHeader/SlotBadge") as Label
		expect_eq(badge.text, "ENTER · 选择", "%s：槽位 %d 待机徽标应提示选择。" % [p_tag, index + 1])
		expect_true(
			view.get_global_rect().encloses(summary.get_global_rect()),
			"%s：槽位 %d 摘要必须完整落在卡片内。" % [p_tag, index + 1],
		)


## 收集节点子树中所有真实 Label 的文本。
func _collect_label_texts(p_node: Node, p_out: PackedStringArray) -> void:
	for child: Node in p_node.get_children():
		if child is Label:
			p_out.append((child as Label).text)
		_collect_label_texts(child, p_out)


## 断言内层选项的玩家可见文字真实出现在受管视图中。
func _expect_option_text(
	p_inner: MenuController, p_entry_id: StringName,
	p_expected: Array[String], p_tag: String,
) -> void:
	var inner_view: Control = p_inner.presenter.get_view(p_entry_id) as Control
	expect_not_null(inner_view, "%s：选项 %s 应有真实视图。" % [p_tag, str(p_entry_id)])
	if inner_view == null:
		return
	var texts: PackedStringArray = PackedStringArray()
	_collect_label_texts(inner_view, texts)
	var joined: String = "\n".join(texts)
	for expected: String in p_expected:
		expect_true(joined.contains(expected), "%s：选项视图应包含「%s」（实际：%s）。" % [p_tag, expected, joined])


## 断言确认区透明显形结束后，整棵内层布局都被卡片裁剪并实际落在卡片范围内。
func _expect_confirmation_layout(p_view: MenuEntryViewEmbedded, p_tag: String) -> void:
	var root: Control = p_view.get_embedded_root()
	expect_not_null(root, "%s：确认区根节点应存在。" % p_tag)
	if root == null:
		return
	expect_true(is_equal_approx(root.self_modulate.a, 1.0), "%s：两帧后确认区应完全显示。" % p_tag)
	expect_true(
		is_equal_approx(p_view.size.y, ACTIVE_HEIGHT),
		"%s：选中卡片高度应为 %.0f。" % [p_tag, ACTIVE_HEIGHT],
	)
	var slot_rect: Rect2 = p_view.get_global_rect()
	var root_rect: Rect2 = root.get_global_rect()
	expect_true(root_rect.has_area() and slot_rect.encloses(root_rect), "%s：确认区根节点应完整落在卡片内。" % p_tag)
	expect_true(root.clip_contents, "%s：确认区根节点必须裁剪越界内容。" % p_tag)
	var surface: Control = root.get_node("Surface") as Control
	var body: Control = root.get_node("Surface/Body") as Control
	var title: Label = root.get_node("Surface/Body/DecisionTitle") as Label
	var hint: Label = root.get_node("Surface/Body/DecisionHint") as Label
	var entries: Control = root.get_node("Surface/Body/DecisionEntries") as Control
	var status: Label = root.get_node("Surface/Body/DecisionStatus") as Label
	for control: Control in [surface, body, title, hint, entries, status]:
		expect_true(control.get_global_rect().has_area(), "%s：%s 应已完成排版并有可见尺寸。" % [p_tag, control.name])
		expect_true(
			root_rect.encloses(control.get_global_rect()),
			"%s：%s 必须完整位于确认区内，不能溢出卡片。" % [p_tag, control.name],
		)
	expect_true(surface.size.y <= root.size.y, "%s：确认底板不能高于根节点。" % p_tag)
	expect_true(
		title.size.y < 80.0 and hint.size.y < 80.0 and status.size.y < 80.0,
		"%s：自动折行标签不应被压成宽度 1 后产生巨型高度。" % p_tag,
	)
	expect_true(
		title.size.x > 300.0 and hint.size.x > 300.0 and status.size.x > 300.0,
		"%s：确认区文字应使用正常行宽。" % p_tag,
	)
	expect_true(entries.size.x > 300.0, "%s：两个并排确认选项应有正常的横向尺寸。" % p_tag)
	expect_true(
		(root.get_node("Surface/Body/DecisionTitle") as Label).text.length() > 0,
		"%s：确认标题应来自实际场景。" % p_tag,
	)


## 读取当前活动的内层控制器，并断言页 id、初始焦点与确认区内容。
func _expect_confirmation_open(p_view: MenuEntryViewEmbedded, p_tag: String) -> MenuController:
	expect_true(p_view.is_embedded_active(), "%s：选中槽位后应出现确认区。" % p_tag)
	var inner: MenuController = p_view.get_inner_controller()
	expect_not_null(inner, "%s：应创建内层控制器。" % p_tag)
	if inner == null or inner.stack == null or inner.presenter == null:
		return null
	expect_eq(_active_page_id(inner.stack), INNER_PAGE_ID, "%s：内层应在 slot_confirm 页。" % p_tag)
	expect_eq(_active_focus(inner.stack), CONFIRM_ID, "%s：确认区初始焦点应在「确认进入」。" % p_tag)
	_expect_option_text(inner, CONFIRM_ID, CONFIRM_TEXTS, p_tag)
	_expect_option_text(inner, CANCEL_ID, CANCEL_TEXTS, p_tag)
	var status: Label = p_view.get_embedded_root().get_node("Surface/Body/DecisionStatus") as Label
	expect_true(status.text.contains("确认进入"), "%s：确认区状态说明应指出当前焦点在确认进入。" % p_tag)
	return inner


## 断言刚选中的槽位套用三层样式，另外两个槽位保持普通外观且没有任何内层强调层残留。
func _expect_layered_styles(
	p_views: Array[MenuEntryViewEmbedded], p_config: MenuEmbeddedConfig,
	p_active_index: int, p_inner: MenuController, p_tag: String,
	p_inner_focus: StringName = CONFIRM_ID,
) -> void:
	for index: int in range(p_views.size()):
		if index == p_active_index:
			_expect_panel_style(
				p_views[index], p_config.active_outer_style,
				"%s：活动父槽位 %d" % [p_tag, index + 1],
			)
			expect_eq(p_views[index].self_modulate, Color.WHITE, "%s：活动父槽位不应淡出。" % p_tag)
		else:
			_expect_no_configured_highlight(p_views[index], p_config, "%s：非活动槽位 %d" % [p_tag, index + 1])
			expect_eq(p_views[index].modulate, Color.WHITE, "%s：其他槽位仍应清晰可见。" % p_tag)
	if p_inner != null and p_inner.presenter != null:
		_expect_inner_overlay(
			p_inner.presenter.get_view(p_inner_focus) as Control, p_config,
			"%s：当前内层焦点项" % p_tag,
		)
		var other_id: StringName = CANCEL_ID if p_inner_focus == CONFIRM_ID else CONFIRM_ID
		_expect_no_inner_overlay(p_inner.presenter.get_view(other_id) as Control, "%s：非焦点内层选项" % p_tag)


## 配置必须声明选中确认的新场景与三种可区分高亮，且不遮暗。
func test_config_and_initial_view_show_full_summaries_without_confirmation() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var original_root_size: Vector2i = tree.root.size
	tree.root.size = TEST_WINDOW_SIZE
	var config: MenuEmbeddedConfig = load(
		"res://scenes/examples/menu_save_slots_demo/save_slot_embedded.tres"
	) as MenuEmbeddedConfig
	expect_not_null(config, "存档槽位示例应使用独立可打包的菜单配置资源。")
	if config != null:
		expect_not_null(config.scene, "配置应指向本示例的内层确认场景。")
		if config.scene != null:
			expect_eq(
				config.scene.resource_path,
				"res://scenes/examples/menu_save_slots_demo/save_slot_confirmation.tscn",
				"应加载改名后的确认场景。",
			)
		expect_eq(
			config.activation_mode, MenuEmbeddedConfig.ActivationMode.ON_CONFIRM,
			"必须保持 ON_CONFIRM：只有选中槽位才出现确认区。",
		)
		expect_true(config.focus_style is StyleBox, "focus_style 应为待机当前槽位的样式。")
		expect_true(config.active_outer_style is StyleBox, "active_outer_style 应为选中后父槽位的弱高亮。")
		expect_true(config.inner_focus_style is StyleBox, "inner_focus_style 应为确认项的强高亮。")
		expect_false(is_same(config.active_outer_style, config.focus_style), "父槽位弱高亮应与待机焦点区分。")
		expect_false(
			is_same(config.inner_focus_style, config.focus_style)
			or is_same(config.inner_focus_style, config.active_outer_style),
			"内层强高亮应独立于两种外层样式。",
		)
		expect_true(is_zero_approx(config.dim_outer), "dim_outer 应为 0，不淡出或遮暗任何存档槽位。")
		expect_true(config.recreate_on_enter, "每次重新选中应重建确认场景，不残留上一次的焦点。")
	var demo: Control = await _mount_scene(DEMO_PATH)
	expect_not_null(demo, "存档槽位演示应能真实实例化并挂载。")
	if demo == null:
		tree.root.size = original_root_size
		return
	var router: MenuInputRouter = demo.get_node("OuterRouter") as MenuInputRouter
	var controller: MenuController = demo.get_node("OuterController") as MenuController
	var presenter: MenuPresenter = demo.get_node("OuterPresenter") as MenuPresenter
	var headline: Label = demo.get_node(RESULT_HEADLINE_PATH) as Label
	var detail: Label = demo.get_node(RESULT_DETAIL_PATH) as Label
	var status: Label = demo.get_node(FOCUS_STATUS_PATH) as Label
	var stack: MenuStack = controller.stack if controller != null else null
	var views: Array[MenuEntryViewEmbedded] = _slot_views(presenter) if presenter != null else []
	expect_true(
		router != null and controller != null and presenter != null and stack != null
		and headline != null and detail != null and status != null,
		"演示应保留外置路由/控制器/展示器与状态文本。",
	)
	expect_eq(views.size(), 3, "外层只应有三个静态声明的槽位卡片。")
	if (
		router == null or stack == null or headline == null or detail == null
		or status == null or views.size() != 3
	):
		_unmount_scene(demo)
		tree.root.size = original_root_size
		return
	expect_true(router.mouse_input_enabled, "存储槽演示应显式开启鼠标输入。")
	expect_eq(router.confirm_action, &"ui_accept", "外层确认应绑定 ui_accept，使 Enter 与小键盘 Enter 都可选中槽位。")
	expect_eq(router.confirm_key, KEY_ENTER, "主键盘 Enter 的直接确认绑定应保留。")
	expect_eq(presenter.view_container.get_child_count(), 3, "鼠标悬停不能新增或删除卡片。")
	expect_eq(stack.get_depth(), 1, "初始只有存档槽位列表这一层。")
	expect_eq(_active_page_id(stack), &"save_slots", "外层根页应为 save_slots。")
	expect_eq(_active_focus(stack), &"slot_1", "初始外层焦点应在槽位 1。")
	_expect_all_slots_idle(views, "初始")
	for index: int in range(views.size()):
		expect_true(views[index].is_visible_in_tree(), "初始槽位 %d 应完整可见。" % (index + 1))
		expect_true(views[index].get_embedded_root() == null, "初始槽位 %d 不应预创建确认场景。" % (index + 1))
	var first_entry: MenuEntryState = stack.get_active_session().get_entry(SLOT_IDS[0])
	expect_eq(
		str(first_entry.metadata.get(&"value_text", "")), SLOT_SUMMARIES[0],
		"状态中的摘要也应与静态展开内容一致。",
	)
	expect_eq(headline.text, INITIAL_HEADLINE, "初始右栏应只引导选择槽位，不显示已进入或等待内层。")
	expect_true(
		detail.text.contains("三个存档槽位已直接展开") and detail.text.contains("Enter"),
		"初始说明应告知摘要已经展开、Enter 才出现确认区。",
	)
	expect_true(
		status.text.contains(SLOT_LABELS[0]) and status.text.contains("已展开"),
		"焦点状态应说明槽位 1 已显示且仍只是选择。",
	)
	expect_null(demo.find_child(INNER_OVERLAY_NAME, true, false), "待机不应创建内层的动态强高亮层。")
	for old_text: String in ["继续冒险", "返回槽位", "内层决策中", "尚未进入内层"]:
		expect_false(
			headline.text.contains(old_text) or detail.text.contains(old_text),
			"初始界面不应残留旧版内层流程文案「%s」。" % old_text,
		)
	_unmount_scene(demo)
	tree.root.size = original_root_size


## ↑↓ 与鼠标悬停只改高亮，绝不展开确认区或改变返回状态。
func test_outer_arrows_and_mouse_hover_only_move_highlight() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var original_root_size: Vector2i = tree.root.size
	tree.root.size = TEST_WINDOW_SIZE
	var demo: Control = await _mount_scene(DEMO_PATH)
	if demo == null:
		expect_not_null(demo, "存档槽位演示场景应能实例化。")
		tree.root.size = original_root_size
		return
	var controller: MenuController = demo.get_node("OuterController") as MenuController
	var presenter: MenuPresenter = demo.get_node("OuterPresenter") as MenuPresenter
	var headline: Label = demo.get_node(RESULT_HEADLINE_PATH) as Label
	var detail: Label = demo.get_node(RESULT_DETAIL_PATH) as Label
	var status: Label = demo.get_node(FOCUS_STATUS_PATH) as Label
	var stack: MenuStack = controller.stack
	var views: Array[MenuEntryViewEmbedded] = _slot_views(presenter)
	var config: MenuEmbeddedConfig = _entry_config(stack, &"slot_1")
	# DOWN → 槽位 2：只移动焦点与待机高亮。
	await _tap_key(tree, KEY_DOWN)
	expect_eq(_active_focus(stack), &"slot_2", "DOWN 应把外层焦点切到槽位 2。")
	expect_eq(stack.get_depth(), 1, "DOWN 只是在存档列表中导航。")
	_expect_all_slots_idle(views, "DOWN 到槽位 2 后")
	_expect_panel_style(views[1], config.focus_style, "DOWN 后的待机槽位 2")
	_expect_no_configured_highlight(views[0], config, "DOWN 后的槽位 1")
	expect_eq(headline.text, INITIAL_HEADLINE, "仅移动焦点不能产生进入或取消结果。")
	expect_true(
		status.text.contains(SLOT_LABELS[1]) and status.text.contains("已展开"),
		"状态应跟随槽位 2 并提示尚未确认。",
	)
	expect_true(
		detail.text.contains(SLOT_LABELS[1]) and detail.text.contains("当前焦点"),
		"初始引导的当前焦点说明也应跟随高亮移到槽位 2。",
	)
	# DOWN → 槽位 3，UP 回槽位 2，再 UP 回槽位 1。
	await _tap_key(tree, KEY_DOWN)
	expect_eq(_active_focus(stack), &"slot_3", "第二次 DOWN 应聚焦槽位 3。")
	_expect_panel_style(views[2], config.focus_style, "待机槽位 3")
	_expect_no_configured_highlight(views[1], config, "槽位 2 失去焦点后")
	await _tap_key(tree, KEY_UP)
	expect_eq(_active_focus(stack), &"slot_2", "UP 应回到槽位 2。")
	await _tap_key(tree, KEY_UP)
	expect_eq(_active_focus(stack), &"slot_1", "再次 UP 应回到槽位 1。")
	_expect_all_slots_idle(views, "方向键往返后")
	_expect_panel_style(views[0], config.focus_style, "回到待机槽位 1")
	expect_eq(headline.text, INITIAL_HEADLINE, "方向键往返不能改变结果面板。")
	expect_true(
		detail.text.contains(SLOT_LABELS[0]) and not detail.text.contains(SLOT_LABELS[1]),
		"回到槽位 1 后初始引导不应残留槽位 2。",
	)
	# 鼠标只悬停在槽位 3 的中心，不按下。
	await _mouse_move(tree, views[2].get_global_rect().get_center())
	await _wait_frames(tree, 3)
	expect_eq(_active_focus(stack), &"slot_3", "鼠标悬停应把外层焦点移到槽位 3。")
	expect_eq(stack.get_depth(), 1, "悬停绝不能压入内层页。")
	_expect_all_slots_idle(views, "仅悬停槽位 3 后")
	_expect_panel_style(views[2], config.focus_style, "悬停后的槽位 3")
	_expect_no_configured_highlight(views[1], config, "悬停后未聚焦槽位 2")
	expect_eq(headline.text, INITIAL_HEADLINE, "鼠标悬停不能产生确认或取消结果。")
	expect_true(demo.is_inside_tree(), "只移动高亮不应离开演示场景。")
	_unmount_scene(demo)
	tree.root.size = original_root_size


## 主键盘 Enter 只选中并展开确认区，首帧透明排版，稳定后所有控件落在卡片内。
func test_enter_selects_slot_first_frame_is_transparent_then_layout_is_stable() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var original_root_size: Vector2i = tree.root.size
	tree.root.size = TEST_WINDOW_SIZE
	var demo: Control = await _mount_scene(DEMO_PATH)
	if demo == null:
		expect_not_null(demo, "存档槽位演示场景应能实例化。")
		tree.root.size = original_root_size
		return
	var controller: MenuController = demo.get_node("OuterController") as MenuController
	var presenter: MenuPresenter = demo.get_node("OuterPresenter") as MenuPresenter
	var headline: Label = demo.get_node(RESULT_HEADLINE_PATH) as Label
	var detail: Label = demo.get_node(RESULT_DETAIL_PATH) as Label
	var stack: MenuStack = controller.stack
	var views: Array[MenuEntryViewEmbedded] = _slot_views(presenter)
	var config: MenuEmbeddedConfig = _entry_config(stack, &"slot_1")
	expect_eq(_active_focus(stack), &"slot_1", "前置：焦点应在槽位 1。")
	# 按下 Enter 的同一调用里先核对状态：已选中并同步撑高卡片，新确认区先完全透明。
	tree.root.push_input(_key_event(KEY_ENTER, true))
	expect_eq(stack.get_depth(), 1, "选中槽位本身不改变外层栈深度。")
	expect_true(views[0].is_embedded_active(), "Enter 应立即使槽位 1 进入确认状态。")
	expect_true(is_equal_approx(views[0].size.y, ACTIVE_HEIGHT), "选中后卡片应第一时间增高到 %.0f。" % ACTIVE_HEIGHT)
	var early_root: Control = views[0].get_embedded_root()
	expect_not_null(early_root, "Enter 应真正创建共享确认场景的实例。")
	if early_root != null:
		expect_true(
			is_zero_approx(early_root.self_modulate.a),
			"新确认区在容器尚未排版的瞬间必须透明，不能把宽度为 1 的巨型折行标签画给玩家。",
		)
		expect_true(early_root.clip_contents, "确认区根节点从一开始就应裁剪任何瞬态越界内容。")
	expect_false(
		is_instance_valid(views[1].get_inner_controller())
		or is_instance_valid(views[2].get_inner_controller()),
		"只有当前槽位创建确认区。",
	)
	await tree.process_frame
	tree.root.push_input(_key_event(KEY_ENTER, false))
	await _wait_frames(tree, 5)
	expect_eq(stack.get_depth(), 1, "外层仍停在存档列表；确认区只属于该槽位。")
	expect_eq(_active_focus(stack), &"slot_1", "确认期间外层焦点与选中槽位保持槽位 1。")
	var inner: MenuController = _expect_confirmation_open(views[0], "主键盘 Enter 后")
	expect_not_null(inner, "应有真实的内层控制器。")
	if inner == null or inner.stack == null or inner.presenter == null:
		_unmount_scene(demo)
		tree.root.size = original_root_size
		return
	expect_eq(inner.stack.get_depth(), 1, "确认场景内部只有当前确认页。")
	expect_eq(views[0].get_embedded_root().get_parent().get_child_count(), 1, "内层确认只能有一个活实例。")
	_expect_confirmation_layout(views[0], "稳定后的确认区")
	_expect_layered_styles(views, config, 0, inner, "确认区展开后")
	expect_eq(headline.text, "等待确认 · 尚未进入存档", "右栏应明确尚未确认，不是旧版内层决策。")
	expect_true(
		detail.text.contains(SLOT_LABELS[0]) and detail.text.contains("Esc"),
		"右栏应显示当前槽位并说明确认区的操作。",
	)
	expect_false(detail.text.contains("继续冒险") or detail.text.contains("返回槽位"), "新确认提示不应含旧版菜单项。")
	# RIGHT → 取消；LEFT → 确认进入。焦点移动只换确认项，不关闭确认区。
	await _tap_key(tree, KEY_RIGHT)
	expect_eq(_active_focus(inner.stack), CANCEL_ID, "RIGHT 应把确认区焦点移到「取消」。")
	expect_true(views[0].is_embedded_active(), "只移动内层焦点不能关闭确认区。")
	# 焦点移动会触发展示器重送样式；并排按钮必须保持紧凑尺寸，不能恢复默认宽度挤爆卡片。
	_expect_confirmation_layout(views[0], "内层 RIGHT 到取消后")
	_expect_layered_styles(views, config, 0, inner, "内层 RIGHT 到取消", CANCEL_ID)
	expect_true(
		(views[0].get_embedded_root().get_node("Surface/Body/DecisionStatus") as Label)
		.text.contains("取消"),
		"内层状态文字应跟随焦点到取消项。",
	)
	expect_eq(headline.text, "等待确认 · 尚未进入存档", "仅移动内层焦点不能提前产生结果。")
	await _tap_key(tree, KEY_LEFT)
	expect_eq(_active_focus(inner.stack), CONFIRM_ID, "LEFT 应回到确认进入。")
	_expect_confirmation_layout(views[0], "内层 LEFT 回到确认后")
	for _index: int in range(3):
		await _tap_key(tree, KEY_RIGHT)
		_expect_confirmation_layout(views[0], "内层往返焦点第 %d 次向右" % (_index + 1))
		await _tap_key(tree, KEY_LEFT)
		_expect_confirmation_layout(views[0], "内层往返焦点第 %d 次向左" % (_index + 1))
	_unmount_scene(demo)
	tree.root.size = original_root_size


## 内层确认/取消、重新进入重建实例、Esc 只收确认区、根 Esc 回总入口。
func test_keyboard_confirm_cancel_escape_reentry_and_root_return() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var original_root_size: Vector2i = tree.root.size
	tree.root.size = TEST_WINDOW_SIZE
	var demo: Control = await _mount_scene(DEMO_PATH)
	if demo == null:
		expect_not_null(demo, "存档槽位演示场景应能实例化。")
		tree.root.size = original_root_size
		return
	var router: MenuInputRouter = demo.get_node("OuterRouter") as MenuInputRouter
	var controller: MenuController = demo.get_node("OuterController") as MenuController
	var presenter: MenuPresenter = demo.get_node("OuterPresenter") as MenuPresenter
	var headline: Label = demo.get_node(RESULT_HEADLINE_PATH) as Label
	var detail: Label = demo.get_node(RESULT_DETAIL_PATH) as Label
	var stack: MenuStack = controller.stack
	var views: Array[MenuEntryViewEmbedded] = _slot_views(presenter)
	var config: MenuEmbeddedConfig = _entry_config(stack, &"slot_1")
	# 槽位 1：Enter 展开，再 Enter 确认进入。右栏显示真实载荷，绝不切换场景。
	await _tap_key(tree, KEY_ENTER)
	await _wait_frames(tree, 3)
	var inner_1: MenuController = views[0].get_inner_controller()
	expect_not_null(inner_1, "槽位 1 确认应实例化内层控制器。")
	expect_true(router.enabled, "外层路由器保持启用，由内嵌视图的输入拦截层锁定外层。")
	await _tap_key(tree, KEY_ENTER)
	await _wait_frames(tree, 3)
	expect_false(views[0].is_embedded_active(), "在「确认进入」上按 Enter 应收起确认区。")
	expect_null(views[0].get_embedded_root(), "确认后应释放确认区内容实例。")
	expect_false(is_instance_valid(inner_1), "确认后旧内层控制器应释放。")
	expect_eq(stack.get_depth(), 1, "确认结果只返回外层，不切换真实游戏场景。")
	expect_eq(_active_focus(stack), &"slot_1", "确认后外层焦点保留在槽位 1。")
	_expect_all_slots_idle(views, "槽位 1 确认后")
	_expect_panel_style(views[0], config.focus_style, "确认后待机槽位 1")
	expect_true(router.enabled, "确认收起后外层路由器继续处理导航。")
	expect_eq(headline.text, ENTERED_HEADLINE + SLOT_LABELS[0], "右栏应以真实槽位名称报告已进入。")
	expect_true(
		detail.text.contains("\"confirmed\": true") and detail.text.contains("\"slot\": \"slot_1\""),
		"确认载荷应写明 confirmed=true 与 slot_1。",
	)
	expect_true(
		detail.text.contains(SLOT_SUMMARIES[0]) and detail.text.contains("不读写真实存档"),
		"右栏应展示对应槽位的完整摘要并说明仅为演示。",
	)
	# 槽位 2：Enter 展开 → RIGHT 到取消 → Enter 显式取消，不进入存档。
	await _tap_key(tree, KEY_DOWN)
	expect_eq(_active_focus(stack), &"slot_2", "DOWN 应切到槽位 2。")
	await _tap_key(tree, KEY_ENTER)
	await _wait_frames(tree, 3)
	var inner_2: MenuController = _expect_confirmation_open(views[1], "槽位 2")
	expect_not_null(inner_2, "槽位 2 应新建内层控制器。")
	if inner_2 == null:
		_unmount_scene(demo)
		tree.root.size = original_root_size
		return
	expect_true(inner_2 != inner_1, "再次选中其他槽位必须创建新的内层实例。")
	_expect_layered_styles(views, config, 1, inner_2, "槽位 2 确认中")
	await _tap_key(tree, KEY_DOWN)
	expect_eq(_active_focus(inner_2.stack), CONFIRM_ID, "确认区只有一行，DOWN 不应越过当前确认项或让外层换槽。")
	expect_eq(_active_focus(stack), &"slot_2", "内层确认期间外层焦点锁定。")
	await _tap_key(tree, KEY_RIGHT)
	expect_eq(_active_focus(inner_2.stack), CANCEL_ID, "RIGHT 后焦点应在取消。")
	await _tap_key(tree, KEY_ENTER)
	await _wait_frames(tree, 3)
	expect_false(views[1].is_embedded_active(), "Enter 确认「取消」后应收起确认区。")
	expect_false(is_instance_valid(inner_2), "显式取消后旧内层实例应释放。")
	expect_eq(_active_focus(stack), &"slot_2", "取消后仍停留在槽位 2 列表项。")
	expect_eq(stack.get_depth(), 1, "取消不改变外层栈。")
	expect_eq(headline.text, CANCELLED_HEADLINE, "显式取消应显示留在列表的真实结果。")
	expect_true(
		detail.text.contains(SLOT_LABELS[1]) and detail.text.contains("\"confirmed\": false")
		and detail.text.contains("\"slot\": \"slot_2\""),
		"取消载荷应标明未确认的槽位 2。",
	)
	expect_false(detail.text.contains("\"confirmed\": true"), "取消不能伪装成已进入。")
	expect_false(detail.text.contains(SLOT_SUMMARIES[0]), "槽位 2 的结果不能残留槽位 1 的摘要。")
	_expect_all_slots_idle(views, "槽位 2 取消后")
	# 槽位 3：小键盘 Enter 也能选中；Esc 只取消确认区，不退出演示。
	await _tap_key(tree, KEY_DOWN)
	expect_eq(_active_focus(stack), &"slot_3", "DOWN 应切到槽位 3。")
	await _tap_key(tree, KEY_KP_ENTER)
	await _wait_frames(tree, 3)
	expect_true(views[2].is_embedded_active(), "小键盘 Enter（ui_accept）也应选中槽位并出现确认区。")
	var inner_3: MenuController = _expect_confirmation_open(views[2], "小键盘 Enter 后")
	expect_not_null(inner_3, "槽位 3 应新建内层控制器。")
	if inner_3 == null:
		_unmount_scene(demo)
		tree.root.size = original_root_size
		return
	expect_true(inner_3 != inner_2 and inner_3 != inner_1, "槽位 3 不能复用前两次的确认实例。")
	var inner_3_id: int = inner_3.get_instance_id()
	_expect_layered_styles(views, config, 2, inner_3, "槽位 3 确认中")
	await _tap_key(tree, KEY_ESCAPE)
	await _wait_frames(tree, 3)
	expect_false(views[2].is_embedded_active(), "Esc 应关闭确认区。")
	expect_false(
		is_instance_valid(inner_3) and inner_3.get_instance_id() == inner_3_id,
		"Esc 后旧内层控制器应释放。",
	)
	expect_true(is_instance_valid(demo) and demo.is_inside_tree(), "Esc 只关闭确认区，不应离开存档演示。")
	expect_eq(stack.get_depth(), 1, "Esc 取消后仍在外层存档列表。")
	expect_eq(_active_focus(stack), &"slot_3", "Esc 取消后焦点保留在槽位 3。")
	expect_eq(headline.text, CANCELLED_HEADLINE, "Esc 取消也应显示未进入的真实结果。")
	expect_true(
		detail.text.contains(SLOT_LABELS[2]) and detail.text.contains("cancelled = true")
		and detail.text.contains("value = null"),
		"Esc 结果应说明空值取消且不携带确认载荷。",
	)
	expect_false(detail.text.contains("\"confirmed\": true"), "Esc 取消不能产生确认载荷。")
	_expect_all_slots_idle(views, "槽位 3 Esc 后")
	_expect_panel_style(views[2], config.focus_style, "Esc 收起后的槽位 3")
	expect_true(router.enabled, "Esc 收起后外层键盘路由恢复。")
	# 确认区已经收起，再按 Esc 才由演示外壳返回总入口。
	await _tap_key(tree, KEY_ESCAPE)
	await _wait_frames(tree, 4)
	var hub: Node = tree.current_scene
	expect_not_null(hub, "外层待机 Esc 后应切换回总入口场景。")
	if hub != null:
		expect_eq(hub.scene_file_path, HUB_PATH, "只有外层待机 Esc 才返回总入口。")
		_unmount_scene(hub)
	_unmount_scene(demo)
	tree.root.size = original_root_size


## 鼠标悬停只高亮，左键选中后点取消或确认进入，三条真实结果路径都可走通。
func test_mouse_click_selects_then_cancel_and_confirm_are_reported() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var original_root_size: Vector2i = tree.root.size
	tree.root.size = TEST_WINDOW_SIZE
	var demo: Control = await _mount_scene(DEMO_PATH)
	if demo == null:
		expect_not_null(demo, "存档槽位演示场景应能实例化。")
		tree.root.size = original_root_size
		return
	var controller: MenuController = demo.get_node("OuterController") as MenuController
	var presenter: MenuPresenter = demo.get_node("OuterPresenter") as MenuPresenter
	var headline: Label = demo.get_node(RESULT_HEADLINE_PATH) as Label
	var detail: Label = demo.get_node(RESULT_DETAIL_PATH) as Label
	var stack: MenuStack = controller.stack
	var views: Array[MenuEntryViewEmbedded] = _slot_views(presenter)
	var config: MenuEmbeddedConfig = _entry_config(stack, &"slot_1")
	_expect_all_slots_idle(views, "鼠标操作前")
	# 点击槽位 2 的摘要区域：悬停先移动外层焦点，左键随后选中当前槽位。
	var slot_2_point: Vector2 = views[1].get_global_rect().get_center()
	await _click_at(tree, slot_2_point)
	await _wait_frames(tree, 4)
	expect_eq(_active_focus(stack), &"slot_2", "左键点击槽位 2 应把焦点移到槽位 2。")
	expect_true(views[1].is_embedded_active(), "左键点击槽位 2 后才出现确认区。")
	var inner_2: MenuController = _expect_confirmation_open(views[1], "鼠标选中槽位 2")
	if inner_2 == null or inner_2.presenter == null:
		_unmount_scene(demo)
		tree.root.size = original_root_size
		return
	_expect_confirmation_layout(views[1], "鼠标选中槽位 2 后")
	_expect_layered_styles(views, config, 1, inner_2, "鼠标选中槽位 2")
	var cancel_view: Control = inner_2.presenter.get_view(CANCEL_ID) as Control
	expect_not_null(cancel_view, "确认区应有可点击的取消视图。")
	if cancel_view == null:
		_unmount_scene(demo)
		tree.root.size = original_root_size
		return
	# 左键点击取消按钮内部：指针移入先让内层焦点跟随到取消，按下后提交取消。
	await _click_at(tree, cancel_view.get_global_rect().position + Vector2(24.0, 14.0))
	await _wait_frames(tree, 4)
	expect_false(views[1].is_embedded_active(), "左键点击取消应关闭确认区。")
	expect_false(is_instance_valid(inner_2), "鼠标取消后旧内层实例应释放。")
	expect_eq(_active_focus(stack), &"slot_2", "鼠标取消后外层焦点仍在槽位 2。")
	_expect_all_slots_idle(views, "鼠标取消后")
	expect_eq(headline.text, CANCELLED_HEADLINE, "鼠标取消应更新右栏为留在列表。")
	expect_true(
		detail.text.contains(SLOT_LABELS[1]) and detail.text.contains("\"confirmed\": false")
		and detail.text.contains("\"slot\": \"slot_2\""),
		"鼠标取消结果应写明槽位 2 与 confirmed=false。",
	)
	# 点击槽位 3：用鼠标选中并确认进入。
	await _click_at(tree, views[2].get_global_rect().get_center())
	await _wait_frames(tree, 4)
	expect_eq(_active_focus(stack), &"slot_3", "左键点击槽位 3 应把焦点移到槽位 3。")
	expect_true(views[2].is_embedded_active(), "槽位 3 被左键选中后应出现确认区。")
	var inner_3: MenuController = _expect_confirmation_open(views[2], "鼠标选中槽位 3")
	if inner_3 == null or inner_3.presenter == null:
		_unmount_scene(demo)
		tree.root.size = original_root_size
		return
	_expect_confirmation_layout(views[2], "鼠标选中槽位 3 后")
	_expect_layered_styles(views, config, 2, inner_3, "鼠标选中槽位 3")
	var confirm_view: Control = inner_3.presenter.get_view(CONFIRM_ID) as Control
	expect_not_null(confirm_view, "确认区应有可点击的确认进入视图。")
	if confirm_view == null:
		_unmount_scene(demo)
		tree.root.size = original_root_size
		return
	await _click_at(tree, confirm_view.get_global_rect().position + Vector2(24.0, 14.0))
	await _wait_frames(tree, 4)
	expect_false(views[2].is_embedded_active(), "左键点击确认进入应关闭确认区。")
	expect_false(is_instance_valid(inner_3), "鼠标确认后旧内层实例应释放。")
	expect_eq(_active_focus(stack), &"slot_3", "鼠标确认后仍保留外层槽位 3 焦点。")
	expect_eq(stack.get_depth(), 1, "鼠标确认后外层仍只有存档列表。")
	_expect_all_slots_idle(views, "鼠标确认后")
	expect_eq(headline.text, ENTERED_HEADLINE + SLOT_LABELS[2], "鼠标确认后右栏应显示已进入槽位 3。")
	expect_true(
		detail.text.contains("\"confirmed\": true") and detail.text.contains("\"slot\": \"slot_3\"")
		and detail.text.contains(SLOT_SUMMARIES[2]),
		"鼠标确认应返回槽位 3 的真实确认载荷与空存档摘要。",
	)
	expect_false(detail.text.contains("\"slot\": \"slot_2\""), "槽位 3 的确认结果不应残留槽位 2。")
	_unmount_scene(demo)
	tree.root.size = original_root_size
