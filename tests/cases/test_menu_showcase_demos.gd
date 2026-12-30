extends MenuTestCase


##
## 九个演示与总入口的回归测试。
##
## 每个场景都真实实例化并挂到根上，随后检查入口信号、鼠标开关、分页与滚动窗口、
## 原生控件写回、皮肤切换、内嵌场景栈以及综合业务的多层返回结果。
##


## 总入口场景路径。
const HUB_SCENE_PATH: String = "res://scenes/examples/menu_demo_hub/menu_demo_hub.tscn"

## 九个独立演示的场景路径，顺序与总入口按钮一致。
const SHOWCASE_PATHS: Array[String] = [
	"res://scenes/examples/menu_input_demo/menu_input_demo.tscn",
	"res://scenes/examples/menu_navigation_demo/menu_navigation_demo.tscn",
	"res://scenes/examples/menu_native_demo/menu_native_demo.tscn",
	"res://scenes/examples/menu_skin_demo/menu_skin_demo.tscn",
	"res://scenes/examples/menu_nested_demo/menu_nested_demo.tscn",
	"res://scenes/examples/menu_complete_demo/menu_complete_demo.tscn",
	"res://scenes/examples/menu_embedded_demo/menu_embedded_demo.tscn",
	"res://scenes/examples/menu_save_slots_demo/menu_save_slots_demo.tscn",
	"res://scenes/examples/menu_free_placement_demo/menu_free_placement_demo.tscn",
]


## 挂载真实演示场景并等待若干帧，让会话、焦点和预放控件完成布局。
func _mount_scene(p_path: String) -> Control:
	var packed: PackedScene = load(p_path) as PackedScene
	if packed == null:
		return null
	var instance: Control = packed.instantiate() as Control
	if instance == null:
		return null
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	tree.root.add_child(instance)
	for _index: int in range(4):
		await tree.process_frame
	return instance


## 从测试根移除并释放演示，避免内嵌场景与预放控件残留。
func _unmount_scene(p_scene: Control) -> void:
	if p_scene == null:
		return
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if p_scene.get_parent() == tree.root:
		tree.root.remove_child(p_scene)
	p_scene.free()


## 查找命名的 Label，找不到时返回 null 交给断言报告。
func _find_label(p_scene: Control, p_name: String) -> Label:
	return p_scene.find_child(p_name, true, false) as Label


## 总入口必须展示九个可鼠标点击、可获焦的入口，并绑定到九个可加载场景。
func test_hub_lists_nine_working_entry_buttons() -> void:
	var hub: Control = await _mount_scene(HUB_SCENE_PATH)
	expect_not_null(hub, "总入口场景应能实例化并挂载。")
	if hub == null:
		return
	var title: Label = _find_label(hub, "HubTitle")
	expect_not_null(title, "总入口应显示标题。")
	if title != null:
		expect_true(title.text.contains("菜单演示总入口"), "总入口标题应说明这是九个演示的入口。")
	var expected_keywords: Array[String] = ["输入", "导航", "原生", "皮肤", "嵌套", "综合", "内嵌", "存档", "自由"]
	for index: int in range(SHOWCASE_PATHS.size()):
		var button: Button = hub.find_child("EntryButton%d" % (index + 1), true, false) as Button
		expect_not_null(button, "第 %d 个总入口按钮应存在。" % (index + 1))
		if button == null:
			continue
		expect_true(button.text.contains(expected_keywords[index]), "入口 %d 的标题应说明演示类别。" % (index + 1))
		expect_false(button.tooltip_text.is_empty(), "入口 %d 应说明覆盖范围。" % (index + 1))
		expect_ne(button.focus_mode, Control.FOCUS_NONE, "入口 %d 必须可用键盘聚焦。" % (index + 1))
		var caption: Label = hub.find_child("EntryCaption%d" % (index + 1), true, false) as Label
		expect_not_null(caption, "入口 %d 应带操作说明。" % (index + 1))
		var connections: Array[Variant] = []
		connections.assign(button.pressed.get_connections())
		expect_eq(connections.size(), 1, "入口 %d 应只绑定一次打开场景的动作。" % (index + 1))
		if connections.is_empty():
			continue
		var connection: Dictionary[StringName, Variant] = {}
		connection.assign(connections[0] as Dictionary)
		var callback: Callable = connection["callable"] as Callable
		expect_eq(String(callback.get_method()), "_on_entry_pressed", "入口 %d 应绑定导航动作。" % (index + 1))
		var bound: Array[Variant] = []
		bound.assign(callback.get_bound_arguments())
		expect_eq(bound.size(), 1, "入口 %d 应绑定一个目标路径。" % (index + 1))
		if bound.is_empty():
			continue
		var target_path: String = str(bound[0])
		expect_eq(target_path, SHOWCASE_PATHS[index], "入口 %d 应指向约定的独立场景。" % (index + 1))
		var packed: PackedScene = load(target_path) as PackedScene
		expect_not_null(packed, "入口 %d 指向的场景应能加载。" % (index + 1))
	_unmount_scene(hub)


## 鼠标默认被拦截，按按钮显式放行后悬停与点击生效，键盘始终可用。
func test_input_demo_pointer_gate_and_keyboard() -> void:
	var demo: Control = await _mount_scene(SHOWCASE_PATHS[0])
	expect_not_null(demo, "输入演示应能实例化并挂载。")
	if demo == null:
		return
	var router: MenuInputRouter = demo.get("_router") as MenuInputRouter
	var controller: MenuController = demo.get("_controller") as MenuController
	var status: Label = _find_label(demo, "StatusLabel")
	var feedback: Label = _find_label(demo, "FeedbackLabel")
	var toggle: Button = demo.find_child("MouseToggleButton", true, false) as Button
	expect_not_null(router, "输入演示应有真实的路由器。")
	expect_not_null(controller, "输入演示应有真实的控制器。")
	expect_not_null(status, "输入演示应显示实时鼠标状态。")
	expect_not_null(feedback, "输入演示应显示确认反馈。")
	expect_not_null(toggle, "输入演示应提供鼠标开关按钮。")
	if router == null or controller == null or status == null or feedback == null or toggle == null:
		_unmount_scene(demo)
		return
	var session: MenuSession = controller.stack.get_active_session() as MenuSession
	expect_not_null(session, "输入演示应有活动会话。")
	if session == null:
		_unmount_scene(demo)
		return
	expect_false(router.mouse_input_enabled, "鼠标输入应默认被拦截。")
	expect_true(status.text.contains("已拦截"), "默认状态应明确告诉用户鼠标被拦截。")
	expect_true(status.text.contains("始终可用"), "状态应说明键盘输入不随鼠标开关变化。")
	expect_true(toggle.text.contains("开启鼠标输入"), "默认按钮应提供显式开启鼠标的入口。")
	expect_false(router.focus_entry(&"reset"), "拦截时悬停聚焦必须被拒绝。")
	expect_false(router.activate_entry(&"reset"), "拦截时鼠标点击必须被拒绝。")
	expect_true(router.route_intent(MenuIntent.move(Vector2i(0, 1))), "鼠标拦截不妨碍键盘方向输入。")
	expect_eq(session.state.focus_id, &"continue", "键盘向下应把焦点移到第二个条目。")
	toggle.pressed.emit()
	expect_true(router.mouse_input_enabled, "点击按钮应显式开启鼠标输入。")
	expect_true(status.text.contains("已允许"), "开启后状态应显示悬停与点击已恢复。")
	expect_true(toggle.text.contains("关闭鼠标输入"), "开启后按钮应提供重新拦截的入口。")
	expect_true(router.focus_entry(&"reset"), "开启后悬停应可聚焦可确认条目。")
	expect_eq(session.state.focus_id, &"reset", "悬停目标应成为当前焦点。")
	expect_true(router.activate_entry(&"reset"), "开启后鼠标点击应可确认。")
	expect_true(feedback.text.contains("确认次数已清零"), "点击重置应触发真实页面动作并显示反馈。")
	toggle.pressed.emit()
	expect_false(router.mouse_input_enabled, "再次点击按钮应恢复默认拦截。")
	expect_false(router.focus_entry(&"reset"), "重新拦截后悬停再次无效。")
	expect_true(router.route_intent(MenuIntent.move(Vector2i(0, -1))), "重新拦截后键盘仍应可用。")
	expect_eq(session.state.focus_id, &"continue", "键盘向上应跳过停用条目到“继续上次旅程”。")
	_unmount_scene(demo)


## 按键独占分页：页内移动、越页落点、首页与末页边界及可见窗口。
func test_navigation_demo_paged_policy_edges() -> void:
	var demo: Control = await _mount_scene(SHOWCASE_PATHS[1])
	expect_not_null(demo, "导航演示应能实例化并挂载。")
	if demo == null:
		return
	var router: MenuInputRouter = demo.get("_router") as MenuInputRouter
	var controller: MenuController = demo.get("_controller") as MenuController
	expect_not_null(router, "导航演示应有真实的路由器。")
	expect_not_null(controller, "导航演示应有真实的控制器。")
	if router == null or controller == null:
		_unmount_scene(demo)
		return
	var session: MenuSession = controller.stack.get_active_session() as MenuSession
	expect_not_null(session, "导航演示应有活动会话。")
	if session == null:
		_unmount_scene(demo)
		return
	expect_true(session.policy is PagedNavigationPolicy, "初始策略应为 PagedNavigationPolicy。")
	expect_eq(session.state.focus_id, &"item_00", "分页策略初始焦点应在第一页第一项。")
	router.route_intent(MenuIntent.move(Vector2i(0, -1)))
	expect_eq(session.state.focus_id, &"item_00", "首页第一项按上键不应移动。")
	session.set_focus(&"item_03")
	router.route_intent(MenuIntent.move(Vector2i(0, 1)))
	expect_eq(session.state.focus_id, &"item_04", "本页最后一项按下键应进入下一页第一项。")
	session.set_focus(&"item_04")
	router.route_intent(MenuIntent.move(Vector2i(0, -1)))
	expect_eq(session.state.focus_id, &"item_03", "下一页第一项按上键应回到上一页最后一项。")
	session.set_focus(&"item_11")
	router.route_intent(MenuIntent.move(Vector2i(0, 1)))
	expect_eq(session.state.focus_id, &"item_11", "末页最后一项按下键不应移动。")
	var paged: PagedNavigationPolicy = session.policy as PagedNavigationPolicy
	expect_not_null(paged, "应能读取真实的分页策略对象。")
	if paged != null:
		var page_ids: Array[StringName] = paged.get_presented_entry_ids(session.state)
		expect_eq(page_ids.size(), 4, "分页窗口应只呈现当前页四项。")
		if page_ids.size() == 4:
			expect_eq(String(page_ids[0]), "item_08", "末页应显示第九项起的条目。")
			expect_eq(String(page_ids[3]), "item_11", "末页应显示到第十二项。")
	_unmount_scene(demo)


## 居中滚动：窗口随焦点移动，开头与末尾焦点停在窗口边缘而非居中。
func test_navigation_demo_scrolling_window() -> void:
	var demo: Control = await _mount_scene(SHOWCASE_PATHS[1])
	expect_not_null(demo, "导航演示应能实例化并挂载。")
	if demo == null:
		return
	var router: MenuInputRouter = demo.get("_router") as MenuInputRouter
	var controller: MenuController = demo.get("_controller") as MenuController
	var window_label: Label = _find_label(demo, "WindowLabel")
	expect_not_null(router, "导航演示应有真实的路由器。")
	expect_not_null(controller, "导航演示应有真实的控制器。")
	expect_not_null(window_label, "导航演示应显示当前窗口。")
	if router == null or controller == null or window_label == null:
		_unmount_scene(demo)
		return
	var tab: Button = demo.find_child("PolicyTab_scrolling", true, false) as Button
	expect_not_null(tab, "应提供 Scrolling 策略标签。")
	if tab == null:
		_unmount_scene(demo)
		return
	tab.pressed.emit()
	await (Engine.get_main_loop() as SceneTree).process_frame
	await (Engine.get_main_loop() as SceneTree).process_frame
	var session: MenuSession = controller.stack.get_active_session() as MenuSession
	expect_not_null(session, "切换策略后仍应有活动会话。")
	if session == null:
		_unmount_scene(demo)
		return
	var scrolling: ScrollingNavigationPolicy = session.policy as ScrollingNavigationPolicy
	expect_not_null(scrolling, "标签应真实切换到 ScrollingNavigationPolicy。")
	if scrolling == null:
		_unmount_scene(demo)
		return
	expect_eq(session.state.focus_id, &"item_00", "切换策略后焦点应在第一项。")
	expect_eq(scrolling.get_window_start(session.state), 0, "首项时窗口应从第一项开始，不能前移。")
	var first_window: Array[StringName] = scrolling.get_presented_entry_ids(session.state)
	expect_eq(first_window.size(), 5, "滚动窗口应显示五项。")
	expect_eq(first_window.find(&"item_00"), 0, "首项应位于窗口首位，而非居中。")
	expect_true(window_label.text.contains("第 1 / 5 位"), "界面应反馈开头焦点位于窗口第 1 位。")
	session.set_focus(&"item_05")
	expect_eq(scrolling.get_window_start(session.state), 3, "焦点到第六项时窗口应从第四项开始。")
	var middle_window: Array[StringName] = scrolling.get_presented_entry_ids(session.state)
	expect_eq(middle_window.find(&"item_05"), 2, "窗口中部时焦点应处于正中（第 3 / 5 位）。")
	var focus_label: Label = _find_label(demo, "FocusLabel")
	expect_not_null(focus_label, "导航演示应显示当前焦点。")
	if focus_label != null:
		expect_true(focus_label.text.contains("选项 06"), "界面应实时显示真实焦点第六项。")
		expect_false(focus_label.text.contains("<null>"), "界面应显示真实值，不能泄漏空值占位。")
	expect_true(window_label.text.contains("第 3 / 5 位"), "界面应反馈居中窗口位置。")
	session.set_focus(&"item_11")
	expect_eq(scrolling.get_window_start(session.state), 7, "末项时窗口应止于最后五项，不能继续滚动。")
	var last_window: Array[StringName] = scrolling.get_presented_entry_ids(session.state)
	expect_eq(last_window.find(&"item_11"), 4, "末项应位于窗口末位，而非居中。")
	expect_true(window_label.text.contains("第 5 / 5 位"), "界面应反馈末尾焦点位于窗口第 5 位。")
	router.route_intent(MenuIntent.move(Vector2i(0, 1)))
	expect_eq(session.state.focus_id, &"item_11", "末项再按下键应保持原位，窗口也不应改变。")
	expect_eq(scrolling.get_window_start(session.state), 7, "无后置项时窗口不应继续居中滚动。")
	_unmount_scene(demo)


## Linear、Grid、Layout、Spatial 都能通过界面切换，并在真实布局上移动焦点。
func test_navigation_demo_other_policies_and_layouts() -> void:
	var demo: Control = await _mount_scene(SHOWCASE_PATHS[1])
	expect_not_null(demo, "导航演示应能实例化并挂载。")
	if demo == null:
		return
	var router: MenuInputRouter = demo.get("_router") as MenuInputRouter
	var controller: MenuController = demo.get("_controller") as MenuController
	var rows: GridContainer = demo.find_child("NavigationRowsHost", true, false) as GridContainer
	expect_not_null(router, "导航演示应有真实的路由器。")
	expect_not_null(controller, "导航演示应有真实的控制器。")
	expect_not_null(rows, "导航演示应有真实的条目布局容器。")
	if router == null or controller == null or rows == null:
		_unmount_scene(demo)
		return
	var linear_tab: Button = demo.find_child("PolicyTab_linear", true, false) as Button
	expect_not_null(linear_tab, "应提供 Linear 策略标签。")
	if linear_tab == null:
		_unmount_scene(demo)
		return
	linear_tab.pressed.emit()
	var session: MenuSession = controller.stack.get_active_session() as MenuSession
	expect_not_null(session, "切换 Linear 后应有活动会话。")
	if session == null:
		_unmount_scene(demo)
		return
	expect_true(session.policy is LinearNavigationPolicy, "Linear 标签应切换到线性策略。")
	expect_eq(rows.columns, 1, "线性策略应为单列布局。")
	var visible_count: int = 0
	for entry: MenuEntryState in session.state.entries:
		if entry.is_visible:
			visible_count += 1
	expect_eq(visible_count, 6, "线性策略应只显示前六项。")
	router.route_intent(MenuIntent.move(Vector2i(0, 1)))
	expect_eq(session.state.focus_id, &"item_01", "线性单列按下键应从第 1 项移到第 2 项。")
	session.set_focus(&"item_05")
	router.route_intent(MenuIntent.move(Vector2i(0, 1)))
	expect_eq(session.state.focus_id, &"item_05", "线性策略下边界不应回绕。")
	var grid_tab: Button = demo.find_child("PolicyTab_grid", true, false) as Button
	expect_not_null(grid_tab, "应提供 Grid 策略标签。")
	if grid_tab != null:
		grid_tab.pressed.emit()
		await (Engine.get_main_loop() as SceneTree).process_frame
		session = controller.stack.get_active_session() as MenuSession
		expect_not_null(session, "切换 Grid 后应有活动会话。")
		if session != null:
			expect_true(session.policy is GridNavigationPolicy, "Grid 标签应切换到网格策略。")
			expect_eq(rows.columns, 3, "网格策略应为三列布局。")
			expect_eq(session.state.focus_id, &"item_00", "切换 Grid 后焦点应重置到第一项。")
			router.route_intent(MenuIntent.move(Vector2i(1, 0)))
			expect_eq(session.state.focus_id, &"item_01", "网格内向右应移到同一行的第二项。")
			router.route_intent(MenuIntent.move(Vector2i(0, 1)))
			expect_eq(session.state.focus_id, &"item_04", "网格向下应移三列到第二行同一列。")
	for policy_key: String in ["layout", "spatial"]:
		var button: Button = demo.find_child("PolicyTab_%s" % policy_key, true, false) as Button
		expect_not_null(button, "应提供 %s 策略标签。" % policy_key)
		if button == null:
			continue
		button.pressed.emit()
		await (Engine.get_main_loop() as SceneTree).process_frame
		session = controller.stack.get_active_session() as MenuSession
		expect_not_null(session, "切换 %s 后应有活动会话。" % policy_key)
		if session == null:
			continue
		if policy_key == "layout":
			expect_true(session.policy is LayoutNavigationPolicy, "Layout 标签应切换到实际布局策略。")
		else:
			expect_true(session.policy is SpatialNavigationPolicy, "Spatial 标签应切换到空间策略。")
		expect_eq(rows.columns, 3, "%s 策略应呈现三列实际布局。" % policy_key)
		expect_eq(session.state.focus_id, &"item_00", "%s 策略切换后焦点应位于第一项。" % policy_key)
		router.route_intent(MenuIntent.move(Vector2i(0, 1)))
		expect_ne(session.state.focus_id, &"item_00", "%s 策略下按下键应产生真实焦点移动。" % policy_key)
	_unmount_scene(demo)


## 滚动后切到其他策略必须重新按新布局排列，不能沿用滚动窗口的旧坐标顺序。
func test_navigation_demo_reflows_after_scrolling_then_switching_policy() -> void:
	var demo: Control = await _mount_scene(SHOWCASE_PATHS[1])
	expect_not_null(demo, "导航演示应能实例化并挂载。")
	if demo == null:
		return
	var router: MenuInputRouter = demo.get("_router") as MenuInputRouter
	var session: MenuSession = demo.get("_session") as MenuSession
	var rows: GridContainer = demo.find_child("NavigationRowsHost", true, false) as GridContainer
	var scrolling_tab: Button = demo.find_child("PolicyTab_scrolling", true, false) as Button
	var paged_tab: Button = demo.find_child("PolicyTab_paged", true, false) as Button
	expect_not_null(router, "导航演示应有真实路由器。")
	expect_not_null(session, "导航演示应有真实会话。")
	expect_not_null(rows, "导航演示应有真实条目容器。")
	expect_not_null(scrolling_tab, "导航演示应有滚动策略标签。")
	expect_not_null(paged_tab, "导航演示应有分页策略标签。")
	if router == null or session == null or rows == null:
		_unmount_scene(demo)
		return
	if scrolling_tab == null or paged_tab == null:
		_unmount_scene(demo)
		return
	scrolling_tab.pressed.emit()
	await (Engine.get_main_loop() as SceneTree).process_frame
	for _index: int in range(7):
		router.route_intent(MenuIntent.move(Vector2i(0, 1)))
	expect_eq(session.state.focus_id, &"item_07", "滚动七次后焦点应到窗口中央的第八项。")
	await (Engine.get_main_loop() as SceneTree).process_frame
	paged_tab.pressed.emit()
	await (Engine.get_main_loop() as SceneTree).process_frame
	await (Engine.get_main_loop() as SceneTree).process_frame
	var visible_ids: Array[StringName] = []
	for child: Node in rows.get_children():
		var view: MenuEntryView = child as MenuEntryView
		if view != null and view.visible:
			visible_ids.append(view.get_entry_id())
	var expected_ids: Array[StringName] = [&"item_00", &"item_01", &"item_02", &"item_03"]
	expect_true(session.policy is PagedNavigationPolicy, "切回后应使用分页策略。")
	expect_eq(visible_ids, expected_ids, "分页首屏应按状态顺序显示前四项，不能混入旧窗口条目。")
	expect_eq(session.state.focus_id, &"item_00", "切回分页后焦点应回到页首。")
	_unmount_scene(demo)


## 原生演示必须呈现真实控件、可写回值、带 res 图标的富文本以及空声音预设说明。
func test_native_demo_real_controls_and_value_writeback() -> void:
	var demo: Control = await _mount_scene(SHOWCASE_PATHS[2])
	expect_not_null(demo, "原生演示应能实例化并挂载。")
	if demo == null:
		return
	var presenter: MenuPresenter = demo.get("_presenter") as MenuPresenter
	var session: MenuSession = demo.get("_session") as MenuSession
	var values_label: Label = _find_label(demo, "NativeValuesLabel")
	var feedback_label: Label = _find_label(demo, "NativeFeedbackLabel")
	var rich: RichTextLabel = demo.find_child("RichTextSample", true, false) as RichTextLabel
	var icon_info: Label = _find_label(demo, "IconSizeInfo")
	var sound_info: Label = _find_label(demo, "SoundInfo")
	expect_not_null(presenter, "原生演示应有真实的展示器。")
	expect_not_null(session, "原生演示应有真实的活动会话。")
	expect_not_null(values_label, "原生演示应显示真实会话值。")
	expect_not_null(feedback_label, "原生演示应显示值变化反馈。")
	expect_not_null(rich, "原生演示应包含富文本标签。")
	expect_not_null(icon_info, "原生演示应标明图标原始尺寸。")
	expect_not_null(sound_info, "原生演示应说明声音资源状态。")
	if presenter == null or session == null or values_label == null or feedback_label == null:
		_unmount_scene(demo)
		return
	var native_types: Dictionary[StringName, String] = {
		&"equip": "CheckBox",
		&"sound": "CheckButton",
		&"quality": "OptionButton",
		&"volume": "HSlider",
		&"dice": "SpinBox",
		&"progress": "ProgressBar",
		&"name": "LineEdit",
		&"note": "TextEdit",
	}
	for entry_id: StringName in native_types:
		var view: MenuEntryViewNative = presenter.get_view(entry_id) as MenuEntryViewNative
		expect_not_null(view, "条目 %s 应使用 MenuEntryViewNative 原生视图。" % str(entry_id))
		if view == null:
			continue
		var native_control: Control = view.get_native_control() as Control
		var expected_class: String = native_types[entry_id]
		expect_not_null(native_control, "条目 %s 应已创建原生控件。" % str(entry_id))
		if native_control != null:
			expect_true(native_control.is_class(expected_class),
				"条目 %s 应使用真实 %s 控件。" % [str(entry_id), expected_class])
	if rich != null:
		expect_true(rich.bbcode_enabled, "富文本展示应启用 BBCode 解析。")
		expect_true(rich.text.contains("[img]res://addons/menu_box/icons/menu_box.svg[/img]"),
			"富文本应使用 res:// 插件图标。")
		expect_true(rich.text.contains("[color=#"), "富文本应包含真实颜色标签。")
	if icon_info != null:
		expect_true(icon_info.text.contains("16 × 16 px"), "应说明图标原始尺寸为 16 × 16 px。")
		expect_true(icon_info.text.contains("原尺寸"), "应说明图标保持原始尺寸绘制。")
	if sound_info != null:
		expect_true(sound_info.text.contains("空预设"), "应说明声音预设默认为空。")
		expect_true(sound_info.text.contains("null"), "应明确说明预设音效字段为空而不是内置音效。")
		expect_true(sound_info.text.contains("MenuSound") or sound_info.text.contains("声音"),
			"应说明声音需要配置真实资源。")
	var equip_view: MenuEntryViewNative = presenter.get_view(&"equip") as MenuEntryViewNative
	if equip_view != null:
		equip_view.native_value_changed.emit(false)
		expect_eq(session.get_entry(&"equip").value, false, "复选框值变化应真实写回会话。")
		expect_true(values_label.text.contains("否"), "会话值区应同步显示复选框的新值。")
		expect_true(feedback_label.text.contains("火把"), "值变化应反馈到具体条目。")
	var volume_view: MenuEntryViewNative = presenter.get_view(&"volume") as MenuEntryViewNative
	if volume_view != null:
		volume_view.native_value_changed.emit(85.0)
		expect_true(is_equal_approx(float(session.get_entry(&"volume").value), 85.0), "滑块值变化应真实写回会话。")
		expect_true(values_label.text.contains("85"), "会话值区应同步显示滑块新值。")
		expect_true(feedback_label.text.contains("音量"), "音量变化应给出对应反馈。")
	var name_view: MenuEntryViewNative = presenter.get_view(&"name") as MenuEntryViewNative
	if name_view != null:
		name_view.native_value_changed.emit("霜月")
		expect_eq(str(session.get_entry(&"name").value), "霜月", "角色名单行输入应真实写回会话。")
		expect_true(values_label.text.contains("霜月"), "会话值区应同步显示新角色名。")
		expect_true(feedback_label.text.contains("角色名"), "角色名变化应给出对应反馈。")
	_unmount_scene(demo)


## 原生演示首次 Esc 只释放真实控件焦点，再按一次才回到总入口。
func test_native_demo_escape_releases_control_before_returning_to_hub() -> void:
	var demo: Control = await _mount_scene(SHOWCASE_PATHS[2])
	expect_not_null(demo, "原生演示应能实例化并挂载。")
	if demo == null:
		return
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var presenter: MenuPresenter = demo.get("_presenter") as MenuPresenter
	var session: MenuSession = demo.get("_session") as MenuSession
	expect_not_null(presenter, "原生演示应有真实展示器。")
	expect_not_null(session, "原生演示应有真实会话。")
	if presenter == null or session == null:
		_unmount_scene(demo)
		return
	session.set_focus(&"equip")
	await tree.process_frame
	await tree.process_frame
	var view: MenuEntryViewNative = presenter.get_view(&"equip") as MenuEntryViewNative
	expect_not_null(view, "装备条目应使用原生视图。")
	if view == null:
		_unmount_scene(demo)
		return
	expect_true(view.has_native_focus(), "菜单焦点应把真实键盘焦点交给装备原生控件。")
	expect_false(demo.call("_is_escape_handled"), "原生控件持有焦点时外壳不得先返回总入口。")
	var first_escape: InputEventKey = InputEventKey.new()
	first_escape.keycode = KEY_ESCAPE
	first_escape.pressed = true
	tree.root.push_input(first_escape)
	await tree.process_frame
	await tree.process_frame
	expect_true(is_instance_valid(demo) and demo.is_inside_tree(), "首次 Esc 只退回菜单焦点层级。")
	expect_false(view.has_native_focus(), "首次 Esc 后真实控件应释放焦点。")
	expect_true(demo.call("_is_escape_handled"), "原生控件退焦后外壳才负责下一次 Esc。")
	if not is_instance_valid(demo) or not demo.is_inside_tree():
		_unmount_scene(demo)
		return
	var second_escape: InputEventKey = InputEventKey.new()
	second_escape.keycode = KEY_ESCAPE
	second_escape.pressed = true
	tree.root.push_input(second_escape)
	await tree.process_frame
	await tree.process_frame
	var hub: Node = tree.current_scene
	expect_not_null(hub, "第二次 Esc 应切换到总入口场景。")
	if hub != null:
		expect_eq(hub.scene_file_path, HUB_SCENE_PATH, "第二次 Esc 应回到约定的总入口场景。")
		tree.current_scene = null
		hub.free()
	_unmount_scene(demo)


## 皮肤演示从零值继承出发，真实切换 blue / deltarune 资源并展示自定义命中层级。
func test_skin_demo_zero_presets_and_custom_lookup() -> void:
	var demo: Control = await _mount_scene(SHOWCASE_PATHS[3])
	expect_not_null(demo, "皮肤演示应能实例化并挂载。")
	if demo == null:
		return
	var presenter: MenuPresenter = demo.get("_presenter") as MenuPresenter
	var name_label: Label = _find_label(demo, "CurrentSkinLabel")
	var source_label: Label = _find_label(demo, "SkinSourceLabel")
	var lookup_label: Label = _find_label(demo, "SkinLookupLabel")
	var feedback_label: Label = _find_label(demo, "SkinFeedbackLabel")
	expect_not_null(presenter, "皮肤演示应有真实的展示器。")
	expect_not_null(name_label, "皮肤演示应显示当前皮肤名称。")
	expect_not_null(source_label, "皮肤演示应说明当前皮肤来源。")
	expect_not_null(lookup_label, "皮肤演示应显示每个条目的命中层级。")
	expect_not_null(feedback_label, "皮肤演示应反馈切换结果。")
	var missing: bool = presenter == null or name_label == null or source_label == null
	missing = missing or lookup_label == null or feedback_label == null
	if missing:
		_unmount_scene(demo)
		return
	var presenter_skin: MenuSkin = presenter.skin
	expect_not_null(presenter_skin, "初始应处于可用的零值皮肤。")
	if presenter_skin != null:
		expect_eq(presenter_skin.resource_path, "", "零值示例应在运行时新建资源，而不是加载预设文件。")
		var zero_style: MenuEntryStyle = presenter_skin.default_style
		expect_not_null(zero_style, "零值示例应有默认条目样式。")
		if zero_style != null:
			expect_false(zero_style.show_panel, "零值默认不应额外显示面板。")
			expect_eq(String(zero_style.focus_marker), "", "零值默认不应设置自定义焦点标记。")
			expect_null(zero_style.sound, "零值默认不应绑定音效。")
	expect_true(lookup_label.text.contains("四条都未设置"), "提示应解释零值字段不命中 id / kind 覆盖。")
	expect_true(source_label.text.contains("零值字段不额外限制尺寸"), "提示应说明零值字段继承视图中性外观。")
	for skin_key: String in ["blue", "deltarune", "custom"]:
		var tab: Button = demo.find_child("SkinTab_%s" % skin_key, true, false) as Button
		expect_not_null(tab, "应提供 %s 皮肤切换按钮。" % skin_key)
		if tab == null:
			continue
		tab.pressed.emit()
		presenter_skin = presenter.skin
		expect_not_null(presenter_skin, "切换到 %s 后应得到真实皮肤资源。" % skin_key)
		if presenter_skin == null:
			continue
		expect_true(feedback_label.text.contains("已切换皮肤"), "切换到 %s 后应有可见反馈。" % skin_key)
		if skin_key == "blue":
			expect_true(presenter_skin.resource_path.ends_with("/blue.tres"), "blue 按钮应切换到插件自带 blue 预设。")
			expect_true(source_label.text.contains("blue.tres"), "说明应标明 blue 资源来源。")
		elif skin_key == "deltarune":
			expect_true(presenter_skin.resource_path.ends_with("/deltarune.tres"),
				"deltarune 按钮应切换到插件自带 deltarune 预设。")
			expect_true(source_label.text.contains("deltarune.tres"), "说明应标明 deltarune 资源来源。")
		else:
			expect_true(presenter_skin.id_styles.has(&"difficulty"), "自定义皮肤应按 id 覆盖 difficulty 条目。")
			expect_true(presenter_skin.kind_styles.has(&"choice"), "自定义皮肤应按 kind 覆盖 choice 条目。")
			expect_false(presenter_skin.default_style.show_panel, "自定义皮肤保留零值 default，不额外绘制面板。")
			var kind_style: MenuEntryStyle = presenter_skin.kind_styles[&"choice"] as MenuEntryStyle
			expect_not_null(kind_style, "自定义皮肤应为 choice 提供真实样式。")
			if kind_style != null:
				expect_true(kind_style.show_panel, "kind 命中样式应启用面板，与零值 default 形成对照。")
			expect_true(lookup_label.text.contains("id_styles[difficulty]"), "自定义查找结果应显示 id 命中。")
			expect_true(lookup_label.text.contains("kind_styles[choice]"), "自定义查找结果应显示 kind 命中。")
	_unmount_scene(demo)


## 嵌套演示复用现有菜单场景栈：进入设置、改值、取消返回并保留设置值，外层不提前离开。
func test_nested_demo_embeds_existing_stack() -> void:
	var demo: Control = await _mount_scene(SHOWCASE_PATHS[4])
	expect_not_null(demo, "嵌套演示应能实例化并挂载。")
	if demo == null:
		return
	var embedded: Control = demo.find_child("MenuSceneStackTest", true, false) as Control
	var back_button: Button = demo.find_child("BackToHubButton", true, false) as Button
	var title: Label = _find_label(demo, "PageTitle")
	expect_not_null(embedded, "嵌套演示应实例化已有 menu_scene_stack_test 场景。")
	expect_not_null(back_button, "嵌套演示应提供返回总入口按钮。")
	expect_not_null(title, "嵌套演示应显示当前区域标题。")
	if embedded == null:
		_unmount_scene(demo)
		return
	var embedded_controller: MenuController = null
	embedded_controller = embedded.find_child("MenuController", true, false) as MenuController
	var embedded_router: MenuInputRouter = null
	embedded_router = embedded.find_child("MenuInputRouter", true, false) as MenuInputRouter
	expect_not_null(embedded_controller, "嵌入场景应有自己的菜单控制器。")
	expect_not_null(embedded_router, "嵌入场景应有自己的输入路由器。")
	if embedded_controller == null or embedded_router == null:
		_unmount_scene(demo)
		return
	expect_eq(embedded_controller.stack.get_depth(), 1, "嵌入场景初始应只有根页一层。")
	var root_session: MenuSession = embedded_controller.stack.get_active_session() as MenuSession
	expect_not_null(root_session, "嵌入场景根页应有活动会话。")
	if root_session == null:
		_unmount_scene(demo)
		return
	expect_eq(String(root_session.state.page_id), "root", "嵌入场景初始页应为 root。")
	expect_true(embedded_router.route_intent(MenuIntent.confirm()), "键盘确认应驱动嵌入场景打开设置。")
	expect_eq(embedded_controller.stack.get_depth(), 2, "打开设置后栈应叠到第二层。")
	var settings_session: MenuSession = embedded_controller.stack.get_active_session() as MenuSession
	expect_not_null(settings_session, "设置子页应成为新的活动会话。")
	if settings_session == null:
		_unmount_scene(demo)
		return
	expect_eq(String(settings_session.state.page_id), "settings", "第二层应为现有 settings 设置页。")
	expect_eq(String(settings_session.state.focus_id), "volume", "设置页初始焦点应为音量条目。")
	expect_true(embedded_router.route_intent(MenuIntent.confirm()), "确认音量应修改设置值。")
	expect_eq(int(settings_session.get_entry(&"volume").value), 70, "音量确认后应从初值 60 增加到 70。")
	expect_true(embedded_router.route_intent(MenuIntent.cancel()), "取消应通过现有场景栈弹出设置页。")
	expect_eq(embedded_controller.stack.get_depth(), 1, "取消后应恢复到根页一层。")
	var returned_session: MenuSession = embedded_controller.stack.get_active_session() as MenuSession
	expect_not_null(returned_session, "返回后根页会话应恢复为活动层。")
	if returned_session != null:
		expect_eq(String(returned_session.state.page_id), "root", "返回后顶层应为根页。")
	expect_true(embedded_router.route_intent(MenuIntent.confirm()), "可再次进入设置确认状态保留。")
	expect_eq(embedded_controller.stack.get_depth(), 2, "第二次确认应再次打开设置。")
	var reopened_session: MenuSession = embedded_controller.stack.get_active_session() as MenuSession
	expect_not_null(reopened_session, "重开后设置会话应存在。")
	if reopened_session != null:
		expect_eq(String(reopened_session.state.page_id), "settings", "重开后顶层仍应为设置页。")
		expect_eq(int(reopened_session.get_entry(&"volume").value), 70, "重开设置后音量应保留已调整的值。")
		expect_true(embedded_router.route_intent(MenuIntent.cancel()), "第二次取消应能回到根页而不退出外层演示。")
		expect_eq(embedded_controller.stack.get_depth(), 1, "第二次取消后应回到根页一层。")
	var final_session: MenuSession = embedded_controller.stack.get_active_session() as MenuSession
	expect_eq(String(final_session.state.page_id), "root", "嵌入栈最终应停在根页，外层演示仍在运行。")
	if title != null:
		expect_true(title.text.contains("场景") or title.text.contains("嵌套"), "标题应说明这是场景栈演示区域。")
	if back_button != null:
		expect_true(back_button.text.contains("返回"), "按钮应明确提供回到总入口的操作。")
	_unmount_scene(demo)


## 综合业务：真实修改行囊、两层确认、返回修改、最终提交、取消与重置的完整键盘闭环。
func test_complete_demo_business_flow_and_feedback() -> void:
	var demo: Control = await _mount_scene(SHOWCASE_PATHS[5])
	expect_not_null(demo, "综合演示应能实例化并挂载。")
	if demo == null:
		return
	var router: MenuInputRouter = demo.get("_router") as MenuInputRouter
	var controller: MenuController = demo.get("_controller") as MenuController
	var bag_label: Label = _find_label(demo, "BagValuesLabel")
	var feedback_label: Label = _find_label(demo, "CompleteFeedbackLabel")
	var return_label: Label = _find_label(demo, "ReturnResultLabel")
	var layer_label: Label = _find_label(demo, "LayerLabel")
	expect_not_null(router, "综合演示应有真实的路由器。")
	expect_not_null(controller, "综合演示应有真实的控制器。")
	expect_not_null(bag_label, "综合演示应显示行囊真实值。")
	expect_not_null(feedback_label, "综合演示应显示操作反馈。")
	expect_not_null(return_label, "综合演示应显示子页返回结果。")
	expect_not_null(layer_label, "综合演示应显示当前层级。")
	var missing: bool = router == null or controller == null or bag_label == null
	missing = missing or feedback_label == null or return_label == null or layer_label == null
	if missing:
		_unmount_scene(demo)
		return
	var pack_session: MenuSession = demo.get("_pack_session") as MenuSession
	expect_not_null(pack_session, "综合演示应持有行囊页会话。")
	if pack_session == null:
		_unmount_scene(demo)
		return
	expect_eq(controller.stack.get_depth(), 1, "综合演示初始应只有行囊主页一层。")
	expect_eq(String(pack_session.state.page_id), "pack", "初始活动页应为 pack。")
	expect_eq(String(pack_session.state.focus_id), "name", "初始键盘焦点应在行囊名条目。")
	expect_true(bag_label.text.contains("阿岚的行囊"), "初始行囊名应为“阿岚的行囊”。")
	expect_true(bag_label.text.contains("干粮 ×2"), "初始应显示干粮两份。")
	expect_true(layer_label.text.contains("第 1 层 / 共 1 层"), "初始层级标签应显示一层。")
	expect_true(router.route_intent(MenuIntent.confirm()), "确认名字条目应编辑真实值。")
	expect_eq(str(pack_session.get_entry(&"name").value), "青松的行囊", "名字确认一次应切换到第二个真实名字。")
	expect_true(bag_label.text.contains("青松的行囊"), "行囊值区应随名字变化刷新。")
	expect_true(router.route_intent(MenuIntent.move(Vector2i(0, 1))), "键盘向下应移动到携带火把。")
	expect_eq(String(pack_session.state.focus_id), "torch", "名字后一个焦点应为火把开关。")
	expect_true(router.route_intent(MenuIntent.confirm()), "确认火把应切换布尔值。")
	expect_eq(pack_session.get_entry(&"torch").value, false, "火把应从携带切换为不携带。")
	expect_true(bag_label.text.contains("火把 ✗"), "行囊值区应显示火把已不携带。")
	expect_true(router.route_intent(MenuIntent.move(Vector2i(0, 1))), "键盘向下应移动到绳索。")
	expect_true(router.route_intent(MenuIntent.confirm()), "确认绳索应切换布尔值。")
	expect_eq(pack_session.get_entry(&"rope").value, true, "绳索应从 false 切换为 true。")
	expect_true(router.route_intent(MenuIntent.move(Vector2i(0, 1))), "键盘向下应移动到干粮。")
	expect_true(router.route_intent(MenuIntent.confirm()), "确认干粮应增加份数。")
	expect_eq(int(pack_session.get_entry(&"food").value), 3, "干粮应从 2 份增加到 3 份。")
	expect_true(router.route_intent(MenuIntent.move(Vector2i(0, 1))), "键盘向下应移动到水壶。")
	expect_true(router.route_intent(MenuIntent.confirm()), "确认水壶应切换档位。")
	expect_eq(int(pack_session.get_entry(&"flask").value), 2, "水壶下标应从 1 增加到 2。")
	expect_true(bag_label.text.contains("水壶 3 L"), "三升水壶档位应真实显示。")
	expect_true(bag_label.text.contains("干粮 ×3"), "干粮值区应显示三份。")
	expect_true(router.route_intent(MenuIntent.move(Vector2i(0, 1))), "键盘向下应移动到核对条目。")
	expect_eq(String(pack_session.state.focus_id), "review", "水壶后一个焦点应为核对行囊。")
	expect_true(router.route_intent(MenuIntent.confirm()), "确认核对条目应进入确认子页。")
	expect_eq(controller.stack.get_depth(), 2, "确认页应叠到第二层。")
	var confirm_session: MenuSession = controller.stack.get_active_session() as MenuSession
	expect_not_null(confirm_session, "确认页应有活动会话。")
	if confirm_session == null:
		_unmount_scene(demo)
		return
	expect_eq(String(confirm_session.state.page_id), "confirm", "第二层应为 confirm 确认页。")
	expect_eq(String(confirm_session.state.focus_id), "confirm_go", "确认页初始焦点应在确认出发。")
	expect_true(layer_label.text.contains("第 2 层 / 共 2 层"), "进入确认页后层级标签应更新为两层。")
	var summary_entry: MenuEntryState = confirm_session.get_entry(&"confirm_summary")
	expect_not_null(summary_entry, "确认页应包含要核对的摘要条目。")
	if summary_entry != null:
		for piece: String in ["青松的行囊", "干粮×3", "水壶3 L", "绳索✓", "火把✗"]:
			var summary_text: String = str(summary_entry.metadata.get(&"value_text", ""))
			expect_true(summary_text.contains(piece), "确认摘要应包含最新编辑值：%s。" % piece)
	expect_true(router.route_intent(MenuIntent.move(Vector2i(0, 1))), "确认页向下应移动到返回修改。")
	expect_eq(String(confirm_session.state.focus_id), "back_edit", "确认页第二个焦点应为返回修改。")
	expect_true(router.route_intent(MenuIntent.confirm()), "选择返回修改应弹回行囊主页。")
	expect_eq(controller.stack.get_depth(), 1, "返回修改后应只剩行囊主页一层。")
	expect_true(return_label.text.contains("返回修改 · 未提交"), "返回结果区应反馈“返回修改 · 未提交”。")
	expect_true(return_label.text.contains("来源：出发确认"), "返回结果区应标明来自出发确认页。")
	expect_true(feedback_label.text.contains("已回到行囊主页"), "反馈应说明已回到行囊主页且状态保留。")
	expect_eq(int(pack_session.get_entry(&"food").value), 3, "返回修改后干粮三份应保留。")
	expect_eq(int(pack_session.get_entry(&"flask").value), 2, "返回修改后水壶三升档应保留。")
	expect_eq(pack_session.get_entry(&"rope").value, true, "返回修改后绳索已勾选状态应保留。")
	expect_eq(pack_session.get_entry(&"torch").value, false, "返回修改后火把已关闭状态应保留。")
	expect_true(router.route_intent(MenuIntent.focus(&"review")), "键盘焦点意图应可回到核对行囊。")
	expect_true(router.route_intent(MenuIntent.confirm()), "再次确认核对应进入确认页。")
	expect_true(router.route_intent(MenuIntent.confirm()), "确认出发应替换为出发凭证页。")
	expect_eq(controller.stack.get_depth(), 2, "提交后凭证页仍应为两层。")
	var result_session: MenuSession = controller.stack.get_active_session() as MenuSession
	expect_not_null(result_session, "凭证页应有活动会话。")
	if result_session == null:
		_unmount_scene(demo)
		return
	expect_eq(String(result_session.state.page_id), "result", "提交后活动页应为 result 出发凭证页。")
	expect_eq(String(result_session.state.focus_id), "ticket_continue", "凭证页初始焦点应为继续旅程。")
	expect_true(layer_label.text.contains("第 2 层 / 共 2 层 · 出发凭证"), "层级标签应说明当前是第二层出发凭证页。")
	var ticket_entry: MenuEntryState = result_session.get_entry(&"ticket_summary")
	expect_not_null(ticket_entry, "凭证页应包含提交时的行囊凭证摘要。")
	if ticket_entry != null:
		var ticket_text: String = str(ticket_entry.metadata.get(&"value_text", ""))
		expect_true(ticket_text.contains("青松的行囊"), "凭证摘要应来自真实编辑后的行囊。")
		expect_true(str(ticket_entry.metadata.get(&"value_text", "")).contains("干粮×3"), "凭证摘要应记录当前干粮份数。")
	expect_true(router.route_intent(MenuIntent.confirm()), "确认继续旅程应弹回行囊主页。")
	expect_eq(controller.stack.get_depth(), 1, "提交返回后应回到一层行囊主页。")
	expect_true(return_label.text.contains("确认提交 · 返回行囊"), "返回结果区应反馈“确认提交 · 返回行囊”。")
	expect_true(return_label.text.contains("来源：出发凭证"), "返回结果区应标明来自出发凭证页。")
	expect_true(feedback_label.text.contains("已回到行囊主页"), "反馈应说明已经带着出发凭证回到行囊主页。")
	expect_true(bag_label.text.contains("青松的行囊"), "提交返回后行囊名应保持“青松的行囊”。")
	expect_true(bag_label.text.contains("干粮 ×3"), "提交返回后干粮三份应保留。")
	expect_true(router.route_intent(MenuIntent.focus(&"review")), "取消路径应从重新聚焦核对行囊开始。")
	expect_true(router.route_intent(MenuIntent.confirm()), "取消路径应先进入确认页。")
	expect_true(router.route_intent(MenuIntent.move(Vector2i(0, 1))), "确认页向下应移动到返回修改。")
	expect_true(router.route_intent(MenuIntent.move(Vector2i(0, 1))), "再次向下应移动到取消本次整理。")
	var active_confirm: MenuSession = controller.stack.get_active_session() as MenuSession
	expect_not_null(active_confirm, "取消前应有活动确认会话。")
	if active_confirm == null:
		_unmount_scene(demo)
		return
	expect_eq(String(active_confirm.state.focus_id), "cancel_trip", "两次向下后的焦点应为取消本次整理。")
	expect_true(router.route_intent(MenuIntent.confirm()), "确认取消整理应发出取消请求并弹回主页。")
	expect_eq(controller.stack.get_depth(), 1, "取消整理后应回到一层行囊主页。")
	expect_true(return_label.text.contains("取消返回 · 未提交"), "返回结果区应反馈“取消返回 · 未提交”。")
	expect_true(return_label.text.contains("来源：出发确认"), "取消结果区应标明来源为出发确认页。")
	expect_eq(int(pack_session.get_entry(&"food").value), 3, "取消不应清空已经编辑的干粮值。")
	expect_eq(int(pack_session.get_entry(&"flask").value), 2, "取消不应清空已经编辑的水壶档位。")
	expect_true(router.route_intent(MenuIntent.focus(&"reset")), "键盘焦点意图应可到达恢复默认行囊。")
	expect_true(router.route_intent(MenuIntent.confirm()), "确认恢复默认应重置真实值与控件反馈。")
	expect_eq(str(pack_session.get_entry(&"name").value), "阿岚的行囊", "重置后行囊名应恢复默认。")
	expect_eq(pack_session.get_entry(&"torch").value, true, "重置后火把应恢复携带。")
	expect_eq(pack_session.get_entry(&"rope").value, false, "重置后绳索应恢复不携带。")
	expect_eq(int(pack_session.get_entry(&"food").value), 2, "重置后干粮应恢复两份。")
	expect_eq(int(pack_session.get_entry(&"flask").value), 1, "重置后水壶应恢复两升档。")
	expect_true(bag_label.text.contains("阿岚的行囊"), "重置后行囊值区应显示默认名字。")
	expect_true(bag_label.text.contains("水壶 2 L"), "重置后行囊值区应显示两升水壶。")
	expect_eq(controller.stack.get_depth(), 1, "重置后应仍停留在行囊主页，不自动离开演示。")
	_unmount_scene(demo)


## 验证演示用统一预设提供可直接切换的二维分页与二维居中滚动。[br]
## 两种方式都使用四列排布、两行三列窗口，检查真实标签、窗口与方向键结果。
func test_navigation_demo_two_dimensional_presets() -> void:
	var demo: Control = await _mount_scene(SHOWCASE_PATHS[1])
	expect_not_null(demo, "导航演示应能实例化并挂载。")
	if demo == null:
		return
	var router: MenuInputRouter = demo.get("_router") as MenuInputRouter
	var controller: MenuController = demo.get("_controller") as MenuController
	var rows: GridContainer = demo.find_child("NavigationRowsHost", true, false) as GridContainer
	var window_label: Label = _find_label(demo, "WindowLabel")
	expect_not_null(router, "二维演示应保留真实路由器。")
	expect_not_null(controller, "二维演示应保留真实控制器。")
	expect_not_null(rows, "二维演示应有真实网格容器。")
	expect_not_null(window_label, "二维演示应显示窗口摘要。")
	if router == null or controller == null or rows == null or window_label == null:
		_unmount_scene(demo)
		return
	var paged_tab: Button = demo.find_child("PolicyTab_paged_grid", true, false) as Button
	expect_not_null(paged_tab, "演示应提供两行三列的二维分页标签。")
	if paged_tab == null:
		_unmount_scene(demo)
		return
	paged_tab.pressed.emit()
	for _frame: int in range(4):
		await (Engine.get_main_loop() as SceneTree).process_frame
	var session: MenuSession = controller.stack.get_active_session() as MenuSession
	expect_not_null(session, "切换二维分页后应有活动会话。")
	if session == null:
		_unmount_scene(demo)
		return
	var paged: PagedNavigationPolicy = session.policy as PagedNavigationPolicy
	expect_not_null(paged, "二维分页标签应创建 PagedNavigationPolicy。")
	if paged == null:
		_unmount_scene(demo)
		return
	expect_true(paged.has_grid_viewport(), "示例预设应启用二维显示区。")
	expect_eq(paged.get_viewport_size(session.state), Vector2i(3, 2), "二维分页窗口应为三列两行。")
	expect_eq(paged.get_page_count(session.state), 4, "四列三行按两行三列分区应为两列两行共四块。")
	expect_eq(rows.columns, 3, "二维分页运行时网格应使用窗口的三列。")
	expect_eq(
		paged.get_presented_entry_ids(session.state),
		[&"item_00", &"item_01", &"item_02", &"item_04", &"item_05", &"item_06"] as Array[StringName],
		"初始二维区块应显示左上两行三列。",
	)
	router.route_intent(MenuIntent.move(Vector2i(1, 0)))
	expect_eq(session.state.focus_id, &"item_01", "区块内向右应移动到下一列。")
	router.route_intent(MenuIntent.move(Vector2i(1, 0)))
	expect_eq(session.state.focus_id, &"item_02", "越过显示区右边界前仍位于区块右列。")
	router.route_intent(MenuIntent.move(Vector2i(1, 0)))
	expect_eq(session.state.focus_id, &"item_03", "越过显示区右边界应进入右侧区块同一行。")
	router.route_intent(MenuIntent.move(Vector2i(1, 0)))
	expect_eq(session.state.focus_id, &"item_03", "总区域最右列继续向右不应转移。")
	session.set_focus(&"item_06")
	router.route_intent(MenuIntent.move(Vector2i(0, 1)))
	expect_eq(session.state.focus_id, &"item_10", "越过显示区下边界应进入下方区块同一列。")
	router.route_intent(MenuIntent.move(Vector2i(0, 1)))
	expect_eq(session.state.focus_id, &"item_10", "总区域最末行继续向下不应转移。")
	expect_true(window_label.text.contains("原点 (1, 3)"), "界面应显示下方区块从原始第三行开始。")
	# 作者在二维分页运行期间主动改列数。下一次仍切到二维预设时应由新显示区接管，
	# 不能把上次临时写入的三列误当成作者选择；切回一维时演示会主动恢复单列。
	rows.columns = 4
	var scrolling_tab: Button = demo.find_child("PolicyTab_scrolling_grid", true, false) as Button
	expect_not_null(scrolling_tab, "演示应提供二维居中滚动标签。")
	if scrolling_tab == null:
		_unmount_scene(demo)
		return
	scrolling_tab.pressed.emit()
	for _frame: int in range(4):
		await (Engine.get_main_loop() as SceneTree).process_frame
	session = controller.stack.get_active_session() as MenuSession
	expect_not_null(session, "切换二维滚动后应有活动会话。")
	if session == null:
		_unmount_scene(demo)
		return
	var scrolling: ScrollingNavigationPolicy = session.policy as ScrollingNavigationPolicy
	expect_not_null(scrolling, "二维滚动标签应创建 ScrollingNavigationPolicy。")
	if scrolling == null:
		_unmount_scene(demo)
		return
	expect_true(scrolling.has_grid_viewport(), "滚动预设应启用二维显示区。")
	expect_eq(scrolling.get_viewport_size(session.state), Vector2i(3, 2), "滚动窗口应为三列两行。")
	expect_eq(rows.columns, 3, "切换二维预设后，新的三列显示区应接管作者刚改过的网格列数。")
	expect_eq(scrolling.get_window_origin(session.state), Vector2i.ZERO, "初始焦点应让摄像机贴住左上角。")
	expect_eq(session.state.focus_id, &"item_00", "切换二维滚动后焦点应重置到第一项。")
	router.route_intent(MenuIntent.move(Vector2i(1, 0)))
	router.route_intent(MenuIntent.move(Vector2i(1, 0)))
	for _frame: int in range(3):
		await (Engine.get_main_loop() as SceneTree).process_frame
	expect_eq(session.state.focus_id, &"item_02", "从首列连续右移两次应到达原始第一行中列。")
	expect_eq(scrolling.get_window_origin(session.state), Vector2i(1, 0), "焦点越过左中列后摄像机应右移一列。")
	expect_true(window_label.text.contains("摄像机原点 (2, 1)"), "界面应即时显示摄像机已水平滚动。")
	router.route_intent(MenuIntent.move(Vector2i(0, 1)))
	await (Engine.get_main_loop() as SceneTree).process_frame
	expect_eq(session.state.focus_id, &"item_06", "中列继续向下应移动到下一行同列。")
	expect_eq(scrolling.get_window_origin(session.state), Vector2i(1, 1), "焦点越过上中行后摄像机应下移一行。")
	router.route_intent(MenuIntent.move(Vector2i(0, 1)))
	router.route_intent(MenuIntent.move(Vector2i(0, 1)))
	await (Engine.get_main_loop() as SceneTree).process_frame
	expect_eq(session.state.focus_id, &"item_10", "到达最后一行后焦点应进入窗口底行。")
	expect_eq(scrolling.get_window_origin(session.state), Vector2i(1, 1), "摄像机到达右下边界后应贴边固定。")
	var list_tab: Button = demo.find_child("PolicyTab_paged", true, false) as Button
	expect_not_null(list_tab, "演示应保留一维分页标签以验证退出二维模式。")
	if list_tab != null:
		list_tab.pressed.emit()
		for _frame: int in range(4):
			await (Engine.get_main_loop() as SceneTree).process_frame
		session = controller.stack.get_active_session() as MenuSession
		var one_dimensional: PagedNavigationPolicy = session.policy as PagedNavigationPolicy
		expect_not_null(one_dimensional, "切回一维分页后应创建普通的分页策略。")
		if one_dimensional != null:
			expect_false(one_dimensional.has_grid_viewport(), "一维分页不应保有二维显示区。")
		expect_eq(rows.columns, 1, "切回普通分页后，演示应主动选择单列布局。")
	_unmount_scene(demo)
