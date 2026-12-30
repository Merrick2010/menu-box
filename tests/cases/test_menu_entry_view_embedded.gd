extends MenuTestCase


##
## 通用内嵌菜单选项的装配、输入转发、返回边界与外观继承测试。[br]
## 用真实控制器、路由器、展示器和由脚本构造的场景覆盖主要使用路径。
##


## 把脚本创建的内层菜单根节点及其全部子节点登记为可打包资源。
func _own_subtree(p_node: Node, p_owner: Node) -> void:
	for child: Node in p_node.get_children():
		child.owner = p_owner
		_own_subtree(child, p_owner)


## 创建含独立内层控制器、路由器和页面树的 Control 根节点。
func _make_inner_root(
	p_entry_ids: Array[StringName],
	p_with_child: bool = false,
) -> Control:
	var inner_root: Control = Control.new()
	inner_root.name = "InnerMenu"
	inner_root.custom_minimum_size = Vector2(480.0, 180.0)
	var controller: MenuController = MenuController.new()
	controller.name = "InnerController"
	controller.auto_setup = false
	inner_root.add_child(controller)
	var inner_router: MenuInputRouter = MenuInputRouter.new()
	inner_router.name = "InnerRouter"
	inner_router.move_left_key = KEY_LEFT
	inner_router.move_right_key = KEY_RIGHT
	inner_router.move_up_key = KEY_UP
	inner_router.move_down_key = KEY_DOWN
	inner_router.confirm_key = KEY_ENTER
	inner_router.cancel_key = KEY_ESCAPE
	controller.add_child(inner_router)
	controller.router = inner_router
	controller.initial_page_id = &"inner_root"
	var container: VBoxContainer = VBoxContainer.new()
	container.name = "InnerViewContainer"
	var presenter: MenuPresenter = MenuPresenter.new()
	presenter.name = "InnerPresenter"
	presenter.view_container = container
	presenter.add_child(container)
	controller.add_child(presenter)
	controller.presenter = presenter
	var page: MenuPage = MenuPage.new()
	page.name = "InnerPage"
	page.page_id = &"inner_root"
	var linear: LinearNavigationPolicy = LinearNavigationPolicy.new()
	linear.layout_axis = LinearNavigationPolicy.LayoutAxis.VERTICAL
	linear.wrap_navigation = false
	page.navigation_policy = linear
	for id: StringName in p_entry_ids:
		var entry: MenuEntry = MenuEntry.new()
		entry.name = String(id)
		entry.entry_id = id
		entry.label = String(id)
		page.add_child(entry)
	controller.add_child(page)
	if p_with_child:
		var child_page: MenuPage = MenuPage.new()
		child_page.name = "ChildPage"
		child_page.page_id = &"inner_child"
		child_page.navigation_policy = LinearNavigationPolicy.new()
		var child_entry: MenuEntry = MenuEntry.new()
		child_entry.name = "ChildEntry"
		child_entry.entry_id = &"child_ok"
		child_entry.label = "child_ok"
		child_page.add_child(child_entry)
		controller.add_child(child_page)
	return inner_root


## 把内层根节点打包成可实例化的场景并保留原节点作为来源。
func _make_inner_scene(
	p_entry_ids: Array[StringName],
	p_with_child: bool = false,
) -> PackedScene:
	var root: Control = _make_inner_root(p_entry_ids, p_with_child)
	_own_subtree(root, root)
	var packed: PackedScene = PackedScene.new()
	expect_eq(packed.pack(root), OK, "内层夹具应能打包成 PackedScene")
	root.free()
	return packed


## 为旧版聚焦即展开的回归夹具显式开启 ON_FOCUS，[br]
## 避免默认确认后进入的新规则混淆原有输入转发、外观与返回边界断言。
func _focus_activated_config(p_scene: PackedScene) -> MenuEmbeddedConfig:
	var config: MenuEmbeddedConfig = MenuEmbeddedConfig.new()
	config.scene = p_scene
	config.override_activation_mode = true
	config.activation_mode = MenuEmbeddedConfig.ActivationMode.ON_FOCUS
	return config


## 创建带一个内嵌条目和一个普通条目的真实外层菜单夹具。
func _mount_outer(
	p_options: Dictionary[StringName, Variant] = {},
) -> Dictionary[StringName, Variant]:
	var fixture: Dictionary[StringName, Variant] = {}
	var root: Control = Control.new()
	root.size = Vector2(1200.0, 800.0)
	var controller: MenuController = MenuController.new()
	controller.auto_setup = false
	root.add_child(controller)
	var container: VBoxContainer = VBoxContainer.new()
	var presenter: MenuPresenter = MenuPresenter.new()
	presenter.view_container = container
	presenter.add_child(container)
	controller.add_child(presenter)
	var router: MenuInputRouter = MenuInputRouter.new()
	router.move_left_key = KEY_LEFT
	router.move_right_key = KEY_RIGHT
	router.move_up_key = KEY_UP
	router.move_down_key = KEY_DOWN
	router.confirm_key = KEY_ENTER
	router.cancel_key = KEY_ESCAPE
	controller.add_child(router)
	var page: MenuPage = MenuPage.new()
	page.page_id = &"outer_page"
	var linear: LinearNavigationPolicy = LinearNavigationPolicy.new()
	linear.layout_axis = LinearNavigationPolicy.LayoutAxis.VERTICAL
	linear.wrap_navigation = false
	if p_options.has(&"can_focus_disabled"):
		linear.can_focus_disabled = bool(p_options[&"can_focus_disabled"])
	page.navigation_policy = linear
	if p_options.has(&"page_config"):
		page.embedded_config = p_options[&"page_config"] as MenuEmbeddedConfig
	var embedded_entry: MenuEntry = MenuEntry.new()
	embedded_entry.entry_id = &"embedded"
	embedded_entry.label = "内嵌菜单"
	if p_options.has(&"entry_config"):
		embedded_entry.embedded_config = p_options[&"entry_config"] as MenuEmbeddedConfig
	if p_options.has(&"source"):
		embedded_entry.embedded_source = p_options[&"source"] as Control
	if p_options.has(&"enabled"):
		embedded_entry.is_enabled = bool(p_options[&"enabled"])
	page.add_child(embedded_entry)
	if p_options.get(&"second", true):
		var sibling_entry: MenuEntry = MenuEntry.new()
		sibling_entry.entry_id = &"other"
		sibling_entry.label = "其他选项"
		page.add_child(sibling_entry)
	controller.add_child(page)
	controller.presenter = presenter
	controller.router = router
	controller.initial_page_id = page.page_id
	fixture[&"root"] = root
	fixture[&"controller"] = controller
	fixture[&"presenter"] = presenter
	fixture[&"router"] = router
	fixture[&"page"] = page
	fixture[&"container"] = container
	(Engine.get_main_loop() as SceneTree).root.add_child(root)
	expect_true(controller.setup(), "外层嵌入式夹具应完成装配")
	await _settle()
	fixture[&"session"] = controller.stack.get_active_session()
	return fixture


## 等待布局、视图创建及延迟释放完成。
func _settle() -> void:
	for _index: int in range(5):
		await (Engine.get_main_loop() as SceneTree).process_frame


## 经外层真实路由器发送一次按下事件。
func _press(p_fixture: Dictionary[StringName, Variant], p_key: Key) -> void:
	var router: MenuInputRouter = p_fixture[&"router"] as MenuInputRouter
	var event: InputEventKey = InputEventKey.new()
	event.keycode = p_key
	event.pressed = true
	expect_true(router.route_event(event), "外层路由器应接收按键 %s" % p_key)


## 读取外层夹具中当前内嵌视图。
func _embedded_view(p_fixture: Dictionary[StringName, Variant]) -> MenuEntryViewEmbedded:
	var presenter: MenuPresenter = p_fixture[&"presenter"] as MenuPresenter
	return presenter.get_view(&"embedded") as MenuEntryViewEmbedded


## 读取外层当前焦点，没有活动会话时返回空标识。
func _outer_focus(p_fixture: Dictionary[StringName, Variant]) -> StringName:
	var session: MenuSession = p_fixture[&"session"] as MenuSession
	if session == null or session.state == null:
		return &""
	return session.state.focus_id


## 读取内层会话，内层尚未创建时返回 null。
func _inner_session(p_view: MenuEntryViewEmbedded) -> MenuSession:
	var controller: MenuController = p_view.get_inner_controller()
	if controller == null or controller.stack == null:
		return null
	return controller.stack.get_active_session()


## 释放外层夹具及其运行期间的夹具资源。
func _free(p_fixture: Dictionary[StringName, Variant]) -> void:
	var presenter: MenuPresenter = p_fixture[&"presenter"] as MenuPresenter
	var root: Control = p_fixture[&"root"] as Control
	presenter.unbind()
	root.free()


## 内层根页动作：压入子页而不结束嵌入。
func _open_child_action(_p_context: MenuContext, _p_entry: MenuEntryState) -> MenuResult:
	return MenuResult.push(&"inner_child")


## 内层子页动作：只弹出子页并携带测试值。
func _child_return_action(_p_context: MenuContext, _p_entry: MenuEntryState) -> MenuResult:
	return MenuResult.pop(&"inner_result")


## 内层根页动作：正常返回并携带结构化数据。
func _root_return_action(_p_context: MenuContext, _p_entry: MenuEntryState) -> MenuResult:
	return MenuResult.pop({&"saved": true})


## 默认必须先确认当前槽位才进入内层，待机聚焦不创建实例也不劫持外层导航。
func test_embedded_confirmation_is_required_by_default() -> void:
	var packed: PackedScene = _make_inner_scene([&"inner_a", &"inner_b"])
	var config: MenuEmbeddedConfig = MenuEmbeddedConfig.new()
	config.scene = packed
	expect_eq(
		config.activation_mode, MenuEmbeddedConfig.ActivationMode.ON_CONFIRM,
		"新的内嵌配置默认选择确认后进入"
	)
	expect_false(config.override_activation_mode, "默认值不冒充显式覆盖上层配置")
	var fixture: Dictionary[StringName, Variant] = await _mount_outer({&"entry_config": config})
	var view: MenuEntryViewEmbedded = _embedded_view(fixture)
	var router: MenuInputRouter = fixture[&"router"] as MenuInputRouter
	expect_true(view.is_focused(), "外层初始焦点位于存档槽位")
	expect_eq(router._intent_interceptors.size(), 1, "待机时为当前槽位监听确认键")
	expect_false(view.is_embedded_active(), "只聚焦槽位不表示已经进入该子场景")
	expect_null(view.get_inner_controller(), "确认之前不创建内层控制器")
	_press(fixture, KEY_DOWN)
	expect_eq(_outer_focus(fixture), &"other", "待机时方向键仍可切换外层槽位")
	expect_false(view.is_embedded_active(), "离开槽位不触发进入")
	_press(fixture, KEY_UP)
	expect_eq(_outer_focus(fixture), &"embedded", "方向键可重新聚焦该槽位")
	expect_null(view.get_inner_controller(), "重新聚焦仍须等待确认")
	_press(fixture, KEY_ENTER)
	expect_eq(_outer_focus(fixture), &"embedded", "进入键由待机槽位消费，不提交外层")
	expect_true(view.is_embedded_active(), "确认后才激活内层输入")
	var first_controller: MenuController = view.get_inner_controller()
	expect_not_null(first_controller, "确认后创建内层控制器")
	expect_eq(_inner_session(view).state.focus_id, &"inner_a", "进入后焦点落到内层首项")
	await _settle()
	var default_outer_style: StyleBox = view.get_theme_stylebox("panel")
	var first_view: Control = first_controller.presenter.get_view(&"inner_a") as Control
	expect_not_null(first_view, "进入后应生成内层首个菜单项的真实视图")
	var first_overlay: Panel = first_view.get_node_or_null(
		"MenuEmbeddedInnerFocusOverlay"
	) as Panel
	expect_not_null(first_overlay, "无需自定义样式也会在内层焦点上绘制强调层")
	if first_overlay != null:
		expect_ne(
			first_overlay.get_theme_stylebox("panel"), default_outer_style,
			"内置内层强调样式应区别于外层弱高亮"
		)
	_press(fixture, KEY_DOWN)
	expect_eq(_inner_session(view).state.focus_id, &"inner_b", "方向键只移动内层焦点")
	expect_eq(_outer_focus(fixture), &"embedded", "父槽位焦点在子场景操作期间保持固定")
	await _settle()
	expect_null(first_view.get_node_or_null("MenuEmbeddedInnerFocusOverlay"), "旧内层焦点强调层已移除")
	_press(fixture, KEY_UP)
	expect_eq(_inner_session(view).state.focus_id, &"inner_a", "内层可继续向上移动焦点")
	_press(fixture, KEY_ESCAPE)
	await _settle()
	expect_false(view.is_embedded_active(), "内层根页取消后回到待机槽位")
	expect_null(view.get_inner_controller(), "默认每次进入会释放旧内层实例")
	expect_false(is_instance_valid(first_controller), "旧内层控制器确实已释放")
	expect_eq(_outer_focus(fixture), &"embedded", "返回后保留承载槽位的外层焦点")
	expect_ne(view.get_theme_stylebox("panel"), default_outer_style, "返回后不再保留内层活动期的弱槽位样式")
	_press(fixture, KEY_ENTER)
	expect_true(view.is_embedded_active(), "返回后再次确认可重新进入")
	expect_ne(view.get_inner_controller(), first_controller, "重新进入使用新控制器实例")
	expect_eq(_inner_session(view).state.focus_id, &"inner_a", "新实例回到自己的初始焦点")
	_free(fixture)


## 默认模式下激活意图只让已聚焦的内嵌槽位进入，不误触发外层业务提交。
func test_embedded_confirmed_mouse_and_activation_layer_priority() -> void:
	var packed: PackedScene = _make_inner_scene([&"inner_a"])
	var config: MenuEmbeddedConfig = MenuEmbeddedConfig.new()
	config.scene = packed
	var fixture: Dictionary[StringName, Variant] = await _mount_outer({&"entry_config": config})
	var view: MenuEntryViewEmbedded = _embedded_view(fixture)
	var router: MenuInputRouter = fixture[&"router"] as MenuInputRouter
	expect_true(router.route_intent(MenuIntent.activate(&"embedded")), "点击当前槽位的意图应被接受")
	expect_true(view.is_embedded_active(), "点击已聚焦槽位立即进入内层")
	expect_eq(_outer_focus(fixture), &"embedded", "点击不改变已聚焦父槽位")
	_press(fixture, KEY_ESCAPE)
	await _settle()
	expect_false(view.is_embedded_active(), "取消返回后恢复父槽位待机")
	expect_true(
		ResourceLoader.exists("res://addons/menu_box/resources/menu_embedded/default_embedded.tres"),
		"默认内嵌资源应可加载"
	)
	_free(fixture)
	var project: MenuEmbeddedConfig = MenuEmbeddedConfig.new()
	project.override_activation_mode = true
	project.activation_mode = MenuEmbeddedConfig.ActivationMode.ON_FOCUS
	var page: MenuEmbeddedConfig = MenuEmbeddedConfig.new()
	var entry: MenuEmbeddedConfig = MenuEmbeddedConfig.new()
	var layers: Array[MenuEmbeddedConfig] = [project, page, entry]
	expect_eq(
		MenuEmbeddedConfig.resolve_activation_mode(layers),
		MenuEmbeddedConfig.ActivationMode.ON_FOCUS,
		"下层显式选择的聚焦即进入会继承给未覆盖的上层"
	)
	page.override_activation_mode = true
	page.activation_mode = MenuEmbeddedConfig.ActivationMode.ON_CONFIRM
	expect_eq(
		MenuEmbeddedConfig.resolve_activation_mode(layers),
		MenuEmbeddedConfig.ActivationMode.ON_CONFIRM,
		"页面显式选择覆盖项目级进入方式"
	)
	entry.override_activation_mode = true
	entry.activation_mode = MenuEmbeddedConfig.ActivationMode.ON_FOCUS
	expect_eq(
		MenuEmbeddedConfig.resolve_activation_mode(layers),
		MenuEmbeddedConfig.ActivationMode.ON_FOCUS,
		"最具体条目级进入方式优先"
	)


## 只配置内嵌场景就自动采用专用视图，并且方向键只移动内层焦点。
func test_embedded_view_automatic_selection_and_keyboard_forwarding() -> void:
	var packed: PackedScene = _make_inner_scene([&"inner_a", &"inner_b", &"inner_c"] )
	var config: MenuEmbeddedConfig = _focus_activated_config(packed)
	var fixture: Dictionary[StringName, Variant] = await _mount_outer({&"entry_config": config})
	var view: MenuEntryViewEmbedded = _embedded_view(fixture)
	expect_not_null(view, "设置条目内嵌配置后应自动采用 MenuEntryViewEmbedded")
	var inner: MenuSession = _inner_session(view)
	expect_not_null(inner, "外层焦点进入内嵌选项时应创建并装配内层菜单")
	expect_eq(inner.state.focus_id, &"inner_a", "内层初始焦点位于首个条目")
	expect_true(view.is_embedded_active(), "内嵌视图应接管外层输入")
	var router: MenuInputRouter = fixture[&"router"] as MenuInputRouter
	expect_eq(router._intent_interceptors.size(), 1, "外层路由器只安装一个拦截器")
	for expected: StringName in [&"inner_b", &"inner_c"] as Array[StringName]:
		_press(fixture, KEY_DOWN)
		expect_eq(inner.state.focus_id, expected, "外层按下键应递送内层到 %s" % expected)
		expect_eq(_outer_focus(fixture), &"embedded", "内层操作时外层焦点保持不动")
	_press(fixture, KEY_DOWN)
	expect_eq(inner.state.focus_id, &"inner_c", "内层末尾不开启回绕")
	for expected: StringName in [&"inner_b", &"inner_a", &"inner_a"] as Array[StringName]:
		_press(fixture, KEY_UP)
		expect_eq(inner.state.focus_id, expected, "外层按上键应递送内层到 %s" % expected)
	expect_eq(_outer_focus(fixture), &"embedded", "上下操作都不穿透到外层")
	_free(fixture)


## 内层根页面取消只折叠内嵌内容，外层仍保有自己的栈和焦点。
func test_embedded_top_level_cancel_folds_and_restores_outer_focus() -> void:
	var packed: PackedScene = _make_inner_scene([&"inner_a", &"inner_b"] )
	var config: MenuEmbeddedConfig = _focus_activated_config(packed)
	var fixture: Dictionary[StringName, Variant] = await _mount_outer({&"entry_config": config})
	var view: MenuEntryViewEmbedded = _embedded_view(fixture)
	var first_inner: MenuController = view.get_inner_controller()
	var first_instance_id: int = first_inner.get_instance_id() if first_inner != null else 0
	var controller: MenuController = fixture[&"controller"] as MenuController
	var results: Array[Variant] = []
	view.embedded_returned.connect(
		func(p_id: StringName, p_value: Variant, p_cancelled: bool) -> void:
			results.append([p_id, p_value, p_cancelled])
	)
	_press(fixture, KEY_ESCAPE)
	expect_false(view.is_embedded_active(), "根层取消后应退出内层交互")
	expect_null(view.get_inner_controller(), "默认每次进入时重建并释放旧内层控制器")
	expect_null(view.get_embedded_root(), "折叠后旧实例应被移除")
	expect_eq(results.size(), 1, "根层取消只发出一次内层返回")
	expect_eq(results[0], [&"embedded", null, true] as Array, "返回包含外层标识、空值和取消标记")
	expect_eq(_outer_focus(fixture), &"embedded", "根层取消后外层焦点留在该条目不自动弹栈")
	expect_eq(controller.stack.get_depth(), 1, "外层菜单栈深度不受内层返回影响")
	var router: MenuInputRouter = fixture[&"router"] as MenuInputRouter
	expect_true(router._intent_interceptors.is_empty(), "折叠后应移除拦截器")
	_press(fixture, KEY_DOWN)
	expect_eq(_outer_focus(fixture), &"other", "退出内层后方向键重新由外层处理")
	_press(fixture, KEY_UP)
	await _settle()
	expect_eq(_outer_focus(fixture), &"embedded", "返回选项后外层焦点可重新进入")
	expect_ne(first_instance_id, 0, "首次进入应有内层控制器")
	expect_ne(
		view.get_inner_controller().get_instance_id(),
		first_instance_id,
		"开启重建时再次进入采用新实例"
	)
	expect_not_null(view.get_inner_controller(), "再次进入应重新创建内层控制器")
	expect_eq(_inner_session(view).state.focus_id, &"inner_a", "新实例焦点回到内层首页首项")
	_free(fixture)


## 内层子页的 POP 只弹内层一页，内层根页返回才结束整个内嵌交互。
func test_embedded_inner_pop_keeps_embedding_until_root_returns() -> void:
	var packed: PackedScene = _make_inner_scene(
		[&"inner_a", &"inner_b", &"open_child"] , true
	)
	var config: MenuEmbeddedConfig = _focus_activated_config(packed)
	var fixture: Dictionary[StringName, Variant] = await _mount_outer({&"entry_config": config})
	var view: MenuEntryViewEmbedded = _embedded_view(fixture)
	var inner: MenuController = view.get_inner_controller()
	var results: Array[Variant] = []
	view.embedded_returned.connect(
		func(p_id: StringName, p_value: Variant, p_cancelled: bool) -> void:
			results.append([p_id, p_value, p_cancelled])
	)
	expect_true(
		inner.context.register_page_action(
			&"inner_root", &"open_child", _open_child_action
		), "应能注册内层压栈动作"
	)
	expect_true(
		inner.context.register_page_action(
			&"inner_child", &"child_ok", _child_return_action
		), "应能注册内层返回动作"
	)
	var outer: MenuController = fixture[&"controller"] as MenuController
	_press(fixture, KEY_DOWN)
	_press(fixture, KEY_DOWN)
	expect_eq(_inner_session(view).state.focus_id, &"open_child", "压栈动作应可被键盘聚焦")
	_press(fixture, KEY_ENTER)
	expect_eq(inner.stack.get_depth(), 2, "确认压栈动作后内层应有子页")
	expect_eq(inner.stack.get_active_session().state.page_id, &"inner_child", "当前显示内层子页")
	expect_true(view.is_embedded_active(), "内层子页仍由同一内嵌视图承载")
	expect_eq(results.size(), 0, "压栈不触发内嵌返回")
	_press(fixture, KEY_ENTER)
	expect_eq(inner.stack.get_depth(), 1, "子页 POP 只回退内层一层")
	expect_eq(inner.stack.get_active_session().state.page_id, &"inner_root", "回退后是内层根页")
	expect_true(view.is_embedded_active(), "子页返回不应折叠仍停留的根页")
	expect_same(view.get_inner_controller(), inner, "子页返回仍复用同一内层控制器")
	expect_eq(results.size(), 0, "子页返回不冒泡成内嵌返回信号")
	expect_eq(outer.stack.get_depth(), 1, "内层子页操作不影响外层栈深度")
	_press(fixture, KEY_ESCAPE)
	expect_eq(results.size(), 1, "随后内层根取消才结束嵌入")
	expect_eq(results[0], [&"embedded", null, true] as Array, "根取消携带取消标记返回")
	expect_eq(outer.stack.get_depth(), 1, "结束嵌入不会自动弹出外层页面")
	_free(fixture)


## 内层根正常 POP 可携带返回数据结束嵌入，且不额外弹出外层页面。
func test_embedded_root_normal_return_emits_value_once() -> void:
	var packed: PackedScene = _make_inner_scene([&"finish"] )
	var config: MenuEmbeddedConfig = _focus_activated_config(packed)
	var fixture: Dictionary[StringName, Variant] = await _mount_outer({&"entry_config": config})
	var view: MenuEntryViewEmbedded = _embedded_view(fixture)
	var inner: MenuController = view.get_inner_controller()
	var results: Array[Variant] = []
	view.embedded_returned.connect(
		func(p_id: StringName, p_value: Variant, p_cancelled: bool) -> void:
			results.append([p_id, p_value, p_cancelled])
	)
	expect_true(
		inner.context.register_page_action(
			&"inner_root", &"finish", _root_return_action
		), "应能注册内层根正常返回动作"
	)
	_press(fixture, KEY_ENTER)
	expect_eq(results.size(), 1, "根正常返回应发出一次内层返回")
	expect_eq(results[0][0], &"embedded", "正常返回携带外层条目标识")
	expect_eq(results[0][1], {&"saved": true}, "正常返回原样传递携带值")
	expect_eq(results[0][2], false, "正常返回不是取消")
	expect_false(view.is_embedded_active(), "根正常返回后折叠内层")
	expect_eq(_outer_focus(fixture), &"embedded", "外层焦点保留在承载项")
	var outer: MenuController = fixture[&"controller"] as MenuController
	expect_eq(outer.stack.get_depth(), 1, "根 POP 不额外弹出外层页面")
	_free(fixture)


## pause_outer 关闭时不拦截外层方向键，但外层仍可访问内层控制器。
func test_embedded_pause_outer_disabled_does_not_lock_outer_navigation() -> void:
	var packed: PackedScene = _make_inner_scene([&"inner_a", &"inner_b"] )
	var config: MenuEmbeddedConfig = _focus_activated_config(packed)
	config.override_pause_outer = true
	config.pause_outer = false
	var fixture: Dictionary[StringName, Variant] = await _mount_outer({&"entry_config": config})
	var view: MenuEntryViewEmbedded = _embedded_view(fixture)
	expect_true(view.is_embedded_active(), "聚焦后仍创建可访问的内层菜单")
	var router: MenuInputRouter = fixture[&"router"] as MenuInputRouter
	expect_eq(router._intent_interceptors.size(), 0, "关闭外层暂停时不注册键盘拦截器")
	_press(fixture, KEY_DOWN)
	expect_eq(_outer_focus(fixture), &"other", "方向键直接移动外层焦点")
	expect_false(view.is_embedded_active(), "焦点离开后内层退出交互")
	expect_null(view.get_inner_controller(), "开启重建时离开即释放旧内层实例")
	_free(fixture)


## 禁用条目不得创建或接管内层键盘，允许聚焦禁用条目时仍可继续移动外层。
func test_embedded_disabled_entry_never_activates_or_consumes_input() -> void:
	var packed: PackedScene = _make_inner_scene([&"inner_a", &"inner_b"] )
	var config: MenuEmbeddedConfig = _focus_activated_config(packed)
	var fixture: Dictionary[StringName, Variant] = await _mount_outer({
		&"entry_config": config, &"enabled": false, &"can_focus_disabled": true,
	})
	var view: MenuEntryViewEmbedded = _embedded_view(fixture)
	expect_not_null(view, "禁用条目仍保留内嵌视图")
	expect_eq(_outer_focus(fixture), &"embedded", "夹具允许焦点落在禁用条目")
	expect_false(view.is_embedded_active(), "禁用内嵌选项不得激活")
	expect_null(view.get_inner_controller(), "禁用内嵌选项不创建内层控制器")
	var router: MenuInputRouter = fixture[&"router"] as MenuInputRouter
	expect_eq(router._intent_interceptors.size(), 0, "禁用内嵌选项不拦截路由")
	_press(fixture, KEY_DOWN)
	expect_eq(_outer_focus(fixture), &"other", "禁用内嵌选项上方向键仍能离开")
	_free(fixture)


## 外层变暗自最近的显式配置继承，不带脏同层其它条目，折叠和切换后恢复。
func test_embedded_dim_inherits_and_changes_with_nested_return() -> void:
	var packed: PackedScene = _make_inner_scene([&"inner_a"] )
	var page_config: MenuEmbeddedConfig = MenuEmbeddedConfig.new()
	page_config.dim_outer = 0.3
	var entry_config: MenuEmbeddedConfig = _focus_activated_config(packed)
	entry_config.dim_outer = 0.6
	var fixture: Dictionary[StringName, Variant] = await _mount_outer({
		&"page_config": page_config, &"entry_config": entry_config,
	})
	var view: MenuEntryViewEmbedded = _embedded_view(fixture)
	expect_not_null(view, "条目显式配置应覆盖页面并启用内嵌视图")
	expect_eq(view._build_layers().size(), 3, "配置层依次包含项目默认、页面和条目")
	expect_true(is_equal_approx(view._effective_dim_outer, 0.6), "条目 0.6 优先于页面 0.3")
	var presenter: MenuPresenter = fixture[&"presenter"] as MenuPresenter
	var sibling: Control = presenter.get_view(&"other") as Control
	expect_not_null(sibling, "另一普通条目应有可见视图")
	expect_true(is_equal_approx(sibling.modulate.a, 0.4), "外层兄弟条目按 0.6 变暗")
	expect_true(is_equal_approx(view.modulate.a, 1.0), "内嵌选项自身不变暗")
	# 真实展示器会在每次视图同步时重新施加变暗，不能只验证首次挂载。
	_press(fixture, KEY_ESCAPE)
	expect_true(is_equal_approx(sibling.modulate.a, 1.0), "内层返回后恢复外层亮度")
	_free(fixture)


## 缺少条目变暗覆盖时回退页面值，三层都没有正值时完全不改外层亮度。
func test_embedded_dim_falls_back_to_page_and_defaults_to_transparent_effect() -> void:
	var packed: PackedScene = _make_inner_scene([&"inner_a"] )
	var page_config: MenuEmbeddedConfig = MenuEmbeddedConfig.new()
	page_config.dim_outer = 0.3
	var entry_config: MenuEmbeddedConfig = _focus_activated_config(packed)
	var fixture: Dictionary[StringName, Variant] = await _mount_outer({
		&"page_config": page_config, &"entry_config": entry_config,
	})
	var view: MenuEntryViewEmbedded = _embedded_view(fixture)
	expect_true(is_equal_approx(view._effective_dim_outer, 0.3), "条目负值继承页面 0.3")
	var sibling: Control = (fixture[&"presenter"] as MenuPresenter).get_view(&"other") as Control
	expect_true(is_equal_approx(sibling.modulate.a, 0.7), "页面 0.3 应用于外层兄弟")
	_free(fixture)
	var default_config: MenuEmbeddedConfig = _focus_activated_config(packed)
	fixture = await _mount_outer({&"entry_config": default_config})
	view = _embedded_view(fixture)
	expect_true(is_zero_approx(view._effective_dim_outer), "默认变暗浓度为 0")
	sibling = (fixture[&"presenter"] as MenuPresenter).get_view(&"other") as Control
	expect_true(is_equal_approx(sibling.modulate.a, 1.0), "默认不改变外层条目透明度")
	_free(fixture)


## 三层覆盖按条目、页面、项目的优先级解析，未显式覆盖的层不遮住上层。
func test_embedded_layered_toggle_resolution_uses_most_specific_override() -> void:
	var project: MenuEmbeddedConfig = MenuEmbeddedConfig.new()
	project.override_pause_outer = true
	project.pause_outer = false
	project.override_highlight_whole_option = true
	project.highlight_whole_option = false
	var page: MenuEmbeddedConfig = MenuEmbeddedConfig.new()
	page.override_pause_outer = true
	page.pause_outer = true
	page.override_highlight_whole_option = true
	page.highlight_whole_option = true
	var entry: MenuEmbeddedConfig = MenuEmbeddedConfig.new()
	entry.override_highlight_whole_option = true
	entry.highlight_whole_option = false
	var layers: Array[MenuEmbeddedConfig] = [project, page, entry]
	expect_true(
		MenuEmbeddedConfig.is_toggle_enabled(
			layers, &"override_pause_outer", &"pause_outer", true
		), "页面覆盖项目暂停规则，条目未覆盖时沿用页面的 true"
	)
	expect_false(
		MenuEmbeddedConfig.is_toggle_enabled(
			layers, &"override_highlight_whole_option", &"highlight_whole_option", true
		), "条目最具体的整项高亮覆盖优先"
	)
	expect_eq(
		MenuEmbeddedConfig.resolve_property(layers, &"dim_outer", -1.0),
		-1.0, "未设置覆盖的数值字段不会意外遮住上层"
	)


## 指定场景内目标叠加原尺寸高亮层，保存控件来源时复制独立实例。
func test_embedded_target_overlay_and_source_instance_copy() -> void:
	var source: Control = _make_inner_root([&"inner_a"] )
	var target: Button = Button.new()
	target.name = "TargetButton"
	target.custom_minimum_size = Vector2(128.0, 48.0)
	target.text = "按钮"
	# 目标放在根上，路径相对于复制的根，不随来源节点一起进入场景树。
	source.add_child(target)
	var config: MenuEmbeddedConfig = MenuEmbeddedConfig.new()
	config.override_activation_mode = true
	config.activation_mode = MenuEmbeddedConfig.ActivationMode.ON_FOCUS
	config.focus_target_path = NodePath("TargetButton")
	var custom_style: StyleBoxFlat = StyleBoxFlat.new()
	custom_style.bg_color = Color(0.2, 0.4, 0.8, 0.2)
	config.focus_style = custom_style
	config.override_use_skin_highlight = true
	config.use_skin_highlight = false
	config.override_recreate_on_enter = true
	config.recreate_on_enter = false
	var fixture: Dictionary[StringName, Variant] = await _mount_outer(
		{&"entry_config": config, &"source": source}
	)
	var view: MenuEntryViewEmbedded = _embedded_view(fixture)
	expect_not_null(view, "仅有条目来源节点且配置非空时也应自动启用内嵌视图")
	var embedded_root: Control = view.get_embedded_root()
	expect_not_null(embedded_root, "应复制来源节点作为独立内层实例")
	expect_ne(embedded_root, source, "实际内嵌根不能直接挂载来源原件")
	expect_eq(source.get_parent(), null, "来源节点不被移出所属场景")
	var copy_target: Button = embedded_root.get_node_or_null("TargetButton") as Button
	expect_not_null(copy_target, "复制的内层实例应含目标控件")
	var overlay: Panel = copy_target.get_node_or_null("MenuEmbeddedFocusOverlay") as Panel
	expect_not_null(overlay, "聚焦时在指定目标安装独立高亮层")
	expect_same(overlay.get_theme_stylebox("panel"), custom_style, "目标高亮层采用自定义样式")
	expect_true(is_equal_approx(overlay.size.x, copy_target.size.x), "高亮层跟随目标宽度")
	expect_false(view.has_theme_stylebox_override("panel"), "指定目标高亮时不重复绘制外层面板")
	view.set_focused(false)
	await _settle()
	expect_null(copy_target.get_node_or_null("MenuEmbeddedFocusOverlay"), "取消焦点后移除目标高亮层")
	expect_false(source.has_node("TargetButton/MenuEmbeddedFocusOverlay"), "高亮层不会写入来源原件")
	_free(fixture)
	source.free()


## 自定义视图工厂不受自动内嵌视图选择影响，仍可主动创建内嵌视图。
func test_embedded_explicit_entry_view_scene_keeps_priority() -> void:
	var packed: PackedScene = _make_inner_scene([&"inner_a"] )
	var config: MenuEmbeddedConfig = _focus_activated_config(packed)
	config.recreate_on_enter = false
	config.override_recreate_on_enter = true
	var fixture: Dictionary[StringName, Variant] = await _mount_outer({&"entry_config": config})
	var view: MenuEntryViewEmbedded = _embedded_view(fixture)
	_press(fixture, KEY_ESCAPE)
	expect_not_null(view.get_inner_controller(), "关闭重建后折叠保留内层实例和状态")
	_press(fixture, KEY_DOWN)
	_press(fixture, KEY_UP)
	expect_not_null(view.get_inner_controller(), "再次聚焦仍沿用保留的内层实例")
	_free(fixture)


## 没有 MenuController 的内嵌界面保持可交互，不得吞掉外层菜单的方向键。
func test_embedded_scene_without_controller_does_not_capture_outer_input() -> void:
	var source: Control = Control.new()
	source.custom_minimum_size = Vector2(320.0, 96.0)
	var button: Button = Button.new()
	button.name = "StandaloneButton"
	button.text = "独立按钮"
	source.add_child(button)
	_own_subtree(source, source)
	var packed: PackedScene = PackedScene.new()
	expect_eq(packed.pack(source), OK, "无控制器的内嵌界面应能打包")
	source.free()
	var config: MenuEmbeddedConfig = _focus_activated_config(packed)
	var fixture: Dictionary[StringName, Variant] = await _mount_outer({&"entry_config": config})
	var view: MenuEntryViewEmbedded = _embedded_view(fixture)
	expect_not_null(view.get_embedded_root(), "无控制器的场景仍应实例化为内嵌内容")
	expect_not_null(
		view.get_embedded_root().get_node_or_null("StandaloneButton"),
		"普通控件应原样保留在内嵌界面中"
	)
	expect_null(view.get_inner_controller(), "场景未提供控制器时不伪造内层菜单")
	expect_false(view.is_embedded_active(), "没有内层路由器的界面不进入按键接管状态")
	var router: MenuInputRouter = fixture[&"router"] as MenuInputRouter
	expect_true(router._intent_interceptors.is_empty(), "没有内层路由器时不注册拦截器")
	_press(fixture, KEY_DOWN)
	expect_eq(_outer_focus(fixture), &"other", "方向键应越过普通内嵌界面移动到外层条目")
	_free(fixture)


## 禁用外观在运行中生效，保留的内层实例恢复可用时清除变色并结束暂停。
func test_embedded_runtime_disable_restores_visuals_and_retained_router() -> void:
	var packed: PackedScene = _make_inner_scene([&"inner_a", &"inner_b"] )
	var config: MenuEmbeddedConfig = _focus_activated_config(packed)
	config.override_recreate_on_enter = true
	config.recreate_on_enter = false
	config.override_disabled_appearance = true
	config.disabled_appearance = true
	config.override_disabled_modulate = true
	config.disabled_modulate = Color(1.0, 1.0, 1.0, 0.25)
	var fixture: Dictionary[StringName, Variant] = await _mount_outer({&"entry_config": config})
	var view: MenuEntryViewEmbedded = _embedded_view(fixture)
	var embedded_root: Control = view.get_embedded_root()
	var inner_router: MenuInputRouter = view.get_inner_controller().router
	var session: MenuSession = fixture[&"session"] as MenuSession
	expect_true(session.set_entry_enabled(&"embedded", false), "运行时可禁用内嵌条目")
	await _settle()
	expect_same(view.get_embedded_root(), embedded_root, "关闭重建后禁用仍保留原内层实例")
	expect_false(view.is_embedded_active(), "禁用后退出内层交互")
	expect_false(inner_router.enabled, "禁用后保留的内层路由器不得继续接收输入")
	expect_true(is_equal_approx(embedded_root.modulate.a, 0.25), "禁用外观应用于保留的内层根节点")
	_press(fixture, KEY_DOWN)
	expect_eq(_outer_focus(fixture), &"other", "禁用后方向键交还外层")
	expect_true(session.set_entry_enabled(&"embedded", true), "运行时可重新启用内嵌条目")
	expect_true(session.set_focus(&"embedded"), "重新启用后外层可再次聚焦内嵌条目")
	await _settle()
	expect_true(view.is_embedded_active(), "重新聚焦后恢复内层交互")
	expect_true(inner_router.enabled, "重新启用后恢复内层路由器")
	expect_true(is_equal_approx(embedded_root.modulate.a, 1.0), "重新启用后恢复内层根节点原始颜色")
	expect_same(view.get_inner_controller().router, inner_router, "重新启用沿用保留的内层路由器")
	_press(fixture, KEY_ESCAPE)
	expect_false(view.is_embedded_active(), "根层取消仍可结束保留实例的嵌入")
	expect_not_null(view.get_inner_controller(), "取消不会释放关闭重建的内层控制器")
	expect_false(inner_router.enabled, "退出后保留的内层路由器停止接收输入")
	_press(fixture, KEY_DOWN)
	expect_eq(_outer_focus(fixture), &"other", "退出后外层方向键不应被保留实例占用")
	_free(fixture)


## 分层高亮把外层槽位与内层真实焦点分开绘制，焦点移动只转移内层强调层。
func test_embedded_layered_highlight_follows_inner_focus_and_restores_outer() -> void:
	var packed: PackedScene = _make_inner_scene([&"inner_a", &"inner_b"])
	var outer_style: StyleBoxFlat = StyleBoxFlat.new()
	outer_style.bg_color = Color(0.15, 0.25, 0.45, 0.35)
	outer_style.border_color = Color(0.35, 0.55, 0.85, 0.8)
	outer_style.set_border_width_all(1)
	var inner_style: StyleBoxFlat = StyleBoxFlat.new()
	inner_style.bg_color = Color(0.95, 0.95, 0.98, 0.12)
	inner_style.border_color = Color.WHITE
	inner_style.set_border_width_all(3)
	var config: MenuEmbeddedConfig = _focus_activated_config(packed)
	config.active_outer_style = outer_style
	config.inner_focus_style = inner_style
	var fixture: Dictionary[StringName, Variant] = await _mount_outer({&"entry_config": config})
	var view: MenuEntryViewEmbedded = _embedded_view(fixture)
	var inner_controller: MenuController = view.get_inner_controller()
	expect_not_null(inner_controller, "分层高亮不改动内层菜单的自动装配")
	if inner_controller == null:
		_free(fixture)
		return
	var presenter: MenuPresenter = inner_controller.presenter
	var first_view: Control = presenter.get_view(&"inner_a") as Control
	var second_view: Control = presenter.get_view(&"inner_b") as Control
	expect_not_null(first_view, "内层焦点条目应有可叠加强调层的真实视图")
	expect_not_null(second_view, "内层第二个条目应有独立真实视图")
	if first_view == null or second_view == null:
		_free(fixture)
		return
	expect_true(view.has_theme_stylebox_override("panel"), "内层激活时外层槽位保留弱选中面板")
	expect_same(
		view.get_theme_stylebox("panel"), outer_style,
		"外层槽位使用 active_outer_style 而不是整槽的 focus_style"
	)
	var first_overlay: Panel = first_view.get_node_or_null(
		"MenuEmbeddedInnerFocusOverlay"
	) as Panel
	expect_not_null(first_overlay, "内层当前焦点控件自动获得独立强调层")
	if first_overlay != null:
		expect_same(first_overlay.get_theme_stylebox("panel"), inner_style, "内层强调层采用 inner_focus_style")
		expect_eq(first_overlay.mouse_filter, Control.MOUSE_FILTER_IGNORE, "强调层不得挡住内层控件鼠标事件")
		expect_eq(first_overlay.focus_mode, Control.FOCUS_NONE, "强调层不得参与键盘焦点竞争")
		expect_eq(first_overlay.size, first_view.size, "强调层覆盖真实焦点视图的完整矩形")
		expect_eq(first_overlay.global_position, first_view.global_position, "强调层位置贴合真实焦点视图")
		# 模拟首次排版前取得的旧坐标，后续控件仅随父容器移动而没有触发尺寸变化。
		first_overlay.global_position = first_view.global_position - Vector2(80.0, 120.0)
		await (Engine.get_main_loop() as SceneTree).process_frame
		expect_eq(
			first_overlay.global_position, first_view.global_position,
			"强调层每帧跟随目标，首次排版或父级移动后不会滞留旧坐标"
		)
		expect_eq(first_overlay.size, first_view.size, "逐帧跟随不改变强调层的目标尺寸")
	expect_null(second_view.get_node_or_null("MenuEmbeddedInnerFocusOverlay"), "非当前焦点没有动态强调层")
	_press(fixture, KEY_DOWN)
	await _settle()
	expect_eq(_inner_session(view).state.focus_id, &"inner_b", "真实外层方向键把内层焦点移到下一项")
	expect_eq(_outer_focus(fixture), &"embedded", "内层接管方向键期间外层焦点不移动")
	expect_null(
		first_view.get_node_or_null("MenuEmbeddedInnerFocusOverlay"),
		"内层焦点离开后旧强调层被清除"
	)
	var second_overlay: Panel = second_view.get_node_or_null(
		"MenuEmbeddedInnerFocusOverlay"
	) as Panel
	expect_not_null(second_overlay, "强调层随内层真实焦点转移到第二个控件")
	if second_overlay != null:
		expect_same(second_overlay.get_theme_stylebox("panel"), inner_style, "转移后的强调层保持配置样式")
	expect_same(view.get_theme_stylebox("panel"), outer_style, "内层移动时外层槽位继续保持弱高亮")
	_press(fixture, KEY_DOWN)
	await _settle()
	expect_eq(_inner_session(view).state.focus_id, &"inner_b", "内层末项再向下时不越出到外层菜单")
	expect_eq(_outer_focus(fixture), &"embedded", "内层末项边界仍保持槽位选择")
	_press(fixture, KEY_ESCAPE)
	await _settle()
	expect_false(view.is_embedded_active(), "内层根页取消后结束分层交互")
	expect_false(is_instance_valid(second_view), "收起内嵌菜单时释放被重建的内层视图及其强调层")
	expect_ne(
		view.get_theme_stylebox("panel"), outer_style,
		"折叠回外层后恢复普通条目的高亮，不再保留内层交互期的弱选中面板"
	)
	expect_eq(_outer_focus(fixture), &"embedded", "返回时保留外层承载选项的焦点")
	_free(fixture)


## 动态高亮样式按条目、页面、项目默认值继承最近的非空对象。
func test_embedded_highlight_styles_inherit_nearest_non_null_layer() -> void:
	var packed: PackedScene = _make_inner_scene([&"inner_a"])
	var page_outer: StyleBoxFlat = StyleBoxFlat.new()
	var page_inner: StyleBoxFlat = StyleBoxFlat.new()
	var entry_outer: StyleBoxFlat = StyleBoxFlat.new()
	var page_config: MenuEmbeddedConfig = MenuEmbeddedConfig.new()
	page_config.active_outer_style = page_outer
	page_config.inner_focus_style = page_inner
	var entry_config: MenuEmbeddedConfig = _focus_activated_config(packed)
	var fixture: Dictionary[StringName, Variant] = await _mount_outer({
		&"page_config": page_config, &"entry_config": entry_config,
	})
	var view: MenuEntryViewEmbedded = _embedded_view(fixture)
	expect_same(view._effective_active_outer_style, page_outer, "条目留空时继承页面的外层弱高亮")
	expect_same(view._effective_inner_focus_style, page_inner, "条目留空时继承页面的内层强调样式")
	_free(fixture)
	entry_config.active_outer_style = entry_outer
	fixture = await _mount_outer({
		&"page_config": page_config, &"entry_config": entry_config,
	})
	view = _embedded_view(fixture)
	expect_same(view._effective_active_outer_style, entry_outer, "条目提供的非空样式覆盖页面")
	expect_same(view._effective_inner_focus_style, page_inner, "条目未提供的内层样式仍单独继承页面")
	expect_true(is_equal_approx(view._effective_dim_outer, 0.0), "新增分层高亮不改变默认外层变暗浓度")
	_free(fixture)
