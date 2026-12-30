extends MenuTestCase


##
## 自由摆放与普通控件适配测试。[br]
## 覆盖两种坐标模式、自然尺寸、全局与局部上下限、固定标记以及真实展示器和鼠标协议。
##


## 鼠标确认实际提交到的条目，检验适配器、路由与业务动作整条链路。
var _activated_ids: Array[StringName] = []

## 最近一次意图派发记录，每项依次保存意图种类、目标与结果种类。
var _intent_log: Array[Variant] = []


## 记录一次业务确认并返回无页面变化的结果。
func _on_action(_p_context: MenuContext, p_entry: MenuEntryState) -> MenuResult:
	_activated_ids.append(p_entry.id)
	return MenuResult.none()


## 建立普通 Button 的适配器。[br]
## 不编写任何外部脚本。
func _make_button_adapter(p_id: StringName, p_text: String) -> MenuEntryViewControl:
	var view: MenuEntryViewControl = MenuEntryViewControl.new()
	view.name = String(p_id)
	view.entry_id = p_id
	var button: Button = Button.new()
	button.name = &"Button"
	button.text = p_text
	button.custom_minimum_size = Vector2(170, 48)
	view.add_child(button)
	return view


## 建立一个适合几何导航的三列错位场景，条目声明顺序与二维位置故意不同。
func _mount_fixture() -> Dictionary[StringName, Variant]:
	_activated_ids.clear()
	var root: Control = Control.new()
	root.name = &"FreePlacementFixture"
	root.size = Vector2(1100, 760)
	var controller: MenuController = MenuController.new()
	controller.name = &"Controller"
	controller.auto_setup = false
	var presenter: MenuPresenter = MenuPresenter.new()
	presenter.name = &"Presenter"
	var layout: MenuPlacementLayout = MenuPlacementLayout.new()
	layout.name = &"Board"
	layout.position = Vector2.ZERO
	layout.size = Vector2(800, 600)
	presenter.view_container = layout
	presenter.add_child(layout)
	var router: MenuInputRouter = MenuInputRouter.new()
	router.name = &"Router"
	router.move_left_key = KEY_LEFT
	router.move_right_key = KEY_RIGHT
	router.move_up_key = KEY_UP
	router.move_down_key = KEY_DOWN
	router.confirm_key = KEY_ENTER
	router.mouse_input_enabled = true
	controller.add_child(presenter)
	controller.add_child(router)
	router.intent_processed.connect(_on_intent_processed)
	root.add_child(controller)
	var page: MenuPage = MenuPage.new()
	page.name = &"PlacementPage"
	page.page_id = &"placement_page"
	page.initial_focus_id = &"a"
	page.navigation_policy = CoordinateNavigationPolicy.new()
	var skin: MenuSkin = MenuSkin.new()
	var style: MenuEntryStyle = MenuEntryStyle.new()
	style.show_panel = true
	style.focus_marker_rect = Rect2(12, 10, 24, 28)
	style.padding_left = 14
	style.padding_right = 14
	style.padding_top = 8
	style.padding_bottom = 8
	skin.default_style = style
	skin.control_min_size = Vector2(230, 74)
	skin.control_max_size = Vector2(320, 92)
	presenter.skin = skin
	# 几何：A 左上、B 右上、C 左下、D 右下偏低；声明顺序打乱。
	var specs: Array[Variant] = [
		{&"id": &"d", &"label": &"右下按钮", &"pos": Vector2(470, 260), &"size": Vector2(220, 78)},
		{&"id": &"b", &"label": &"右上按钮", &"pos": Vector2(350, 34), &"size": Vector2(340, 84)},
		{&"id": &"a", &"label": &"左上按钮", &"pos": Vector2(36, 38), &"size": Vector2(260, 84)},
		{&"id": &"c", &"label": &"左下标签", &"pos": Vector2(28, 174), &"size": Vector2(280, 86)},
	]
	var adapters: Dictionary[StringName, MenuEntryViewControl] = {}
	var placements: Array[MenuPlacementItem] = []
	for spec_value: Variant in specs:
		var spec: Dictionary[StringName, Variant] = {}
		spec.assign(spec_value as Dictionary)
		var id: StringName = spec[&"id"] as StringName
		var control: Control
		if id == &"c":
			control = MenuEntryViewControl.new()
			var label: Label = Label.new()
			label.name = &"Label"
			label.text = String(spec[&"label"])
			label.custom_minimum_size = Vector2(170, 48)
			control.add_child(label)
			(control as MenuEntryViewControl).entry_id = id
		else:
			control = _make_button_adapter(id, String(spec[&"label"]))
		control.name = String(id)
		layout.add_child(control)
		adapters[id] = control as MenuEntryViewControl
		var placement: MenuPlacementItem = MenuPlacementItem.new()
		placement.entry_id = id
		placement.position = spec[&"pos"] as Vector2
		placement.size = spec[&"size"] as Vector2
		placements.append(placement)
		var menu_entry: MenuEntry = MenuEntry.new()
		menu_entry.name = id
		menu_entry.entry_id = id
		menu_entry.label = String(spec[&"label"])
		menu_entry.value = "就绪"
		menu_entry.value_text = "就绪"
		page.add_child(menu_entry)
	layout.items = placements
	# 使用列表逆序摆放项，控件仍按标识查找，不依赖 items 的顺序。
	layout.items.reverse()
	controller.add_child(page)
	controller.presenter = presenter
	controller.router = router
	controller.initial_page_id = page.page_id
	(Engine.get_main_loop() as SceneTree).root.add_child(root)
	return {
		&"root": root, &"controller": controller, &"presenter": presenter,
		&"layout": layout, &"router": router, &"skin": skin, &"style": style,
		&"adapters": adapters, &"page": page,
	}


## 释放夹具前断开展示器，避免延迟布局回调访问已释放对象。
func _free_fixture(p_fixture: Dictionary[StringName, Variant]) -> void:
	(p_fixture[&"presenter"] as MenuPresenter).unbind()
	(p_fixture[&"root"] as Node).free()


## 记录路由器接受的意图种类、目标与最终结果种类。
func _on_intent_processed(
	p_intent: MenuIntent, p_result: MenuResult,
	_p_session: MenuSession, _p_entry: MenuEntryState,
) -> void:
	_intent_log.append([p_intent.kind, p_intent.entry_id, p_result.kind])


## 等待展示器延迟采集布局与容器排序完成。
func _settle_frames(p_count: int = 4) -> void:
	for _index: int in range(p_count):
		await (Engine.get_main_loop() as SceneTree).process_frame


## 原生 Button 与 Label 自动进入展示器视图集合，不新增脚本也不丢失正常负载。
func test_adapters_present_native_controls_and_layout_rects() -> void:
	var fixture: Dictionary[StringName, Variant] = _mount_fixture()
	var controller: MenuController = fixture[&"controller"] as MenuController
	var layout: MenuPlacementLayout = fixture[&"layout"] as MenuPlacementLayout
	var adapters: Dictionary[StringName, MenuEntryViewControl] = {}
	adapters.assign(fixture[&"adapters"] as Dictionary)
	expect_true(controller.setup(), "真实菜单装配成功")
	await _settle_frames()
	expect_eq(controller.stack.get_depth(), 1, "页面进入共享栈")
	expect_eq(
		adapters[&"a"].get_content_control() as Control,
		(adapters[&"a"] as Node).get_node(^"Button") as Control,
		"Button 是实际 raw content",
	)
	expect_eq(
		(adapters[&"c"] as MenuEntryViewControl).get_content_control() as Control,
		(adapters[&"c"] as Node).get_node(^"Label") as Control,
		"Label 不需要脚本也可适配",
	)
	expect_eq(adapters[&"a"].get_content_control().get("text"), "左上按钮", "原生文字未被包装改写")
	expect_eq(
		(adapters[&"a"] as MenuEntryViewControl).get_view_state().value_text,
		"就绪", "条目值进入统一展示快照",
	)
	expect_eq(layout.get_placed_controls().size(), 4, "四项均被摆放")
	for id: StringName in [&"a", &"b", &"c", &"d"]:
		var rect: Rect2 = layout.get_item_rect(id)
		expect_true(rect.size.x > 0.0 and rect.size.y > 0.0, "布局矩形对 %s 非空" % id)
	var session: MenuSession = controller.stack.get_active_session()
	expect_eq(session.state.find_entry(&"a").view_rect, layout.get_item_rect(&"a"), "展示器将实际矩形采集给坐标策略")
	expect_eq(session.state.find_entry(&"c").view_rect, layout.get_item_rect(&"c"), "Label 适配器同样采集矩形")


## 只读自由摆放：位置/尺寸与 items 次序无关，切换稀疏网格和负坐标平移正确。
func test_placement_modes_natural_sizes_and_bounds() -> void:
	var root: Control = Control.new()
	root.size = Vector2(1500, 700)
	var layout: MenuPlacementLayout = MenuPlacementLayout.new()
	root.add_child(layout)
	layout.size = Vector2(1400, 600)
	(Engine.get_main_loop() as SceneTree).root.add_child(root)
	var views: Dictionary[StringName, MenuEntryViewControl] = {}
	for id: StringName in [&"wide", &"tall", &"auto"]:
		var view: MenuEntryViewControl = MenuEntryViewControl.new()
		view.entry_id = id
		var button: Button = Button.new()
		button.text = String(id)
		button.custom_minimum_size = Vector2(120, 44)
		view.add_child(button)
		layout.add_child(view)
		views[id] = view
	layout.configure_item(&"wide", Vector2(50, 20), Vector2(300, 100))
	layout.configure_item(&"tall", Vector2(400, 10), Vector2(140, 150))
	layout.place_in_grid(&"auto", Vector2i(-2, 1))
	layout.cell_size = Vector2(300, 100)
	layout.cell_gap = Vector2(12, 16)
	layout.content_padding = Vector2(20, 24)
	layout.configure_item(&"wide", Vector2(50, 20), Vector2(300, 100))
	layout.configure_item(&"tall", Vector2(400, 10), Vector2(140, 150))
	layout.refresh_placement()
	await _settle_frames(3)
	expect_true(
		views[&"wide"].get_rect().position.is_equal_approx(Vector2(70, 44)),
		"自由模式采用任意像素坐标，并叠加内容内边距",
	)
	expect_true(views[&"wide"].get_rect().size.is_equal_approx(Vector2(300, 100)), "自由模式采用首选大小")
	expect_true(views[&"tall"].get_rect().position.is_equal_approx(Vector2(420, 34)), "交错位置不吸附到网格")
	var natural: Vector2 = views[&"auto"].get_rect().size
	expect_true(natural.x >= 120 and natural.y >= 44, "未设置的轴使用控件自然尺寸")
	var before_mode: Rect2 = views[&"wide"].get_rect()
	layout.placement_mode = MenuPlacementLayout.PlacementMode.FREE_PIXELS
	expect_eq(views[&"wide"].get_rect(), before_mode, "相同模式赋值不改变现有摆放")
	layout.placement_mode = MenuPlacementLayout.PlacementMode.SPARSE_GRID
	layout.configure_item(&"wide", Vector2(0, 0), Vector2.ZERO)
	layout.configure_item(&"tall", Vector2(0, 0), Vector2.ZERO)
	# set 写入的位置在网格模式不参与计算；清空成默认格原点会重叠，改用显式格坐标。
	for item: MenuPlacementItem in layout.items:
		if item.entry_id == &"wide":
			item.grid_position = Vector2i(-2, 0)
			item.size = Vector2.ZERO
		elif item.entry_id == &"tall":
			item.grid_position = Vector2i(1, -1)
			item.size = Vector2.ZERO
	layout.refresh_placement()
	await _settle_frames(3)
	# 最小格为 (-2,-1)，故 tall 原点 padding + (3,0)*(192,80)，auto 原点 padding + (0,2)*(192,80)。
	expect_eq(layout._grid_anchor(), Vector2i(-2, -1), "负格坐标以最小行列作锚点")
	expect_true(
		views[&"tall"].get_rect().position.is_equal_approx(Vector2(20 + 3 * 312, 24)),
		"稀疏网格允许跳格且负坐标整体平移",
	)
	expect_true(
		views[&"auto"].get_rect().position.is_equal_approx(Vector2(20, 24 + 2 * 116)),
		"网格模式自动项可占空位",
	)
	expect_true(
		views[&"auto"].get_rect().size.is_equal_approx(Vector2(300, 100)),
		"网格未设尺寸的轴取足量 cell_size",
	)
	var bounds: Vector2 = layout.get_combined_minimum_size()
	expect_true(bounds.x >= 956 + 300 and bounds.y >= 256 + 100, "容器最小尺寸包围全部网格项")
	var hidden_ok: bool = layout.get_placement_for(&"missing") == null
	expect_true(hidden_ok, "未登记标识返回空且不创建资源")
	root.free()


## 通过真实皮肤解析每轴继承、局部覆盖与冲突上限优先。[br]
## 标记覆盖不写菜单状态。
func test_skin_and_item_size_marker_limits() -> void:
	var fixture: Dictionary[StringName, Variant] = _mount_fixture()
	var controller: MenuController = fixture[&"controller"] as MenuController
	var layout: MenuPlacementLayout = fixture[&"layout"] as MenuPlacementLayout
	var adapters: Dictionary[StringName, MenuEntryViewControl] = {}
	adapters.assign(fixture[&"adapters"] as Dictionary)
	var skin: MenuSkin = fixture[&"skin"] as MenuSkin
	var style: MenuEntryStyle = fixture[&"style"] as MenuEntryStyle
	style.control_min_size = Vector2(0, 78)
	style.control_max_size = Vector2(300, 0)
	skin.id_styles[&"d"] = _make_override_style()
	expect_true(controller.setup(), "带皮肤限制的夹具装配成功")
	await _settle_frames(6)
	var a: MenuEntryViewControl = adapters[&"a"] as MenuEntryViewControl
	var b: MenuEntryViewControl = adapters[&"b"] as MenuEntryViewControl
	var d: MenuEntryViewControl = adapters[&"d"] as MenuEntryViewControl
	expect_eq(a.get_control_size_minimum(), Vector2(230, 78), "局部零轴继承全局，正轴覆盖")
	expect_eq(a.get_control_size_maximum(), Vector2(300, 92), "局部最大宽覆盖，零轴继承全局高")
	expect_eq(a.size.x, 260.0, "已给首选宽度位于上下限内不被改写")
	expect_eq(a.size.y, 84.0, "已给首选高度位于上下限内不被改写")
	expect_true(is_equal_approx(b.size.x, 300.0), "超过局部最大宽的首选宽度夹到上限")
	expect_eq(b.size.y, 84.0, "未超过高的项保持首选高")
	expect_eq(d.get_control_size_minimum(), Vector2(140, 60), "独立样式屏蔽全局下限")
	expect_eq(d.get_control_size_maximum(), Vector2(240, 80), "独立样式屏蔽全局上限")
	expect_true(d.size.is_equal_approx(Vector2(220, 78)), "独立上下限内保留条目首选尺寸")
	expect_eq(a._active_marker_rect(), Rect2(12, 10, 24, 28), "适配器读取皮肤固定标记矩形")
	var placement_a: MenuPlacementItem = layout.get_placement_for(&"a")
	placement_a.override_focus_marker = true
	placement_a.focus_marker_rect = Rect2(4, 6, 30, 34)
	layout.refresh_placement()
	await _settle_frames(3)
	expect_eq(a._active_marker_rect(), Rect2(4, 6, 30, 34), "条目固定标记覆盖皮肤")
	placement_a.override_size_limits = true
	placement_a.minimum_size = Vector2(280, 96)
	placement_a.maximum_size = Vector2(240, 88)
	layout.refresh_placement()
	await _settle_frames(4)
	expect_eq(a.size, Vector2(240, 88), "条目限制冲突时上限优先且不产生负尺寸")
	expect_eq(controller.stack.get_active_session().state.focus_id, &"a", "重新摆放和夹取尺寸不改变当前焦点")
	_free_fixture(fixture)


## 创建独立局部数字限制的样式，验证零分量能够屏蔽全局而不是继承。
func _make_override_style() -> MenuEntryStyle:
	var style: MenuEntryStyle = MenuEntryStyle.new()
	style.override_control_size_limits = true
	style.control_min_size = Vector2(140, 60)
	style.control_max_size = Vector2(240, 80)
	style.show_panel = true
	return style


## 方向键依据真实摆放导航，绕过声明顺序。[br]
## 鼠标悬停只聚焦，原生按钮 pressed 才激活。
func test_real_geometry_keyboard_and_pointer_flow() -> void:
	var fixture: Dictionary[StringName, Variant] = _mount_fixture()
	var controller: MenuController = fixture[&"controller"] as MenuController
	var router: MenuInputRouter = fixture[&"router"] as MenuInputRouter
	var adapters: Dictionary[StringName, MenuEntryViewControl] = {}
	adapters.assign(fixture[&"adapters"] as Dictionary)
	expect_true(controller.setup(), "键盘与鼠标夹具装配成功")
	controller.context.register_action(&"a", Callable(self, &"_on_action"))
	controller.context.register_action(&"b", Callable(self, &"_on_action"))
	controller.context.register_action(&"c", Callable(self, &"_on_action"))
	controller.context.register_action(&"d", Callable(self, &"_on_action"))
	await _settle_frames(6)
	_intent_log.clear()
	_press_key(router, KEY_RIGHT)
	expect_eq(controller.stack.get_active_session().state.focus_id, &"b", "真实中心坐标：a 向右到 b")
	_press_key(router, KEY_DOWN)
	expect_eq(controller.stack.get_active_session().state.focus_id, &"d", "b 向下到 d，不受入口声明顺序影响")
	_press_key(router, KEY_UP)
	_press_key(router, KEY_LEFT)
	_press_key(router, KEY_DOWN)
	expect_eq(controller.stack.get_active_session().state.focus_id, &"c", "a 向下到 c")
	_press_key(router, KEY_RIGHT)
	expect_eq(controller.stack.get_active_session().state.focus_id, &"d", "c 向右到斜向最近的 d")
	var button_b: Button = (adapters[&"b"] as Node).get_node(^"Button") as Button
	var label_c: Label = (adapters[&"c"] as Node).get_node(^"Label") as Label
	button_b.mouse_entered.emit()
	expect_eq(controller.stack.get_active_session().state.focus_id, &"b", "原生 Button 悬停生成 FOCUS，不激活")
	expect_true(_activated_ids.is_empty(), "悬停不提交业务动作")
	label_c.mouse_entered.emit()
	expect_eq(controller.stack.get_active_session().state.focus_id, &"c", "普通 Label 也转发悬停聚焦")
	button_b.pressed.emit()
	expect_eq(_activated_ids, [&"b"] as Array[StringName], "原生 Button pressed 转发一次 ACTIVATE")
	expect_eq(controller.stack.get_active_session().state.focus_id, &"b", "鼠标激活同时聚焦目标项")
	expect_eq(_intent_log.back()[0], MenuIntent.Kind.ACTIVATE, "路由器收到激活意图")
	expect_eq(_intent_log.back()[1], &"b", "激活意图携带条目标识")
	expect_eq(_intent_log.back()[2], MenuResult.Kind.NONE, "业务动作结果原样返回")
	router.mouse_input_enabled = false
	expect_eq(button_b.mouse_filter, Control.MOUSE_FILTER_STOP, "关闭后原生按钮恢复自身鼠标过滤")
	expect_eq(button_b.focus_mode, Control.FOCUS_ALL, "关闭后原生按钮恢复自身键盘焦点模式")
	expect_eq(label_c.mouse_filter, Control.MOUSE_FILTER_IGNORE, "关闭后普通控件恢复原始过滤")
	expect_eq(button_b.mouse_default_cursor_shape, Control.CURSOR_ARROW, "关闭后恢复作者原始指针形状")
	button_b.pressed.emit()
	var click: InputEventMouseButton = InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	label_c.gui_input.emit(click)
	expect_eq(_activated_ids, [&"b"] as Array[StringName], "鼠标总开关关闭后原生及普通控件均不激活")
	expect_eq(label_c.mouse_filter, Control.MOUSE_FILTER_IGNORE, "关闭后普通控件过滤被设为 IGNORE")
	router.mouse_input_enabled = true
	expect_eq(label_c.mouse_filter, Control.MOUSE_FILTER_STOP, "重新开启恢复可接收点击的过滤器")
	expect_eq(button_b.focus_mode, Control.FOCUS_NONE, "重新开启再次由适配器接管 Button 焦点绘制")
	label_c.gui_input.emit(click)
	expect_eq(_activated_ids, [&"b", &"c"] as Array[StringName], "普通 Label 左键转发一次 ACTIVATE")
	_free_fixture(fixture)


## 通过路由派发键码的按下事件，复用实际游戏输入约定。
func _press_key(p_router: MenuInputRouter, p_keycode: Key) -> void:
	var key_event: InputEventKey = InputEventKey.new()
	key_event.keycode = p_keycode
	key_event.pressed = true
	p_router.route_event(key_event)


## 原生预览仅采用明确调用方，不要求禁用聚焦条目的视觉绘制。[br]
## 范围外测试拒绝。
func test_adapter_rebind_releases_old_connection_and_restores_metadata() -> void:
	var view: MenuEntryViewControl = MenuEntryViewControl.new()
	var first: Button = Button.new()
	first.text = "first"
	first.mouse_default_cursor_shape = Control.CURSOR_HELP
	first.focus_mode = Control.FOCUS_CLICK
	view.add_child(first)
	var router: MenuInputRouter = MenuInputRouter.new()
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	tree.root.add_child(view)
	tree.root.add_child(router)
	router.mouse_input_enabled = true
	view.bind_router(router)
	view.set_pointer_input_enabled(true)
	expect_eq(first.focus_mode, Control.FOCUS_NONE, "适配接管期间关闭原生 Button 自己的焦点绘制")
	expect_eq(first.mouse_default_cursor_shape, Control.CURSOR_HELP, "接管时保留作者设置的自定义指针")
	expect_eq(first.mouse_filter, Control.MOUSE_FILTER_STOP, "原生按钮过滤保持可用")
	var second: Button = Button.new()
	second.text = "second"
	view.set_content_control(second)
	expect_eq(first.mouse_filter, Control.MOUSE_FILTER_STOP, "换绑后旧按钮过滤恢复为原始值")
	expect_eq(first.focus_mode, Control.FOCUS_CLICK, "换绑恢复旧按钮的焦点模式")
	expect_eq(first.mouse_default_cursor_shape, Control.CURSOR_HELP, "换绑恢复旧按钮的指针形状")
	expect_true(first.pressed.get_connections().is_empty(), "旧按钮不再连接适配器")
	view.set_content_control(null)
	expect_eq(second.mouse_filter, Control.MOUSE_FILTER_STOP, "解绑后恢复原始按钮过滤")
	expect_eq(second.focus_mode, Control.FOCUS_ALL, "解绑恢复原始焦点模式")
	view.queue_free()
	router.queue_free()
