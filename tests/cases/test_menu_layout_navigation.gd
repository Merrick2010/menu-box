extends MenuTestCase


##
## 自动布局方向导航测试。[br]
## 覆盖四种方向规则、越界开关、禁用与隐藏条目，以及真实容器的矩形同步。
##


## 用给定标识和展示矩形构造状态，条目的默认位置顺序沿用数组顺序。
func _make_rect_state(
	p_ids: Array[StringName],
	p_rects: Array[Rect2],
) -> MenuState:
	var entries: Array[MenuEntryState] = []
	for index: int in p_ids.size():
		var entry: MenuEntryState = MenuEntryState.new(p_ids[index])
		entry.view_rect = p_rects[index]
		entries.append(entry)
	return MenuState.new(&"layout_page", entries)


## 查询策略从指定条目出发得到的候选标识，无候选时返回空标识。
func _candidate_id(
	p_policy: NavigationPolicy,
	p_state: MenuState,
	p_from_id: StringName,
	p_direction: Vector2i,
) -> StringName:
	var from_entry: MenuEntryState = p_state.find_entry(p_from_id)
	var candidate: MenuEntryState = p_policy.find_candidate(p_state, from_entry, p_direction)
	if candidate == null:
		return &""
	return candidate.id


## 断言策略在给定起点和方向下应返回指定的候选标识。
func _expect_candidate(
	p_policy: NavigationPolicy,
	p_state: MenuState,
	p_from_id: StringName,
	p_direction: Vector2i,
	p_expected_id: StringName,
) -> void:
	var message: String = "从 %s 沿 %s 应得到 %s" % [
		p_from_id,
		p_direction,
		p_expected_id if p_expected_id != &"" else &"无候选",
	]
	expect_eq(_candidate_id(p_policy, p_state, p_from_id, p_direction), p_expected_id, message)


## 构造两行三列且留有行间隙的展示矩形测试状态。
func _make_grid_state() -> MenuState:
	return _make_rect_state(
		[&"a", &"b", &"c", &"d", &"e", &"f"],
		[
			Rect2(0, 0, 100, 40),
			Rect2(100, 0, 100, 40),
			Rect2(200, 0, 100, 40),
			Rect2(0, 50, 100, 40),
			Rect2(100, 50, 100, 40),
			Rect2(200, 50, 100, 40),
		],
	)


## 创建指定越界开关的自动布局策略。
func _make_grid_policy(p_wrap: bool) -> LayoutNavigationPolicy:
	var policy: LayoutNavigationPolicy = LayoutNavigationPolicy.new()
	policy.wrap_navigation = p_wrap
	return policy


## 把指定标识的条目设为禁用。
func _set_disabled(p_state: MenuState, p_ids: Array[StringName]) -> void:
	for entry_id: StringName in p_ids:
		p_state.find_entry(entry_id).is_enabled = false


## 把真实展示器、指定布局容器和菜单页装配到场景树，返回待清理的夹具。
func _mount_menu_fixture(
	p_container: Container,
	p_ids: Array[StringName],
	p_disabled: Array[StringName] = [],
	p_policy: NavigationPolicy = null,
) -> Dictionary[StringName, Variant]:
	var root: Control = Control.new()
	root.name = &"LayoutNavigationFixture"
	var controller: MenuController = MenuController.new()
	controller.name = &"Controller"
	controller.auto_setup = false
	root.add_child(controller)
	var presenter: MenuPresenter = MenuPresenter.new()
	presenter.name = &"Presenter"
	presenter.view_container = p_container
	p_container.name = &"Entries"
	presenter.add_child(p_container)
	controller.add_child(presenter)
	var router: MenuInputRouter = MenuInputRouter.new()
	router.name = &"Router"
	router.move_left_key = KEY_LEFT
	router.move_right_key = KEY_RIGHT
	router.move_up_key = KEY_UP
	router.move_down_key = KEY_DOWN
	controller.add_child(router)
	var page: MenuPage = MenuPage.new()
	page.name = &"Page"
	page.page_id = &"layout_page"
	page.navigation_policy = p_policy
	for entry_id: StringName in p_ids:
		var menu_entry: MenuEntry = MenuEntry.new()
		menu_entry.name = entry_id
		menu_entry.entry_id = entry_id
		menu_entry.label = String(entry_id)
		menu_entry.is_enabled = not p_disabled.has(entry_id)
		page.add_child(menu_entry)
	controller.add_child(page)
	controller.presenter = presenter
	controller.router = router
	controller.initial_page_id = page.page_id
	var scene_tree: SceneTree = Engine.get_main_loop() as SceneTree
	scene_tree.root.add_child(root)
	expect_true(controller.setup(), "布局导航夹具应完成装配")
	var session: MenuSession = controller.stack.get_active_session()
	expect_not_null(session, "布局导航夹具应有活动会话")
	return {
		&"root": root,
		&"presenter": presenter,
		&"router": router,
		&"session": session,
	}


## 解除展示器绑定并释放夹具根节点。
func _free_menu_fixture(p_fixture: Dictionary[StringName, Variant]) -> void:
	var presenter: MenuPresenter = p_fixture[&"presenter"] as MenuPresenter
	var root: Control = p_fixture[&"root"] as Control
	presenter.unbind()
	root.free()


## 等待两帧，让容器完成排序并把展示矩形同步到会话状态。
func _settle_layout() -> void:
	var scene_tree: SceneTree = Engine.get_main_loop() as SceneTree
	await scene_tree.process_frame
	await scene_tree.process_frame


## 通过输入路由派发一次指定键码的按下事件。
func _press_key(p_fixture: Dictionary[StringName, Variant], p_keycode: Key) -> void:
	var router: MenuInputRouter = p_fixture[&"router"] as MenuInputRouter
	var key_event: InputEventKey = InputEventKey.new()
	key_event.keycode = p_keycode
	key_event.pressed = true
	router.route_event(key_event)


## 返回夹具当前会话的焦点标识。
func _focus_id(p_fixture: Dictionary[StringName, Variant]) -> StringName:
	var session: MenuSession = p_fixture[&"session"] as MenuSession
	return session.state.focus_id


## 断言夹具当前焦点是指定条目。
func _expect_focus(p_fixture: Dictionary[StringName, Variant], p_expected: StringName) -> void:
	expect_eq(_focus_id(p_fixture), p_expected, "当前焦点应为 %s" % p_expected)


## 默认策略禁止回绕且忽略无效方向、空输入与外来起点。
func test_layout_policy_defaults_and_invalid_moves() -> void:
	var policy: LayoutNavigationPolicy = LayoutNavigationPolicy.new()
	expect_true(policy is GridNavigationPolicy, "自动布局策略继承网格回绕和切换规则")
	expect_false(policy.wrap_navigation, "自动布局默认禁止越界回绕")
	expect_false(policy.can_focus_disabled, "自动布局默认不聚焦禁用条目")
	var state: MenuState = _make_grid_state()
	var first: MenuEntryState = state.find_entry(&"a")
	var initial_focus: StringName = state.focus_id
	expect_null(policy.find_candidate(null, first, Vector2i.RIGHT), "空状态不导航")
	expect_null(policy.find_candidate(state, null, Vector2i.RIGHT), "空起点不导航")
	for direction: Vector2i in [Vector2i.ZERO, Vector2i(1, 1), Vector2i(2, 0)]:
		expect_null(policy.find_candidate(state, first, direction),
			"零向量、斜向或非单位向量不导航")
	var original_rect: Rect2 = first.view_rect
	expect_null(policy.find_candidate(state, MenuEntryState.new(&"a"), Vector2i.RIGHT),
		"同标识的另一条目不能代替起点")
	expect_eq(first.view_rect, original_rect, "查询不修改条目矩形")
	expect_eq(state.focus_id, initial_focus, "策略查询不写焦点")


## 未启用回绕时按矩形行列方向移动，边缘方向返回无候选。
func test_layout_resolves_rect_directions_without_wrap() -> void:
	var policy: LayoutNavigationPolicy = _make_grid_policy(false)
	var state: MenuState = _make_grid_state()
	_expect_candidate(policy, state, &"a", Vector2i.RIGHT, &"b")
	_expect_candidate(policy, state, &"a", Vector2i.LEFT, &"")
	_expect_candidate(policy, state, &"a", Vector2i.UP, &"")
	_expect_candidate(policy, state, &"a", Vector2i.DOWN, &"d")
	_expect_candidate(policy, state, &"b", Vector2i.LEFT, &"a")
	_expect_candidate(policy, state, &"b", Vector2i.RIGHT, &"c")
	_expect_candidate(policy, state, &"b", Vector2i.UP, &"")
	_expect_candidate(policy, state, &"b", Vector2i.DOWN, &"e")
	_expect_candidate(policy, state, &"c", Vector2i.LEFT, &"b")
	_expect_candidate(policy, state, &"c", Vector2i.RIGHT, &"")
	_expect_candidate(policy, state, &"c", Vector2i.DOWN, &"f")
	_expect_candidate(policy, state, &"d", Vector2i.LEFT, &"")
	_expect_candidate(policy, state, &"d", Vector2i.RIGHT, &"e")
	_expect_candidate(policy, state, &"d", Vector2i.UP, &"a")
	_expect_candidate(policy, state, &"d", Vector2i.DOWN, &"")
	_expect_candidate(policy, state, &"e", Vector2i.UP, &"b")
	_expect_candidate(policy, state, &"e", Vector2i.DOWN, &"")
	_expect_candidate(policy, state, &"f", Vector2i.LEFT, &"e")
	_expect_candidate(policy, state, &"f", Vector2i.RIGHT, &"")
	_expect_candidate(policy, state, &"f", Vector2i.UP, &"c")


## 启用回绕时只在当前行、列或实际对齐的条目之间循环。
func test_layout_wraps_within_view_rows_and_columns() -> void:
	var policy: LayoutNavigationPolicy = _make_grid_policy(true)
	var state: MenuState = _make_grid_state()
	_expect_candidate(policy, state, &"c", Vector2i.RIGHT, &"a")
	_expect_candidate(policy, state, &"a", Vector2i.LEFT, &"c")
	_expect_candidate(policy, state, &"f", Vector2i.RIGHT, &"d")
	_expect_candidate(policy, state, &"d", Vector2i.LEFT, &"f")
	_expect_candidate(policy, state, &"a", Vector2i.UP, &"d")
	_expect_candidate(policy, state, &"d", Vector2i.DOWN, &"a")
	_expect_candidate(policy, state, &"b", Vector2i.UP, &"e")
	_expect_candidate(policy, state, &"e", Vector2i.DOWN, &"b")
	_expect_candidate(policy, state, &"c", Vector2i.UP, &"f")
	_expect_candidate(policy, state, &"f", Vector2i.DOWN, &"c")
	_expect_candidate(policy, state, &"b", Vector2i.DOWN, &"e")
	_expect_candidate(policy, state, &"e", Vector2i.UP, &"b")
	var other_alignment: MenuState = _make_rect_state(
		[&"left", &"right", &"next"],
		[Rect2(0, 0, 100, 40), Rect2(100, 6, 100, 40), Rect2(0, 80, 100, 40)],
	)
	_expect_candidate(policy, other_alignment, &"right", Vector2i.RIGHT, &"left")
	_expect_candidate(policy, other_alignment, &"left", Vector2i.LEFT, &"right")
	_expect_candidate(policy, other_alignment, &"left", Vector2i.DOWN, &"next")
	_expect_candidate(policy, other_alignment, &"next", Vector2i.DOWN, &"left")


## 扫描时跳过禁用、隐藏和不可聚焦条目，并遵守是否允许聚焦禁用条目的设置。
func test_layout_skips_disabled_and_hidden_while_scanning() -> void:
	var policy: LayoutNavigationPolicy = _make_grid_policy(false)
	var state: MenuState = _make_grid_state()
	_set_disabled(state, [&"b"])
	state.find_entry(&"e").is_visible = false
	state.find_entry(&"c").can_focus = false
	_expect_candidate(policy, state, &"a", Vector2i.RIGHT, &"")
	_expect_candidate(policy, state, &"a", Vector2i.DOWN, &"d")
	_expect_candidate(policy, state, &"d", Vector2i.UP, &"a")
	_expect_candidate(policy, state, &"d", Vector2i.RIGHT, &"f")
	_expect_candidate(policy, state, &"f", Vector2i.UP, &"")
	_expect_candidate(policy, state, &"f", Vector2i.LEFT, &"d")
	_set_disabled(state, [&"d"])
	state.find_entry(&"a").is_enabled = false
	_expect_candidate(policy, state, &"a", Vector2i.DOWN, &"")
	_expect_candidate(policy, state, &"d", Vector2i.RIGHT, &"f")
	policy.can_focus_disabled = true
	_expect_candidate(policy, state, &"a", Vector2i.RIGHT, &"b")
	_expect_candidate(policy, state, &"a", Vector2i.DOWN, &"d")
	_expect_candidate(policy, state, &"d", Vector2i.RIGHT, &"f")
	state.find_entry(&"b").is_visible = false
	_expect_candidate(policy, state, &"a", Vector2i.RIGHT, &"")
	state.find_entry(&"b").is_visible = true
	state.find_entry(&"b").can_focus = false
	_expect_candidate(policy, state, &"a", Vector2i.RIGHT, &"")
	state.find_entry(&"e").is_visible = true
	state.find_entry(&"e").is_enabled = false
	_expect_candidate(policy, state, &"d", Vector2i.RIGHT, &"e")
	_expect_candidate(policy, state, &"d", Vector2i.DOWN, &"")


## 回绕扫描耗尽所有其他条目后返回无候选，绝不返回起点自身。
func test_layout_wrap_exhausts_disabled_without_self_fallback() -> void:
	var wrap_policy: LayoutNavigationPolicy = _make_grid_policy(true)
	var state: MenuState = _make_grid_state()
	_set_disabled(state, [&"b"])
	_expect_candidate(wrap_policy, state, &"a", Vector2i.RIGHT, &"c")
	_expect_candidate(wrap_policy, state, &"c", Vector2i.RIGHT, &"a")
	_expect_candidate(wrap_policy, state, &"c", Vector2i.LEFT, &"a")
	_set_disabled(state, [&"c"])
	_expect_candidate(wrap_policy, state, &"a", Vector2i.RIGHT, &"")
	_expect_candidate(wrap_policy, state, &"a", Vector2i.LEFT, &"")
	_expect_candidate(wrap_policy, state, &"b", Vector2i.RIGHT, &"a")
	_expect_candidate(wrap_policy, state, &"b", Vector2i.LEFT, &"a")
	state.find_entry(&"b").is_enabled = true
	_expect_candidate(wrap_policy, state, &"b", Vector2i.RIGHT, &"a")
	state.find_entry(&"a").can_focus = false
	state.find_entry(&"b").is_visible = false
	_expect_candidate(wrap_policy, state, &"b", Vector2i.RIGHT, &"")
	var no_wrap_policy: LayoutNavigationPolicy = _make_grid_policy(false)
	_expect_candidate(no_wrap_policy, state, &"a", Vector2i.RIGHT, &"")
	_expect_candidate(no_wrap_policy, state, &"b", Vector2i.LEFT, &"")


## 条目尚无展示矩形时退回纵向顺序导航，并继续遵守禁用与回绕规则。
func test_layout_unpresented_fallback_preserves_vertical_order() -> void:
	var state: MenuState = MenuState.new(&"entries_page", [
		MenuEntryState.new(&"first"),
		MenuEntryState.new(&"second"),
		MenuEntryState.new(&"third"),
		MenuEntryState.new(&"fourth"),
	])
	var policy: LayoutNavigationPolicy = _make_grid_policy(false)
	_expect_candidate(policy, state, &"first", Vector2i.DOWN, &"second")
	_expect_candidate(policy, state, &"second", Vector2i.DOWN, &"third")
	_expect_candidate(policy, state, &"third", Vector2i.DOWN, &"fourth")
	_expect_candidate(policy, state, &"fourth", Vector2i.DOWN, &"")
	_expect_candidate(policy, state, &"second", Vector2i.UP, &"first")
	_expect_candidate(policy, state, &"first", Vector2i.UP, &"")
	_expect_candidate(policy, state, &"second", Vector2i.RIGHT, &"")
	_expect_candidate(policy, state, &"second", Vector2i.LEFT, &"")
	_set_disabled(state, [&"second", &"third"])
	_expect_candidate(policy, state, &"first", Vector2i.DOWN, &"fourth")
	policy.wrap_navigation = true
	_expect_candidate(policy, state, &"fourth", Vector2i.DOWN, &"first")
	_expect_candidate(policy, state, &"first", Vector2i.UP, &"fourth")
	_set_disabled(state, [&"fourth"])
	_expect_candidate(policy, state, &"first", Vector2i.DOWN, &"")
	_expect_candidate(policy, state, &"fourth", Vector2i.UP, &"first")
	state.find_entry(&"third").is_enabled = true
	_expect_candidate(policy, state, &"first", Vector2i.DOWN, &"third")
	state.find_entry(&"third").view_rect = Rect2(0, 100, 80, 30)
	_expect_candidate(policy, state, &"first", Vector2i.DOWN, &"third")
	state.find_entry(&"first").view_rect = Rect2(0, 0, 80, 30)
	_expect_candidate(policy, state, &"first", Vector2i.DOWN, &"third")
	state.find_entry(&"third").view_rect = Rect2()
	_expect_candidate(policy, state, &"first", Vector2i.DOWN, &"")


## 横向容器中左右键按实际横向顺序移动且跳过禁用条目，上下键不移动。
func test_layout_follows_hbox_and_skips_disabled_controls() -> void:
	var container: HBoxContainer = HBoxContainer.new()
	var fixture: Dictionary[StringName, Variant] = _mount_menu_fixture(
		container,
		[&"first", &"disabled", &"last"],
		[&"disabled"],
	)
	var session: MenuSession = fixture[&"session"] as MenuSession
	(session.policy as LayoutNavigationPolicy).wrap_navigation = true
	await _settle_layout()
	var first_rect: Rect2 = session.state.find_entry(&"first").view_rect
	var last_rect: Rect2 = session.state.find_entry(&"last").view_rect
	expect_true(first_rect.size.x > 0.0 and first_rect.size.y > 0.0, "HBox条目应记录实际矩形")
	expect_true(last_rect.position.x > first_rect.position.x, "HBox条目的横坐标应递增")
	_expect_focus(fixture, &"first")
	_press_key(fixture, KEY_RIGHT)
	_expect_focus(fixture, &"last")
	_press_key(fixture, KEY_DOWN)
	_expect_focus(fixture, &"last")
	_press_key(fixture, KEY_UP)
	_expect_focus(fixture, &"last")
	_press_key(fixture, KEY_RIGHT)
	_expect_focus(fixture, &"first")
	_press_key(fixture, KEY_LEFT)
	_expect_focus(fixture, &"last")
	var router: MenuInputRouter = fixture[&"router"] as MenuInputRouter
	router.mouse_input_enabled = true
	expect_true(router.focus_entry(&"disabled"), "指针可请求聚焦任意存在的条目")
	_expect_focus(fixture, &"last")
	expect_true(router.focus_entry(&"first"), "指针可直接聚焦启用条目")
	_expect_focus(fixture, &"first")
	_free_menu_fixture(fixture)


## 纵向容器中上下键按实际纵向顺序移动，可按越界开关往返首尾。
func test_layout_follows_vbox_and_honors_optional_wrap() -> void:
	var container: VBoxContainer = VBoxContainer.new()
	var fixture: Dictionary[StringName, Variant] = _mount_menu_fixture(
		container,
		[&"top", &"middle", &"bottom"],
	)
	var session: MenuSession = fixture[&"session"] as MenuSession
	var layout_policy: LayoutNavigationPolicy = session.policy as LayoutNavigationPolicy
	expect_false(layout_policy.wrap_navigation, "纵向布局默认禁止回绕")
	layout_policy.wrap_navigation = true
	await _settle_layout()
	var top_rect: Rect2 = session.state.find_entry(&"top").view_rect
	var bottom_rect: Rect2 = session.state.find_entry(&"bottom").view_rect
	expect_true(top_rect.size.y > 0.0, "VBox条目应记录实际矩形")
	expect_true(bottom_rect.position.y > top_rect.position.y, "VBox条目的纵坐标应递增")
	_expect_focus(fixture, &"top")
	_press_key(fixture, KEY_RIGHT)
	_expect_focus(fixture, &"top")
	_press_key(fixture, KEY_LEFT)
	_expect_focus(fixture, &"top")
	_press_key(fixture, KEY_DOWN)
	_expect_focus(fixture, &"middle")
	_press_key(fixture, KEY_DOWN)
	_expect_focus(fixture, &"bottom")
	_press_key(fixture, KEY_DOWN)
	_expect_focus(fixture, &"top")
	_press_key(fixture, KEY_UP)
	_expect_focus(fixture, &"bottom")
	layout_policy.wrap_navigation = false
	_press_key(fixture, KEY_UP)
	_expect_focus(fixture, &"middle")
	_press_key(fixture, KEY_UP)
	_expect_focus(fixture, &"top")
	_press_key(fixture, KEY_UP)
	_expect_focus(fixture, &"top")
	_press_key(fixture, KEY_DOWN)
	_expect_focus(fixture, &"middle")
	_press_key(fixture, KEY_DOWN)
	_expect_focus(fixture, &"bottom")
	_press_key(fixture, KEY_DOWN)
	_expect_focus(fixture, &"bottom")
	_free_menu_fixture(fixture)


## 网格容器中方向键按行列移动，不规则末行按实际位置处理。
func test_layout_follows_grid_rows_columns_and_uneven_tail() -> void:
	var container: GridContainer = GridContainer.new()
	container.columns = 3
	var fixture: Dictionary[StringName, Variant] = _mount_menu_fixture(
		container,
		[&"a", &"b", &"c", &"d", &"e", &"f", &"g"],
	)
	var session: MenuSession = fixture[&"session"] as MenuSession
	(session.policy as LayoutNavigationPolicy).wrap_navigation = true
	await _settle_layout()
	var rect_a: Rect2 = session.state.find_entry(&"a").view_rect
	var rect_b: Rect2 = session.state.find_entry(&"b").view_rect
	var rect_d: Rect2 = session.state.find_entry(&"d").view_rect
	var rect_g: Rect2 = session.state.find_entry(&"g").view_rect
	expect_true(rect_b.position.x > rect_a.position.x and is_equal_approx(rect_b.position.y,
		rect_a.position.y), "Grid第一行应横向排列")
	expect_true(rect_d.position.y > rect_a.position.y and is_equal_approx(rect_d.position.x,
		rect_a.position.x), "Grid第二行应与第一行同列")
	expect_true(rect_g.position.y > rect_d.position.y and is_equal_approx(rect_g.position.x,
		rect_a.position.x), "Grid不完整末行应从第一列重新排起")
	_expect_focus(fixture, &"a")
	_press_key(fixture, KEY_RIGHT)
	_expect_focus(fixture, &"b")
	_press_key(fixture, KEY_RIGHT)
	_expect_focus(fixture, &"c")
	_press_key(fixture, KEY_RIGHT)
	_expect_focus(fixture, &"a")
	_press_key(fixture, KEY_LEFT)
	_expect_focus(fixture, &"c")
	_press_key(fixture, KEY_DOWN)
	_expect_focus(fixture, &"f")
	_press_key(fixture, KEY_DOWN)
	_expect_focus(fixture, &"c")
	_press_key(fixture, KEY_LEFT)
	_expect_focus(fixture, &"b")
	_press_key(fixture, KEY_LEFT)
	_expect_focus(fixture, &"a")
	_press_key(fixture, KEY_DOWN)
	_expect_focus(fixture, &"d")
	_press_key(fixture, KEY_DOWN)
	_expect_focus(fixture, &"g")
	_press_key(fixture, KEY_DOWN)
	_expect_focus(fixture, &"a")
	_press_key(fixture, KEY_UP)
	_expect_focus(fixture, &"g")
	_press_key(fixture, KEY_UP)
	_expect_focus(fixture, &"d")
	_press_key(fixture, KEY_UP)
	_expect_focus(fixture, &"a")
	_press_key(fixture, KEY_UP)
	_expect_focus(fixture, &"g")
	_press_key(fixture, KEY_RIGHT)
	_expect_focus(fixture, &"g")
	_press_key(fixture, KEY_LEFT)
	_expect_focus(fixture, &"g")
	_free_menu_fixture(fixture)


## 网格容器中跳过禁用条目，回绕时其余候选全部禁用则停在原位。
func test_layout_skips_disabled_in_grid_and_stops_when_all_blocked() -> void:
	var container: GridContainer = GridContainer.new()
	container.columns = 3
	var fixture: Dictionary[StringName, Variant] = _mount_menu_fixture(
		container,
		[&"a", &"b", &"c", &"d", &"e", &"f", &"g"],
		[&"b", &"d"],
	)
	var session: MenuSession = fixture[&"session"] as MenuSession
	await _settle_layout()
	_expect_focus(fixture, &"a")
	_press_key(fixture, KEY_RIGHT)
	_expect_focus(fixture, &"c")
	_press_key(fixture, KEY_LEFT)
	_expect_focus(fixture, &"a")
	_press_key(fixture, KEY_DOWN)
	_expect_focus(fixture, &"g")
	_press_key(fixture, KEY_UP)
	_expect_focus(fixture, &"a")
	_press_key(fixture, KEY_RIGHT)
	_expect_focus(fixture, &"c")
	expect_true(session.set_entry_enabled(&"f", false), "可禁用当前列其余条目")
	_press_key(fixture, KEY_DOWN)
	_expect_focus(fixture, &"c")
	expect_true(session.set_entry_enabled(&"a", false), "可禁用当前行的其余条目")
	_press_key(fixture, KEY_LEFT)
	_expect_focus(fixture, &"c")
	_press_key(fixture, KEY_UP)
	_expect_focus(fixture, &"c")
	expect_true(session.set_entry_enabled(&"b", true), "可重新启用路径上的条目")
	_press_key(fixture, KEY_LEFT)
	_expect_focus(fixture, &"b")
	_press_key(fixture, KEY_RIGHT)
	_expect_focus(fixture, &"c")
	_free_menu_fixture(fixture)


## 网格容器的列数变化后重新同步矩形，方向键按新布局导航。
func test_layout_refreshes_rects_when_grid_columns_change() -> void:
	var container: GridContainer = GridContainer.new()
	container.columns = 3
	var fixture: Dictionary[StringName, Variant] = _mount_menu_fixture(
		container,
		[&"a", &"b", &"c", &"d"],
	)
	var session: MenuSession = fixture[&"session"] as MenuSession
	await _settle_layout()
	_expect_focus(fixture, &"a")
	_press_key(fixture, KEY_DOWN)
	_expect_focus(fixture, &"d")
	container.columns = 2
	await _settle_layout()
	var rect_a: Rect2 = session.state.find_entry(&"a").view_rect
	var rect_c: Rect2 = session.state.find_entry(&"c").view_rect
	expect_true(rect_c.position.y > rect_a.position.y and is_equal_approx(rect_c.position.x,
		rect_a.position.x), "缩为两列后第三项应位于第二行首列")
	_press_key(fixture, KEY_UP)
	_expect_focus(fixture, &"b")
	_press_key(fixture, KEY_DOWN)
	_expect_focus(fixture, &"d")
	_press_key(fixture, KEY_LEFT)
	_expect_focus(fixture, &"c")
	_free_menu_fixture(fixture)
