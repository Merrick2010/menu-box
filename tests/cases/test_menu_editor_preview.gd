extends MenuTestCase


##
## 菜单展示器的编辑器预览测试。
##


## 只接受 choice 条目的测试视图脚本。
const CHOICE_ONLY_VIEW: GDScript = preload("res://tests/support/choice_only_view.gd")


## 测试对象上记录的工厂创建顺序。
var _factory_ids: Array[StringName] = []


## 返回带显示文本的测试条目声明节点。
func _make_entry_node(
	p_id: StringName,
	p_label: String = "",
	p_value: Variant = null,
	p_kind: StringName = &"button",
) -> MenuEntry:
	var entry: MenuEntry = MenuEntry.new()
	entry.entry_id = p_id
	entry.kind = p_kind
	entry.value = p_value
	entry.label = p_label
	return entry


## 返回用于预览状态同步的条目状态。
func _make_state(
	p_id: StringName,
	p_label: String,
	p_value: Variant,
	p_kind: StringName = &"button",
) -> MenuEntryState:
	var state: MenuEntryState = MenuEntryState.new(p_id, p_kind, p_value)
	state.metadata[&"label"] = p_label
	return state


## 返回不连接运行时栈的预览会话。
func _make_preview_session(
	p_entries: Array[MenuEntryState],
	p_focus_id: StringName = &"",
) -> MenuSession:
	var session: MenuSession = MenuSession.new(MenuState.new(&"preview", p_entries))
	if not p_focus_id.is_empty():
		session.set_focus(p_focus_id)
	return session


## 测试用视图工厂：记录创建顺序并返回默认条目视图。
func _make_factory_view(p_entry: MenuEntryState) -> Control:
	_factory_ids.append(p_entry.id)
	var view: MenuEntryViewDefault = MenuEntryViewDefault.new()
	view.name = StringName("Factory_%s" % p_entry.id)
	return view


## 记录动态预览视图的实例 id，避免延后释放后继续持有失效引用。
func _track_view(p_view_ids: Array[int], p_view: Control) -> void:
	if p_view != null:
		p_view_ids.append(p_view.get_instance_id())


## 释放仍存活的动态预览视图。[br]
## 已经由场景树回收的实例自动跳过。
func _free_tracked_views(p_view_ids: Array[int]) -> void:
	for view_id: int in p_view_ids:
		var tracked: Node = instance_from_id(view_id) as Node
		if tracked != null and is_instance_valid(tracked):
			tracked.free()


## 递归收集菜单目录下的全部 GDScript 路径。
func _collect_menu_scripts(p_directory: String, p_paths: Array[String]) -> void:
	var directory: DirAccess = DirAccess.open(p_directory)
	if directory == null:
		return
	for file_name: String in directory.get_files():
		if file_name.ends_with(".gd"):
			p_paths.append(p_directory.path_join(file_name))
	for child_name: String in directory.get_directories():
		_collect_menu_scripts(p_directory.path_join(child_name), p_paths)


## 全部菜单类都标记为 @tool，才能在编辑器中执行预览逻辑。
func test_all_menu_classes_are_tool_enabled() -> void:
	var paths: Array[String] = []
	_collect_menu_scripts("res://addons/menu_box", paths)
	expect_eq(paths.size(), 40, "插件目录包含入口、全部菜单脚本、几何测量与两份模板源码")
	for path: String in paths:
		var script: Script = load(path) as Script
		expect_not_null(script, "菜单脚本可以加载：%s" % path)
		if script != null:
			expect_true(script.is_tool(), "菜单脚本启用 @tool：%s" % path)


## 页面预览会话不写运行时缓存、不发创建信号，也不影响独立的运行时会话。
func test_menu_page_preview_session_is_isolated_from_runtime_cache() -> void:
	var page: MenuPage = MenuPage.new()
	page.page_id = &"settings"
	page.initial_focus_id = &"b"
	var policy: LinearNavigationPolicy = LinearNavigationPolicy.new()
	policy.layout_axis = LinearNavigationPolicy.LayoutAxis.HORIZONTAL
	page.navigation_policy = policy
	var entry_a: MenuEntry = _make_entry_node(&"a", "甲", 1)
	var entry_b: MenuEntry = _make_entry_node(&"b", "乙", 2)
	page.add_child(entry_a)
	page.add_child(entry_b)
	var created_sessions: Array[MenuSession] = []
	page.session_created.connect(
		func(p_session: MenuSession, _p_payload: Variant) -> void:
			created_sessions.append(p_session)
	)
	var preview_a: MenuSession = page.create_preview_session()
	expect_not_null(preview_a, "页面可以从当前声明创建预览会话")
	if preview_a != null:
		expect_eq(preview_a.state.page_id, &"settings", "预览会话沿用页面 id")
		expect_eq(preview_a.state.focus_id, &"b", "预览会话应用初始焦点")
		expect_same(preview_a.policy, policy, "预览会话沿用页面导航策略")
		expect_eq(preview_a.state.entries.size(), 2, "预览会话收集页面条目")
		expect_eq(preview_a.state.find_entry(&"a").value, 1, "预览会话复制条目初值")
		expect_true(preview_a.set_entry_value(&"a", 9), "可以独立修改预览会话状态")
	expect_eq(created_sessions.size(), 0, "创建预览会话不发出 session_created")
	expect_null(page.get_cached_session(), "创建预览会话不写入运行时缓存")
	var preview_b: MenuSession = page.create_preview_session()
	expect_not_null(preview_b, "再次创建预览会话仍可使用原始声明")
	if preview_b != null:
		expect_ne(preview_b, preview_a, "每次预览按当前声明返回独立会话")
		expect_eq(preview_b.state.find_entry(&"a").value, 1, "新的预览会话不继承上次修改")
	expect_null(page.get_cached_session(), "重复预览仍不写入运行时缓存")
	page.page_id = &""
	var unnamed_preview: MenuSession = page.create_preview_session()
	expect_not_null(unnamed_preview, "尚未填写 page_id 时也可以独立预览")
	if unnamed_preview != null:
		expect_eq(unnamed_preview.state.page_id, &"__preview__", "空 page_id 使用预览占位标识")
	page.free()


## 展示器在预览中采用预放视图，按状态刷新且不建立运行时栈连接。
func test_presenter_preview_adopts_authored_views_and_restores_them() -> void:
	var container: Control = Control.new()
	var view_b: MenuEntryViewDefault = MenuEntryViewDefault.new()
	view_b.name = &"AuthoredB"
	view_b.entry_id = &"b"
	view_b.preview_label = "原始乙"
	view_b.preview_value_text = "乙值"
	view_b.preview_focused = false
	view_b.show_editor_preview()
	var spacer: Label = Label.new()
	spacer.name = &"Spacer"
	spacer.text = "间隔"
	container.add_child(view_b)
	container.add_child(spacer)
	var view_a: MenuEntryViewDefault = MenuEntryViewDefault.new()
	view_a.name = &"AuthoredA"
	view_a.entry_id = &"a"
	view_a.preview_label = "原始甲"
	view_a.preview_value_text = "甲值"
	view_a.preview_focused = true
	view_a.show_editor_preview()
	container.add_child(view_a)
	var presenter: MenuPresenter = MenuPresenter.new()
	presenter.view_container = container
	var entries: Array[MenuEntryState] = [
		_make_state(&"a", "甲", 10),
		_make_state(&"b", "乙", 20),
	]
	var session: MenuSession = _make_preview_session(entries, &"b")
	presenter.preview_session(session)
	expect_same(presenter.get_view(&"a"), view_a, "预放视图 a 被预览采用")
	expect_same(presenter.get_view(&"b"), view_b, "预放视图 b 被预览采用")
	expect_same(container.get_child(0), view_a, "预览按状态顺序排列预放视图")
	expect_same(container.get_child(1), view_b, "预览把 b 排在 a 后面")
	expect_eq(view_a.get_label_text(), "甲", "预览用条目状态刷新名称")
	expect_eq(view_b.get_value_text(), "20", "预览用条目状态刷新值")
	expect_false(view_a.is_focused(), "预览清除旧焦点外观")
	expect_true(view_b.is_focused(), "预览只聚焦当前条目")
	expect_null(presenter.stack, "预览不绑定运行时菜单栈")
	expect_null(presenter.router, "预览不绑定运行时路由器")
	expect_true(session.set_entry_value(&"a", 11), "修改预览用会话的值")
	expect_true(session.set_entry_visible(&"b", false), "修改预览用会话的可见性")
	presenter.preview_session(session)
	expect_same(presenter.get_view(&"a"), view_a, "刷新状态继续复用预放视图")
	expect_eq(view_a.get_value_text(), "11", "重新预览刷新已有视图的值")
	expect_false(view_b.visible, "预览按状态隐藏不可见条目")
	presenter.clear_editor_preview()
	expect_null(presenter.get_view(&"a"), "清理预览后不留下视图映射")
	expect_null(presenter.get_view(&"b"), "清理预览移除临时视图映射")
	expect_true(view_a.visible, "清理预览恢复预放视图原来的可见性")
	expect_true(view_b.visible, "清理预览恢复被隐藏的预放视图")
	expect_eq(view_a.get_label_text(), "原始甲", "清理预览恢复独立预览名称")
	expect_eq(view_b.get_label_text(), "原始乙", "清理预览恢复另一独立预览名称")
	expect_eq(view_a.get_value_text(), "甲值", "清理预览恢复独立预览值")
	expect_true(view_a.is_focused(), "清理预览恢复 authored 焦点属性")
	expect_false(view_b.is_focused(), "清理预览恢复 authored 非焦点属性")
	presenter.clear_editor_preview()
	expect_true(view_a.visible, "重复清理预览保持幂等")
	presenter.free()
	container.free()


## 预览动态视图按 id 和 kind 复用、重排，并处理新增、类型变化和清理。
func test_presenter_preview_reuses_dynamic_views_and_tracks_declarations() -> void:
	var container: Control = Control.new()
	var presenter: MenuPresenter = MenuPresenter.new()
	presenter.view_container = container
	presenter.entry_view_factory = Callable(self, "_make_factory_view")
	var initial_entries: Array[MenuEntryState] = [
		_make_state(&"a", "甲", 1),
		_make_state(&"b", "乙", 2),
		_make_state(&"c", "丙", 3),
	]
	var generated_view_ids: Array[int] = []
	var first_session: MenuSession = _make_preview_session(initial_entries, &"b")
	presenter.preview_session(first_session)
	var view_a: Control = presenter.get_view(&"a")
	var view_b: Control = presenter.get_view(&"b")
	var view_c: Control = presenter.get_view(&"c")
	_track_view(generated_view_ids, view_a)
	_track_view(generated_view_ids, view_b)
	_track_view(generated_view_ids, view_c)
	expect_eq(_factory_ids, [&"a", &"b", &"c"] as Array[StringName], "按状态顺序调用工厂")
	expect_true(view_a is MenuEntryViewDefault and view_b is MenuEntryViewDefault, "工厂结果作为预览视图")
	expect_true(view_c is MenuEntryViewDefault and view_c != null, "第三个条目也创建了预览视图")
	expect_eq(container.get_child_count(), 3, "预览把全部临时视图挂入容器")
	expect_true(view_b != null and view_b.is_focused(), "初始焦点应用到动态视图")
	var changed_entries: Array[MenuEntryState] = [
		_make_state(&"c", "丙新", 30, &"button"),
		_make_state(&"a", "甲新", 10, &"toggle"),
		_make_state(&"b", "乙新", 20, &"button"),
		_make_state(&"d", "丁", 40, &"button"),
	]
	var changed_c: MenuEntryState = changed_entries[0]
	changed_c.is_visible = false
	var changed_session: MenuSession = _make_preview_session(changed_entries, &"d")
	presenter.preview_session(changed_session)
	expect_same(presenter.get_view(&"b"), view_b, "同 id 同 kind 的 b 视图被复用")
	expect_same(presenter.get_view(&"c"), view_c, "同 id 同 kind 的 c 视图被复用")
	expect_ne(presenter.get_view(&"a"), view_a, "同 id 不同 kind 时重建 a 视图")
	var rebuilt_a: Control = presenter.get_view(&"a")
	var view_d: Control = presenter.get_view(&"d")
	_track_view(generated_view_ids, rebuilt_a)
	_track_view(generated_view_ids, view_d)
	expect_eq(_factory_ids.size(), 5, "只为新类型和新条目再次调用工厂")
	expect_eq(container.get_child(0), view_c, "预览按新状态重排首个视图")
	expect_eq(container.get_child(1), rebuilt_a, "预览按新状态重排第二个视图")
	expect_eq(container.get_child(2), view_b, "预览按新状态重排第三个视图")
	expect_eq(container.get_child(3), view_d, "新增条目视图追加到末尾")
	expect_eq(view_c.get_label_text(), "丙新", "复用视图接收新名称")
	expect_false(view_c.visible, "复用视图接收新可见性")
	expect_eq(rebuilt_a.get_label_text(), "甲新", "重建视图接收新状态")
	expect_eq(view_b.get_value_text(), "20", "复用视图接收新值")
	expect_true(view_d != null and view_d.is_focused(), "新焦点应用到新视图")
	var reduced_entries: Array[MenuEntryState] = [
		_make_state(&"c", "丙新", 30, &"button"),
	]
	var reduced_session: MenuSession = _make_preview_session(reduced_entries)
	presenter.preview_session(reduced_session)
	expect_same(presenter.get_view(&"c"), view_c, "剩余条目继续复用原视图")
	expect_null(presenter.get_view(&"a"), "声明删除后不再映射 a")
	expect_null(presenter.get_view(&"b"), "声明删除后不再映射 b")
	expect_null(presenter.get_view(&"d"), "声明删除后不再映射 d")
	expect_eq(container.get_child_count(), 1, "容器只保留仍被声明的视图")
	presenter.refresh()
	var refreshed_c: Control = presenter.get_view(&"c")
	_track_view(generated_view_ids, refreshed_c)
	expect_ne(refreshed_c, view_c, "预览中的 refresh 重建临时视图")
	expect_eq(container.get_child_count(), 1, "refresh 后容器仍只有一个条目视图")
	expect_eq(refreshed_c.get_label_text(), "丙新", "refresh 按最近预览状态重新应用内容")
	expect_null(presenter.stack, "预览 refresh 不会转为运行时绑定")
	presenter.preview_session(null)
	expect_null(presenter.get_view(&"c"), "preview_session(null) 清理预览")
	expect_eq(container.get_child_count(), 0, "清理后容器不保留临时视图")
	_free_tracked_views(generated_view_ids)
	presenter.free()
	container.free()


## 与条目 kind 不匹配的预放视图不采用，预览结束恢复它和其他预放视图的可见性。
func test_presenter_preview_hides_rejected_authored_view_then_restores_it() -> void:
	var container: Control = Control.new()
	var authored_choice: MenuEntryViewDefault = CHOICE_ONLY_VIEW.new() as MenuEntryViewDefault
	authored_choice.name = &"AuthoredChoice"
	authored_choice.entry_id = &"pick"
	container.add_child(authored_choice)
	var presenter: MenuPresenter = MenuPresenter.new()
	presenter.view_container = container
	var entries: Array[MenuEntryState] = [
		_make_state(&"pick", "按钮", 1, &"button"),
	]
	var session: MenuSession = _make_preview_session(entries)
	presenter.preview_session(session)
	var preview_view: Control = presenter.get_view(&"pick")
	expect_not_null(preview_view, "类型不匹配时仍有预览视图")
	expect_ne(preview_view, authored_choice, "不匹配的 authored 视图不会被采用")
	expect_true(preview_view is MenuEntryViewDefault, "类型不匹配时预览回退默认视图")
	expect_false(authored_choice.visible, "未被采用的 authored 视图在预览期间隐藏")
	expect_eq(container.get_child_count(), 2, "预览容器保留 authored 并加入回退视图")
	presenter.clear_editor_preview()
	expect_true(authored_choice.visible, "清理预览恢复未被采用的 authored 可见性")
	expect_null(presenter.get_view(&"pick"), "清理后回退视图不再映射")
	expect_eq(container.get_child_count(), 1, "清理释放回退视图只留下 authored")
	if preview_view != null and is_instance_valid(preview_view):
		preview_view.free()
	presenter.free()
	container.free()


## 控制器直接刷新编辑器预览，不完成运行时 setup，并随节点声明与策略参数更新。
func test_controller_refreshes_preview_from_scene_declarations() -> void:
	var controller: MenuController = MenuController.new()
	controller.auto_setup = false
	controller.initial_page_id = &"main"
	var presenter: MenuPresenter = MenuPresenter.new()
	var container: Control = Control.new()
	presenter.add_child(container)
	presenter.view_container = container
	controller.add_child(presenter)
	var router: MenuInputRouter = MenuInputRouter.new()
	controller.add_child(router)
	var page: MenuPage = MenuPage.new()
	page.page_id = &"main"
	page.initial_focus_id = &"a"
	var entry_a: MenuEntry = _make_entry_node(&"a", "旧甲", 1)
	var entry_b: MenuEntry = _make_entry_node(&"b", "乙", 2)
	page.add_child(entry_a)
	page.add_child(entry_b)
	controller.add_child(page)
	var emitted_sessions: Array[MenuSession] = []
	page.session_created.connect(
		func(p_session: MenuSession, _p_payload: Variant) -> void:
			emitted_sessions.append(p_session)
	)
	controller.refresh_editor_preview()
	var generated_view_ids: Array[int] = []
	var view_a: Control = presenter.get_view(&"a")
	var view_b: Control = presenter.get_view(&"b")
	_track_view(generated_view_ids, view_a)
	_track_view(generated_view_ids, view_b)
	expect_not_null(view_a, "控制器为初始页条目创建预览视图")
	expect_not_null(view_b, "控制器为第二个条目创建预览视图")
	if view_a is MenuEntryViewDefault:
		expect_eq((view_a as MenuEntryViewDefault).get_label_text(), "旧甲", "预览使用条目声明文本")
		expect_true((view_a as MenuEntryViewDefault).is_focused(), "预览使用页面初始焦点")
	expect_false(controller.is_setup(), "编辑器预览不完成运行时 setup")
	expect_null(controller.stack, "编辑器预览不创建运行时栈")
	expect_null(controller.context, "编辑器预览不创建运行时上下文")
	expect_eq(controller.pages.size(), 0, "编辑器预览不注册运行时页面")
	expect_null(presenter.stack, "预览展示器不绑定运行时栈")
	expect_null(presenter.router, "预览展示器不绑定路由器")
	expect_null(page.get_cached_session(), "编辑器预览不使用页面运行时缓存")
	expect_eq(emitted_sessions.size(), 0, "编辑器预览不触发页面运行时创建信号")
	entry_a.label = "新甲"
	entry_a.is_enabled = false
	controller.refresh_editor_preview()
	expect_same(presenter.get_view(&"a"), view_a, "条目文本变化复用原预览视图")
	if view_a is MenuEntryViewDefault:
		expect_eq((view_a as MenuEntryViewDefault).get_label_text(), "新甲", "条目文本变化实时刷新")
		expect_false((view_a as MenuEntryViewDefault).is_enabled(), "条目禁用变化实时刷新")
	entry_a.kind = &"slider"
	controller.refresh_editor_preview()
	var rebuilt_a: Control = presenter.get_view(&"a")
	_track_view(generated_view_ids, rebuilt_a)
	expect_ne(rebuilt_a, view_a, "条目 kind 变化时重建该预览视图")
	if rebuilt_a is MenuEntryViewDefault:
		expect_eq((rebuilt_a as MenuEntryViewDefault).get_label_text(), "新甲", "重建视图读取最新文本")
	page.initial_focus_id = &"b"
	controller.refresh_editor_preview()
	expect_true(view_b != null and view_b.is_focused(), "修改初始焦点后刷新焦点外观")
	if rebuilt_a is MenuEntryViewDefault:
		expect_false((rebuilt_a as MenuEntryViewDefault).is_focused(), "旧焦点外观同步清除")
	var policy: LinearNavigationPolicy = LinearNavigationPolicy.new()
	page.navigation_policy = policy
	controller.refresh_editor_preview()
	var policy_session: MenuSession = presenter._preview_session
	expect_not_null(policy_session, "页面设置导航策略后仍生成预览会话")
	if policy_session != null:
		expect_same(policy_session.policy, policy, "预览会话采用页面策略实例")
	policy.layout_axis = LinearNavigationPolicy.LayoutAxis.HORIZONTAL
	controller.refresh_editor_preview()
	expect_ne(presenter._preview_session, policy_session, "策略参数变化时重建预览会话")
	var active_policy: LinearNavigationPolicy = null
	if presenter._preview_session != null:
		active_policy = presenter._preview_session.policy as LinearNavigationPolicy
	expect_not_null(active_policy, "重建的预览会话仍使用线性导航策略")
	if active_policy != null:
		expect_eq(
			active_policy.layout_axis,
			LinearNavigationPolicy.LayoutAxis.HORIZONTAL,
			"重建的预览会话读取策略新参数",
		)
	var final_view_b: Control = presenter.get_view(&"b")
	var final_view_a: Control = presenter.get_view(&"a")
	_track_view(generated_view_ids, final_view_b)
	_track_view(generated_view_ids, final_view_a)
	presenter.clear_editor_preview()
	_free_tracked_views(generated_view_ids)
	controller.free()


## 编辑器预览切换窗口策略时不能沿用上一次预览保存的几何顺序。
func test_preview_reflows_when_window_policy_changes() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var root: Control = Control.new()
	root.size = Vector2(1800.0, 1200.0)
	var container: VBoxContainer = VBoxContainer.new()
	var presenter: MenuPresenter = MenuPresenter.new()
	presenter.view_container = container
	presenter.add_child(container)
	root.add_child(presenter)
	tree.root.add_child(root)
	for _index: int in range(4):
		await tree.process_frame
	var entries: Array[MenuEntryState] = []
	for index: int in range(7):
		entries.append(_make_state(StringName("e%d" % index), "条目%d" % index, index))
	var session: MenuSession = _make_preview_session(entries, &"e0")
	var paged: PagedNavigationPolicy = PagedNavigationPolicy.new()
	paged.page_size = 3
	session.policy = paged
	presenter.preview_session(session)
	for _index: int in range(4):
		await tree.process_frame
	var visible_ids: Array[StringName] = []
	for child: Node in container.get_children():
		var view: Control = child as Control
		if view != null and view.visible:
			visible_ids.append((view as MenuEntryViewDefault).get_entry_id())
	var expected_paged: Array[StringName] = [&"e0", &"e1", &"e2"]
	expect_eq(visible_ids, expected_paged, "预览分页首屏应显示并排列前三项。")
	var scrolling: ScrollingNavigationPolicy = ScrollingNavigationPolicy.new()
	scrolling.page_size = 5
	session.policy = scrolling
	presenter.preview_session(session)
	for _index: int in range(4):
		await tree.process_frame
	visible_ids.clear()
	for child: Node in container.get_children():
		var view: Control = child as Control
		if view != null and view.visible:
			visible_ids.append((view as MenuEntryViewDefault).get_entry_id())
	var expected_scroll: Array[StringName] = [&"e0", &"e1", &"e2", &"e3", &"e4"]
	expect_eq(visible_ids, expected_scroll, "预览切换为滚动后应立即按新窗口顺序显示五项。")
	expect_true(session.set_focus(&"e4"), "预览会话应能移动焦点。")
	presenter.preview_session(session)
	for _index: int in range(2):
		await tree.process_frame
	visible_ids.clear()
	for child: Node in container.get_children():
		var view: Control = child as Control
		if view != null and view.visible:
			visible_ids.append((view as MenuEntryViewDefault).get_entry_id())
	var expected_middle: Array[StringName] = [&"e2", &"e3", &"e4", &"e5", &"e6"]
	expect_eq(visible_ids, expected_middle, "预览的居中窗口应重新排列到新的起始条目。")
	session.policy = paged
	presenter.preview_session(session)
	for _index: int in range(4):
		await tree.process_frame
	visible_ids.clear()
	for child: Node in container.get_children():
		var view: Control = child as Control
		if view != null and view.visible:
			visible_ids.append((view as MenuEntryViewDefault).get_entry_id())
	var expected_second_page: Array[StringName] = [&"e3", &"e4", &"e5"]
	expect_eq(visible_ids, expected_second_page, "预览切回分页应按焦点所在页重新排列。")
	presenter.clear_editor_preview()
	root.free()


## 控制器可选择预览页面、处理缺失页面，并支持关闭后清理以及重新开启。
func test_controller_preview_selection_and_disable() -> void:
	var controller: MenuController = MenuController.new()
	var presenter: MenuPresenter = MenuPresenter.new()
	var container: Control = Control.new()
	presenter.add_child(container)
	presenter.view_container = container
	controller.add_child(presenter)
	var first_page: MenuPage = MenuPage.new()
	first_page.page_id = &"first"
	var first_entry: MenuEntry = _make_entry_node(&"first_item", "第一页", 1)
	first_page.add_child(first_entry)
	controller.add_child(first_page)
	var pages_root: Node = Node.new()
	pages_root.name = &"Nested"
	controller.add_child(pages_root)
	var second_page: MenuPage = MenuPage.new()
	second_page.page_id = &"second"
	var second_entry: MenuEntry = _make_entry_node(&"second_item", "第二页", 2)
	second_page.add_child(second_entry)
	pages_root.add_child(second_page)
	var generated_view_ids: Array[int] = []
	controller.initial_page_id = &""
	controller.refresh_editor_preview()
	var first_view: Control = presenter.get_view(&"first_item")
	_track_view(generated_view_ids, first_view)
	expect_not_null(first_view, "initial_page_id 为空时预览深度优先的第一个页面")
	expect_null(presenter.get_view(&"second_item"), "预览只显示选中的页面")
	controller.initial_page_id = &"second"
	controller.refresh_editor_preview()
	var second_view: Control = presenter.get_view(&"second_item")
	_track_view(generated_view_ids, second_view)
	expect_not_null(second_view, "initial_page_id 指向后代页面时预览该页")
	expect_null(presenter.get_view(&"first_item"), "切换预览页后移除旧页条目映射")
	controller.initial_page_id = &"missing"
	controller.refresh_editor_preview()
	expect_null(presenter.get_view(&"second_item"), "找不到预览页时清理旧预览")
	expect_eq(container.get_child_count(), 0, "缺失页面不留下临时视图")
	controller.initial_page_id = &"first"
	controller.refresh_editor_preview()
	first_view = presenter.get_view(&"first_item")
	_track_view(generated_view_ids, first_view)
	expect_not_null(first_view, "恢复有效预览页后重新生成视图")
	controller.preview_in_editor = false
	controller.refresh_editor_preview()
	expect_null(presenter.get_view(&"first_item"), "关闭 preview_in_editor 时清理预览")
	expect_eq(container.get_child_count(), 0, "关闭预览后容器不留下临时视图")
	controller.preview_in_editor = true
	controller.refresh_editor_preview()
	second_view = presenter.get_view(&"first_item")
	_track_view(generated_view_ids, second_view)
	expect_not_null(second_view, "重新开启预览后按声明恢复显示")
	presenter.clear_editor_preview()
	_free_tracked_views(generated_view_ids)
	controller.free()
