extends MenuTestCase


##
## 存档槽位演示的回归测试。
##
## 真实挂载静态场景，通过根窗口注入键盘与鼠标事件驱动外层/内层路由器：[br]
## 检查配置里的两种 StyleBox 分层高亮、ON_CONFIRM 待机不创建内层、Enter/左键进入内层、[br]
## 内层焦点移动时外层锁定与高亮跟随、Esc 只折叠内层并保留槽位、重新进入时重新实例化，[br]
## 以及内层确认/取消/根页 Esc 交回的真实结果更新。
##


## 存档槽位演示场景路径。
const DEMO_PATH: String = "res://scenes/examples/menu_save_slots_demo/menu_save_slots_demo.tscn"

## 总入口场景路径。
const HUB_PATH: String = "res://scenes/examples/menu_demo_hub/menu_demo_hub.tscn"

## 演示测试使用的桌面窗口尺寸。
const TEST_WINDOW_SIZE: Vector2i = Vector2i(1280, 960)

## 外层三个槽位的条目 id。
const SLOT_IDS: Array[StringName] = [&"slot_1", &"slot_2", &"slot_3"]

## 外层三个槽位的标签，与 MenuEntry.label 及脚本中的结果名称一致。
const SLOT_LABELS: Array[String] = [
	"槽位 01 · 星港旅人",
	"槽位 02 · 潮汐灯塔",
	"槽位 03 · 未启程的旅人",
]

## “继续冒险”条目的 id。
const CONTINUE_ID: StringName = &"continue_adventure"

## “返回槽位”条目的 id。
const BACK_ID: StringName = &"back_to_slots"

## 插件绘制内层强高亮的动态 Panel 名称。
const INNER_OVERLAY_NAME: String = "MenuEmbeddedInnerFocusOverlay"

## 结果标题 Label 的节点路径。
const RESULT_HEADLINE_PATH: String = (
	"PageMargin/PageColumn/BodyRow/ResultPanel/ResultColumn/ResultHeadline"
)

## 结果详情 Label 的节点路径。
const RESULT_DETAIL_PATH: String = (
	"PageMargin/PageColumn/BodyRow/ResultPanel/ResultColumn/ResultDetail"
)

## 外层焦点状态 Label 的节点路径。
const FOCUS_STATUS_PATH: String = (
	"PageMargin/PageColumn/BodyRow/ResultPanel/ResultColumn/FocusStatusLabel"
)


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


## 向真实根窗口注入一次完整按键。
func _tap_key(p_tree: SceneTree, p_key: int) -> void:
	p_tree.root.push_input(_key_event(p_key, true))
	await p_tree.process_frame
	p_tree.root.push_input(_key_event(p_key, false))
	await p_tree.process_frame
	await p_tree.process_frame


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
	await p_tree.process_frame
	await p_tree.process_frame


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
	expect_true(
		applied != null and applied == p_expected,
		"%s：实际应用的 panel 样式应是配置指定的 StyleBox。" % p_tag,
	)


## 断言外层视图没有套用任何配置的高亮样式（仍是主题的普通待机外观）。
func _expect_no_configured_highlight(
	p_view: Control, p_config: MenuEmbeddedConfig, p_tag: String,
) -> void:
	var applied: StyleBox = _panel_style(p_view)
	expect_not_null(applied, "%s：普通外层槽位仍应有主题自带的 panel 样式。" % p_tag)
	if p_config == null:
		return
	expect_true(
		applied != p_config.focus_style
			and applied != p_config.active_outer_style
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
	expect_true(
		overlay.size.x > 0.0 and overlay.size.y > 0.0,
		"%s：强调层应覆盖真实的内层焦点区域。" % p_tag,
	)


## 断言指定内层视图上没有任何强高亮强调层。
func _expect_no_inner_overlay(p_inner_view: Control, p_tag: String) -> void:
	if p_inner_view == null or not is_instance_valid(p_inner_view):
		return
	expect_null(
		p_inner_view.get_node_or_null(INNER_OVERLAY_NAME),
		"%s：非焦点的内层选项不应保留强高亮强调层。" % p_tag,
	)


## 断言所有槽位都处于不活动的待机状态：没有内层实例、没有变暗。
func _expect_all_slots_idle(p_views: Array[MenuEntryViewEmbedded], p_tag: String) -> void:
	for index: int in range(p_views.size()):
		var view: MenuEntryViewEmbedded = p_views[index]
		expect_not_null(view, "%s：槽位 %d 的视图应存在。" % [p_tag, index + 1])
		if view == null:
			continue
		expect_false(view.is_embedded_active(), "%s：槽位 %d 不应处于内层活动状态。" % [p_tag, index + 1])
		expect_null(view.get_inner_controller(), "%s：槽位 %d 不应创建内层控制器。" % [p_tag, index + 1])
		expect_null(view.get_embedded_root(), "%s：槽位 %d 不应创建内层内容实例。" % [p_tag, index + 1])
		expect_eq(view.modulate, Color.WHITE, "%s：槽位 %d 不应被淡出或遮暗。" % [p_tag, index + 1])
		expect_eq(view.self_modulate, Color.WHITE, "%s：槽位 %d 自身应保持完全不透明。" % [p_tag, index + 1])


## 收集节点子树中所有真实 Label 的文本。
func _collect_label_texts(p_node: Node, p_out: PackedStringArray) -> void:
	for child: Node in p_node.get_children():
		if child is Label:
			p_out.append((child as Label).text)
		_collect_label_texts(child, p_out)


## 断言三个内层决策项的文字真实出现在内层视图中（由 presenter 渲染）。
func _expect_inner_option_text(
	p_inner: MenuController, p_entry_id: StringName, p_expected: PackedStringArray, p_tag: String,
) -> void:
	var inner_view: Control = p_inner.presenter.get_view(p_entry_id) as Control
	expect_not_null(inner_view, "%s：内层选项 %s 应有真实视图。" % [p_tag, str(p_entry_id)])
	if inner_view == null:
		return
	var texts: PackedStringArray = PackedStringArray()
	_collect_label_texts(inner_view, texts)
	var joined: String = "\n".join(texts)
	for expected: String in p_expected:
		expect_true(
			joined.contains(expected),
			"%s：内层选项 %s 的视图文字应包含「%s」（实际：%s）。" % [p_tag, str(p_entry_id), expected, joined],
		)


## 配置资源必须明确声明分层高亮的两个 StyleBox，并保持 ON_CONFIRM 与不遮暗。
func test_config_declares_layered_styleboxes_on_confirm_and_no_dim() -> void:
	var config: MenuEmbeddedConfig = load(
		"res://scenes/examples/menu_save_slots_demo/save_slot_embedded.tres"
	) as MenuEmbeddedConfig
	expect_not_null(config, "存档槽位示例应使用独立可打包的 MenuEmbeddedConfig 资源。")
	if config == null:
		return
	expect_not_null(config.scene, "配置应指向本示例目录内的内层决策场景。")
	if config.scene != null:
		expect_eq(
			config.scene.resource_path,
			"res://scenes/examples/menu_save_slots_demo/save_slot_decision.tscn",
			"内层决策场景应来自本示例目录，不依赖外部未打包资源。",
		)
	expect_false(config.override_activation_mode, "示例不应覆盖默认激活模式，保持 ON_CONFIRM。")
	expect_eq(
		config.activation_mode, MenuEmbeddedConfig.ActivationMode.ON_CONFIRM,
		"激活模式应为 ON_CONFIRM：待机聚焦只高亮外层，确认后才进入内层。",
	)
	expect_true(config.focus_style is StyleBox, "focus_style 应为非空 StyleBox，作为待机外层焦点高亮。")
	expect_true(config.active_outer_style is StyleBox, "active_outer_style 应为非空 StyleBox，作为父槽位的弱高亮。")
	expect_true(config.inner_focus_style is StyleBox, "inner_focus_style 应为非空 StyleBox，作为内层焦点的独立强高亮。")
	expect_false(is_same(config.active_outer_style, config.focus_style), "父槽位弱高亮应与待机焦点样式区分。")
	expect_false(is_same(config.inner_focus_style, config.active_outer_style), "内层强高亮应与父槽位弱高亮区分。")
	expect_false(is_same(config.inner_focus_style, config.focus_style), "内层强高亮应与外层待机焦点区分。")
	expect_true(is_zero_approx(config.dim_outer), "dim_outer 应显式为 0：不淡出、不遮暗父/外层槽位。")
	expect_true(config.override_recreate_on_enter, "应显式开启每次进入时重建内层实例。")
	expect_true(config.recreate_on_enter, "recreate_on_enter 应为 true，取消或 Esc 折叠后释放旧实例。")
	expect_true(config.highlight_whole_option, "内层未指定 focus_target_path 时保持整卡外层高亮。")


## 初始与待机只高亮外层当前槽位，不创建任何内层内容，上下键仍可切换三个槽位。
func test_idle_only_outer_slots_highlight_and_arrows_switch_without_entering() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var original_root_size: Vector2i = tree.root.size
	tree.root.size = TEST_WINDOW_SIZE
	var demo: Control = await _mount_scene(DEMO_PATH)
	expect_not_null(demo, "存档槽位演示场景应能实例化并挂载。")
	if demo == null:
		tree.root.size = original_root_size
		return
	var router: MenuInputRouter = demo.get_node("OuterRouter") as MenuInputRouter
	var controller: MenuController = demo.get_node("OuterController") as MenuController
	var presenter: MenuPresenter = demo.get_node("OuterPresenter") as MenuPresenter
	var headline: Label = demo.get_node(RESULT_HEADLINE_PATH) as Label
	var status: Label = demo.get_node(FOCUS_STATUS_PATH) as Label
	var stack: MenuStack = controller.stack if controller != null else null
	var views: Array[MenuEntryViewEmbedded] = []
	if presenter != null:
		views = _slot_views(presenter)
	if (
		router == null or controller == null or presenter == null or headline == null or status == null
		or stack == null or views.size() != 3
	):
		_unmount_scene(demo)
		tree.root.size = original_root_size
		return
	expect_true(router.mouse_input_enabled, "外层路由器应显式启用鼠标输入，支持左键点击槽位。")
	expect_eq(stack.get_depth(), 1, "外层初始应只有根页。")
	expect_eq(_active_page_id(stack), &"save_slots", "外层根页应为 save_slots。")
	expect_eq(_active_focus(stack), &"slot_1", "初始外层焦点应在槽位 1。")
	expect_eq(presenter.view_container.get_child_count(), 3, "外层只有三个静态声明的槽位视图，不应动态增删卡片。")
	for index: int in range(3):
		var config: MenuEmbeddedConfig = _entry_config(stack, SLOT_IDS[index])
		expect_not_null(config, "槽位 %d 应共用菜单配置资源。" % (index + 1))
		if config != null and index == 0:
			expect_false(config.override_activation_mode, "运行中的槽位应继承 ON_CONFIRM 默认模式。")
			_expect_panel_style(views[0], config.focus_style, "初始槽位 1")
			_expect_no_configured_highlight(views[1], config, "初始槽位 2")
			_expect_no_configured_highlight(views[2], config, "初始槽位 3")
		expect_eq(
			views[index].get_node("SlotHeader/SlotText/SlotTitle").get("text"), SLOT_LABELS[index],
			"静态卡片标题应来自外层 label。",
		)
		var summary: Label = views[index].get_node("SlotHeader/SlotText/SlotSummary") as Label
		expect_true(summary.visible, "待机卡片应显示 value_text 摘要。")
		expect_false(summary.text.is_empty(), "待机卡片摘要不应为空。")
	_expect_all_slots_idle(views, "初始")
	expect_eq(headline.text, "尚未进入内层", "初始右侧结果应保持待决定。")
	expect_true(status.text.contains("待机"), "初始状态条应说明外层待机。")
	expect_true(status.text.contains(SLOT_LABELS[0]), "初始状态条应标出外层焦点槽位。")
	# DOWN：槽位 1 → 槽位 2，只换外层高亮。
	await _tap_key(tree, KEY_DOWN)
	expect_eq(_active_focus(stack), &"slot_2", "DOWN 应把外层焦点切到槽位 2。")
	expect_eq(stack.get_depth(), 1, "待机 DOWN 不应压入新页。")
	var config_2: MenuEmbeddedConfig = _entry_config(stack, &"slot_2")
	_expect_panel_style(views[1], config_2.focus_style if config_2 != null else null, "DOWN 后槽位 2")
	_expect_no_configured_highlight(views[0], config_2, "DOWN 后槽位 1")
	_expect_all_slots_idle(views, "DOWN 后")
	expect_eq(headline.text, "尚未进入内层", "只移动外层焦点不应产生返回结果。")
	expect_true(
		status.text.contains(SLOT_LABELS[1]) and status.text.contains("待机"),
		"状态条应跟随外层焦点到槽位 2 且仍待机。",
	)
	# DOWN：槽位 2 → 槽位 3。
	await _tap_key(tree, KEY_DOWN)
	expect_eq(_active_focus(stack), &"slot_3", "第二次 DOWN 应把外层焦点切到槽位 3。")
	var config_3: MenuEmbeddedConfig = _entry_config(stack, &"slot_3")
	_expect_panel_style(views[2], config_3.focus_style if config_3 != null else null, "DOWN 后槽位 3")
	_expect_no_configured_highlight(views[1], config_3, "再次 DOWN 后槽位 2")
	_expect_all_slots_idle(views, "第二次 DOWN 后")
	# UP：槽位 3 → 槽位 2 → 槽位 1。
	await _tap_key(tree, KEY_UP)
	expect_eq(_active_focus(stack), &"slot_2", "UP 应把外层焦点从槽位 3 切回槽位 2。")
	_expect_panel_style(views[1], config_2.focus_style if config_2 != null else null, "UP 后槽位 2")
	_expect_no_configured_highlight(views[2], config_2, "UP 后槽位 3")
	await _tap_key(tree, KEY_UP)
	expect_eq(_active_focus(stack), &"slot_1", "再次 UP 应把外层焦点切回槽位 1。")
	_expect_no_configured_highlight(views[1], config_2, "回到槽位 1 后的槽位 2")
	_expect_all_slots_idle(views, "UP 回到槽位 1 后")
	expect_eq(headline.text, "尚未进入内层", "待机方向键切换全程都不应提前创建内层或产生结果。")
	expect_true(status.text.contains("待机") and status.text.contains(SLOT_LABELS[0]), "状态条应回到槽位 1 待机。")
	expect_true(demo.is_inside_tree(), "外层待机切换不应离开演示场景。")
	_unmount_scene(demo)
	tree.root.size = original_root_size


## Enter 确认才激活槽位 1 的内层。RIGHT/LEFT 只移动内层焦点，DOWN/UP 被拦截。
## 外层弱高亮与内层强高亮随焦点真实生效，Esc 只折叠内层并保留槽位焦点。
func test_enter_activates_inner_layered_styles_follow_focus_and_esc_folds_back() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var original_root_size: Vector2i = tree.root.size
	tree.root.size = TEST_WINDOW_SIZE
	var demo: Control = await _mount_scene(DEMO_PATH)
	expect_not_null(demo, "存档槽位演示场景应能实例化并挂载。")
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
	var views: Array[MenuEntryViewEmbedded] = []
	if presenter != null:
		views = _slot_views(presenter)
	if (
		router == null or controller == null or presenter == null or headline == null or detail == null
		or status == null or stack == null or views.size() != 3
	):
		_unmount_scene(demo)
		tree.root.size = original_root_size
		return
	expect_eq(_active_focus(stack), &"slot_1", "前置：初始外层焦点在槽位 1。")
	_expect_all_slots_idle(views, "按 Enter 前")
	var config: MenuEmbeddedConfig = _entry_config(stack, &"slot_1")
	expect_not_null(config, "槽位 1 应挂有内嵌配置。")
	if config == null:
		_unmount_scene(demo)
		tree.root.size = original_root_size
		return
	_expect_panel_style(views[0], config.focus_style, "按 Enter 前的槽位 1")
	# Enter：槽位 1 进入内层，初始焦点在“继续冒险”。
	await _tap_key(tree, KEY_ENTER)
	await _wait_frames(tree, 2)
	expect_true(views[0].is_embedded_active(), "Enter 后槽位 1 应进入内层活动状态。")
	expect_eq(_active_focus(stack), &"slot_1", "进入内层后外层焦点应保持在槽位 1。")
	expect_eq(stack.get_depth(), 1, "激活内层不应改变外层栈深度。")
	expect_eq(presenter.view_container.get_child_count(), 3, "激活内层不应动态增删外层槽位视图。")
	var inner: MenuController = views[0].get_inner_controller()
	expect_not_null(inner, "槽位 1 应创建内层控制器。")
	if inner == null or inner.stack == null or inner.presenter == null or inner.router == null:
		_unmount_scene(demo)
		tree.root.size = original_root_size
		return
	var inner_stack: MenuStack = inner.stack
	expect_eq(inner_stack.get_depth(), 1, "内层初始应只有决策根页。")
	expect_eq(_active_page_id(inner_stack), &"slot_decision", "内层根页应为 slot_decision。")
	expect_eq(_active_focus(inner_stack), CONTINUE_ID, "内层初始焦点应在“继续冒险”。")
	expect_eq(headline.text, "内层决策中 · 等待决定", "进入内层后结果面板应切到等待决定，尚未产生返回结果。")
	expect_true(
		detail.text.contains(SLOT_LABELS[0]) and detail.text.contains("返回槽位"),
		"等待决定说明应标明当前父槽位与可确认或返回的内层选项。",
	)
	expect_null(views[1].get_embedded_root(), "内层活动期间槽位 2 仍不应创建内容。")
	expect_null(views[2].get_embedded_root(), "内层活动期间槽位 3 仍不应创建内容。")
	var inner_root: Control = views[0].get_embedded_root()
	expect_not_null(inner_root, "槽位 1 的已确认内层应实例化决策场景。")
	if inner_root == null:
		_unmount_scene(demo)
		tree.root.size = original_root_size
		return
	expect_true(
		inner_root.scene_file_path.ends_with("menu_save_slots_demo/save_slot_decision.tscn"),
		"内层根节点应为示例目录内 save_slot_decision.tscn 的实例。",
	)
	expect_eq(str(inner_root.call("get_slot_id")), "slot_1", "同一决策场景实例化到槽位 1 后应读取到 slot_1。")
	expect_eq(str(inner_root.call("get_slot_label")), SLOT_LABELS[0], "同一决策场景实例化到槽位 1 后应读取到槽位 1 的名称。")
	var decision_title: Label = inner_root.get_node_or_null("Surface/Body/DecisionTitle") as Label
	var decision_status: Label = inner_root.get_node_or_null("Surface/Body/DecisionStatus") as Label
	expect_not_null(decision_title, "内层应有静态的决策标题。")
	expect_not_null(decision_status, "内层应有静态的决策状态标签。")
	if decision_title != null:
		expect_eq(decision_title.text, "要继续这段冒险吗？", "内层应展示通用存档决策标题。")
	_expect_inner_option_text(inner, CONTINUE_ID, PackedStringArray(["继续冒险", "读取存档"]), "激活后")
	_expect_inner_option_text(inner, BACK_ID, PackedStringArray(["返回槽位", "保留进度"]), "激活后")
	if decision_status != null:
		expect_true(decision_status.text.contains(SLOT_LABELS[0]), "内层状态应显示当前父槽位名称。")
		expect_true(decision_status.text.contains("待决定"), "内层初始应等待用户确认。")
	# 分层高亮：父槽位保持较弱 active_outer_style，未聚焦兄弟槽位不套用任何高亮。
	_expect_panel_style(views[0], config.active_outer_style, "内层活动时的父槽位 1")
	expect_true(_panel_style(views[0]) != config.focus_style, "内层活动时父槽位不应继续使用外层待机焦点样式。")
	expect_true(_panel_style(views[0]) != config.inner_focus_style, "父槽位不应被套上内层强高亮。")
	_expect_no_configured_highlight(views[1], config, "内层活动时的槽位 2")
	_expect_no_configured_highlight(views[2], config, "内层活动时的槽位 3")
	expect_true(views[0].is_embedded_active(), "父槽位仍应是活动视图。")
	expect_false(views[1].is_embedded_active(), "槽位 2 不应被激活。")
	expect_false(views[2].is_embedded_active(), "槽位 3 不应被激活。")
	expect_true(
		views[0].get_node("SlotHeader/SlotText/SlotSummary").get("visible") == false,
		"内层展开时槽位卡片摘要应让位给内层内容。",
	)
	expect_true(
		views[1].get_node("SlotHeader/SlotText/SlotSummary").get("visible") == true,
		"未激活槽位仍显示静态摘要。",
	)
	var continue_view: Control = inner.presenter.get_view(CONTINUE_ID) as Control
	var back_view: Control = inner.presenter.get_view(BACK_ID) as Control
	expect_not_null(continue_view, "内层应有“继续冒险”的真实视图。")
	expect_not_null(back_view, "内层应有“返回槽位”的真实视图。")
	_expect_inner_overlay(continue_view, config, "激活后内层焦点“继续冒险”")
	_expect_no_inner_overlay(back_view, "激活后非焦点的“返回槽位”")
	expect_null(views[0].get_node_or_null(INNER_OVERLAY_NAME), "强高亮强调层应叠加在内层焦点选项上，而不是父槽位卡片根上。")
	expect_true(
		status.text.contains(SLOT_LABELS[0]) and status.text.contains("内层决策中"),
		"状态条应显示槽位 1 内层决策中。",
	)
	# RIGHT：内层焦点移到第二项“返回槽位”，外层焦点与父弱高亮保持不变。
	await _tap_key(tree, KEY_RIGHT)
	await _wait_frames(tree, 2)
	expect_eq(_active_focus(inner_stack), BACK_ID, "RIGHT 应把内层焦点移到第二项“返回槽位”。")
	expect_eq(_active_focus(stack), &"slot_1", "RIGHT 只移动内层焦点，外层焦点必须仍是槽位 1。")
	expect_eq(stack.get_depth(), 1, "RIGHT 不应改变外层栈。")
	expect_true(views[0].is_embedded_active(), "RIGHT 后槽位 1 内层应仍活动。")
	_expect_panel_style(views[0], config.active_outer_style, "RIGHT 后的父槽位 1")
	_expect_no_configured_highlight(views[1], config, "RIGHT 后的槽位 2")
	_expect_inner_overlay(back_view, config, "RIGHT 后内层焦点“返回槽位”")
	_expect_no_inner_overlay(continue_view, "RIGHT 后非焦点的“继续冒险”")
	if decision_status != null:
		expect_true(decision_status.text.contains("返回槽位"), "RIGHT 后内层状态应说明当前停在“返回槽位”。")
		expect_true(decision_status.text.contains("不会继续"), "停在“返回槽位”时状态应明确尚未继续。")
	expect_eq(headline.text, "内层决策中 · 等待决定", "仅移动内层焦点不应提前产生返回结果，仍停留在等待决定。")
	# LEFT：内层焦点回到第一项，强调层跟随回到“继续冒险”。
	await _tap_key(tree, KEY_LEFT)
	await _wait_frames(tree, 2)
	expect_eq(_active_focus(inner_stack), CONTINUE_ID, "LEFT 应把内层焦点移回第一项“继续冒险”。")
	expect_eq(_active_focus(stack), &"slot_1", "LEFT 后外层焦点应仍是槽位 1。")
	_expect_panel_style(views[0], config.active_outer_style, "LEFT 后的父槽位 1")
	_expect_inner_overlay(continue_view, config, "LEFT 后内层焦点“继续冒险”")
	_expect_no_inner_overlay(back_view, "LEFT 后非焦点的“返回槽位”")
	if decision_status != null:
		expect_true(
			decision_status.text.contains("继续冒险") and decision_status.text.contains("待决定"),
			"LEFT 后状态应说明仍在等待确认。",
		)
	# 内层活动期间：DOWN / UP 必须被拦截，不能切换外层槽位，也不能改变内层焦点。
	await _tap_key(tree, KEY_DOWN)
	expect_eq(_active_focus(stack), &"slot_1", "内层活动期间 DOWN 不得把外层焦点切到槽位 2。")
	expect_eq(_active_focus(inner_stack), CONTINUE_ID, "内层活动期间垂直方向键不应移动横向决策焦点。")
	expect_true(
		views[0].is_embedded_active() and not views[1].is_embedded_active(),
		"DOWN 后仍应只有槽位 1 处于内层活动。",
	)
	_expect_panel_style(views[0], config.active_outer_style, "内层 DOWN 后的父槽位 1")
	_expect_inner_overlay(continue_view, config, "内层 DOWN 后“继续冒险”")
	await _tap_key(tree, KEY_UP)
	expect_eq(_active_focus(stack), &"slot_1", "内层活动期间 UP 不得改变外层焦点。")
	expect_eq(_active_focus(inner_stack), CONTINUE_ID, "内层活动期间 UP 不应移动横向决策焦点。")
	expect_true(views[0].is_embedded_active(), "UP 后槽位 1 内层应仍活动。")
	# 把内层焦点停在第二项时按 DOWN/UP，也同样不应切槽或跳回第一项。
	await _tap_key(tree, KEY_RIGHT)
	expect_eq(_active_focus(inner_stack), BACK_ID, "再次 RIGHT 应把内层焦点停在第二项。")
	await _tap_key(tree, KEY_DOWN)
	expect_eq(_active_focus(stack), &"slot_1", "焦点在第二项时 DOWN 也不得切换外层槽位。")
	expect_eq(_active_focus(inner_stack), BACK_ID, "焦点在第二项时 DOWN 不应改变内层焦点。")
	await _tap_key(tree, KEY_UP)
	expect_eq(_active_focus(stack), &"slot_1", "焦点在第二项时 UP 也不得切换外层槽位。")
	expect_eq(_active_focus(inner_stack), BACK_ID, "焦点在第二项时 UP 不应改变内层焦点。")
	_expect_all_slots_idle_after_first(views, "内层处理方向键后")
	# Esc：内层根页只折叠回母槽位，外层焦点保留在槽位 1，不跳到总入口、不携带确认载荷。
	await _tap_key(tree, KEY_ESCAPE)
	await _wait_frames(tree, 3)
	expect_false(views[0].is_embedded_active(), "内层根页 Esc 应折叠槽位 1 的内层。")
	expect_null(views[0].get_inner_controller(), "Esc 折叠后应释放内层控制器引用。")
	expect_null(views[0].get_embedded_root(), "Esc 折叠后应释放内层内容实例，等待下次重新创建。")
	expect_false(is_instance_valid(inner), "Esc 折叠后旧内层控制器节点应已被释放。")
	expect_eq(_active_focus(stack), &"slot_1", "Esc 折叠后外层焦点应保留在原槽位 1。")
	expect_eq(stack.get_depth(), 1, "Esc 折叠后外层仍应停在根页。")
	expect_true(demo.is_inside_tree(), "内层 Esc 不应切换到总入口。")
	expect_true(is_instance_valid(demo), "内层 Esc 后演示实例应继续存在。")
	_expect_panel_style(views[0], config.focus_style, "Esc 折叠后的槽位 1")
	_expect_no_configured_highlight(views[1], config, "Esc 折叠后的槽位 2")
	_expect_no_configured_highlight(views[2], config, "Esc 折叠后的槽位 3")
	expect_null(demo.find_child(INNER_OVERLAY_NAME, true, false), "Esc 折叠后内层的强高亮强调层应全部移除。")
	_expect_all_slots_idle(views, "Esc 折叠后")
	expect_true(
		views[0].get_node("SlotHeader/SlotText/SlotSummary").get("visible") == true,
		"Esc 折叠后槽位卡片应恢复静态摘要。",
	)
	expect_eq(headline.text, "已按 Esc 收起 · 未继续", "Esc 收起应真实更新结果标题为未继续。")
	expect_true(
		detail.text.contains(SLOT_LABELS[0]) and detail.text.contains("slot_1"),
		"Esc 结果详情应标明原槽位。",
	)
	expect_true(
		detail.text.contains("cancelled = true") and detail.text.contains("value = null"),
		"Esc 交回应是无选择载荷的取消。",
	)
	expect_false(detail.text.contains("\"continue\": true"), "Esc 结果不应伪装成已继续冒险。")
	expect_true(
		status.text.contains(SLOT_LABELS[0]) and status.text.contains("待机"),
		"Esc 折叠后状态条应回到槽位 1 待机。",
	)
	# Esc 折叠后外层路由恢复：DOWN 能再次切到槽位 2。
	await _tap_key(tree, KEY_DOWN)
	expect_eq(_active_focus(stack), &"slot_2", "内层 Esc 后外层方向键应恢复可用。")
	var config_2: MenuEmbeddedConfig = _entry_config(stack, &"slot_2")
	_expect_panel_style(views[1], config_2.focus_style if config_2 != null else null, "Esc 后切到槽位 2")
	_expect_all_slots_idle(views, "Esc 后切到槽位 2")
	await _tap_key(tree, KEY_UP)
	expect_eq(_active_focus(stack), &"slot_1", "回到槽位 1 待机。")
	# 内外层都收起后，再按一次 Esc 才由基类返回总入口，证明内层 Esc 没有直接退出演示。
	tree.current_scene = demo
	await _tap_key(tree, KEY_ESCAPE)
	await _wait_frames(tree, 6)
	var hub: Node = tree.current_scene
	expect_not_null(hub, "外层待机 Esc 后应存在总入口场景。")
	if hub != null and hub != demo:
		expect_eq(hub.scene_file_path, HUB_PATH, "外层待机 Esc 应返回总入口。")
		_unmount_scene(hub)
	elif hub == demo:
		_unmount_scene(demo)
	tree.current_scene = null
	tree.root.size = original_root_size


## 供测试内部使用：断言只有槽位 1 仍处于内层活动，其余两个槽位没有创建内容且全部未变暗。
func _expect_all_slots_idle_after_first(
	p_views: Array[MenuEntryViewEmbedded], p_tag: String,
) -> void:
	expect_true(p_views[0].is_embedded_active(), "%s：槽位 1 应仍处于内层活动状态。" % p_tag)
	for index: int in range(p_views.size()):
		var view: MenuEntryViewEmbedded = p_views[index]
		expect_eq(view.modulate, Color.WHITE, "%s：槽位 %d 不应被淡出或遮暗。" % [p_tag, index + 1])
		expect_eq(view.self_modulate, Color.WHITE, "%s：槽位 %d 自身应保持完全不透明。" % [p_tag, index + 1])
		if index > 0:
			expect_false(view.is_embedded_active(), "%s：槽位 %d 不应被激活。" % [p_tag, index + 1])
			expect_null(view.get_embedded_root(), "%s：槽位 %d 不应创建内层内容。" % [p_tag, index + 1])


## 折叠后再进入槽位 2、槽位 3 都会重新实例化内层，并读取到各自的外层槽位名称。
func test_reentry_creates_fresh_inner_instances_for_slots_two_and_three() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var original_root_size: Vector2i = tree.root.size
	tree.root.size = TEST_WINDOW_SIZE
	var demo: Control = await _mount_scene(DEMO_PATH)
	expect_not_null(demo, "存档槽位演示场景应能实例化并挂载。")
	if demo == null:
		tree.root.size = original_root_size
		return
	var controller: MenuController = demo.get_node("OuterController") as MenuController
	var presenter: MenuPresenter = demo.get_node("OuterPresenter") as MenuPresenter
	var status: Label = demo.get_node(FOCUS_STATUS_PATH) as Label
	var stack: MenuStack = controller.stack if controller != null else null
	var views: Array[MenuEntryViewEmbedded] = []
	if presenter != null:
		views = _slot_views(presenter)
	if controller == null or presenter == null or status == null or stack == null or views.size() != 3:
		_unmount_scene(demo)
		tree.root.size = original_root_size
		return
	var config: MenuEmbeddedConfig = _entry_config(stack, &"slot_1")
	expect_not_null(config, "三个槽位应共用同一份 MenuEmbeddedConfig。")
	if config == null:
		_unmount_scene(demo)
		tree.root.size = original_root_size
		return
	# 槽位 1 第一次进入。
	await _tap_key(tree, KEY_ENTER)
	await _wait_frames(tree, 2)
	var inner_1: MenuController = views[0].get_inner_controller()
	expect_not_null(inner_1, "槽位 1 首次进入应有内层实例。")
	if inner_1 == null:
		_unmount_scene(demo)
		tree.root.size = original_root_size
		return
	var id_1: int = inner_1.get_instance_id()
	var root_1: Control = views[0].get_embedded_root()
	expect_not_null(root_1, "槽位 1 首次进入应有内层内容实例。")
	_expect_inner_overlay(inner_1.presenter.get_view(CONTINUE_ID) as Control, config, "槽位 1 首次进入")
	await _tap_key(tree, KEY_ESCAPE)
	await _wait_frames(tree, 3)
	expect_false(views[0].is_embedded_active(), "槽位 1 Esc 后应折叠。")
	expect_false(is_instance_valid(inner_1), "槽位 1 折叠后首次内层控制器应被释放。")
	expect_false(is_instance_valid(root_1), "槽位 1 折叠后首次内层内容实例应被释放。")
	expect_eq(_active_focus(stack), &"slot_1", "槽位 1 折叠后外层焦点仍在槽位 1。")
	# 槽位 2：DOWN 后 Enter，重新创建新的内层实例。
	await _tap_key(tree, KEY_DOWN)
	expect_eq(_active_focus(stack), &"slot_2", "DOWN 后外层焦点应在槽位 2。")
	_expect_all_slots_idle(views, "切到槽位 2 待机")
	await _tap_key(tree, KEY_ENTER)
	await _wait_frames(tree, 2)
	expect_true(views[1].is_embedded_active(), "Enter 后槽位 2 应进入内层。")
	expect_false(views[0].is_embedded_active(), "进入槽位 2 时槽位 1 不应重新激活。")
	expect_null(views[0].get_embedded_root(), "槽位 1 不应残留内层内容。")
	var inner_2: MenuController = views[1].get_inner_controller()
	expect_not_null(inner_2, "槽位 2 应有自己的内层实例。")
	if (
		inner_2 == null or inner_2.stack == null or inner_2.presenter == null
		or inner_2.get_instance_id() == id_1
	):
		expect_not_null(inner_2, "槽位 2 内层应可读取。")
		_unmount_scene(demo)
		tree.root.size = original_root_size
		return
	var id_2: int = inner_2.get_instance_id()
	expect_ne(id_2, id_1, "槽位 2 的内层控制器应是重新实例化的新对象。")
	expect_eq(_active_focus(stack), &"slot_2", "槽位 2 内层活动时外层焦点保持槽位 2。")
	expect_eq(inner_2.stack.get_depth(), 1, "槽位 2 新内层应回到根页。")
	expect_eq(_active_focus(inner_2.stack), CONTINUE_ID, "槽位 2 新内层初始焦点应重新在“继续冒险”。")
	var root_2: Control = views[1].get_embedded_root()
	expect_not_null(root_2, "槽位 2 应实例化决策场景。")
	if root_2 != null:
		expect_eq(str(root_2.call("get_slot_id")), "slot_2", "槽位 2 内层应读取到 slot_2。")
		expect_eq(str(root_2.call("get_slot_label")), SLOT_LABELS[1], "槽位 2 内层应读取到槽位 2 名称。")
		var decision_status_2: Label = root_2.get_node_or_null("Surface/Body/DecisionStatus") as Label
		if decision_status_2 != null:
			expect_true(decision_status_2.text.contains(SLOT_LABELS[1]), "槽位 2 内层状态文案应标明槽位 2。")
	_expect_panel_style(views[1], config.active_outer_style, "槽位 2 内层活动时的父槽位")
	_expect_no_configured_highlight(views[0], config, "槽位 2 内层活动时的槽位 1")
	_expect_no_configured_highlight(views[2], config, "槽位 2 内层活动时的槽位 3")
	expect_true(
		views[1].get_node("SlotHeader/SlotText/SlotSummary").get("visible") == false,
		"槽位 2 展开时摘要隐藏。",
	)
	_expect_inner_overlay(inner_2.presenter.get_view(CONTINUE_ID) as Control, config, "槽位 2 初始内层焦点")
	_expect_inner_option_text(inner_2, CONTINUE_ID, PackedStringArray(["继续冒险", "读取存档"]), "槽位 2")
	_expect_inner_option_text(inner_2, BACK_ID, PackedStringArray(["返回槽位", "保留进度"]), "槽位 2")
	expect_true(
		status.text.contains(SLOT_LABELS[1]) and status.text.contains("内层决策中"),
		"状态条应显示槽位 2 内层决策中。",
	)
	# Esc 折叠槽位 2，再进入槽位 3。
	await _tap_key(tree, KEY_ESCAPE)
	await _wait_frames(tree, 3)
	expect_false(views[1].is_embedded_active(), "槽位 2 Esc 后应折叠。")
	expect_false(is_instance_valid(inner_2), "槽位 2 折叠后内层控制器应被释放。")
	expect_false(is_instance_valid(root_2), "槽位 2 折叠后内层内容应被释放。")
	expect_eq(_active_focus(stack), &"slot_2", "槽位 2 Esc 后外层焦点保留在槽位 2。")
	_expect_panel_style(views[1], config.focus_style, "Esc 后槽位 2 回到待机焦点样式")
	_expect_all_slots_idle(views, "槽位 2 Esc 后")
	await _tap_key(tree, KEY_DOWN)
	expect_eq(_active_focus(stack), &"slot_3", "DOWN 后外层焦点应在槽位 3。")
	await _tap_key(tree, KEY_ENTER)
	await _wait_frames(tree, 2)
	expect_true(views[2].is_embedded_active(), "Enter 后槽位 3 应进入内层。")
	expect_false(views[0].is_embedded_active() or views[1].is_embedded_active(), "进入槽位 3 时其它槽位不应激活。")
	expect_null(views[0].get_embedded_root(), "槽位 1 不应残留内层内容。")
	expect_null(views[1].get_embedded_root(), "槽位 2 不应残留内层内容。")
	var inner_3: MenuController = views[2].get_inner_controller()
	expect_not_null(inner_3, "槽位 3 应有自己的内层实例。")
	if inner_3 == null or inner_3.stack == null or inner_3.presenter == null:
		_unmount_scene(demo)
		tree.root.size = original_root_size
		return
	var id_3: int = inner_3.get_instance_id()
	expect_ne(id_3, id_1, "槽位 3 的内层控制器不应是槽位 1 的旧实例。")
	expect_ne(id_3, id_2, "槽位 3 的内层控制器不应是槽位 2 的旧实例。")
	expect_eq(_active_focus(stack), &"slot_3", "槽位 3 内层活动时外层焦点保持槽位 3。")
	expect_eq(inner_3.stack.get_depth(), 1, "槽位 3 新内层应回到根页。")
	expect_eq(_active_focus(inner_3.stack), CONTINUE_ID, "槽位 3 新内层初始焦点应重新在“继续冒险”。")
	var root_3: Control = views[2].get_embedded_root()
	expect_not_null(root_3, "槽位 3 应实例化决策场景。")
	if root_3 != null:
		expect_eq(str(root_3.call("get_slot_id")), "slot_3", "槽位 3 内层应读取到 slot_3。")
		expect_eq(str(root_3.call("get_slot_label")), SLOT_LABELS[2], "槽位 3 内层应读取到槽位 3 名称。")
	_expect_panel_style(views[2], config.active_outer_style, "槽位 3 内层活动时的父槽位")
	_expect_no_configured_highlight(views[0], config, "槽位 3 内层活动时的槽位 1")
	_expect_no_configured_highlight(views[1], config, "槽位 3 内层活动时的槽位 2")
	_expect_inner_overlay(inner_3.presenter.get_view(CONTINUE_ID) as Control, config, "槽位 3 初始内层焦点")
	_expect_no_inner_overlay(inner_3.presenter.get_view(BACK_ID) as Control, "槽位 3 非焦点的“返回槽位”")
	expect_true(
		status.text.contains(SLOT_LABELS[2]) and status.text.contains("内层决策中"),
		"状态条应显示槽位 3 内层决策中。",
	)
	# 槽位 3 的内层焦点移动与 Esc 同样只影响内层。
	await _tap_key(tree, KEY_RIGHT)
	await _wait_frames(tree, 2)
	expect_eq(_active_focus(inner_3.stack), BACK_ID, "槽位 3 内层 RIGHT 应切到“返回槽位”。")
	expect_eq(_active_focus(stack), &"slot_3", "槽位 3 内层 RIGHT 不应改变外层焦点。")
	_expect_inner_overlay(
		inner_3.presenter.get_view(BACK_ID) as Control, config, "槽位 3 RIGHT 后焦点“返回槽位”",
	)
	await _tap_key(tree, KEY_ESCAPE)
	await _wait_frames(tree, 3)
	expect_false(views[2].is_embedded_active(), "槽位 3 Esc 应折叠。")
	expect_false(is_instance_valid(inner_3), "槽位 3 折叠后内层控制器应被释放。")
	expect_false(is_instance_valid(root_3), "槽位 3 折叠后内层内容应被释放。")
	expect_eq(_active_focus(stack), &"slot_3", "槽位 3 Esc 后外层焦点保留在槽位 3。")
	_expect_panel_style(views[2], config.focus_style, "Esc 后槽位 3 回到待机焦点样式")
	expect_null(demo.find_child(INNER_OVERLAY_NAME, true, false), "全部折叠后不应残留任何内层强调层。")
	_expect_all_slots_idle(views, "槽位 3 Esc 后")
	_unmount_scene(demo)
	tree.root.size = original_root_size


## 真实键盘确认/取消与根页 Esc 都会把结果写回右侧结果标签，且随所选槽位变化。
func test_confirm_cancel_and_root_escape_update_real_results() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var original_root_size: Vector2i = tree.root.size
	tree.root.size = TEST_WINDOW_SIZE
	var demo: Control = await _mount_scene(DEMO_PATH)
	expect_not_null(demo, "存档槽位演示场景应能实例化并挂载。")
	if demo == null:
		tree.root.size = original_root_size
		return
	var controller: MenuController = demo.get_node("OuterController") as MenuController
	var presenter: MenuPresenter = demo.get_node("OuterPresenter") as MenuPresenter
	var headline: Label = demo.get_node(RESULT_HEADLINE_PATH) as Label
	var detail: Label = demo.get_node(RESULT_DETAIL_PATH) as Label
	var status: Label = demo.get_node(FOCUS_STATUS_PATH) as Label
	var stack: MenuStack = controller.stack if controller != null else null
	var views: Array[MenuEntryViewEmbedded] = []
	if presenter != null:
		views = _slot_views(presenter)
	if (
		controller == null or presenter == null or headline == null or detail == null
		or status == null or stack == null or views.size() != 3
	):
		_unmount_scene(demo)
		tree.root.size = original_root_size
		return
	var config: MenuEmbeddedConfig = _entry_config(stack, &"slot_1")
	expect_not_null(config, "槽位 1 应挂有内嵌配置。")
	if config == null:
		_unmount_scene(demo)
		tree.root.size = original_root_size
		return
	expect_eq(headline.text, "尚未进入内层", "前置：初始尚无返回结果。")
	# ① 槽位 1：Enter 进入 → RIGHT 到“返回槽位” → Enter 取消。
	await _tap_key(tree, KEY_ENTER)
	await _wait_frames(tree, 2)
	var inner_1: MenuController = views[0].get_inner_controller()
	expect_not_null(inner_1, "槽位 1 应有内层实例。")
	if inner_1 == null:
		_unmount_scene(demo)
		tree.root.size = original_root_size
		return
	var inner_1_id: int = inner_1.get_instance_id()
	await _tap_key(tree, KEY_RIGHT)
	expect_eq(_active_focus(inner_1.stack), BACK_ID, "RIGHT 后内层焦点应在“返回槽位”。")
	_expect_inner_overlay(inner_1.presenter.get_view(BACK_ID) as Control, config, "取消前内层焦点“返回槽位”")
	await _tap_key(tree, KEY_ENTER)
	await _wait_frames(tree, 3)
	expect_false(views[0].is_embedded_active(), "在“返回槽位”上确认后内层应收起。")
	expect_false(is_instance_valid(inner_1), "取消后内层控制器实例应被释放。")
	expect_eq(_active_focus(stack), &"slot_1", "取消后外层焦点应保留在槽位 1。")
	_expect_panel_style(views[0], config.focus_style, "取消后的槽位 1")
	_expect_all_slots_idle(views, "槽位 1 取消后")
	expect_eq(headline.text, "已返回槽位 · 未继续", "内层“返回槽位”应把结果标题更新为未继续。")
	expect_false(headline.text.contains("等待决定"), "取消结果应替换掉等待决定占位。")
	expect_true(
		detail.text.contains("已选择槽位：" + SLOT_LABELS[0]) and detail.text.contains("slot = slot_1"),
		"取消结果应标明所选槽位 1 与 slot_1。",
	)
	expect_true(detail.text.contains("\"continue\": false"), "取消载荷应显式携带 continue=false。")
	expect_false(detail.text.contains("\"continue\": true"), "取消结果不应同时显示继续为真。")
	expect_true(detail.text.contains("没有读取任何进度"), "取消结果应说明未读取任何进度。")
	expect_true(
		status.text.contains(SLOT_LABELS[0]) and status.text.contains("待机"),
		"取消后状态条应显示槽位 1 待机。",
	)
	expect_null(demo.find_child(INNER_OVERLAY_NAME, true, false), "取消折叠后不应残留内层强调层。")
	# ② 槽位 1 再次进入，初始焦点“继续冒险”直接 Enter 确认。
	await _tap_key(tree, KEY_ENTER)
	await _wait_frames(tree, 2)
	var inner_1b: MenuController = views[0].get_inner_controller()
	expect_not_null(inner_1b, "槽位 1 再次进入应重新创建内层实例。")
	if inner_1b == null or inner_1b.stack == null:
		_unmount_scene(demo)
		tree.root.size = original_root_size
		return
	expect_ne(inner_1b.get_instance_id(), inner_1_id, "重新进入槽位 1 应得到新的内层控制器实例。")
	expect_eq(_active_focus(inner_1b.stack), CONTINUE_ID, "重新进入后内层初始焦点应重新在“继续冒险”。")
	await _tap_key(tree, KEY_ENTER)
	await _wait_frames(tree, 3)
	expect_false(views[0].is_embedded_active(), "在“继续冒险”上确认后内层应收起。")
	expect_false(is_instance_valid(inner_1b), "确认后内层控制器实例应被释放。")
	expect_eq(_active_focus(stack), &"slot_1", "确认后外层焦点应保留在槽位 1。")
	expect_eq(stack.get_depth(), 1, "确认后外层仍只有根页。")
	_expect_panel_style(views[0], config.focus_style, "确认后的槽位 1")
	_expect_all_slots_idle(views, "槽位 1 确认后")
	expect_eq(headline.text, "已选择继续冒险", "内层“继续冒险”应把结果标题更新为已选择继续冒险。")
	expect_false(headline.text.contains("等待决定"), "确认结果应替换掉等待决定占位。")
	expect_true(
		detail.text.contains("已选择槽位：" + SLOT_LABELS[0]) and detail.text.contains("slot = slot_1"),
		"确认结果应显示所选槽位 1 与 slot_1。",
	)
	expect_true(
		detail.text.contains("\"continue\": true") and detail.text.contains("MenuResult.pop"),
		"确认结果应显示内层 pop 交回的真实 continue=true 载荷。",
	)
	expect_false(detail.text.contains("\"continue\": false"), "确认结果不应携带取消载荷。")
	expect_true(
		status.text.contains(SLOT_LABELS[0]) and status.text.contains("待机"),
		"确认后状态条应显示槽位 1 待机。",
	)
	expect_null(demo.find_child(INNER_OVERLAY_NAME, true, false), "确认折叠后不应残留内层强调层。")
	# ③ 槽位 2：DOWN → Enter 进入 → Enter 直接确认，结果应切换到槽位 2 的真实载荷。
	await _tap_key(tree, KEY_DOWN)
	expect_eq(_active_focus(stack), &"slot_2", "DOWN 应把外层焦点切到槽位 2。")
	await _tap_key(tree, KEY_ENTER)
	await _wait_frames(tree, 2)
	var inner_2: MenuController = views[1].get_inner_controller()
	expect_not_null(inner_2, "槽位 2 应有内层实例。")
	if inner_2 == null or inner_2.stack == null:
		_unmount_scene(demo)
		tree.root.size = original_root_size
		return
	expect_eq(_active_focus(inner_2.stack), CONTINUE_ID, "槽位 2 内层初始焦点应在“继续冒险”。")
	_expect_panel_style(views[1], config.active_outer_style, "槽位 2 确认前的父槽位")
	await _tap_key(tree, KEY_ENTER)
	await _wait_frames(tree, 3)
	expect_false(views[1].is_embedded_active(), "槽位 2 确认后内层应收起。")
	expect_eq(_active_focus(stack), &"slot_2", "槽位 2 确认后外层焦点应保留在槽位 2。")
	_expect_panel_style(views[1], config.focus_style, "确认后的槽位 2")
	_expect_no_configured_highlight(views[0], config, "槽位 2 确认后的槽位 1")
	_expect_no_configured_highlight(views[2], config, "槽位 2 确认后的槽位 3")
	_expect_all_slots_idle(views, "槽位 2 确认后")
	expect_eq(headline.text, "已选择继续冒险", "槽位 2 确认后结果标题应为已选择继续冒险。")
	expect_true(
		detail.text.contains("已选择槽位：" + SLOT_LABELS[1]) and detail.text.contains("slot = slot_2"),
		"槽位 2 确认结果应显示槽位 2，而不是上一次的槽位 1。",
	)
	expect_false(detail.text.contains("slot = slot_1"), "槽位 2 确认后结果不应残留上一次的 slot_1。")
	expect_true(
		detail.text.contains("\"slot\": \"slot_2\"") and detail.text.contains("\"continue\": true"),
		"槽位 2 确认载荷应为 continue=true、slot=slot_2。",
	)
	expect_true(
		status.text.contains(SLOT_LABELS[1]) and status.text.contains("待机"),
		"槽位 2 确认后状态条应显示槽位 2 待机。",
	)
	# ④ 槽位 3：DOWN → Enter 进入 → Esc 收起，结果应切换为槽位 3 的 Esc 取消。
	await _tap_key(tree, KEY_DOWN)
	expect_eq(_active_focus(stack), &"slot_3", "DOWN 应把外层焦点切到槽位 3。")
	await _tap_key(tree, KEY_ENTER)
	await _wait_frames(tree, 2)
	var inner_3: MenuController = views[2].get_inner_controller()
	expect_not_null(inner_3, "槽位 3 应有内层实例。")
	if inner_3 == null:
		_unmount_scene(demo)
		tree.root.size = original_root_size
		return
	_expect_panel_style(views[2], config.active_outer_style, "槽位 3 Esc 前的父槽位")
	await _tap_key(tree, KEY_ESCAPE)
	await _wait_frames(tree, 3)
	expect_false(views[2].is_embedded_active(), "槽位 3 Esc 后内层应收起。")
	expect_false(is_instance_valid(inner_3), "槽位 3 Esc 后内层控制器实例应被释放。")
	expect_eq(_active_focus(stack), &"slot_3", "槽位 3 Esc 后外层焦点应保留在槽位 3。")
	expect_true(demo.is_inside_tree(), "槽位 3 Esc 不应退出演示。")
	_expect_panel_style(views[2], config.focus_style, "Esc 后的槽位 3")
	_expect_all_slots_idle(views, "槽位 3 Esc 后")
	expect_eq(headline.text, "已按 Esc 收起 · 未继续", "槽位 3 Esc 后结果标题应显示未继续。")
	expect_true(
		detail.text.contains("保留槽位：" + SLOT_LABELS[2]) and detail.text.contains("slot_3"),
		"槽位 3 Esc 结果应标明槽位 3。",
	)
	expect_false(detail.text.contains("已选择槽位：" + SLOT_LABELS[1]), "槽位 3 Esc 后结果不应残留槽位 2。")
	expect_true(
		detail.text.contains("cancelled = true") and detail.text.contains("value = null"),
		"Esc 结果应显示无载荷取消。",
	)
	expect_true(
		status.text.contains(SLOT_LABELS[2]) and status.text.contains("待机"),
		"槽位 3 Esc 后状态条应显示槽位 3 待机。",
	)
	expect_null(demo.find_child(INNER_OVERLAY_NAME, true, false), "全部返回后不应残留内层强调层。")
	_unmount_scene(demo)
	tree.root.size = original_root_size


## 真实左键点击当前槽位才进入内层，内层悬停移动焦点，左键按下确认/返回写回结果。
## （指针对视图像素做真实命中：悬停走 mouse_entered，按下走 gui_input → 路由器激活。）
func test_real_mouse_click_enters_inner_and_reports_results() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var original_root_size: Vector2i = tree.root.size
	tree.root.size = TEST_WINDOW_SIZE
	var demo: Control = await _mount_scene(DEMO_PATH)
	expect_not_null(demo, "存档槽位演示场景应能实例化并挂载。")
	if demo == null:
		tree.root.size = original_root_size
		return
	var controller: MenuController = demo.get_node("OuterController") as MenuController
	var presenter: MenuPresenter = demo.get_node("OuterPresenter") as MenuPresenter
	var headline: Label = demo.get_node(RESULT_HEADLINE_PATH) as Label
	var detail: Label = demo.get_node(RESULT_DETAIL_PATH) as Label
	var status: Label = demo.get_node(FOCUS_STATUS_PATH) as Label
	var stack: MenuStack = controller.stack if controller != null else null
	var views: Array[MenuEntryViewEmbedded] = []
	if presenter != null:
		views = _slot_views(presenter)
	if (
		controller == null or presenter == null or headline == null or detail == null
		or status == null or stack == null or views.size() != 3
	):
		_unmount_scene(demo)
		tree.root.size = original_root_size
		return
	var config: MenuEmbeddedConfig = _entry_config(stack, &"slot_1")
	expect_not_null(config, "槽位 1 应挂有内嵌配置。")
	if config == null:
		_unmount_scene(demo)
		tree.root.size = original_root_size
		return
	_expect_all_slots_idle(views, "鼠标点击前")
	# 左键点击待机槽位 2 的卡片中心：先聚焦再进入内层。
	var slot_2_rect: Rect2 = views[1].get_global_rect()
	expect_true(slot_2_rect.has_area(), "槽位 2 应有可点击的真实屏幕区域。")
	await _click_at(tree, slot_2_rect.get_center())
	await _wait_frames(tree, 3)
	expect_eq(_active_focus(stack), &"slot_2", "左键点击槽位 2 应把外层焦点切到槽位 2。")
	expect_true(views[1].is_embedded_active(), "左键点击当前槽位 2 应进入内层。")
	expect_false(views[0].is_embedded_active() or views[2].is_embedded_active(), "点击槽位 2 不应激活其它槽位。")
	var mouse_inner: MenuController = views[1].get_inner_controller()
	expect_not_null(mouse_inner, "鼠标进入后槽位 2 应有内层控制器。")
	if mouse_inner == null or mouse_inner.stack == null or mouse_inner.presenter == null:
		_unmount_scene(demo)
		tree.root.size = original_root_size
		return
	expect_eq(_active_page_id(mouse_inner.stack), &"slot_decision", "鼠标进入后内层应在决策根页。")
	expect_eq(_active_focus(mouse_inner.stack), CONTINUE_ID, "鼠标进入后内层初始焦点应在“继续冒险”。")
	_expect_panel_style(views[1], config.active_outer_style, "鼠标进入后的父槽位 2")
	_expect_no_configured_highlight(views[0], config, "鼠标进入后的槽位 1")
	_expect_no_configured_highlight(views[2], config, "鼠标进入后的槽位 3")
	var mouse_back: Control = mouse_inner.presenter.get_view(BACK_ID) as Control
	var mouse_continue: Control = mouse_inner.presenter.get_view(CONTINUE_ID) as Control
	expect_not_null(mouse_back, "鼠标流程应能定位内层“返回槽位”视图。")
	expect_not_null(mouse_continue, "鼠标流程应能定位内层“继续冒险”视图。")
	if mouse_back == null or mouse_continue == null:
		_unmount_scene(demo)
		tree.root.size = original_root_size
		return
	_expect_inner_overlay(mouse_continue, config, "鼠标进入后内层初始焦点")
	# 左键点击“返回槽位”视图左上角内侧：移动进入该视图时悬停先把内层焦点移到它，
	# 随后的按下由内层路由器直接激活“返回槽位”（取消并收起内层）。
	# 指针留在槽位 2 卡片的范围内，折叠后的外层悬停焦点因此保持槽位 2。
	var back_point: Vector2 = mouse_back.get_global_rect().position + Vector2(24.0, 12.0)
	await _click_at(tree, back_point)
	await _wait_frames(tree, 3)
	expect_false(views[1].is_embedded_active(), "左键点击内层“返回槽位”应收起内层。")
	expect_false(is_instance_valid(mouse_inner), "鼠标取消后内层控制器应被释放。")
	expect_eq(_active_focus(stack), &"slot_2", "鼠标取消后外层焦点应仍在槽位 2。")
	expect_eq(stack.get_depth(), 1, "鼠标取消后外层仍只有根页。")
	_expect_panel_style(views[1], config.focus_style, "鼠标取消后的槽位 2")
	_expect_all_slots_idle(views, "鼠标取消后")
	expect_eq(headline.text, "已返回槽位 · 未继续", "鼠标取消应真实更新结果标题。")
	expect_true(
		detail.text.contains(SLOT_LABELS[1]) and detail.text.contains("slot_2")
		and detail.text.contains("\"continue\": false"),
		"鼠标取消结果应显示槽位 2 与 continue=false。",
	)
	expect_false(detail.text.contains("\"continue\": true"), "鼠标取消结果不应携带继续为真的载荷。")
	expect_true(
		status.text.contains(SLOT_LABELS[1]) and status.text.contains("待机"),
		"鼠标取消后状态条应显示槽位 2 待机。",
	)
	expect_null(demo.find_child(INNER_OVERLAY_NAME, true, false), "鼠标取消折叠后不应残留内层强调层。")
	# 鼠标点击槽位 3 卡片中心进入，随后点击“继续冒险”确认。
	var slot_3_rect: Rect2 = views[2].get_global_rect()
	expect_true(slot_3_rect.has_area(), "槽位 3 应有可点击的真实屏幕区域。")
	await _click_at(tree, slot_3_rect.get_center())
	await _wait_frames(tree, 3)
	expect_eq(_active_focus(stack), &"slot_3", "左键点击槽位 3 应把外层焦点切到槽位 3。")
	expect_true(views[2].is_embedded_active(), "左键点击当前槽位 3 应进入内层。")
	var mouse_inner_3: MenuController = views[2].get_inner_controller()
	expect_not_null(mouse_inner_3, "鼠标进入后槽位 3 应有内层控制器。")
	if mouse_inner_3 == null or mouse_inner_3.presenter == null:
		_unmount_scene(demo)
		tree.root.size = original_root_size
		return
	_expect_panel_style(views[2], config.active_outer_style, "鼠标进入后的父槽位 3")
	var mouse_continue_3: Control = mouse_inner_3.presenter.get_view(CONTINUE_ID) as Control
	var mouse_back_3: Control = mouse_inner_3.presenter.get_view(BACK_ID) as Control
	expect_not_null(mouse_continue_3, "槽位 3 鼠标流程应能定位“继续冒险”。")
	expect_not_null(mouse_back_3, "槽位 3 鼠标流程应能定位“返回槽位”。")
	if mouse_continue_3 == null or mouse_back_3 == null:
		_unmount_scene(demo)
		tree.root.size = original_root_size
		return
	_expect_inner_overlay(mouse_continue_3, config, "槽位 3 鼠标进入后的内层焦点")
	var continue_point: Vector2 = mouse_continue_3.get_global_rect().position + Vector2(24.0, 12.0)
	await _click_at(tree, continue_point)
	await _wait_frames(tree, 3)
	expect_false(views[2].is_embedded_active(), "左键点击内层“继续冒险”应确认并收起内层。")
	expect_false(is_instance_valid(mouse_inner_3), "鼠标确认后内层控制器应被释放。")
	expect_eq(_active_focus(stack), &"slot_3", "鼠标确认后外层焦点应仍在槽位 3。")
	expect_eq(stack.get_depth(), 1, "鼠标确认后外层仍只有根页。")
	_expect_panel_style(views[2], config.focus_style, "鼠标确认后的槽位 3")
	_expect_all_slots_idle(views, "鼠标确认后")
	expect_eq(headline.text, "已选择继续冒险", "鼠标确认应真实更新结果标题为已选择继续冒险。")
	expect_true(
		detail.text.contains(SLOT_LABELS[2]) and detail.text.contains("slot_3"),
		"鼠标确认结果应显示槽位 3。",
	)
	expect_true(
		detail.text.contains("\"continue\": true") and detail.text.contains("MenuResult.pop"),
		"鼠标确认结果应显示 continue=true 的 pop 载荷。",
	)
	expect_false(detail.text.contains(SLOT_LABELS[1]), "槽位 3 鼠标确认后结果不应残留槽位 2。")
	expect_true(
		status.text.contains(SLOT_LABELS[2]) and status.text.contains("待机"),
		"鼠标确认后状态条应显示槽位 3 待机。",
	)
	expect_null(demo.find_child(INNER_OVERLAY_NAME, true, false), "鼠标确认折叠后不应残留内层强调层。")
	_unmount_scene(demo)
	tree.root.size = original_root_size
