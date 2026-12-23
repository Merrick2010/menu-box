extends MenuTestCase


##
## 菜单节点组件测试，覆盖页面、条目、控制器与展示器。
##


## 只接受 choice 条目的测试视图脚本。
const CHOICE_ONLY_VIEW: GDScript = preload("res://tests/support/choice_only_view.gd")


## 返回带完整字段的测试条目节点。
func _make_entry_node(p_id: StringName) -> MenuEntry:
	var entry: MenuEntry = MenuEntry.new()
	entry.entry_id = p_id
	entry.kind = &"button"
	entry.value = p_id
	entry.label = String(p_id)
	return entry


## 返回挂有指定条目节点的测试页面。
func _make_page(p_page_id: StringName, p_entries: Array[MenuEntry]) -> MenuPage:
	var page: MenuPage = MenuPage.new()
	page.page_id = p_page_id
	for entry: MenuEntry in p_entries:
		page.add_child(entry)
	return page


## 返回带名称和值文本的测试条目状态。
func _make_state(
	p_id: StringName,
	p_kind: StringName,
	p_value: Variant,
	p_label: String,
) -> MenuEntryState:
	var state: MenuEntryState = MenuEntryState.new(p_id, p_kind, p_value)
	state.metadata[&"label"] = p_label
	return state


## 节点声明完整转换为运行时状态，并保留与后续节点修改的隔离。
func test_menu_entry_copies_declaration_to_state() -> void:
	var entry: MenuEntry = MenuEntry.new()
	entry.entry_id = &"volume"
	entry.kind = &"slider"
	entry.value = 0.5
	entry.label = "音量"
	entry.value_text = "50%"
	entry.is_enabled = false
	entry.is_visible = false
	entry.can_focus = false
	entry.position = Vector2(115.0, 102.0)
	entry.extra = {
		&"max": 100,
		"unit": "%",
		&"": "ignored",
		&"empty": null,
	}
	var state: MenuEntryState = entry.to_state()
	expect_eq(state.id, &"volume", "节点条目 id 写入状态")
	expect_eq(state.kind, &"slider", "节点 kind 写入状态")
	expect_eq(state.value, 0.5, "节点 value 写入状态")
	expect_false(state.is_enabled, "节点禁用状态写入状态")
	expect_false(state.is_visible, "节点隐藏状态写入状态")
	expect_false(state.can_focus, "节点不可聚焦状态写入状态")
	expect_eq(state.position, Vector2(115.0, 102.0), "节点逻辑位置写入状态")
	expect_eq(state.metadata.get(&"label"), "音量", "label 属性进入 label 元数据")
	expect_eq(state.metadata.get(&"value_text"), "50%", "value_text 属性进入同值元数据")
	expect_eq(state.metadata.get(&"max"), 100, "extra 条目进入元数据")
	expect_eq(state.metadata.get(&"unit"), "%", "字符串键转换为 StringName")
	expect_false(state.metadata.has(&""), "空键被忽略")
	expect_false(state.metadata.has(&"empty"), "null 值被忽略")
	entry.label = "已修改"
	entry.is_enabled = true
	entry.position = Vector2.ONE
	entry.extra[&"max"] = 1
	expect_eq(state.metadata.get(&"label"), "音量", "修改节点 label 不影响已生成状态")
	expect_false(state.is_enabled, "修改节点启用后状态保持原值")
	expect_eq(state.position, Vector2(115.0, 102.0), "修改节点位置后状态保持原值")
	expect_eq(state.metadata.get(&"max"), 100, "修改 extra 不影响已生成元数据")
	entry.free()
	var defaults: MenuEntry = MenuEntry.new()
	var default_state: MenuEntryState = defaults.to_state()
	expect_eq(default_state.kind, &"button", "kind 默认是 button")
	expect_null(default_state.value, "value 默认是 null")
	expect_false(default_state.metadata.has(&"label"), "空 label 不写入元数据")
	expect_false(default_state.metadata.has(&"value_text"), "空 value_text 不写入元数据")
	defaults.free()


## 页面深度优先收集嵌套条目并保持声明顺序，首次创建发出信号与载荷。
func test_menu_page_collects_nested_entries_in_order() -> void:
	var page: MenuPage = MenuPage.new()
	page.page_id = &"settings"
	var first: MenuEntry = _make_entry_node(&"first")
	var second: MenuEntry = _make_entry_node(&"second")
	var third: MenuEntry = _make_entry_node(&"third")
	var group: Node = Node.new()
	group.name = &"Group"
	group.add_child(second)
	page.add_child(first)
	page.add_child(group)
	page.add_child(third)
	var emitted_sessions: Array[MenuSession] = []
	var emitted_payloads: Array[Variant] = []
	page.session_created.connect(
		func(p_session: MenuSession, p_payload: Variant) -> void:
			emitted_sessions.append(p_session)
			emitted_payloads.append(p_payload)
	)
	var session: MenuSession = page.create_session(null, &"payload")
	expect_not_null(session, "合法页面创建会话")
	if session != null:
		var ids: Array[StringName] = []
		for entry: MenuEntryState in session.state.entries:
			ids.append(entry.id)
		expect_eq(ids, [&"first", &"second", &"third"], "嵌套条目按深度优先顺序收集")
		expect_eq(session.state.page_id, &"settings", "会话页面 id 来自 MenuPage")
		expect_eq(emitted_sessions.size(), 1, "首次创建发出一次 session_created")
		expect_same(emitted_sessions[0], session, "信号携带刚创建的会话")
		expect_eq(emitted_payloads[0], &"payload", "信号原样传递创建载荷")
		expect_same(page.get_cached_session(), session, "默认配置缓存已创建会话")
	page.free()


## 嵌套页面只读自己的直接子树，不把子页面的条目算作父页面条目。
func test_menu_page_stops_collecting_at_nested_page() -> void:
	var outer: MenuPage = _make_page(&"outer", [_make_entry_node(&"outer_entry")])
	var inner: MenuPage = _make_page(&"inner", [_make_entry_node(&"inner_entry")])
	outer.add_child(inner)

	var outer_session: MenuSession = outer.create_session(null)
	var inner_session: MenuSession = inner.create_session(null)
	expect_not_null(outer_session, "父页面可以创建会话")
	expect_not_null(inner_session, "子页面可以独立创建会话")
	if outer_session != null:
		expect_eq(outer_session.state.get_entry_ids(), [&"outer_entry"], "父页面不收集子页面条目")
	if inner_session != null:
		expect_eq(inner_session.state.get_entry_ids(), [&"inner_entry"], "子页面保留自己的条目")
	outer.free()


## 复用页面返回同一实例，invalidate 后重新读取场景声明。
func test_menu_page_reuses_session_and_invalidate_rebuilds() -> void:
	var entry: MenuEntry = _make_entry_node(&"first")
	entry.value = 1
	var page: MenuPage = _make_page(&"main", [entry])
	var created_count: Array[int] = [0]
	page.session_created.connect(
		func(_p_session: MenuSession, _p_payload: Variant) -> void:
			created_count[0] += 1
	)
	var first_session: MenuSession = page.create_session(null, "one")
	var second_session: MenuSession = page.create_session(null, "two")
	expect_same(second_session, first_session, "缓存复用返回同一会话")
	expect_eq(created_count[0], 1, "复用时不再发出创建信号")
	if first_session != null:
		expect_true(first_session.set_entry_value(&"first", 9), "修改缓存会话的值")
	expect_same(page.get_cached_session(), first_session, "get_cached_session 返回当前缓存")
	page.invalidate()
	expect_null(page.get_cached_session(), "invalidate 清除缓存")
	entry.value = 2
	var rebuilt: MenuSession = page.create_session(null, "three")
	expect_ne(rebuilt, first_session, "invalidate 后创建新实例")
	expect_eq(created_count[0], 2, "重建时再次发出创建信号")
	if rebuilt != null:
		var state: MenuEntryState = rebuilt.state.find_entry(&"first") as MenuEntryState
		expect_not_null(state, "重建会话仍包含 first 条目")
		if state != null:
			expect_eq(state.value, 2, "重建重新读取节点修改后的初始值")
	page.free()


## 关闭复用的页面每次创建独立会话，并把新载荷交给节点所有者。
func test_menu_page_non_reused_passes_payload_each_time() -> void:
	var entry: MenuEntry = _make_entry_node(&"counter")
	entry.value = 1
	var page: MenuPage = _make_page(&"journey", [entry])
	page.reuse_session = false
	var emitted_payloads: Array[Variant] = []
	page.session_created.connect(
		func(_p_session: MenuSession, p_payload: Variant) -> void:
			emitted_payloads.append(p_payload)
	)
	var first_session: MenuSession = page.create_session(null, "first-payload")
	var second_session: MenuSession = page.create_session(null, "second-payload")
	expect_not_null(first_session, "第一次创建成功")
	expect_not_null(second_session, "第二次创建成功")
	expect_ne(second_session, first_session, "关闭复用时两次创建不同实例")
	expect_null(page.get_cached_session(), "不复用时没有缓存会话")
	expect_eq(emitted_payloads.size(), 2, "每次创建都发出 session_created")
	expect_eq(emitted_payloads[0], "first-payload", "首次信号传递首次载荷")
	expect_eq(emitted_payloads[1], "second-payload", "再次信号传递新载荷")
	if first_session != null and second_session != null:
		expect_true(first_session.set_entry_value(&"counter", 9), "修改第一个会话的值")
		var other: MenuEntryState = second_session.state.find_entry(&"counter") as MenuEntryState
		expect_not_null(other, "第二个会话包含独立条目")
		if other != null:
			expect_eq(other.value, 1, "第二个会话不继承第一个会话的状态")
	page.free()


## 页面把初始焦点和导航策略交给会话，无效焦点回退到默认条目。
func test_menu_page_applies_focus_and_policy() -> void:
	var first: MenuEntry = _make_entry_node(&"first")
	var second: MenuEntry = _make_entry_node(&"second")
	var page: MenuPage = _make_page(&"main", [first, second])
	page.initial_focus_id = &"second"
	var grid: GridNavigationPolicy = GridNavigationPolicy.new()
	grid.wrap_navigation = false
	page.navigation_policy = grid
	var session: MenuSession = page.create_session(null)
	expect_not_null(session, "带策略的页面创建会话")
	if session != null:
		expect_eq(session.state.focus_id, &"second", "initial_focus_id 设置初始焦点")
		expect_same(session.policy, grid, "导航策略实例传给会话")
		var configured: GridNavigationPolicy = session.policy as GridNavigationPolicy
		expect_not_null(configured, "会话采用 GridNavigationPolicy")
		if configured != null:
			expect_false(configured.wrap_navigation, "策略导出配置被读取")
	var fallback: MenuPage = _make_page(&"fallback", [_make_entry_node(&"first")])
	fallback.initial_focus_id = &"missing"
	var default_session: MenuSession = fallback.create_session(null)
	expect_not_null(default_session, "无效初始焦点不阻止创建")
	if default_session != null:
		expect_eq(default_session.state.focus_id, &"first", "无效初始焦点保留默认首个条目")
		expect_true(default_session.policy is LayoutNavigationPolicy, "未指定策略使用自动布局策略")
	page.free()
	fallback.free()


## 缺失页面 id、缺失条目 id 和重复条目 id 都拒绝创建会话。
func test_menu_page_rejects_invalid_declarations() -> void:
	var missing_page: MenuPage = MenuPage.new()
	var missing_entry: MenuEntry = _make_entry_node(&"")
	var empty_entry_page: MenuPage = _make_page(&"empty-entry", [missing_entry])
	var duplicate_a: MenuEntry = _make_entry_node(&"same")
	var duplicate_b: MenuEntry = _make_entry_node(&"same")
	var duplicate_page: MenuPage = _make_page(&"duplicate", [duplicate_a, duplicate_b])
	expect_null(missing_page.create_session(null), "空 page_id 返回 null")
	expect_null(empty_entry_page.create_session(null), "空 entry_id 使创建失败")
	expect_null(duplicate_page.create_session(null), "重复 entry_id 使创建失败")
	expect_null(missing_page.get_cached_session(), "失败不缓存会话")
	expect_null(empty_entry_page.get_cached_session(), "空条目页面不缓存")
	missing_page.free()
	empty_entry_page.free()
	duplicate_page.free()


## 控制器注册场景页面、绑定路由与展示器，并可重复 setup 保持接线不变。
func test_menu_controller_sets_up_pages_and_dependencies() -> void:
	var root: Node = Node.new()
	var container: Control = Control.new()
	container.name = &"Views"
	root.add_child(container)
	var presenter: MenuPresenter = MenuPresenter.new()
	presenter.view_container = container
	root.add_child(presenter)
	var router: MenuInputRouter = MenuInputRouter.new()
	root.add_child(router)
	var controller: MenuController = MenuController.new()
	controller.auto_setup = false
	controller.initial_page_id = &"main"
	controller.router = router
	controller.presenter = presenter
	root.add_child(controller)
	var main_entry: MenuEntry = _make_entry_node(&"first")
	var main_page: MenuPage = _make_page(&"main", [main_entry, _make_entry_node(&"second")])
	main_page.initial_focus_id = &"second"
	controller.add_child(main_page)
	var other_page: MenuPage = _make_page(&"other", [_make_entry_node(&"other-entry")])
	controller.add_child(other_page)
	var setup_count: Array[int] = [0]
	controller.setup_completed.connect(
		func() -> void:
			setup_count[0] += 1
	)
	expect_true(controller.setup(), "setup 返回成功")
	expect_true(controller.is_setup(), "setup 后 is_setup 为真")
	expect_eq(setup_count[0], 1, "首次 setup 发出 setup_completed")
	var first_context: MenuContext = controller.context
	var first_stack: MenuStack = controller.stack
	expect_not_null(first_context, "setup 创建 MenuContext")
	expect_not_null(first_stack, "setup 创建 MenuStack")
	expect_eq(controller.pages.size(), 2, "递归登记两个 MenuPage")
	expect_same(controller.get_page(&"main"), main_page, "get_page 返回主页面节点")
	expect_same(controller.get_page(&"other"), other_page, "get_page 返回其他页面节点")
	expect_null(controller.get_page(&"missing"), "未知页面返回 null")
	if first_context != null:
		expect_true(first_context.has_page(&"main"), "上下文注册 main 工厂")
		expect_true(first_context.has_page(&"other"), "上下文注册 other 工厂")
	expect_same(router.stack, first_stack, "路由器绑定控制器创建的新栈")
	expect_same(presenter.stack, first_stack, "展示器绑定同一个栈")
	expect_same(presenter.router, router, "展示器保留同一路由器")
	expect_same(presenter.view_container, container, "展示器使用导出容器")
	if first_stack != null:
		expect_eq(first_stack.get_depth(), 1, "setup 压入初始页面")
		expect_eq(first_stack.get_active_session().state.page_id, &"main", "初始页面正确")
		expect_eq(first_stack.get_active_session().state.focus_id, &"second", "初始焦点来自页面节点")
	expect_eq(container.get_child_count(), 2, "初始页面生成两个条目视图")
	var second_view: Control = presenter.get_view(&"second")
	expect_not_null(second_view, "初始焦点条目有对应视图")
	expect_true(controller.setup(), "重复 setup 仍返回成功")
	expect_eq(setup_count[0], 1, "重复 setup 不再发出完成信号")
	expect_same(controller.context, first_context, "重复 setup 不替换上下文")
	expect_same(controller.stack, first_stack, "重复 setup 不替换栈")
	if first_stack != null:
		expect_eq(first_stack.get_depth(), 1, "重复 setup 不重复压页")
	expect_same(presenter.get_view(&"second"), second_view, "重复 setup 不重建视图")
	root.free()


## 控制器可递归查找后代展示器与路由器，并在 _ready 中按 auto_setup 自动装配。
func test_menu_controller_discovers_dependencies_and_autosetup() -> void:
	var container: Control = Control.new()
	var controller: MenuController = MenuController.new()
	controller.initial_page_id = &"main"
	var router: MenuInputRouter = MenuInputRouter.new()
	router.name = &"ChildRouter"
	controller.add_child(router)
	var presenter: MenuPresenter = MenuPresenter.new()
	presenter.name = &"ChildPresenter"
	presenter.view_container = container
	controller.add_child(presenter)
	controller.add_child(_make_page(&"main", [_make_entry_node(&"first")]))
	expect_null(controller.context, "_ready 前尚未装配")
	controller._ready()
	expect_true(controller.is_setup(), "auto_setup 为真时 _ready 自动调用 setup")
	expect_same(controller.router, router, "递归查找后代路由器")
	expect_same(controller.presenter, presenter, "递归查找后代展示器")
	expect_same(router.stack, controller.stack, "查找到的路由器完成绑定")
	expect_same(presenter.stack, controller.stack, "查找到的展示器完成绑定")
	expect_eq(container.get_child_count(), 1, "自动装配为初始页面生成视图")
	var view: Control = presenter.get_view(&"first")
	expect_not_null(view, "自动装配后可以按条目 id 找到视图")
	presenter.unbind()
	if view != null and is_instance_valid(view):
		view.free()
	controller.free()
	container.free()


## 通过控制器上下文打开场景页面时传递载荷，并沿用节点页面的复用策略。
func test_menu_controller_uses_scene_page_factories() -> void:
	var controller: MenuController = MenuController.new()
	controller.auto_setup = false
	controller.initial_page_id = &"root"
	var root_page: MenuPage = _make_page(&"root", [_make_entry_node(&"go")])
	var child_entry: MenuEntry = _make_entry_node(&"value")
	child_entry.value = 1
	var child_page: MenuPage = _make_page(&"child", [child_entry])
	child_page.reuse_session = false
	controller.add_child(root_page)
	controller.add_child(child_page)
	var payloads: Array[Variant] = []
	child_page.session_created.connect(
		func(_p_session: MenuSession, p_payload: Variant) -> void:
			payloads.append(p_payload)
	)
	expect_true(controller.setup(), "仅含页面与初始页的控制器可以装配")
	expect_same(controller.presenter, null, "未提供或查找不到展示器时保持 null")
	expect_same(controller.router, null, "未提供或查找不到路由器时保持 null")
	var stack: MenuStack = controller.stack
	expect_true(stack.push_page(&"child", "first"), "通过栈压入节点页面")
	expect_true(stack.push_page(&"child", "second"), "再次以新载荷压入节点页面")
	expect_eq(payloads, ["first", "second"] as Array[Variant], "每次新会话收到自己的载荷")
	expect_eq(stack.get_active_session().state.find_entry(&"value").value, 1, "新会话使用默认值")
	expect_true(stack.pop(), "可弹出栈顶的第一次子页面会话")
	expect_true(stack.pop(), "可弹出栈顶的第二次子页面会话")
	expect_eq(stack.get_depth(), 1, "返回后仍保留根页面")
	controller.free()


## 展示器采用场景预放视图，按条目顺序重排、刷新状态并只隐藏而不销毁。
func test_presenter_adopts_scene_views_in_entry_order() -> void:
	var container: Control = Control.new()
	var authored_b: MenuEntryViewDefault = MenuEntryViewDefault.new()
	authored_b.entry_id = &"b"
	authored_b.name = &"AuthoredB"
	container.add_child(authored_b)
	var authored_a: MenuEntryViewDefault = MenuEntryViewDefault.new()
	authored_a.entry_id = &"a"
	authored_a.name = &"AuthoredA"
	container.add_child(authored_a)
	var entries: Array[MenuEntryState] = [
		_make_state(&"a", &"button", 1, "甲"),
		_make_state(&"b", &"button", 2, "乙"),
	]
	var session: MenuSession = MenuSession.new(MenuState.new(&"main", entries))
	expect_true(session.set_focus(&"b"), "测试会话聚焦 b")
	var stack: MenuStack = MenuStack.new()
	expect_true(stack.push_session(session), "测试会话压栈")
	var presenter: MenuPresenter = MenuPresenter.new()
	presenter.bind(stack, null, container)
	expect_same(presenter.get_view(&"a"), authored_a, "id 为 a 的预放视图被采用")
	expect_same(presenter.get_view(&"b"), authored_b, "id 为 b 的预放视图被采用")
	expect_eq(container.get_child_count(), 2, "预放视图没有被复制或替换")
	expect_same(container.get_child(0), authored_a, "展示器按条目顺序把 a 重排到最前")
	expect_same(container.get_child(1), authored_b, "展示器按条目顺序把 b 排到其后")
	expect_eq(authored_a.get_label_text(), "甲", "预放视图收到 a 的标签状态")
	expect_eq(authored_b.get_value_text(), "2", "预放视图收到 b 的值状态")
	expect_false(authored_a.is_focused(), "a 不呈现焦点")
	expect_true(authored_b.is_focused(), "b 呈现焦点")
	expect_true(session.set_entry_value(&"b", 9), "修改 b 的值")
	expect_same(presenter.get_view(&"b"), authored_b, "状态变化不重建预放视图")
	expect_eq(authored_b.get_value_text(), "9", "预放视图随会话状态刷新")
	expect_true(session.set_entry_visible(&"a", false), "隐藏条目 a")
	expect_false(authored_a.visible, "被隐藏条目的预放视图隐藏")
	expect_true(session.set_entry_visible(&"a", true), "重新显示条目 a")
	expect_true(authored_a.visible, "重新显示后同一预放视图恢复可见")
	presenter.unbind()
	expect_true(is_instance_valid(authored_a), "unbind 不释放预放视图 a")
	expect_true(is_instance_valid(authored_b), "unbind 不释放预放视图 b")
	expect_eq(container.get_child_count(), 2, "unbind 后预放视图仍留在原作者容器")
	expect_false(authored_a.visible, "unbind 把采用过的视图隐藏")
	expect_false(authored_b.visible, "unbind 隐藏另一采用视图")
	expect_false(authored_b.is_focused(), "unbind 清除采用视图的焦点外观")
	presenter.bind(stack, null, container)
	expect_same(presenter.get_view(&"a"), authored_a, "重新绑定可再次采用同一批视图")
	expect_true(authored_a.visible, "重新绑定按状态恢复可见性")
	expect_true(authored_b.is_focused(), "重新绑定按状态恢复焦点")
	presenter.unbind()
	presenter.free()
	authored_a.free()
	authored_b.free()
	container.free()


## 展示器只在 id 与视图 kind 兼容时采用预放视图，否则回退受管默认视图。
func test_presenter_rejects_wrong_kind_and_falls_back() -> void:
	var container: Control = Control.new()
	var authored_choice: MenuEntryViewDefault = CHOICE_ONLY_VIEW.new() as MenuEntryViewDefault
	authored_choice.entry_id = &"choice"
	authored_choice.name = &"AuthoredChoice"
	container.add_child(authored_choice)
	var authored_alpha: MenuEntryViewDefault = MenuEntryViewDefault.new()
	authored_alpha.entry_id = &"alpha"
	authored_alpha.name = &"AuthoredAlpha"
	container.add_child(authored_alpha)
	var entries: Array[MenuEntryState] = [
		_make_state(&"alpha", &"button", null, "通配"),
		_make_state(&"choice", &"button", null, "类型不匹配"),
		_make_state(&"gamma", &"choice", &"C", "无预放视图"),
	]
	var session: MenuSession = MenuSession.new(MenuState.new(&"main", entries))
	var stack: MenuStack = MenuStack.new()
	expect_true(stack.push_session(session), "测试会话压栈")
	var presenter: MenuPresenter = MenuPresenter.new()
	presenter.bind(stack, null, container)
	expect_same(presenter.get_view(&"alpha"), authored_alpha, "通配默认视图按 id 被采用")
	var choice_view: Control = presenter.get_view(&"choice")
	var gamma_view: Control = presenter.get_view(&"gamma")
	expect_not_null(choice_view, "kind 不匹配时仍有可用视图")
	expect_not_null(gamma_view, "无预放视图时生成受管视图")
	expect_ne(choice_view, authored_choice, "类型化视图不接受 button 类型条目")
	expect_true(choice_view is MenuEntryViewDefault, "kind 不匹配时回退默认 MenuEntryViewDefault")
	expect_true(gamma_view is MenuEntryViewDefault, "无预放视图时回退默认 MenuEntryViewDefault")
	expect_false(authored_choice.visible, "未被采用的预放视图保持隐藏")
	expect_eq(authored_choice.get_entry_id(), &"choice", "未被采用的视图保留原声明 id")
	var dynamic_views: Array[Control] = [choice_view, gamma_view]
	presenter.unbind()
	expect_true(is_instance_valid(authored_alpha), "unbind 不释放被采用的视图")
	expect_true(is_instance_valid(authored_choice), "unbind 不释放类型不匹配的预放视图")
	expect_eq(container.get_child_count(), 2, "unbind 后只剩两个预放视图")
	expect_same(container.get_child(0), authored_alpha, "采用视图仍在容器并排在前面")
	expect_same(container.get_child(1), authored_choice, "未采用视图仍在容器且保持隐藏")
	for dynamic_view: Control in dynamic_views:
		if dynamic_view != null and is_instance_valid(dynamic_view):
			dynamic_view.free()
	presenter.free()
	authored_choice.free()
	authored_alpha.free()
	container.free()


## 未预放视图时可实例化 entry_view_scene 模板，模板视图仍受展示器生命周期管理。
func test_presenter_instantiates_view_scene_when_not_preplaced() -> void:
	var container: Control = Control.new()
	var entries: Array[MenuEntryState] = [_make_state(&"only", &"button", 3, "唯一")]
	var session: MenuSession = MenuSession.new(MenuState.new(&"main", entries))
	var stack: MenuStack = MenuStack.new()
	expect_true(stack.push_session(session), "测试会话压栈")
	var presenter: MenuPresenter = MenuPresenter.new()
	presenter.entry_view_scene = load(
		"res://addons/menu_box/nodes/views/menu_entry_view_default.tscn",
	) as PackedScene
	presenter.bind(stack, null, container)
	var view: Control = presenter.get_view(&"only")
	expect_not_null(view, "entry_view_scene 被实例化并绑定")
	if view != null:
		expect_true(view is MenuEntryViewDefault, "实例化出的模板是 MenuEntryViewDefault")
		expect_eq(view.get_label_text(), "唯一", "模板实例收到状态标签")
		expect_eq(view.get_value_text(), "3", "模板实例收到状态值")
		expect_same(container.get_child(0), view, "模板视图挂到指定容器")
	presenter.unbind()
	presenter.free()
	container.free()
