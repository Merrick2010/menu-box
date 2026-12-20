extends MenuTestCase


##
## MenuSceneHost 场景式分层测试。[br]
## 覆盖控制器自动接入、冻结与仅禁输入、输入拦截、父状态保留、返回数据、
## 取消、递归同场景、复用与释放、无效场景回滚、注销、断开和重连。[br]
## 所有用例同步执行，场景在断言完成后立即释放。
##


## 子菜单展示器使用的真实条目视图。
const ENTRY_VIEW_SCENE: PackedScene = preload(
	"res://addons/menu_box/views/menu_entry_view_default.tscn"
)

## 记录子菜单载荷的测试根脚本。
const PAYLOAD_PROBE_SCRIPT: Script = preload("res://tests/support/submenu_payload_probe.gd")


## 将节点的全部后代归属到打包根，保证 PackedScene 可以保存完整场景。
func _assign_owner_recursive(p_node: Node, p_owner: Node) -> void:
	for child: Node in p_node.get_children():
		child.owner = p_owner
		_assign_owner_recursive(child, p_owner)


## 在代码中构造一个合法的场景式子菜单。
## 场景包含全屏鼠标遮挡、标题、条目容器、唯一 MenuPage 与展示器。
func _build_submenu_scene(
	p_page_id: StringName,
	p_reuse_session: bool,
) -> PackedScene:
	var root: Control = Control.new()
	root.name = "SubmenuRoot"
	root.size = Vector2(640.0, 480.0)
	root.set_script(PAYLOAD_PROBE_SCRIPT)
	var backdrop: ColorRect = ColorRect.new()
	backdrop.name = "Backdrop"
	backdrop.color = Color(0.04, 0.06, 0.1, 0.88)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(backdrop)
	var title: Label = Label.new()
	title.name = "Title"
	title.position = Vector2(28.0, 20.0)
	title.text = "Scene submenu: %s" % p_page_id
	root.add_child(title)
	var items: VBoxContainer = VBoxContainer.new()
	items.name = "Items"
	items.position = Vector2(28.0, 72.0)
	items.size = Vector2(360.0, 220.0)
	root.add_child(items)
	var page: MenuPage = MenuPage.new()
	page.name = "Page"
	page.page_id = p_page_id
	page.initial_focus_id = &"continue"
	page.reuse_session = p_reuse_session
	root.add_child(page)
	var toggle_entry: MenuEntry = MenuEntry.new()
	toggle_entry.name = "ToggleEntry"
	toggle_entry.entry_id = &"value_toggle"
	toggle_entry.kind = &"toggle"
	toggle_entry.value = false
	toggle_entry.label = "Toggle value"
	toggle_entry.value_text = "OFF"
	page.add_child(toggle_entry)
	var continue_entry: MenuEntry = MenuEntry.new()
	continue_entry.name = "ContinueEntry"
	continue_entry.entry_id = &"continue"
	continue_entry.label = "Continue"
	page.add_child(continue_entry)
	var back_entry: MenuEntry = MenuEntry.new()
	back_entry.name = "BackEntry"
	back_entry.entry_id = &"back"
	back_entry.label = "Back"
	page.add_child(back_entry)
	var presenter: MenuPresenter = MenuPresenter.new()
	presenter.name = "Presenter"
	presenter.view_container = items
	presenter.entry_view_scene = ENTRY_VIEW_SCENE
	root.add_child(presenter)
	_assign_owner_recursive(root, root)
	var packed: PackedScene = PackedScene.new()
	var result: Error = packed.pack(root)
	if result != OK:
		push_error("无法打包场景式子菜单测试场景 '%s'。" % p_page_id)
	root.free()
	return packed


## 构造一个根节点不是 Control 的非法场景。
func _build_non_control_scene() -> PackedScene:
	var root: Node = Node.new()
	root.name = "NotAControl"
	var packed: PackedScene = PackedScene.new()
	packed.pack(root)
	root.free()
	return packed


## 创建根菜单、根展示器、路由器、场景宿主与自动 setup 的控制器。
## 子菜单登记包含复用、非复用和仅禁输入三种代表配置。
func _mount_fixture() -> Dictionary[String, Variant]:
	var root: Control = Control.new()
	root.name = "SceneHostIntegrationRoot"
	root.size = Vector2(1280.0, 720.0)
	var base_layer: Control = Control.new()
	base_layer.name = "BaseLayer"
	base_layer.size = Vector2(1280.0, 720.0)
	base_layer.process_mode = Node.PROCESS_MODE_INHERIT
	root.add_child(base_layer)
	var base_items: VBoxContainer = VBoxContainer.new()
	base_items.name = "BaseItems"
	base_items.position = Vector2(32.0, 48.0)
	base_items.size = Vector2(360.0, 220.0)
	base_layer.add_child(base_items)
	var base_presenter: MenuPresenter = MenuPresenter.new()
	base_presenter.name = "BasePresenter"
	base_presenter.view_container = base_items
	base_presenter.entry_view_scene = ENTRY_VIEW_SCENE
	root.add_child(base_presenter)
	var router: MenuInputRouter = MenuInputRouter.new()
	router.name = "Router"
	root.add_child(router)
	var detail_scene: PackedScene = _build_submenu_scene(&"detail", true)
	var fresh_scene: PackedScene = _build_submenu_scene(&"fresh", false)
	var ambient_scene: PackedScene = _build_submenu_scene(&"ambient", true)
	var registrations: Array[MenuSceneRegistration] = [
		MenuSceneRegistration.create(&"detail", detail_scene),
		MenuSceneRegistration.create(&"fresh", fresh_scene),
		MenuSceneRegistration.create(
			&"ambient",
			ambient_scene,
			MenuSceneRegistration.ParentMode.INPUT_ONLY,
		),
	]
	var host: MenuSceneHost = MenuSceneHost.new()
	host.name = "SceneHost"
	host.base_layer = base_layer
	host.submenus = registrations
	root.add_child(host)
	var controller: MenuController = MenuController.new()
	controller.name = "Controller"
	controller.initial_page_id = &"root"
	controller.router = router
	controller.presenter = base_presenter
	controller.scene_host = host
	root.add_child(controller)
	var root_page: MenuPage = MenuPage.new()
	root_page.name = "RootPage"
	root_page.page_id = &"root"
	root_page.initial_focus_id = &"open_detail"
	controller.add_child(root_page)
	for entry_id: StringName in [&"open_detail", &"open_fresh", &"open_ambient", &"extra"]:
		var entry: MenuEntry = MenuEntry.new()
		entry.name = String(entry_id).to_pascal_case()
		entry.entry_id = entry_id
		entry.label = String(entry_id)
		root_page.add_child(entry)
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	tree.root.add_child(root)
	return {
		"root": root,
		"base_layer": base_layer,
		"base_items": base_items,
		"base_presenter": base_presenter,
		"router": router,
		"host": host,
		"controller": controller,
		"stack": controller.stack,
		"root_session": controller.stack.get_active_session(),
		"detail_registration": registrations[0],
	}


## 从 SceneTree 摘除并释放一个测试夹具。
func _unmount_fixture(p_fixture: Dictionary[String, Variant]) -> void:
	var root: Control = p_fixture["root"] as Control
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if root.get_parent() == tree.root:
		tree.root.remove_child(root)
	root.free()


## 压入一个已登记页面并返回新的活动会话。
func _push_page(
	p_stack: MenuStack,
	p_page_id: StringName,
	p_payload: Variant = null,
) -> MenuSession:
	expect_true(p_stack.push_page(p_page_id, p_payload), "成功压入页面 '%s'" % p_page_id)
	return p_stack.get_active_session()


## 返回宿主当前未被排队释放的暗化遮罩，用于检查重连后创建的新实例。
func _get_live_dim_overlay(p_host: MenuSceneHost) -> ColorRect:
	for child: Node in p_host.get_children():
		var overlay: ColorRect = child as ColorRect
		if overlay != null and not overlay.is_queued_for_deletion():
			return overlay
	return null


## 场景式宿主返回正常结果及字典数据。
func _handle_pop_value_action(_p_context: MenuContext, _p_entry: MenuEntryState) -> MenuResult:
	return MenuResult.pop({"saved": true, "level": 42})


## 场景式宿主取消并返回字符串数据。
func _handle_cancel_value_action(_p_context: MenuContext, _p_entry: MenuEntryState) -> MenuResult:
	return MenuResult.cancel_requested(&"cancelled_value")


## 控制器自动 setup 后，宿主应登记三个场景页并固定根展示器。
func test_controller_auto_attaches_and_pins_root_presenter() -> void:
	var fixture: Dictionary[String, Variant] = _mount_fixture()
	var host: MenuSceneHost = fixture["host"] as MenuSceneHost
	var controller: MenuController = fixture["controller"] as MenuController
	var presenter: MenuPresenter = fixture["base_presenter"] as MenuPresenter
	var root_session: MenuSession = fixture["root_session"] as MenuSession
	expect_true(controller.is_setup(), "控制器已自动 setup")
	expect_true(host.is_attached(), "宿主已自动 attach")
	expect_eq(host.controller, controller, "宿主指向同一控制器")
	expect_true(controller.context.has_page(&"detail"), "上下文登记 detail 场景页")
	expect_true(controller.context.has_page(&"fresh"), "上下文登记 fresh 场景页")
	expect_true(controller.context.has_page(&"ambient"), "上下文登记 ambient 场景页")
	expect_eq(controller.pages.size(), 1, "场景页不加入控制器静态页面映射")
	expect_eq(controller.stack.get_depth(), 1, "初始根页仍在栈中")
	expect_true(presenter.is_pinned_to(root_session), "根展示器固定到根会话")
	expect_eq(presenter.get_presented_session(), root_session, "根展示器显示根会话")
	expect_false(host.get_input_blocker().visible, "没有子菜单时拦截层隐藏")
	var base_layer: Control = fixture["base_layer"] as Control
	expect_eq(base_layer.process_mode, Node.PROCESS_MODE_INHERIT, "没有子菜单时基础层处理模式不变")
	_unmount_fixture(fixture)


## 压入场景子菜单后，父会话状态保留、基础层冻结且输入拦截层位于顶层下方。
func test_frozen_child_preserves_parent_state_and_blocks_pointer() -> void:
	var fixture: Dictionary[String, Variant] = _mount_fixture()
	var host: MenuSceneHost = fixture["host"] as MenuSceneHost
	var stack: MenuStack = fixture["stack"] as MenuStack
	var root_session: MenuSession = fixture["root_session"] as MenuSession
	var base_layer: Control = fixture["base_layer"] as Control
	var base_items: VBoxContainer = fixture["base_items"] as VBoxContainer
	var presenter: MenuPresenter = fixture["base_presenter"] as MenuPresenter
	expect_true(root_session.set_focus(&"open_fresh"), "先移动根页焦点")
	expect_true(root_session.set_entry_value(&"open_detail", &"kept"), "先修改根页条目值")
	var original_view: Node = base_items.get_child(0)
	var original_view_count: int = base_items.get_child_count()
	var detail_session: MenuSession = _push_page(stack, &"detail")
	var detail_root: Control = host.get_layer_root(detail_session)
	expect_not_null(detail_root, "活动 detail 会话有场景根节点")
	expect_true(detail_root.visible, "顶层子菜单可见")
	expect_eq(detail_root.process_mode, Node.PROCESS_MODE_INHERIT, "顶层保留原处理模式")
	expect_eq(base_layer.process_mode, Node.PROCESS_MODE_DISABLED, "FROZEN 冻结基础层")
	expect_same(presenter, fixture["base_presenter"] as Object, "根展示器实例未替换")
	expect_true(presenter.is_pinned_to(root_session), "根展示器继续固定到根会话")
	expect_eq(root_session.state.focus_id, &"open_fresh", "父焦点保持")
	expect_eq(root_session.state.find_entry(&"open_detail").value, &"kept", "父条目值保持")
	expect_eq(base_items.get_child_count(), original_view_count, "根视图数量未变化")
	expect_same(base_items.get_child(0), original_view, "根视图实例未重建")
	expect_eq(stack.get_active_session().state.focus_id, &"continue", "顶层有独立的初始焦点")
	var blocker: Control = host.get_input_blocker()
	expect_true(blocker.visible, "顶层存在时输入拦截层可见")
	expect_eq(blocker.mouse_filter, Control.MOUSE_FILTER_STOP, "拦截层停止鼠标事件")
	expect_eq(detail_root.get_parent(), host, "子菜单场景挂在宿主下")
	expect_eq(blocker.get_index() + 1, detail_root.get_index(), "拦截层紧贴顶层子菜单下方")
	_unmount_fixture(fixture)


## 返回父层时恢复基础层与焦点，复用模式应取回同一实例、会话和条目状态。
func test_pop_restores_parent_and_reuses_same_layer() -> void:
	var fixture: Dictionary[String, Variant] = _mount_fixture()
	var host: MenuSceneHost = fixture["host"] as MenuSceneHost
	var stack: MenuStack = fixture["stack"] as MenuStack
	var root_session: MenuSession = fixture["root_session"] as MenuSession
	var base_layer: Control = fixture["base_layer"] as Control
	var presenter: MenuPresenter = fixture["base_presenter"] as MenuPresenter
	var activated: Array[MenuSession] = []
	var deactivated: Array[MenuSession] = []
	host.layer_activated.connect(
		func(_p_page_id: StringName, _p_root: Control, p_session: MenuSession) -> void:
			activated.append(p_session)
	)
	host.layer_deactivated.connect(
		func(_p_page_id: StringName, _p_root: Control, p_session: MenuSession) -> void:
			deactivated.append(p_session)
	)
	var first_session: MenuSession = _push_page(stack, &"detail")
	var first_root: Control = host.get_layer_root(first_session)
	expect_eq(activated.size(), 1, "首次打开激活一层")
	expect_same(activated[0], first_session, "激活通知携带正确会话")
	expect_true(first_session.set_focus(&"value_toggle"), "改变子层焦点")
	expect_true(first_session.set_entry_value(&"value_toggle", true), "改变子层条目值")
	expect_true(stack.pop(), "弹出子菜单")
	expect_eq(deactivated.size(), 1, "弹出时停用一层")
	expect_same(deactivated[0], first_session, "停用通知携带正确会话")
	expect_same(stack.get_active_session(), root_session, "根会话重新成为活动会话")
	expect_eq(base_layer.process_mode, Node.PROCESS_MODE_INHERIT, "基础层处理模式恢复")
	expect_false(host.get_input_blocker().visible, "返回根页后拦截层隐藏")
	expect_false(first_root.visible, "复用层返回后隐藏")
	expect_eq(first_root.process_mode, Node.PROCESS_MODE_DISABLED, "复用层返回后停用")
	expect_true(presenter.is_pinned_to(root_session), "根展示器重新显示根会话")
	expect_eq(host.get_layer_count(&"detail"), 1, "复用层仍被保留")
	var second_session: MenuSession = _push_page(stack, &"detail")
	expect_same(second_session, first_session, "再次打开取回同一会话")
	expect_same(host.get_layer_root(second_session), first_root, "再次打开取回同一场景根")
	expect_true(second_session.state.find_entry(&"value_toggle").value, "复用后条目值保留")
	expect_eq(second_session.state.focus_id, &"value_toggle", "复用后焦点保留")
	var move_result: MenuResult = second_session.handle_intent(MenuIntent.move(Vector2i.DOWN))
	expect_true(move_result.kind != MenuResult.Kind.NONE, "复用会话仍可导航")
	expect_eq(activated.size(), 2, "复用时再次发出激活通知")
	expect_eq(host.get_layer_count(&"detail"), 1, "复用不会新增实例")
	expect_eq(base_layer.process_mode, Node.PROCESS_MODE_DISABLED, "再次打开重新冻结基础层")
	expect_eq(presenter.get_presented_session(), root_session, "根展示器仍在后台保留根会话")
	_unmount_fixture(fixture)


## 非复用模式弹出时释放实例和会话，再次打开创建全新的活动层。
func test_no_reuse_releases_then_creates_new_layer() -> void:
	var fixture: Dictionary[String, Variant] = _mount_fixture()
	var host: MenuSceneHost = fixture["host"] as MenuSceneHost
	var stack: MenuStack = fixture["stack"] as MenuStack
	var activated_roots: Array[Control] = []
	var released_roots: Array[Control] = []
	var released_ids: Array[StringName] = []
	host.layer_activated.connect(
		func(_p_page_id: StringName, p_root: Control, _p_session: MenuSession) -> void:
			activated_roots.append(p_root)
	)
	host.layer_released.connect(
		func(p_page_id: StringName, p_root: Control) -> void:
			released_ids.append(p_page_id)
			released_roots.append(p_root)
	)
	var first_session: MenuSession = _push_page(stack, &"fresh")
	var first_root: Control = host.get_layer_root(first_session)
	expect_true(first_session.set_entry_value(&"value_toggle", true), "修改一次性子层状态")
	expect_true(stack.pop(), "弹出非复用子菜单")
	expect_eq(host.get_layer_count(&"fresh"), 0, "非复用层弹出后不计入保留层数")
	expect_null(host.get_layer_root(first_session), "被释放会话不再映射场景")
	expect_false(first_root.visible, "被释放场景已隐藏")
	expect_null(first_root.get_parent(), "被释放场景已从宿主摘除")
	expect_true(first_root.is_queued_for_deletion(), "被释放场景进入删除队列")
	expect_eq(released_roots.size(), 1, "释放通知发出一次")
	expect_same(released_roots[0], first_root, "释放通知携带原场景根")
	expect_eq(released_ids, [&"fresh"] as Array[StringName], "释放通知携带页面标识")
	var second_session: MenuSession = _push_page(stack, &"fresh")
	var second_root: Control = host.get_layer_root(second_session)
	expect_ne(second_session, first_session, "再次打开得到新会话")
	expect_ne(second_root, first_root, "再次打开得到新场景根")
	expect_eq(host.get_layer_count(&"fresh"), 1, "此时只保留一个新活动层")
	expect_eq(second_session.state.find_entry(&"value_toggle").value, false, "新会话从初始值开始")
	expect_eq(activated_roots.size(), 2, "新实例再次激活")
	_unmount_fixture(fixture)


## INPUT_ONLY 只阻止下层接收菜单输入，不冻结基础层或下层场景的节点处理。
func test_input_only_parent_mode_restores_processing() -> void:
	var fixture: Dictionary[String, Variant] = _mount_fixture()
	var host: MenuSceneHost = fixture["host"] as MenuSceneHost
	var stack: MenuStack = fixture["stack"] as MenuStack
	var base_layer: Control = fixture["base_layer"] as Control
	var ambient_session: MenuSession = _push_page(stack, &"ambient")
	var ambient_root: Control = host.get_layer_root(ambient_session)
	expect_eq(base_layer.process_mode, Node.PROCESS_MODE_INHERIT, "INPUT_ONLY 不冻结基础层")
	expect_eq(ambient_root.process_mode, Node.PROCESS_MODE_INHERIT, "INPUT_ONLY 顶层保持处理")
	expect_true(host.get_input_blocker().visible, "INPUT_ONLY 仍使用输入拦截层")
	var detail_session: MenuSession = _push_page(stack, &"detail")
	var detail_root: Control = host.get_layer_root(detail_session)
	expect_eq(base_layer.process_mode, Node.PROCESS_MODE_DISABLED, "其上 FROZEN 层仍冻结基础层")
	expect_eq(ambient_root.process_mode, Node.PROCESS_MODE_DISABLED, "其上 FROZEN 层冻结下层场景")
	expect_eq(detail_root.process_mode, Node.PROCESS_MODE_INHERIT, "新顶层保持处理")
	expect_true(stack.pop(), "弹出 FROZEN 顶层")
	expect_same(stack.get_active_session(), ambient_session, "回到 INPUT_ONLY 顶层")
	expect_eq(base_layer.process_mode, Node.PROCESS_MODE_INHERIT, "基础层恢复运行")
	expect_eq(ambient_root.process_mode, Node.PROCESS_MODE_INHERIT, "INPUT_ONLY 下层恢复处理")
	expect_true(ambient_root.visible, "INPUT_ONLY 下层恢复可见活动")
	_unmount_fixture(fixture)


## 同一个场景可以递归叠加多层，每层都有独立根节点、会话和状态。
func test_same_scene_can_recurse_with_distinct_layers() -> void:
	var fixture: Dictionary[String, Variant] = _mount_fixture()
	var host: MenuSceneHost = fixture["host"] as MenuSceneHost
	var stack: MenuStack = fixture["stack"] as MenuStack
	var root_session: MenuSession = fixture["root_session"] as MenuSession
	var first_session: MenuSession = _push_page(stack, &"detail")
	var first_root: Control = host.get_layer_root(first_session)
	expect_true(first_session.set_focus(&"value_toggle"), "第一层改变焦点")
	expect_true(first_session.set_entry_value(&"value_toggle", true), "第一层改变条目值")
	var second_session: MenuSession = _push_page(stack, &"detail")
	var second_root: Control = host.get_layer_root(second_session)
	expect_eq(stack.get_depth(), 3, "相同页面递归后栈深度为三")
	expect_ne(second_session, first_session, "递归层不复用正在使用的会话")
	expect_ne(second_root, first_root, "递归层创建独立场景实例")
	expect_eq(host.get_layer_count(&"detail"), 2, "递归保留两个活动实例")
	expect_eq(second_session.state.focus_id, &"continue", "递归层使用自己的初始焦点")
	expect_eq(second_session.state.find_entry(&"value_toggle").value, false, "递归层初始值与第一层独立")
	expect_true(first_root.visible, "被覆盖的递归层仍然可见")
	expect_eq(first_root.process_mode, Node.PROCESS_MODE_DISABLED, "被覆盖的递归层冻结")
	expect_true(second_root.visible, "递归顶层可见")
	expect_eq(second_root.process_mode, Node.PROCESS_MODE_INHERIT, "递归顶层可处理")
	expect_true(first_session.state.find_entry(&"value_toggle").value, "第一层状态未被第二层修改")
	expect_true(stack.pop(), "弹出递归顶层一次")
	expect_same(stack.get_active_session(), first_session, "回到第一层会话")
	expect_true(first_root.visible, "第一层重新可见")
	expect_eq(first_root.process_mode, Node.PROCESS_MODE_INHERIT, "第一层恢复处理")
	expect_false(second_root.visible, "第二层进入隐藏复用池")
	expect_eq(second_root.process_mode, Node.PROCESS_MODE_DISABLED, "第二层进入停用复用池")
	expect_eq(first_session.state.focus_id, &"value_toggle", "第一层焦点保持")
	expect_true(first_session.state.find_entry(&"value_toggle").value, "第一层条目值保持")
	expect_true(stack.pop(), "弹出第一层，返回根页")
	expect_same(stack.get_active_session(), root_session, "根会话恢复活动")
	expect_eq(host.get_layer_count(&"detail"), 2, "两层都进入空闲池保留")
	var reused_session: MenuSession = _push_page(stack, &"detail")
	expect_same(reused_session, first_session, "再次打开优先取回最近归还的第一层")
	expect_same(host.get_layer_root(reused_session), first_root, "取回第一层的同一个根节点")
	expect_eq(reused_session.state.focus_id, &"value_toggle", "取回层保留此前焦点")
	_unmount_fixture(fixture)


## 较深递归中逐层返回时，每层的焦点、值和可见性都按栈顺序恢复。
func test_deep_nesting_restores_each_layer_in_order() -> void:
	var fixture: Dictionary[String, Variant] = _mount_fixture()
	var host: MenuSceneHost = fixture["host"] as MenuSceneHost
	var stack: MenuStack = fixture["stack"] as MenuStack
	var sessions: Array[MenuSession] = []
	var roots: Array[Control] = []
	for index: int in range(5):
		var session: MenuSession = _push_page(stack, &"detail")
		var root: Control = host.get_layer_root(session)
		sessions.append(session)
		roots.append(root)
		var layer_value: bool = index % 2 == 0
		expect_true(session.set_entry_value(&"value_toggle", layer_value), "设置第 %d 层独立值" % index)
		expect_true(session.set_focus(&"back"), "设置第 %d 层焦点为 back" % index)
	expect_eq(stack.get_depth(), 6, "根页加五层场景子菜单")
	expect_eq(host.get_layer_count(&"detail"), 5, "存在五个互不相同的详情实例")
	for index: int in range(sessions.size()):
		var expected_mode: Node.ProcessMode = (
			Node.PROCESS_MODE_INHERIT
			if index == sessions.size() - 1
			else Node.PROCESS_MODE_DISABLED
		)
		expect_eq(roots[index].process_mode, expected_mode, "第 %d 层冻结状态正确" % index)
	for index: int in range(sessions.size() - 1, -1, -1):
		expect_same(stack.get_active_session(), sessions[index], "当前顶层为第 %d 层" % index)
		expect_true(roots[index].visible, "第 %d 层顶层可见" % index)
		expect_eq(roots[index].process_mode, Node.PROCESS_MODE_INHERIT, "第 %d 层顶层运行" % index)
		expect_eq(
			sessions[index].state.find_entry(&"value_toggle").value,
			index % 2 == 0,
			"第 %d 层值正确" % index,
		)
		expect_eq(sessions[index].state.focus_id, &"back", "第 %d 层焦点仍为 back" % index)
		expect_true(stack.pop(), "弹出第 %d 层" % index)
	expect_eq(stack.get_depth(), 1, "全部子层弹出后只剩根页")
	expect_eq(host.get_layer_count(&"detail"), 5, "五层均可复用保留")
	_unmount_fixture(fixture)


## 场景页面通过 payload 创建会话，复用实例再次打开时不替换其旧状态。
func test_payload_is_delivered_when_new_scene_session_is_created() -> void:
	var fixture: Dictionary[String, Variant] = _mount_fixture()
	var host: MenuSceneHost = fixture["host"] as MenuSceneHost
	var stack: MenuStack = fixture["stack"] as MenuStack
	var payload: Dictionary[String, Variant] = {"tab": &"audio", "levels": [30, 80]}
	var session: MenuSession = _push_page(stack, &"detail", payload)
	var root: Control = host.get_layer_root(session)
	expect_eq(root.call("get_received_payload"), payload, "新场景收到完整 payload")
	expect_true(session.set_entry_value(&"value_toggle", true), "保存已分配状态")
	expect_true(stack.pop(), "先返回根页")
	var other_payload: Dictionary[String, Variant] = {"tab": &"video"}
	var reused: MenuSession = _push_page(stack, &"detail", other_payload)
	expect_same(reused, session, "复用模式仍返回原会话")
	var reused_root: Control = host.get_layer_root(reused)
	expect_eq(reused_root.call("get_received_payload"), payload, "复用不重新触发创建载荷")
	expect_true(reused.state.find_entry(&"value_toggle").value, "复用保留已有状态")
	expect_true(stack.pop(), "返回根页")
	var fresh: MenuSession = _push_page(stack, &"fresh", other_payload)
	var fresh_root: Control = host.get_layer_root(fresh)
	expect_eq(fresh_root.call("get_received_payload"), other_payload, "全新实例收到本次 payload")
	_unmount_fixture(fixture)


## 动作返回值和取消状态通过共享栈通知原父会话，同时按栈规则恢复场景层。
func test_return_values_and_cancelled_flag_reach_parent() -> void:
	var fixture: Dictionary[String, Variant] = _mount_fixture()
	var host: MenuSceneHost = fixture["host"] as MenuSceneHost
	var controller: MenuController = fixture["controller"] as MenuController
	var stack: MenuStack = fixture["stack"] as MenuStack
	var root_session: MenuSession = fixture["root_session"] as MenuSession
	expect_true(
		controller.context.register_page_action(&"detail", &"continue", _handle_pop_value_action),
		"注册正常返回值动作",
	)
	expect_true(
		controller.context.register_page_action(&"detail", &"back", _handle_cancel_value_action),
		"注册取消返回值动作",
	)
	var events: Array[Dictionary] = []
	stack.submenu_returned.connect(
		func(
			p_child_page_id: StringName,
			p_child: MenuSession,
			p_parent: MenuSession,
			p_value: Variant,
			p_cancelled: bool,
		) -> void:
			events.append({
				"page": p_child_page_id,
				"child": p_child,
				"parent": p_parent,
				"value": p_value,
				"cancelled": p_cancelled,
			})
	)
	var child: MenuSession = _push_page(stack, &"detail")
	expect_eq(stack.dispatch(MenuIntent.confirm()).kind, MenuResult.Kind.POP, "确认动作正常弹出")
	expect_eq(stack.get_depth(), 1, "正常返回后回到根页")
	expect_eq(events.size(), 1, "正常返回通知一次")
	if events.size() == 1:
		expect_eq(events[0]["page"], &"detail", "通知携带子页面标识")
		expect_same(events[0]["child"] as Object, child, "通知携带子会话")
		expect_same(events[0]["parent"] as Object, root_session, "通知携带父会话")
		expect_eq(events[0]["value"], {"saved": true, "level": 42}, "通知携带返回值")
		expect_eq(events[0]["cancelled"], false, "正常返回 cancelled 为 false")
	expect_eq(host.get_layer_count(&"detail"), 1, "正常返回后复用层保留")
	var cancelled_child: MenuSession = _push_page(stack, &"detail")
	expect_same(cancelled_child, child, "取回复用会话")
	expect_true(cancelled_child.set_focus(&"back"), "聚焦取消动作")
	expect_eq(
		stack.dispatch(MenuIntent.confirm()).kind,
		MenuResult.Kind.CANCEL_REQUESTED,
		"动作返回取消结果",
	)
	expect_eq(events.size(), 2, "取消返回通知一次")
	if events.size() == 2:
		expect_eq(events[1]["value"], &"cancelled_value", "取消携带自己的返回值")
		expect_eq(events[1]["cancelled"], true, "取消返回 cancelled 为 true")
		expect_same(events[1]["parent"] as Object, root_session, "取消通知父会话正确")
	_push_page(stack, &"detail")
	expect_true(stack.pop(), "外部直接弹出场景层")
	expect_eq(events.size(), 3, "外部弹出也发出子菜单返回")
	if events.size() == 3:
		expect_null(events[2]["value"], "外部弹出默认无返回值")
		expect_eq(events[2]["cancelled"], false, "调用栈 pop 作为正常返回通知父层")
	expect_eq(host.get_layer_count(&"detail"), 1, "弹出仍保留复用实例")
	_unmount_fixture(fixture)


## 目标场景缺页、页面标识不匹配或根节点不是 Control 时压栈失败且不遗留层。
func test_invalid_registered_scenes_fail_without_partial_layers() -> void:
	var fixture: Dictionary[String, Variant] = _mount_fixture()
	var host: MenuSceneHost = fixture["host"] as MenuSceneHost
	var stack: MenuStack = fixture["stack"] as MenuStack
	var root_session: MenuSession = fixture["root_session"] as MenuSession
	var base_layer: Control = fixture["base_layer"] as Control
	var child_count_before: int = host.get_child_count()
	var mismatch_scene: PackedScene = _build_submenu_scene(&"wrong_internal_id", true)
	expect_true(host.register_submenu(&"broken_id", mismatch_scene), "可以先登记结构不匹配的场景")
	expect_false(stack.push_page(&"broken_id"), "内部 page_id 不匹配时压栈失败")
	expect_eq(stack.get_depth(), 1, "失败后栈深度不变")
	expect_same(stack.get_active_session(), root_session, "失败后根会话仍活动")
	expect_eq(host.get_layer_count(&"broken_id"), 0, "失败不留下活动或空闲层")
	expect_eq(host.get_child_count(), child_count_before, "失败实例立即清理，不留在宿主下")
	expect_eq(base_layer.process_mode, Node.PROCESS_MODE_INHERIT, "失败不冻结基础层")
	expect_false(host.get_input_blocker().visible, "失败不显示输入拦截层")
	expect_true(host.unregister_submenu(&"broken_id"), "无效登记仍可正常注销")
	expect_true(host.register_submenu(&"not_control", _build_non_control_scene()), "登记非 Control 根场景")
	expect_false(stack.push_page(&"not_control"), "根节点不是 Control 时压栈失败")
	expect_eq(stack.get_depth(), 1, "非 Control 场景不改变栈")
	expect_eq(host.get_layer_count(&"not_control"), 0, "非 Control 场景不创建层")
	expect_eq(host.get_child_count(), child_count_before, "非 Control 场景未挂在宿主下")
	_unmount_fixture(fixture)


## 登记冲突、重复、空值与控制器既有页面冲突均被拒绝，失败的 attach 完整回滚。
func test_registration_and_attach_failures_roll_back_cleanly() -> void:
	var fixture: Dictionary[String, Variant] = _mount_fixture()
	var host: MenuSceneHost = fixture["host"] as MenuSceneHost
	var controller: MenuController = fixture["controller"] as MenuController
	var root: Control = fixture["root"] as Control
	expect_false(host.register_submenu(&"", _build_submenu_scene(&"nameless", true)), "拒绝空页面标识")
	expect_false(host.register_submenu(&"detail", _build_submenu_scene(&"detail", true)), "拒绝重复登记")
	expect_false(host.register_submenu(&"no_scene", null), "拒绝空场景")
	expect_false(host.register_submenu(&"root", _build_submenu_scene(&"root", true)), "拒绝与静态控制器页面冲突")
	var other_scene: PackedScene = _build_submenu_scene(&"other", true)
	var conflicting_host: MenuSceneHost = MenuSceneHost.new()
	root.add_child(conflicting_host)
	conflicting_host.submenus = [
		MenuSceneRegistration.create(&"other", other_scene),
		MenuSceneRegistration.create(&"root", other_scene),
	]
	expect_false(conflicting_host.attach(controller), "含既有页面冲突的宿主 attach 失败")
	expect_false(conflicting_host.is_attached(), "失败的宿主不保留连接状态")
	expect_false(controller.context.has_page(&"other"), "失败前已登记的 other 被回滚")
	expect_true(controller.context.has_page(&"detail"), "原宿主登记不受失败影响")
	expect_true(host.is_attached(), "原宿主仍保持连接")
	conflicting_host.submenus = [
		MenuSceneRegistration.create(&"other", other_scene),
		MenuSceneRegistration.create(&"other", _build_submenu_scene(&"other", false)),
	]
	expect_false(conflicting_host.attach(controller), "同一列表内重复页面使 attach 失败")
	expect_false(controller.context.has_page(&"other"), "重复失败后仍无残留上下文页面")
	expect_false(conflicting_host.is_attached(), "重复失败后宿主仍未连接")
	conflicting_host.queue_free()
	_unmount_fixture(fixture)


## 活动层阻止注销与断开。[br]
## 回到空闲后可清理、重新登记并完整重连。
func test_unregister_detach_and_reattach_lifecycle() -> void:
	var fixture: Dictionary[String, Variant] = _mount_fixture()
	var host: MenuSceneHost = fixture["host"] as MenuSceneHost
	var controller: MenuController = fixture["controller"] as MenuController
	var stack: MenuStack = fixture["stack"] as MenuStack
	var root_session: MenuSession = fixture["root_session"] as MenuSession
	var base_layer: Control = fixture["base_layer"] as Control
	var presenter: MenuPresenter = fixture["base_presenter"] as MenuPresenter
	_push_page(stack, &"detail")
	expect_false(host.unregister_submenu(&"detail"), "活动场景层存在时拒绝注销")
	expect_true(controller.context.has_page(&"detail"), "拒绝注销后上下文仍保留页面")
	expect_false(host.detach(), "活动场景层存在时拒绝 detach")
	expect_true(host.is_attached(), "拒绝 detach 后仍连接")
	expect_true(stack.pop(), "先返回根页")
	expect_true(host.unregister_submenu(&"detail"), "空闲后可注销场景子菜单")
	expect_false(controller.context.has_page(&"detail"), "注销后移除上下文页面")
	expect_eq(host.get_layer_count(&"detail"), 0, "注销释放该页面全部空闲实例")
	expect_false(stack.push_page(&"detail"), "注销后不能再压入 detail")
	expect_true(
		host.register_submenu(&"detail", _build_submenu_scene(&"detail", true)),
		"运行时可以重新登记同名页面",
	)
	expect_true(controller.context.has_page(&"detail"), "重新登记恢复上下文页面")
	var runtime_session: MenuSession = _push_page(stack, &"detail")
	expect_not_null(host.get_layer_root(runtime_session), "重新登记后可以打开运行时会话")
	expect_false(host.detach(), "再次有活动层时仍拒绝 detach")
	expect_true(stack.pop(), "再次回到根页")
	expect_true(host.detach(), "只有空闲层时可以 detach")
	expect_false(host.is_attached(), "detach 清除连接状态")
	expect_false(controller.context.has_page(&"detail"), "detach 注销全部宿主页面")
	expect_eq(host.get_layer_count(&"detail"), 0, "detach 释放全部空闲实例")
	expect_null(host.get_input_blocker(), "detach 清理输入拦截层")
	expect_eq(base_layer.process_mode, Node.PROCESS_MODE_INHERIT, "detach 恢复基础层处理模式")
	expect_null(presenter.get_pinned_session(), "detach 后根展示器不再固定")
	expect_same(presenter.stack, stack, "detach 后根展示器改回普通栈绑定")
	expect_same(stack.get_active_session(), root_session, "detach 后根会话仍活动")
	expect_true(host.attach(controller), "同一宿主可重新连接控制器")
	expect_true(host.is_attached(), "重连后恢复连接状态")
	expect_true(controller.context.has_page(&"detail"), "重连恢复检查器中声明的场景页")
	var reattached_session: MenuSession = _push_page(stack, &"detail")
	expect_not_null(host.get_layer_root(reattached_session), "重连后可重新创建场景层")
	expect_eq(base_layer.process_mode, Node.PROCESS_MODE_DISABLED, "重连后正常冻结基础层")
	_unmount_fixture(fixture)


## 默认不暗化。[br]
## 设置浓度后，遮罩随场景栈显示并位于下层与拦截层之间。
func test_parent_dim_overlay_follows_active_scene_layers() -> void:
	var fixture: Dictionary[String, Variant] = _mount_fixture()
	var host: MenuSceneHost = fixture["host"] as MenuSceneHost
	var stack: MenuStack = fixture["stack"] as MenuStack
	var blocker: Control = host.get_input_blocker()
	var overlay: ColorRect = host.get_node_or_null("MenuSceneParentDimOverlay") as ColorRect
	expect_not_null(overlay, "接入后宿主创建专用暗化遮罩")
	if overlay == null:
		_unmount_fixture(fixture)
		return
	expect_eq(host.parent_dim_opacity, 0.0, "父层暗化浓度默认是 0")
	expect_false(overlay.visible, "根页没有子菜单时不显示遮罩")
	expect_eq(overlay.color, Color(0.0, 0.0, 0.0, 0.0), "默认遮罩完全透明")
	expect_eq(overlay.mouse_filter, Control.MOUSE_FILTER_IGNORE, "遮罩不拦截鼠标")
	expect_eq(overlay.focus_mode, Control.FOCUS_NONE, "遮罩不获取焦点")
	expect_eq(overlay.anchor_left, 0.0, "遮罩左锚点为 0")
	expect_eq(overlay.anchor_top, 0.0, "遮罩上锚点为 0")
	expect_eq(overlay.anchor_right, 1.0, "遮罩右锚点为 1")
	expect_eq(overlay.anchor_bottom, 1.0, "遮罩下锚点为 1")
	expect_eq(overlay.offset_left, 0.0, "遮罩左偏移为 0")
	expect_eq(overlay.offset_top, 0.0, "遮罩上偏移为 0")
	expect_eq(overlay.offset_right, 0.0, "遮罩右偏移为 0")
	expect_eq(overlay.offset_bottom, 0.0, "遮罩下偏移为 0")
	host.parent_dim_opacity = 0.5
	expect_false(overlay.visible, "只在根页时即使设置浓度也不显示遮罩")
	expect_true(is_equal_approx(overlay.color.a, 0.5), "根页时也会记录新的遮罩浓度")
	var detail_session: MenuSession = _push_page(stack, &"detail")
	var detail_root: Control = host.get_layer_root(detail_session)
	expect_true(overlay.visible, "打开子菜单后显示父层遮罩")
	expect_true(is_equal_approx(overlay.color.a, 0.5), "遮罩透明度匹配设置")
	expect_true(is_zero_approx(overlay.color.r), "遮罩红色分量为 0")
	expect_true(is_zero_approx(overlay.color.g), "遮罩绿色分量为 0")
	expect_true(is_zero_approx(overlay.color.b), "遮罩蓝色分量为 0")
	expect_eq(overlay.get_index() + 1, blocker.get_index(), "遮罩紧邻输入拦截层下方")
	expect_eq(blocker.get_index() + 1, detail_root.get_index(), "拦截层仍紧邻顶层场景下方")
	expect_eq(detail_root.modulate, Color.WHITE, "不直接改变子菜单根节点的透明度")
	var base_layer: Control = fixture["base_layer"] as Control
	expect_eq(base_layer.modulate, Color.WHITE, "不直接改变父层的 modulate")
	expect_eq(overlay.get_parent(), host, "遮罩由宿主直接持有")
	var fresh_session: MenuSession = _push_page(stack, &"fresh")
	var fresh_root: Control = host.get_layer_root(fresh_session)
	expect_true(overlay.visible, "叠上第二层子菜单时仍显示同一遮罩")
	expect_same(host.get_node("MenuSceneParentDimOverlay"), overlay, "多层叠加不会重复创建遮罩")
	expect_true(detail_root.get_index() < overlay.get_index(), "被覆盖的下层位于遮罩下方")
	expect_eq(overlay.get_index() + 1, blocker.get_index(), "多层时遮罩仍在拦截层下方")
	expect_eq(blocker.get_index() + 1, fresh_root.get_index(), "多层时只有最顶层在拦截层上方")
	expect_true(stack.pop(), "返回上一层子菜单")
	expect_true(overlay.visible, "回到下层子菜单时保持父层暗化")
	expect_eq(overlay.get_index() + 1, blocker.get_index(), "回到下层后遮罩仍紧邻拦截层")
	expect_eq(blocker.get_index() + 1, detail_root.get_index(), "回到下层后拦截层仍紧邻顶层")
	expect_true(stack.pop(), "返回根页")
	expect_false(overlay.visible, "回到根页后隐藏遮罩")
	expect_false(blocker.visible, "回到根页后隐藏拦截层")
	_unmount_fixture(fixture)


## 子菜单打开期间可即时调整遮罩浓度，越界输入被限制到 0 和 1。
func test_parent_dim_opacity_updates_while_child_is_open() -> void:
	var fixture: Dictionary[String, Variant] = _mount_fixture()
	var host: MenuSceneHost = fixture["host"] as MenuSceneHost
	var stack: MenuStack = fixture["stack"] as MenuStack
	var blocker: Control = host.get_input_blocker()
	var base_layer: Control = fixture["base_layer"] as Control
	var overlay: ColorRect = host.get_node_or_null("MenuSceneParentDimOverlay") as ColorRect
	expect_not_null(overlay, "接入后存在遮罩")
	if overlay == null:
		_unmount_fixture(fixture)
		return
	var detail_session: MenuSession = _push_page(stack, &"detail")
	var detail_root: Control = host.get_layer_root(detail_session)
	expect_false(overlay.visible, "浓度为 0 时即使有子菜单也不显示遮罩")
	expect_eq(blocker.get_index() + 1, detail_root.get_index(), "无遮罩时拦截层仍紧邻顶层")
	host.parent_dim_opacity = 0.35
	expect_true(overlay.visible, "从 0 调高后立即显示遮罩")
	expect_true(is_equal_approx(overlay.color.a, 0.35), "立即应用新的半透明浓度")
	expect_true(is_zero_approx(overlay.color.r), "运行中调整仍保持黑色")
	expect_eq(overlay.get_index() + 1, blocker.get_index(), "运行中显示后遮罩位于拦截层下方")
	expect_eq(blocker.get_index() + 1, detail_root.get_index(), "运行中显示后顶层仍位于最上方")
	expect_eq(base_layer.process_mode, Node.PROCESS_MODE_DISABLED, "仅调整透明度不改变暂停策略")
	expect_eq(detail_root.modulate, Color.WHITE, "仅调整透明度不修改顶层 modulate")
	host.parent_dim_opacity = -1.5
	expect_eq(host.parent_dim_opacity, 0.0, "小于 0 的浓度限制为 0")
	expect_false(overlay.visible, "浓度降到 0 后立即隐藏遮罩")
	expect_true(blocker.visible, "隐藏遮罩不影响输入拦截层")
	expect_eq(blocker.get_index() + 1, detail_root.get_index(), "隐藏遮罩后顶层位置仍正确")
	host.parent_dim_opacity = 2.0
	expect_eq(host.parent_dim_opacity, 1.0, "大于 1 的浓度限制为 1")
	expect_true(overlay.visible, "调高到最大值后显示遮罩")
	expect_true(is_equal_approx(overlay.color.a, 1.0), "最大浓度是不透明纯黑")
	expect_eq(overlay.get_index() + 1, blocker.get_index(), "最大值时遮罩位于拦截层下方")
	expect_eq(blocker.get_index() + 1, detail_root.get_index(), "最大值时顶层仍位于最上方")
	host.parent_dim_opacity = 0.0
	host.parent_dim_opacity = 0.6
	expect_true(overlay.visible, "从 0 再次调高时恢复显示")
	expect_true(is_equal_approx(overlay.color.a, 0.6), "重复切换后仍使用最新浓度")
	expect_eq(overlay.get_index() + 1, blocker.get_index(), "重复切换后遮罩顺序仍正确")
	expect_eq(blocker.get_index() + 1, detail_root.get_index(), "重复切换后顶层顺序仍正确")
	_unmount_fixture(fixture)


## 仅禁输入模式也可暗化。[br]
## 断开连接释放遮罩，重连创建独立的新实例。
func test_parent_dim_overlay_supports_input_only_and_reattach() -> void:
	var fixture: Dictionary[String, Variant] = _mount_fixture()
	var host: MenuSceneHost = fixture["host"] as MenuSceneHost
	var controller: MenuController = fixture["controller"] as MenuController
	var stack: MenuStack = fixture["stack"] as MenuStack
	var base_layer: Control = fixture["base_layer"] as Control
	host.parent_dim_opacity = 0.4
	var overlay: ColorRect = host.get_node_or_null("MenuSceneParentDimOverlay") as ColorRect
	expect_not_null(overlay, "接入后存在遮罩")
	if overlay == null:
		_unmount_fixture(fixture)
		return
	var blocker: Control = host.get_input_blocker()
	var ambient_session: MenuSession = _push_page(stack, &"ambient")
	var ambient_root: Control = host.get_layer_root(ambient_session)
	expect_eq(base_layer.process_mode, Node.PROCESS_MODE_INHERIT, "INPUT_ONLY 不冻结基础层")
	expect_eq(ambient_root.process_mode, Node.PROCESS_MODE_INHERIT, "INPUT_ONLY 不冻结顶层")
	expect_true(blocker.visible, "INPUT_ONLY 仍拦截下层鼠标")
	expect_true(overlay.visible, "INPUT_ONLY 子菜单也可暗化背景")
	expect_true(is_equal_approx(overlay.color.a, 0.4), "INPUT_ONLY 使用配置的遮罩浓度")
	expect_eq(overlay.get_index() + 1, blocker.get_index(), "INPUT_ONLY 的遮罩位于拦截层下方")
	expect_eq(blocker.get_index() + 1, ambient_root.get_index(), "INPUT_ONLY 的顶层位于最上方")
	expect_eq(base_layer.modulate, Color.WHITE, "INPUT_ONLY 不改变基础层透明度")
	expect_eq(ambient_root.modulate, Color.WHITE, "INPUT_ONLY 不改变顶层透明度")
	expect_false(host.detach(), "仍有活动场景层时不能断开")
	expect_true(overlay.visible, "拒绝断开后遮罩继续显示")
	expect_true(stack.pop(), "返回根页以便断开")
	expect_false(overlay.visible, "返回根页后 INPUT_ONLY 遮罩隐藏")
	expect_true(host.detach(), "没有活动场景层时可以断开")
	expect_null(host.get_input_blocker(), "断开后清除输入拦截层引用")
	expect_true(overlay.is_queued_for_deletion(), "断开后释放遮罩")
	expect_true(host.attach(controller), "同一宿主可以重新接入")
	var new_overlay: ColorRect = _get_live_dim_overlay(host)
	expect_not_null(new_overlay, "重连后创建新的遮罩实例")
	if new_overlay == null:
		_unmount_fixture(fixture)
		return
	expect_false(new_overlay == overlay, "重连后的遮罩不是待释放的旧实例")
	expect_true(is_equal_approx(new_overlay.color.a, 0.4), "重连后保留设置的遮罩浓度")
	expect_false(new_overlay.visible, "仅有根页时新遮罩隐藏")
	var detail_session: MenuSession = _push_page(stack, &"detail")
	var detail_root: Control = host.get_layer_root(detail_session)
	var reattached_blocker: Control = host.get_input_blocker()
	expect_true(new_overlay.visible, "重连后打开子菜单会显示新遮罩")
	expect_eq(new_overlay.get_index() + 1, reattached_blocker.get_index(), "新遮罩位于重连拦截层下方")
	expect_eq(reattached_blocker.get_index() + 1, detail_root.get_index(), "重连后顶层仍在最上方")
	expect_eq(base_layer.process_mode, Node.PROCESS_MODE_DISABLED, "重连后暂停策略正常工作")
	_unmount_fixture(fixture)
