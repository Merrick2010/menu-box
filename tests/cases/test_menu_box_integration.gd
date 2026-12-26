extends MenuTestCase


##
## MenuBox 集成测试：直接挂载真实测试场景，不替换场景内的控制器、路由或展示器。[br]
## 覆盖页面装配、键盘与鼠标入口、栈转换、状态更新、视图复用、拒绝反馈和策略导航。[br]
## 所有用例同步执行，与无头测试运行器兼容。[br]
## 每个用例结束时立即释放场景。
##


## 被测的真实集成场景。
const TEST_SCENE: PackedScene = preload("res://scenes/examples/menu_box_test/menu_box_test.tscn")


## 断言活动页面与栈深度。
func _expect_active_page(
	p_scene: Control,
	p_page_id: StringName,
	p_depth: int,
	p_label: String,
) -> void:
	var stack: MenuStack = _get_controller(p_scene).stack
	var session: MenuSession = stack.get_active_session()
	expect_eq(stack.get_depth(), p_depth, "%s：栈深度" % p_label)
	expect_not_null(session, "%s：存在活动会话" % p_label)
	if session != null and session.state != null:
		expect_eq(session.state.page_id, p_page_id, "%s：活动页面 id" % p_label)


## 返回场景内由控制器创建的菜单控制器。
func _get_controller(p_scene: Control) -> MenuController:
	return p_scene.get_node("MenuController") as MenuController


## 返回场景内由控制器绑定的输入路由器。
func _get_router(p_scene: Control) -> MenuInputRouter:
	return p_scene.get_node("MenuInputRouter") as MenuInputRouter


## 返回场景内由控制器绑定的展示器。
func _get_presenter(p_scene: Control) -> MenuPresenter:
	return p_scene.get_node("MenuPresenter") as MenuPresenter


## 构造一个已按下的动作输入事件。
func _make_action_event(p_action: StringName) -> InputEventAction:
	var event: InputEventAction = InputEventAction.new()
	event.action = p_action
	event.pressed = true
	event.strength = 1.0
	return event


## 构造指定物理键、按下状态和回显标记的键盘事件。
func _make_key_event(p_keycode: Key, p_pressed: bool, p_echo: bool) -> InputEventKey:
	var event: InputEventKey = InputEventKey.new()
	event.physical_keycode = p_keycode
	event.pressed = p_pressed
	event.echo = p_echo
	return event


## 构造一个鼠标按钮输入事件。
func _make_mouse_button_event(p_button: MouseButton, p_pressed: bool) -> InputEventMouseButton:
	var event: InputEventMouseButton = InputEventMouseButton.new()
	event.button_index = p_button
	event.pressed = p_pressed
	event.position = Vector2(20.0, 20.0)
	return event


## 通过场景的路由器发送一个动作按下事件。
func _is_press_routed(p_scene: Control, p_action: StringName) -> bool:
	return _get_router(p_scene).route_event(_make_action_event(p_action))


## 返回当前活动会话的焦点 id。[br]
## 没有活动会话时返回空字符串名。
func _get_focus_id(p_scene: Control) -> StringName:
	var session: MenuSession = _get_controller(p_scene).stack.get_active_session()
	if session == null or session.state == null:
		return &""
	return session.state.focus_id


## 读取场景脚本保存的最近反馈。
func _get_feedback(p_scene: Control) -> String:
	return String(p_scene.call("get_feedback_text"))


## 读取场景脚本保存的最近意图文本。
func _get_last_intent(p_scene: Control) -> String:
	return String(p_scene.call("get_last_intent_text"))


## 读取场景脚本保存的最近拒绝文本。
func _get_rejection(p_scene: Control) -> String:
	return String(p_scene.call("get_rejection_text"))


## 实例化真实场景并加入无头 SceneTree，使子节点 _ready 同步完成装配。
func _mount_scene() -> Control:
	var scene: Control = TEST_SCENE.instantiate() as Control
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	tree.root.add_child(scene)
	return scene


## 立即从 SceneTree 摘除并释放测试场景。
func _unmount_scene(p_scene: Control) -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if p_scene.get_parent() == tree.root:
		tree.root.remove_child(p_scene)
	p_scene.free()


## 统计容器内可见的直接子节点，排除展示器为复用而保留的隐藏预放视图。
func _get_visible_child_count(p_parent: Node) -> int:
	var count: int = 0
	for child: Node in p_parent.get_children():
		if child is CanvasItem and (child as CanvasItem).visible:
			count += 1
	return count


## 通过真实键盘路由从根页进入综合测试页：设置焦点到帮助，再确认进入、确认替换。
func _open_playground(p_scene: Control) -> void:
	_is_press_routed(p_scene, &"move_down")
	_is_press_routed(p_scene, &"confirm")
	_is_press_routed(p_scene, &"confirm")


## 场景装配后根页、四类页面声明、服务、预置视图和诊断标签应完整可用。
func test_scene_mounts_with_complete_configuration() -> void:
	var scene: Control = _mount_scene()
	expect_true(scene != null and scene.is_inside_tree(), "场景实例已加入场景树")
	expect_true(bool(scene.call("is_scene_initialized")), "根脚本已完成动作与信号初始化")
	var controller: MenuController = _get_controller(scene)
	var router: MenuInputRouter = _get_router(scene)
	var presenter: MenuPresenter = _get_presenter(scene)
	expect_not_null(controller, "找到 MenuController")
	expect_not_null(router, "找到 MenuInputRouter")
	expect_not_null(presenter, "找到 MenuPresenter")
	expect_true(controller.is_setup(), "控制器在子节点 _ready 中自动完成 setup")
	expect_true(router.enabled, "路由器默认启用")
	expect_eq(controller.pages.size(), 4, "场景声明了四个页面")
	var root_page: MenuPage = controller.get_page(&"root")
	var settings_page: MenuPage = controller.get_page(&"settings")
	var help_page: MenuPage = controller.get_page(&"help")
	var playground_page: MenuPage = controller.get_page(&"playground")
	expect_not_null(root_page, "注册根页面")
	expect_not_null(settings_page, "注册设置页面")
	expect_not_null(help_page, "注册帮助页面")
	expect_not_null(playground_page, "注册综合测试页面")
	expect_null(root_page.navigation_policy, "根页未显式指定策略")
	expect_true(root_page.reuse_session, "根页默认复用会话")
	expect_eq(settings_page.initial_focus_id, &"volume", "设置页初焦为 volume")
	expect_true(settings_page.reuse_session, "设置页显式保持会话复用")
	expect_eq(help_page.initial_focus_id, &"open_playground", "帮助页初焦为 open_playground")
	expect_false(help_page.reuse_session, "帮助页每次创建新会话")
	var help_linear: LinearNavigationPolicy = help_page.navigation_policy as LinearNavigationPolicy
	expect_not_null(help_linear, "帮助页装载横向线性策略子资源")
	expect_eq(help_linear.layout_axis, LinearNavigationPolicy.LayoutAxis.HORIZONTAL, "帮助页策略轴为横向")
	expect_true(help_linear.wrap_navigation, "帮助页横向线性策略显式开启回绕")
	expect_eq(playground_page.initial_focus_id, &"cell_a", "综合页初焦为 cell_a")
	expect_false(playground_page.reuse_session, "综合页每次创建新会话")
	var grid_policy: GridNavigationPolicy = playground_page.navigation_policy as GridNavigationPolicy
	expect_not_null(grid_policy, "综合页装载网格策略子资源")
	expect_true(grid_policy.wrap_navigation, "综合页网格策略显式开启回绕")
	expect_eq(grid_policy.alignment_tolerance, 1.0, "网格策略保留对齐容差")
	expect_false(grid_policy.can_focus_disabled, "网格策略默认跳过禁用条目")
	expect_eq(controller.initial_page_id, &"root", "控制器显式指定初始根页")
	expect_true(controller.auto_setup, "控制器保持默认自动 setup")
	expect_true(is_same(router.stack, controller.stack), "路由器绑定控制器的栈")
	expect_true(is_same(presenter.stack, controller.stack), "展示器绑定同一栈")
	expect_true(is_same(presenter.router, router), "展示器通过绑定持有同一路由器")
	expect_same(controller.context.get_service(&"test_scene") as Object, scene, "根脚本登记场景服务")
	_expect_active_page(scene, &"root", 1, "挂载后的根页")
	var root_session: MenuSession = controller.stack.get_active_session()
	expect_true(root_session.policy is LayoutNavigationPolicy, "未声明策略时使用自动布局策略")
	var default_layout: LayoutNavigationPolicy = root_session.policy as LayoutNavigationPolicy
	expect_not_null(default_layout, "默认策略是自动布局策略")
	if default_layout != null:
		expect_false(default_layout.wrap_navigation, "默认自动布局策略禁止回绕")
	expect_eq(_get_focus_id(scene), &"open_settings", "根页初始焦点为首个可聚焦条目")
	expect_eq(
		root_session.state.get_entry_ids(),
		[&"open_settings", &"open_help", &"report_denied"] as Array[StringName],
		"根页条目顺序与声明一致",
	)
	expect_same(root_page.get_cached_session(), root_session, "根页首个会话被缓存")
	expect_null(settings_page.get_cached_session(), "设置页尚未创建时不缓存会话")
	expect_null(help_page.get_cached_session(), "不复用帮助页不保留缓存会话")
	expect_null(playground_page.get_cached_session(), "不复用综合页不保留缓存会话")
	var authored: MenuEntryViewDefault = (
		scene.get_node("%OpenSettingsPreview") as MenuEntryViewDefault
	)
	expect_not_null(authored, "根场景预放 MenuEntryViewDefault")
	expect_same(presenter.get_view(&"open_settings") as Object, authored as Object, "预放视图按 id 被采用而非重建")
	expect_true(authored.visible, "被采用的预放视图保持可见")
	expect_true(authored.is_focused(), "被采用的预放视图展示真实焦点")
	expect_true(authored.is_enabled(), "被采用的预放视图展示可用状态")
	expect_eq(authored.get_label_text(), "设置 · Settings", "预放视图文本被真实状态覆盖")
	expect_eq(authored.get_value_text(), "PUSH →", "预放值文本被真实状态覆盖")
	var container: Control = presenter.view_container
	expect_eq(container.get_child_count(), 3, "根页三个条目均展示且预放置换不增加额外节点")
	var help_view: MenuEntryViewDefault = presenter.get_view(&"open_help") as MenuEntryViewDefault
	expect_not_null(help_view, "未预放的条目从视图场景创建")
	expect_false(help_view.is_focused(), "非焦点视图不带焦点外观")
	expect_eq(help_view.get_label_text(), "帮助 · Help", "视图场景显示条目名称")
	var stack_label: Label = scene.get_node("%StackLabel") as Label
	var focus_label: Label = scene.get_node("%FocusLabel") as Label
	expect_eq(stack_label.text, "STACK 1 / root", "页眉显示真实栈深度与页 id")
	expect_eq(focus_label.text, "FOCUS  open_settings", "焦点标签显示初始焦点")
	expect_true(_get_feedback(scene).begins_with("Ready."), "挂载后显示初始帮助提示")
	expect_eq(_get_rejection(scene), "none", "挂载后没有拒绝记录")
	expect_eq(_get_last_intent(scene), "none", "挂载后尚无路由意图")
	_unmount_scene(scene)


## 从根页确认设置入口会压栈、隐藏预放视图。[br]
## 取消返回后恢复同一根会话与同一预放视图。
func test_keyboard_push_and_cancel_restore_root_session_and_adopted_view() -> void:
	var scene: Control = _mount_scene()
	var controller: MenuController = _get_controller(scene)
	var presenter: MenuPresenter = _get_presenter(scene)
	var stack: MenuStack = controller.stack
	var root_session: MenuSession = stack.get_active_session()
	var authored: MenuEntryViewDefault = (
		scene.get_node("%OpenSettingsPreview") as MenuEntryViewDefault
	)
	var root_view_open_settings: Control = presenter.get_view(&"open_settings")
	expect_true(_is_press_routed(scene, &"confirm"), "按下 confirm 生成并派发意图")
	_expect_active_page(scene, &"settings", 2, "确认设置入口")
	expect_eq(_get_focus_id(scene), &"volume", "进入设置页聚焦 volume")
	expect_eq(_get_last_intent(scene), "CONFIRM", "诊断记录 CONFIRM 意图")
	expect_eq(_get_feedback(scene), "Action: open_settings · PUSH settings", "场景记录压栈动作反馈")
	expect_true(is_same(stack.get_sessions()[0], root_session), "根页会话保留在栈底")
	expect_eq(root_session.state.focus_id, &"open_settings", "入栈前根会话焦点保持")
	var settings_session: MenuSession = stack.get_active_session()
	var settings_page: MenuPage = controller.get_page(&"settings")
	expect_same(
		settings_page.get_cached_session() as Object,
		settings_session as Object,
		"设置页首次进入创建并缓存会话",
	)
	expect_eq(_get_visible_child_count(presenter.view_container), 4, "设置页展示四个可见的真实视图")
	expect_false(authored.visible, "根页预放视图离开根页时仅隐藏")
	expect_false(authored.is_focused(), "隐藏的预放视图清除焦点外观")
	expect_false(authored.is_inside_tree() == false, "预放视图仍留在场景树中等待复用")
	expect_eq(root_view_open_settings, authored, "入栈前根页使用预放视图")
	expect_null(presenter.get_view(&"open_settings"), "配置页活动时旧根视图不暴露为当前视图")
	var volume_view: MenuEntryViewDefault = presenter.get_view(&"volume") as MenuEntryViewDefault
	expect_not_null(volume_view, "设置页 volume 视图创建")
	expect_true(volume_view.is_focused(), "volume 视图同步初始焦点")
	expect_eq(volume_view.get_label_text(), "主音量 · Volume", "设置条目展示场景标签")
	expect_eq(volume_view.get_value_text(), "75%", "设置条目展示场景值文本")
	expect_true(_is_press_routed(scene, &"cancel"), "按下 cancel 生成取消意图")
	_expect_active_page(scene, &"root", 1, "取消设置页")
	expect_same(stack.get_active_session() as Object, root_session as Object, "返回根页恢复同一会话对象")
	expect_eq(_get_focus_id(scene), &"open_settings", "返回根页保留原有焦点")
	expect_eq(_get_last_intent(scene), "CANCEL", "诊断记录 CANCEL 意图")
	expect_same(presenter.get_view(&"open_settings") as Object, authored as Object, "返回根页重新采用同一预放视图")
	expect_true(authored.visible, "返回后预放视图恢复可见")
	expect_true(authored.is_focused(), "返回后预放视图恢复焦点外观")
	expect_eq(presenter.view_container.get_child_count(), 3, "返回根页后临时设置视图被移除")
	expect_null(presenter.get_view(&"volume"), "设置 view 不再映射到当前展示")
	expect_same(
		settings_page.get_cached_session() as Object,
		settings_session as Object,
		"设置页缓存跨页面切换保留",
	)
	expect_true(authored.get_parent() == presenter.view_container, "预放视图仍直接挂在活动展示容器")
	_unmount_scene(scene)


## 设置页确认修改值并复用同一视图。[br]
## 重复进入设置页时缓存会话、值和最后焦点仍在。
func test_settings_confirm_updates_values_in_place_and_reuses_session() -> void:
	var scene: Control = _mount_scene()
	_is_press_routed(scene, &"confirm")
	var stack: MenuStack = _get_controller(scene).stack
	var presenter: MenuPresenter = _get_presenter(scene)
	var settings_page: MenuPage = _get_controller(scene).get_page(&"settings")
	var session: MenuSession = stack.get_active_session()
	var volume_view: MenuEntryViewDefault = presenter.get_view(&"volume") as MenuEntryViewDefault
	var music_view: MenuEntryViewDefault = presenter.get_view(&"music") as MenuEntryViewDefault
	var sfx_view: MenuEntryViewDefault = presenter.get_view(&"sfx") as MenuEntryViewDefault
	expect_eq(int(session.get_entry(&"volume").value), 75, "音量初始值来自场景声明")
	expect_true(_is_press_routed(scene, &"confirm"), "确认 volume 生成意图")
	expect_eq(int(session.get_entry(&"volume").value), 85, "确认一次音量增加 10")
	expect_eq(str(session.get_entry(&"volume").metadata[&"value_text"]), "85%", "动作同时更新条目值文本")
	expect_same(presenter.get_view(&"volume") as Object, volume_view as Object, "确认修改值不重建同 kind 视图")
	expect_eq(volume_view.get_value_text(), "85%", "视图同步最新值文本")
	expect_eq(_get_feedback(scene), "Action: volume · 85% (same session and view)", "场景记录音量动作反馈")
	_is_press_routed(scene, &"confirm")
	_is_press_routed(scene, &"confirm")
	expect_eq(int(session.get_entry(&"volume").value), 0, "音量超过 100 后回卷到 0")
	expect_eq(volume_view.get_value_text(), "0%", "回卷后同一视图刷新为 0%")
	expect_same(presenter.get_view(&"volume") as Object, volume_view as Object, "多次值变更后仍保留视图")
	expect_eq(_get_focus_id(scene), &"volume", "确认值变更不移动焦点")
	expect_true(_is_press_routed(scene, &"move_down"), "下移至 music")
	expect_eq(_get_focus_id(scene), &"music", "线性策略按顺序聚焦 music")
	expect_false(volume_view.is_focused(), "离开 volume 后取消其焦点外观")
	expect_true(music_view.is_focused(), "music 视图同步焦点外观")
	expect_true(_is_press_routed(scene, &"confirm"), "确认 music 开关")
	expect_false(bool(session.get_entry(&"music").value), "music 从 true 切到 false")
	expect_eq(str(session.get_entry(&"music").metadata[&"value_text"]), "OFF", "music 显示文本同步 OFF")
	expect_same(presenter.get_view(&"music") as Object, music_view as Object, "开关更新不替换 music 视图")
	expect_eq(music_view.get_value_text(), "OFF", "music 视图显示 OFF")
	expect_true(_get_feedback(scene).contains("music · OFF"), "场景反馈包含 music 结果")
	expect_true(_is_press_routed(scene, &"move_down"), "下移至 sfx")
	expect_eq(_get_focus_id(scene), &"sfx", "线性策略聚焦 sfx")
	expect_true(_is_press_routed(scene, &"confirm"), "确认 sfx 开关")
	expect_false(bool(session.get_entry(&"sfx").value), "sfx 从 true 切到 false")
	expect_same(presenter.get_view(&"sfx") as Object, sfx_view as Object, "sfx 视图保持同实例")
	expect_eq(sfx_view.get_value_text(), "OFF", "sfx 视图刷新 OFF")
	expect_true(_is_press_routed(scene, &"move_down"), "下移至 back")
	expect_eq(_get_focus_id(scene), &"back", "线性策略聚焦页内 back")
	expect_true(_is_press_routed(scene, &"confirm"), "确认页内 back 动作")
	_expect_active_page(scene, &"root", 1, "设置页内动作返回")
	expect_same(settings_page.get_cached_session() as Object, session as Object, "设置页缓存保留被修改的会话对象")
	expect_eq(int(session.get_entry(&"volume").value), 0, "离开后缓存会话保留音量值")
	expect_false(bool(session.get_entry(&"music").value), "离开后缓存会话保留 music 值")
	expect_eq(session.state.focus_id, &"back", "离开后缓存会话保留最后焦点")
	expect_eq(_get_feedback(scene), "Action: page-scoped back · POP", "页内 back 不走全局回退")
	expect_true(_is_press_routed(scene, &"confirm"), "从根页再次进入设置")
	_expect_active_page(scene, &"settings", 2, "再次进入设置页")
	expect_same(stack.get_active_session() as Object, session as Object, "再次进入复用设置会话对象")
	expect_eq(_get_focus_id(scene), &"back", "再次进入恢复离开前的最后焦点")
	var reopened_volume: MenuEntryViewDefault = (
		presenter.get_view(&"volume") as MenuEntryViewDefault
	)
	var reopened_music: MenuEntryViewDefault = presenter.get_view(&"music") as MenuEntryViewDefault
	var reopened_sfx: MenuEntryViewDefault = presenter.get_view(&"sfx") as MenuEntryViewDefault
	expect_eq(reopened_volume.get_value_text(), "0%", "重新进入时 volume 视图展示缓存值 0%")
	expect_eq(reopened_music.get_value_text(), "OFF", "重新进入时 music 视图展示缓存 OFF")
	expect_eq(reopened_sfx.get_value_text(), "OFF", "重新进入时 sfx 视图展示缓存 OFF")
	expect_true(reopened_volume.is_enabled(), "复用会话的设置视图仍为可用")
	_unmount_scene(scene)


## 根页默认纵向回绕并跳过禁用、隐藏和不可聚焦条目。[br]
## 没有候选时静默保持焦点，主动业务拒绝才产生反馈。
func test_root_navigation_wrap_skip_unavailable_and_rejection_feedback() -> void:
	var scene: Control = _mount_scene()
	var session: MenuSession = _get_controller(scene).stack.get_active_session()
	(session.policy as LayoutNavigationPolicy).wrap_navigation = true
	var presenter: MenuPresenter = _get_presenter(scene)
	var root_page: MenuPage = _get_controller(scene).get_page(&"root")
	expect_true(_is_press_routed(scene, &"move_up"), "根页首项向上生成意图")
	expect_eq(_get_focus_id(scene), &"report_denied", "首项向上回绕到末项")
	expect_eq(_get_last_intent(scene), "MOVE(0,-1)", "诊断记录向上移动向量")
	expect_true(_is_press_routed(scene, &"move_down"), "末项向下生成意图")
	expect_eq(_get_focus_id(scene), &"open_settings", "末项向下回绕到首项")
	expect_eq(_get_last_intent(scene), "MOVE(0,1)", "诊断记录向下移动向量")
	var help_view: MenuEntryViewDefault = presenter.get_view(&"open_help") as MenuEntryViewDefault
	var denied_view: MenuEntryViewDefault = (
		presenter.get_view(&"report_denied") as MenuEntryViewDefault
	)
	expect_true(session.set_entry_enabled(&"open_help", false), "动态禁用 open_help 成功")
	expect_false(help_view.is_enabled(), "禁用状态通过状态变化同步到现有视图")
	expect_true(help_view.visible, "禁用条目仍可见")
	expect_true(session.set_entry_visible(&"report_denied", false), "动态隐藏 report_denied 成功")
	expect_true(session.set_entry_focusable(&"report_denied", false), "动态取消 report_denied 的可聚焦性成功")
	expect_false(denied_view.visible, "隐藏状态同步到现有视图")
	var feedback_before_missing_candidate: String = _get_feedback(scene)
	expect_true(_is_press_routed(scene, &"move_up"), "无可用候选的向上移动仍完成路由")
	expect_eq(_get_focus_id(scene), &"open_settings", "无候选时焦点不变")
	expect_eq(_get_last_intent(scene), "MOVE(0,-1)", "无候选移动仍记录为已路由意图")
	expect_eq(_get_feedback(scene), feedback_before_missing_candidate, "无候选属于正常 NONE 结果，不覆盖业务反馈")
	expect_eq(_get_rejection(scene), "none", "无候选不是拒绝，不写入拒绝诊断")
	expect_true(session.set_entry_enabled(&"open_help", true), "恢复 open_help 可用")
	expect_true(help_view.is_enabled(), "恢复可用后现有视图同步颜色和状态")
	expect_true(_is_press_routed(scene, &"move_up"), "从首项向上回绕时跳过仍隐藏的末项")
	expect_eq(_get_focus_id(scene), &"open_help", "回绕跳过隐藏且不可聚焦的 report_denied 并到达 open_help")
	expect_true(help_view.is_focused(), "新焦点视图更新焦点外观")
	expect_true(_is_press_routed(scene, &"move_down"), "从 open_help 向下移动")
	expect_eq(_get_focus_id(scene), &"open_settings", "向下跳过隐藏末项并回绕到首项")
	expect_true(session.set_entry_visible(&"report_denied", true), "恢复 report_denied 可见")
	expect_true(session.set_entry_focusable(&"report_denied", true), "恢复 report_denied 可聚焦")
	expect_true(denied_view.visible, "恢复可见后视图重新显示")
	expect_true(_is_press_routed(scene, &"move_up"), "从首项向上回绕到恢复后的末项")
	expect_eq(_get_focus_id(scene), &"report_denied", "恢复后的末项重新可聚焦")
	expect_true(denied_view.is_focused(), "恢复后的末项视图显示焦点")
	expect_true(_is_press_routed(scene, &"move_down"), "从末项向下回绕")
	expect_eq(_get_focus_id(scene), &"open_settings", "回绕回到首项")
	expect_true(_is_press_routed(scene, &"move_up"), "从首项向上移动到主动拒绝条目")
	expect_eq(_get_focus_id(scene), &"report_denied", "确认反馈前焦点为 report_denied")
	expect_true(_is_press_routed(scene, &"confirm"), "确认主动返回 REJECTED 的业务动作")
	expect_eq(_get_feedback(scene), "Rejected report_denied — ENTRY_DISABLED", "主动业务拒绝更新反馈并展示原因")
	expect_eq(_get_rejection(scene), "report_denied · ENTRY_DISABLED", "主动业务拒绝更新拒绝诊断")
	expect_eq(_get_focus_id(scene), &"report_denied", "被动作拒绝后仍聚焦原条目")
	expect_same(root_page.get_cached_session() as Object, session as Object, "动态状态变更全程使用同一根会话")
	_unmount_scene(scene)


## 帮助页横向线性导航左右回绕，纵向移动没有候选并静默忽略。[br]
## tips 可内联更新，back 使用全局动作回退。
func test_help_horizontal_navigation_tips_and_global_back_fallback() -> void:
	var scene: Control = _mount_scene()
	var controller: MenuController = _get_controller(scene)
	var stack: MenuStack = controller.stack
	var presenter: MenuPresenter = _get_presenter(scene)
	var help_page: MenuPage = controller.get_page(&"help")
	_is_press_routed(scene, &"move_down")
	expect_eq(_get_focus_id(scene), &"open_help", "根页焦点移至 open_help")
	expect_true(_is_press_routed(scene, &"confirm"), "确认打开帮助页")
	_expect_active_page(scene, &"help", 2, "打开帮助页")
	expect_eq(_get_focus_id(scene), &"open_playground", "帮助页初焦 open_playground")
	expect_null(help_page.get_cached_session(), "不复用帮助页在创建后不保留缓存")
	var help_session: MenuSession = stack.get_active_session()
	var help_linear: LinearNavigationPolicy = help_session.policy as LinearNavigationPolicy
	expect_true(help_linear != null, "帮助会话持有横向线性策略")
	help_linear.wrap_navigation = true
	expect_eq(help_linear.layout_axis, LinearNavigationPolicy.LayoutAxis.HORIZONTAL, "帮助会话策略为横向")
	var tips_view: MenuEntryViewDefault = presenter.get_view(&"tips") as MenuEntryViewDefault
	var back_view: MenuEntryViewDefault = presenter.get_view(&"back") as MenuEntryViewDefault
	expect_not_null(tips_view, "帮助页 tips 视图存在")
	expect_not_null(back_view, "帮助页全局 back 条目视图存在")
	expect_eq(
		_get_visible_child_count(presenter.view_container),
		3,
		"帮助页仅显示 open_playground、tips、back 三个可见条目",
	)
	expect_true(_is_press_routed(scene, &"move_left"), "帮助页首项按左键")
	expect_eq(_get_focus_id(scene), &"back", "横向首项向左回绕到末项 back")
	expect_eq(_get_last_intent(scene), "MOVE(-1,0)", "诊断记录横向移动向量")
	expect_true(_is_press_routed(scene, &"move_right"), "从末项按右键")
	expect_eq(_get_focus_id(scene), &"open_playground", "横向末项向右回绕到首项")
	expect_true(_is_press_routed(scene, &"move_right"), "从首项向右移动")
	expect_eq(_get_focus_id(scene), &"tips", "横向移动聚焦 tips")
	expect_true(tips_view.is_focused(), "tips 视图同步焦点")
	expect_true(_is_press_routed(scene, &"confirm"), "确认 tips 动作")
	expect_true(bool(help_session.get_entry(&"tips").value), "tips 布尔值从 false 变为 true")
	expect_eq(
		str(help_session.get_entry(&"tips").metadata[&"value_text"]),
		"Checked",
		"tips 动作刷新元数据文本",
	)
	expect_same(presenter.get_view(&"tips") as Object, tips_view as Object, "帮助动作更新同一 tips 视图")
	expect_eq(tips_view.get_value_text(), "Checked", "tips 视图显示 Checked")
	expect_eq(_get_last_intent(scene), "CONFIRM", "确认动作后诊断意图为 CONFIRM")
	expect_true(_is_press_routed(scene, &"move_right"), "从 tips 向右移动")
	expect_eq(_get_focus_id(scene), &"back", "横向移动聚焦 back")
	var feedback_before_vertical: String = _get_feedback(scene)
	expect_true(_is_press_routed(scene, &"move_down"), "在横向策略按纵向键")
	expect_eq(_get_focus_id(scene), &"back", "纵向移动没有候选时焦点保持")
	expect_eq(_get_feedback(scene), feedback_before_vertical, "无候选移动不覆盖现有反馈")
	expect_eq(_get_rejection(scene), "none", "无候选移动不记录拒绝")
	expect_eq(_get_last_intent(scene), "MOVE(0,1)", "无候选移动仍记录为已路由意图")
	expect_true(_is_press_routed(scene, &"move_right"), "从 back 向右按横向键")
	expect_eq(_get_focus_id(scene), &"open_playground", "从末项向右回绕至首项")
	var global_back: Callable = controller.context.resolve_action(&"help", &"back")
	expect_true(global_back.is_valid(), "帮助页 back 可解析到全局动作")
	expect_true(_is_press_routed(scene, &"move_left"), "从首项向左回绕到 back")
	expect_eq(_get_focus_id(scene), &"back", "准备确认全局回退动作")
	expect_true(_is_press_routed(scene, &"confirm"), "确认帮助页 back")
	_expect_active_page(scene, &"root", 1, "全局 back 回退根页")
	expect_eq(_get_focus_id(scene), &"open_help", "返回根页恢复原焦点 open_help")
	expect_eq(_get_feedback(scene), "Action: global back fallback · POP", "帮助页 back 确认走全局回退处理器")
	expect_eq(stack.get_depth(), 1, "全局回退只弹出一层")
	expect_null(help_page.get_cached_session(), "不复用帮助页在退出后仍不保留缓存")
	expect_true(_is_press_routed(scene, &"confirm"), "再次从根页打开帮助")
	expect_eq(_get_focus_id(scene), &"open_playground", "再次进入帮助页重新从初焦开始")
	expect_false(bool(stack.get_active_session().get_entry(&"tips").value), "不复用帮助页使 tips 状态恢复初始值")
	expect_true(_is_press_routed(scene, &"confirm"), "在帮助页确认 open_playground")
	_expect_active_page(scene, &"playground", 2, "帮助页被综合页替换")
	expect_eq(_get_focus_id(scene), &"cell_a", "替换后的综合页使用自身初焦")
	expect_eq(_get_feedback(scene), "Action: open_playground · REPLACE help", "记录 REPLACE 动作反馈")
	expect_true(
		is_same(stack.get_sessions()[0], _get_controller(scene).get_page(&"root").get_cached_session()),
		"REPLACE 保留栈底根会话",
	)
	expect_eq(stack.get_sessions().size(), 2, "REPLACE 后栈深保持为二")
	expect_null(help_page.get_cached_session(), "不复用帮助页被替换后不保留缓存")
	expect_true(_is_press_routed(scene, &"cancel"), "综合页通过通用取消弹栈")
	_expect_active_page(scene, &"root", 1, "取消综合页返回根页")
	expect_eq(_get_focus_id(scene), &"open_help", "从帮助进入综合页后返回仍恢复根焦点 open_help")
	_unmount_scene(scene)


## 综合页网格策略按行列移动、同行同列回绕。[br]
## 没有候选的移动返回 NONE 且不改变焦点或反馈。
func test_playground_grid_navigation_wraps_rows_and_columns() -> void:
	var scene: Control = _mount_scene()
	_open_playground(scene)
	_expect_active_page(scene, &"playground", 2, "进入综合页")
	expect_eq(_get_focus_id(scene), &"cell_a", "网格初焦为 cell_a")
	expect_eq(_get_feedback(scene), "Action: open_playground · REPLACE help", "进入综合页保留替换反馈")
	var presenter: MenuPresenter = _get_presenter(scene)
	var active_session: MenuSession = _get_controller(scene).stack.get_active_session()
	var grid_policy: GridNavigationPolicy = active_session.policy as GridNavigationPolicy
	expect_not_null(grid_policy, "综合会话持有网格策略")
	grid_policy.wrap_navigation = true
	var view_a: MenuEntryViewDefault = presenter.get_view(&"cell_a") as MenuEntryViewDefault
	var view_b: MenuEntryViewDefault = presenter.get_view(&"cell_b") as MenuEntryViewDefault
	var view_c: MenuEntryViewDefault = presenter.get_view(&"cell_c") as MenuEntryViewDefault
	var view_d: MenuEntryViewDefault = presenter.get_view(&"cell_d") as MenuEntryViewDefault
	var view_back: MenuEntryViewDefault = presenter.get_view(&"back") as MenuEntryViewDefault
	expect_not_null(view_a, "cell_a 视图存在")
	expect_not_null(view_d, "cell_d 视图存在")
	expect_eq(_get_visible_child_count(presenter.view_container), 5, "综合页展示五个可见条目视图")
	expect_true(view_a.is_focused(), "初始 cell_a 视图显示焦点")
	expect_true(_is_press_routed(scene, &"move_right"), "从 cell_a 向右")
	expect_eq(_get_focus_id(scene), &"cell_b", "向右到同行 cell_b")
	expect_false(view_a.is_focused(), "离开 cell_a 清除旧焦点表现")
	expect_true(view_b.is_focused(), "cell_b 视图获得焦点表现")
	expect_true(_is_press_routed(scene, &"move_right"), "从行末 cell_b 向右")
	expect_eq(_get_focus_id(scene), &"cell_a", "同行回绕到 cell_a")
	expect_true(_is_press_routed(scene, &"move_down"), "从 cell_a 向下")
	expect_eq(_get_focus_id(scene), &"cell_c", "向下到同列 cell_c")
	expect_true(_is_press_routed(scene, &"move_right"), "从 cell_c 向右")
	expect_eq(_get_focus_id(scene), &"cell_d", "向右到同行 cell_d")
	expect_true(view_d.is_focused(), "cell_d 视图显示焦点")
	expect_true(_is_press_routed(scene, &"move_right"), "从行末 cell_d 向右")
	expect_eq(_get_focus_id(scene), &"cell_c", "同行回绕到 cell_c")
	expect_true(_is_press_routed(scene, &"move_down"), "从 cell_c 向下")
	expect_eq(_get_focus_id(scene), &"back", "向下到同列底部 back")
	expect_true(view_back.is_focused(), "back 视图显示焦点")
	var feedback_before_missing_column: String = _get_feedback(scene)
	expect_true(_is_press_routed(scene, &"move_right"), "从底部 back 向右")
	expect_eq(_get_focus_id(scene), &"back", "该行无其他条目时焦点保持 back")
	expect_eq(_get_feedback(scene), feedback_before_missing_column, "无同行候选不覆盖业务反馈")
	expect_eq(_get_rejection(scene), "none", "无同行候选不写入拒绝诊断")
	expect_eq(_get_last_intent(scene), "MOVE(1,0)", "无候选的移动仍记录 MOVE(1,0) 意图")
	expect_true(_is_press_routed(scene, &"move_up"), "从 back 向上")
	expect_eq(_get_focus_id(scene), &"cell_c", "向上到同列 cell_c")
	expect_true(_is_press_routed(scene, &"move_up"), "从 cell_c 向上")
	expect_eq(_get_focus_id(scene), &"cell_a", "向上到同列顶部 cell_a")
	expect_true(_is_press_routed(scene, &"move_up"), "从列顶 cell_a 向上")
	expect_eq(_get_focus_id(scene), &"back", "同列向上回绕到最底部 back")
	expect_true(_is_press_routed(scene, &"move_down"), "从列底 back 向下")
	expect_eq(_get_focus_id(scene), &"cell_a", "同列向下回绕到最顶部可用的 cell_a")
	expect_true(_is_press_routed(scene, &"move_left"), "从 cell_a 向左")
	expect_eq(_get_focus_id(scene), &"cell_b", "同一行向左回绕到最右侧可用的 cell_b")
	expect_true(_is_press_routed(scene, &"move_down"), "从右列顶部 cell_b 向下")
	expect_eq(_get_focus_id(scene), &"cell_d", "同列向下前进到 cell_d")
	expect_true(_is_press_routed(scene, &"move_down"), "从右列底部 cell_d 向下")
	expect_eq(_get_focus_id(scene), &"cell_b", "同列向下回绕到最顶部可用的 cell_b")
	expect_true(_is_press_routed(scene, &"move_up"), "从右列顶部 cell_b 向上")
	expect_eq(_get_focus_id(scene), &"cell_d", "同列向上回绕到最底部可用的 cell_d")
	expect_true(_is_press_routed(scene, &"move_up"), "从右列底部 cell_d 向上")
	expect_eq(_get_focus_id(scene), &"cell_b", "同列向上前进到 cell_b")
	_unmount_scene(scene)


## 综合页动态隐藏、禁用和取消可聚焦性会立即影响视图与网格候选。[br]
## 恢复后重新可选。
func test_playground_grid_skips_hidden_disabled_and_nonfocusable_entries() -> void:
	var scene: Control = _mount_scene()
	_open_playground(scene)
	var session: MenuSession = _get_controller(scene).stack.get_active_session()
	var presenter: MenuPresenter = _get_presenter(scene)
	var router: MenuInputRouter = _get_router(scene)
	router.mouse_input_enabled = true
	var view_b: MenuEntryViewDefault = presenter.get_view(&"cell_b") as MenuEntryViewDefault
	var view_c: MenuEntryViewDefault = presenter.get_view(&"cell_c") as MenuEntryViewDefault
	var view_d: MenuEntryViewDefault = presenter.get_view(&"cell_d") as MenuEntryViewDefault
	expect_true(session.set_entry_visible(&"cell_b", false), "隐藏 cell_b")
	expect_false(view_b.visible, "隐藏状态立即同步到 cell_b 视图")
	var feedback_before_skip: String = _get_feedback(scene)
	expect_true(_is_press_routed(scene, &"move_right"), "同行唯一候选隐藏时仍路由右键")
	expect_eq(_get_focus_id(scene), &"cell_a", "隐藏的 cell_b 被跳过且无回绕候选时焦点不变")
	expect_eq(_get_feedback(scene), feedback_before_skip, "跳过隐藏条目后的无候选结果不覆盖反馈")
	expect_eq(_get_rejection(scene), "none", "跳过隐藏条目后的无候选结果不写入拒绝诊断")
	expect_true(session.set_entry_visible(&"cell_b", true), "恢复 cell_b 可见")
	expect_true(view_b.visible, "恢复可见同步到 cell_b 视图")
	expect_true(_is_press_routed(scene, &"move_right"), "恢复后从 cell_a 向右")
	expect_eq(_get_focus_id(scene), &"cell_b", "恢复可见的 cell_b 重新可选")
	expect_true(router.focus_entry(&"cell_a"), "通过路由器直接聚焦 cell_a")
	expect_eq(_get_focus_id(scene), &"cell_a", "直接聚焦意图生效")
	expect_true(session.set_entry_enabled(&"cell_c", false), "禁用同列 cell_c")
	expect_false(view_c.is_enabled(), "禁用状态立即同步到 cell_c 视图")
	expect_true(view_c.visible, "禁用的 cell_c 仍可见")
	expect_true(_is_press_routed(scene, &"move_down"), "从 cell_a 向下跳过禁用 cell_c")
	expect_eq(_get_focus_id(scene), &"back", "同列向下跳过 cell_c 并到 back")
	expect_true(session.set_entry_enabled(&"cell_c", true), "恢复 cell_c 可用")
	expect_true(view_c.is_enabled(), "恢复可用状态同步到现有视图")
	expect_true(router.focus_entry(&"cell_a"), "再次聚焦 cell_a 以验证不可聚焦条目")
	expect_true(session.set_entry_focusable(&"cell_d", false), "取消 cell_d 可聚焦性")
	expect_true(view_d.visible and view_d.is_enabled(), "不可聚焦的 cell_d 仍可见且可用")
	expect_true(_is_press_routed(scene, &"move_right"), "从 cell_a 向右到 cell_b")
	expect_eq(_get_focus_id(scene), &"cell_b", "到达可聚焦的 cell_b")
	var feedback_before_unfocusable: String = _get_feedback(scene)
	expect_true(_is_press_routed(scene, &"move_down"), "从 cell_b 向下")
	expect_eq(_get_focus_id(scene), &"cell_b", "同列唯一候选 cell_d 不可聚焦时焦点保持")
	expect_eq(_get_feedback(scene), feedback_before_unfocusable, "不可聚焦候选造成无候选时不覆盖反馈")
	expect_eq(_get_rejection(scene), "none", "不可聚焦候选造成无候选时不写入拒绝诊断")
	expect_true(session.set_entry_focusable(&"cell_d", true), "恢复 cell_d 可聚焦性")
	expect_true(_is_press_routed(scene, &"move_down"), "恢复后从 cell_b 向下")
	expect_eq(_get_focus_id(scene), &"cell_d", "恢复可聚焦的 cell_d 重新可选")
	expect_true(view_d.is_focused(), "cell_d 获得焦点表现")
	_unmount_scene(scene)


## 综合页各动作更新值而不重建视图。[br]
## 页面内 back 覆盖全局返回。[br]
## 不复用页面重进后状态重置。
func test_playground_actions_preserve_views_and_override_back() -> void:
	var scene: Control = _mount_scene()
	var controller: MenuController = _get_controller(scene)
	var stack: MenuStack = controller.stack
	var presenter: MenuPresenter = _get_presenter(scene)
	_open_playground(scene)
	var playground_page: MenuPage = controller.get_page(&"playground")
	var session: MenuSession = stack.get_active_session()
	var view_a: MenuEntryViewDefault = presenter.get_view(&"cell_a") as MenuEntryViewDefault
	var view_b: MenuEntryViewDefault = presenter.get_view(&"cell_b") as MenuEntryViewDefault
	var view_c: MenuEntryViewDefault = presenter.get_view(&"cell_c") as MenuEntryViewDefault
	var view_d: MenuEntryViewDefault = presenter.get_view(&"cell_d") as MenuEntryViewDefault
	expect_eq(int(session.get_entry(&"cell_a").value), 0, "cell_a 初始计数为 0")
	expect_eq(view_a.get_value_text(), "Count 0", "cell_a 视图显示初始计数")
	expect_true(_is_press_routed(scene, &"confirm"), "确认 cell_a")
	expect_eq(int(session.get_entry(&"cell_a").value), 1, "cell_a 计数递增到 1")
	expect_eq(view_a.get_value_text(), "Count 1", "cell_a 计数视图同步")
	expect_same(presenter.get_view(&"cell_a") as Object, view_a as Object, "cell_a 计数不重建视图")
	expect_true(_is_press_routed(scene, &"confirm"), "再次确认 cell_a")
	expect_eq(int(session.get_entry(&"cell_a").value), 2, "cell_a 计数递增到 2")
	expect_eq(view_a.get_value_text(), "Count 2", "cell_a 视图同步到 Count 2")
	expect_true(_get_feedback(scene).contains("cell_a · Count 2"), "计数器反馈包含条目与最新计数")
	expect_true(_is_press_routed(scene, &"move_right"), "移动到 cell_b")
	expect_eq(_get_focus_id(scene), &"cell_b", "cell_b 获得焦点")
	expect_true(_is_press_routed(scene, &"confirm"), "确认 cell_b")
	expect_eq(int(session.get_entry(&"cell_b").value), 6, "cell_b 从场景初值 5 递增到 6")
	expect_eq(view_b.get_value_text(), "Count 6", "cell_b 视图同步到 Count 6")
	expect_same(presenter.get_view(&"cell_b") as Object, view_b as Object, "cell_b 计数不重建视图")
	expect_true(_is_press_routed(scene, &"move_left"), "回到 cell_a")
	expect_true(_is_press_routed(scene, &"move_down"), "向下到 cell_c")
	expect_eq(_get_focus_id(scene), &"cell_c", "焦点位于 cell_c")
	expect_true(_is_press_routed(scene, &"confirm"), "确认 cell_c")
	expect_true(bool(session.get_entry(&"cell_c").value), "cell_c 开关变为 true")
	expect_eq(view_c.get_value_text(), "ON", "cell_c 视图显示 ON")
	expect_same(presenter.get_view(&"cell_c") as Object, view_c as Object, "cell_c 开关不重建视图")
	expect_true(_is_press_routed(scene, &"confirm"), "再次确认 cell_c")
	expect_false(bool(session.get_entry(&"cell_c").value), "cell_c 开关变回 false")
	expect_eq(view_c.get_value_text(), "OFF", "cell_c 视图显示 OFF")
	expect_true(_is_press_routed(scene, &"move_right"), "向右到 cell_d")
	expect_eq(_get_focus_id(scene), &"cell_d", "焦点位于 cell_d")
	expect_true(_is_press_routed(scene, &"confirm"), "第一次确认 cell_d")
	expect_eq(int(session.get_entry(&"cell_d").value), 1, "cell_d 选项递增到 1")
	expect_eq(view_d.get_value_text(), "Choice B", "cell_d 视图显示 Choice B")
	expect_true(_is_press_routed(scene, &"confirm"), "第二次确认 cell_d")
	expect_eq(view_d.get_value_text(), "Choice C", "cell_d 视图显示 Choice C")
	expect_true(_is_press_routed(scene, &"confirm"), "第三次确认 cell_d")
	expect_eq(int(session.get_entry(&"cell_d").value), 0, "cell_d 选项目录三循环回 0")
	expect_eq(view_d.get_value_text(), "Choice A", "cell_d 视图循环回 Choice A")
	expect_same(presenter.get_view(&"cell_d") as Object, view_d as Object, "三次选项变更保持同一视图实例")
	expect_true(_is_press_routed(scene, &"move_left"), "从 cell_d 左移到 cell_c")
	expect_true(_is_press_routed(scene, &"move_down"), "从 cell_c 下移到 back")
	expect_eq(_get_focus_id(scene), &"back", "准备确认综合页页内 back")
	expect_true(_is_press_routed(scene, &"confirm"), "确认综合页 back")
	_expect_active_page(scene, &"root", 1, "综合页 back 返回根页")
	expect_eq(_get_feedback(scene), "Action: page-scoped back · POP", "综合页 back 使用页内动作而非全局回退")
	expect_null(playground_page.get_cached_session(), "不复用综合页退出后不保留缓存")
	expect_true(_is_press_routed(scene, &"confirm"), "从根页再次进入帮助（当前焦点 open_help）")
	expect_true(_is_press_routed(scene, &"confirm"), "再次从帮助进入综合页")
	_expect_active_page(scene, &"playground", 2, "第二次进入综合页")
	var reopened: MenuSession = stack.get_active_session()
	expect_false(is_same(reopened, session), "reuse_session=false 时再次进入创建新会话对象")
	expect_eq(int(reopened.get_entry(&"cell_a").value), 0, "重进综合页时 cell_a 计数恢复声明初值")
	expect_eq(int(reopened.get_entry(&"cell_b").value), 5, "重进综合页时 cell_b 计数恢复声明初值")
	expect_eq(
		str(reopened.get_entry(&"cell_c").metadata[&"value_text"]),
		"OFF",
		"重进综合页时 cell_c 文本恢复 OFF",
	)
	expect_eq(int(reopened.get_entry(&"cell_d").value), 0, "重进综合页时 cell_d 选项恢复初值")
	expect_eq(reopened.state.focus_id, &"cell_a", "重进综合页时恢复初焦 cell_a")
	var reopened_view: MenuEntryViewDefault = presenter.get_view(&"cell_a") as MenuEntryViewDefault
	expect_eq(reopened_view.get_value_text(), "Count 0", "新会话驱动的新视图恢复 Count 0")
	_unmount_scene(scene)


## 真实视图的鼠标进入信号聚焦条目，左键 gui_input 激活。[br]
## 禁用条目的悬停和点击被拒绝且不执行动作。
func test_mouse_hover_click_and_disabled_presenter_feedback() -> void:
	var scene: Control = _mount_scene()
	_get_router(scene).mouse_input_enabled = true
	var stack: MenuStack = _get_controller(scene).stack
	var presenter: MenuPresenter = _get_presenter(scene)
	var root_session: MenuSession = stack.get_active_session()
	var settings_view: MenuEntryViewDefault = (
		presenter.get_view(&"open_settings") as MenuEntryViewDefault
	)
	var help_view: MenuEntryViewDefault = presenter.get_view(&"open_help") as MenuEntryViewDefault
	expect_true(settings_view.is_focused(), "初始设置入口视图具有焦点")
	help_view.mouse_entered.emit()
	expect_eq(_get_focus_id(scene), &"open_help", "鼠标进入帮助条目发出 FOCUS 并使其实焦")
	expect_eq(_get_last_intent(scene), "FOCUS(open_help)", "鼠标聚焦意图被诊断记录")
	expect_false(settings_view.is_focused(), "鼠标悬停离开旧项后清除旧视图焦点")
	expect_true(help_view.is_focused(), "鼠标悬停目标视图显示焦点")
	expect_same(stack.get_active_session() as Object, root_session as Object, "悬停不改变活动会话")
	help_view.gui_input.emit(_make_mouse_button_event(MOUSE_BUTTON_LEFT, true))
	_expect_active_page(scene, &"help", 2, "左键点击帮助视图")
	expect_eq(_get_last_intent(scene), "ACTIVATE(open_help)", "左键点击意图为 ACTIVATE")
	expect_eq(_get_feedback(scene), "Action: open_help · PUSH help", "点击激活调用了真实场景动作")
	var help_session: MenuSession = stack.get_active_session()
	var tips_view: MenuEntryViewDefault = presenter.get_view(&"tips") as MenuEntryViewDefault
	var playground_view: MenuEntryViewDefault = (
		presenter.get_view(&"open_playground") as MenuEntryViewDefault
	)
	expect_true(help_session.set_entry_enabled(&"tips", false), "禁用鼠标测试目标 tips")
	expect_false(tips_view.is_enabled(), "被禁用的 tips 视图立即显示禁用状态")
	expect_true(playground_view.is_focused(), "禁用非焦点条目不影响当前 open_playground 焦点")
	tips_view.mouse_entered.emit()
	expect_eq(_get_focus_id(scene), &"open_playground", "悬停禁用条目不会移动焦点")
	expect_eq(_get_last_intent(scene), "FOCUS(tips)", "悬停禁用条目仍生成可诊断的 FOCUS 意图")
	expect_true(_get_feedback(scene).contains("tips"), "禁用悬停反馈包含目标条目")
	expect_true(_get_rejection(scene).contains("tips"), "禁用悬停的拒绝记录包含目标")
	expect_true(_get_rejection(scene).contains("ENTRY_DISABLED"), "禁用悬停拒绝原因是 ENTRY_DISABLED")
	tips_view.gui_input.emit(_make_mouse_button_event(MOUSE_BUTTON_LEFT, true))
	expect_eq(_get_last_intent(scene), "ACTIVATE(tips)", "点击禁用条目仍生成可诊断的 ACTIVATE 意图")
	expect_eq(stack.get_depth(), 2, "点击禁用条目不会改变栈")
	expect_true(bool(help_session.get_entry(&"tips").value) == false, "点击禁用条目不会调用 tips 动作")
	expect_eq(_get_focus_id(scene), &"open_playground", "点击禁用条目不会改变焦点")
	expect_true(_get_feedback(scene).contains("ENTRY_DISABLED"), "点击禁用条目的展示器反馈包含 ENTRY_DISABLED")
	expect_true(_get_rejection(scene).contains("tips"), "点击禁用条目的拒绝记录包含 tips")
	var intent_before_ignored: String = _get_last_intent(scene)
	tips_view.gui_input.emit(_make_mouse_button_event(MOUSE_BUTTON_RIGHT, true))
	expect_eq(_get_last_intent(scene), intent_before_ignored, "右键点击不生成菜单意图")
	expect_eq(stack.get_depth(), 2, "右键点击不改变页面")
	tips_view.gui_input.emit(_make_mouse_button_event(MOUSE_BUTTON_LEFT, false))
	expect_eq(_get_last_intent(scene), intent_before_ignored, "左键释放不生成菜单意图")
	expect_eq(stack.get_depth(), 2, "左键释放不改变页面")
	_unmount_scene(scene)


## 真实场景可在关闭鼠标后完全使用键盘，重新允许鼠标后悬停与点击恢复。
func test_mouse_input_toggle_with_real_scene() -> void:
	var scene: Control = _mount_scene()
	var router: MenuInputRouter = _get_router(scene)
	var stack: MenuStack = _get_controller(scene).stack
	var presenter: MenuPresenter = _get_presenter(scene)
	var settings_view: MenuEntryViewDefault = (
		presenter.get_view(&"open_settings") as MenuEntryViewDefault
	)
	var help_view: MenuEntryViewDefault = presenter.get_view(&"open_help") as MenuEntryViewDefault
	expect_false(router.mouse_input_enabled, "真实场景默认关闭鼠标操作")
	router.mouse_input_enabled = true
	router.mouse_input_enabled = false
	var feedback_before: String = _get_feedback(scene)
	var rejection_before: String = _get_rejection(scene)
	help_view.mouse_entered.emit()
	settings_view.gui_input.emit(_make_mouse_button_event(MOUSE_BUTTON_LEFT, true))
	expect_eq(_get_focus_id(scene), &"open_settings", "关闭鼠标后悬停与点击不改变真实场景焦点")
	expect_true(settings_view.is_focused(), "关闭鼠标后当前焦点外观保持不变")
	expect_false(help_view.is_focused(), "关闭鼠标后悬停目标不显示焦点")
	expect_eq(_get_last_intent(scene), "none", "关闭鼠标后不生成真实场景鼠标意图")
	expect_eq(_get_feedback(scene), feedback_before, "关闭鼠标后点击不执行动作也不更新反馈")
	expect_eq(_get_rejection(scene), rejection_before, "关闭鼠标后不产生拒绝记录")
	_expect_active_page(scene, &"root", 1, "关闭鼠标后真实场景仍停留在根页")
	expect_true(router.route_event(_make_key_event(KEY_DOWN, true, false)), "真实场景方向键在仅键盘模式可用")
	expect_eq(_get_focus_id(scene), &"open_help", "真实方向键聚焦帮助入口")
	expect_eq(_get_last_intent(scene), "MOVE(0,1)", "真实方向键生成并记录 MOVE 意图")
	expect_true(router.route_event(_make_key_event(KEY_Z, true, false)), "真实 Z 键在仅键盘模式可用")
	_expect_active_page(scene, &"help", 2, "真实确认键进入帮助页")
	expect_eq(_get_last_intent(scene), "CONFIRM", "真实确认键生成并记录 CONFIRM 意图")
	expect_eq(_get_feedback(scene), "Action: open_help · PUSH help", "键盘确认仍执行真实页面动作")
	var help_session: MenuSession = stack.get_active_session()
	var tips_view: MenuEntryViewDefault = presenter.get_view(&"tips") as MenuEntryViewDefault
	var playground_view: MenuEntryViewDefault = (
		presenter.get_view(&"open_playground") as MenuEntryViewDefault
	)
	expect_true(tips_view.is_focused() or playground_view.is_focused(), "帮助页存在键盘焦点")
	expect_true(help_session.set_focus(&"open_playground"), "帮助页准备聚焦打开综合页")
	playground_view.mouse_entered.emit()
	tips_view.gui_input.emit(_make_mouse_button_event(MOUSE_BUTTON_LEFT, true))
	expect_eq(_get_focus_id(scene), &"open_playground", "子页的鼠标悬停与点击同样被拦截")
	expect_eq(bool(help_session.get_entry(&"tips").value), false, "子页鼠标点击不执行 tips 动作")
	expect_eq(_get_last_intent(scene), "CONFIRM", "子页被拦截的鼠标操作不覆盖意图诊断")
	expect_eq(_get_feedback(scene), "Action: open_help · PUSH help", "子页被拦截的鼠标操作不覆盖反馈")
	expect_eq(stack.get_depth(), 2, "子页被拦截的鼠标点击不切换页面")
	expect_true(router.route_event(_make_key_event(KEY_Z, true, false)), "帮助页键盘确认可用")
	_expect_active_page(scene, &"playground", 2, "帮助页键盘确认替换为综合页")
	expect_true(router.route_event(_make_key_event(KEY_X, true, false)), "综合页键盘取消可用")
	_expect_active_page(scene, &"root", 1, "综合页键盘取消返回根页")
	expect_eq(_get_last_intent(scene), "CANCEL", "键盘取消生成并记录 CANCEL 意图")
	router.mouse_input_enabled = true
	help_view = presenter.get_view(&"open_help") as MenuEntryViewDefault
	help_view.mouse_entered.emit()
	expect_eq(_get_focus_id(scene), &"open_help", "重新允许鼠标后根页悬停恢复")
	expect_eq(_get_last_intent(scene), "FOCUS(open_help)", "恢复后的根页悬停生成 FOCUS 意图")
	help_view.gui_input.emit(_make_mouse_button_event(MOUSE_BUTTON_LEFT, true))
	_expect_active_page(scene, &"help", 2, "恢复后的根页点击打开帮助")
	expect_eq(_get_last_intent(scene), "ACTIVATE(open_help)", "恢复后的根页点击生成 ACTIVATE 意图")
	tips_view = presenter.get_view(&"tips") as MenuEntryViewDefault
	tips_view.mouse_entered.emit()
	expect_eq(_get_focus_id(scene), &"tips", "重新允许鼠标后子页悬停恢复")
	expect_eq(_get_last_intent(scene), "FOCUS(tips)", "恢复后的悬停生成 FOCUS 意图")
	tips_view.gui_input.emit(_make_mouse_button_event(MOUSE_BUTTON_LEFT, true))
	expect_eq(bool(stack.get_active_session().get_entry(&"tips").value), true, "恢复后的左键执行 tips 动作")
	expect_eq(_get_last_intent(scene), "ACTIVATE(tips)", "恢复后的左键生成 ACTIVATE 意图")
	expect_true(_get_feedback(scene).contains("Action: tips"), "恢复后的点击更新真实反馈")
	router.mouse_input_enabled = false
	tips_view.gui_input.emit(_make_mouse_button_event(MOUSE_BUTTON_LEFT, true))
	expect_eq(bool(stack.get_active_session().get_entry(&"tips").value), true, "运行时再次关闭后点击不执行动作")
	expect_eq(_get_last_intent(scene), "ACTIVATE(tips)", "运行时再次关闭后不生成新意图")
	_unmount_scene(scene)


## 根页取消被安全忽略。[br]
## 显式清栈后清理活动视图，空栈继续派发输入保持稳定。
func test_root_cancel_clears_stack_and_views_then_empty_dispatch_is_safe() -> void:
	var scene: Control = _mount_scene()
	var stack: MenuStack = _get_controller(scene).stack
	var presenter: MenuPresenter = _get_presenter(scene)
	var authored: MenuEntryViewDefault = (
		scene.get_node("%OpenSettingsPreview") as MenuEntryViewDefault
	)
	var feedback_before_cancel: String = _get_feedback(scene)
	expect_true(_is_press_routed(scene, &"cancel"), "根页取消仍被路由器接收")
	expect_eq(stack.get_depth(), 1, "根页取消不会弹出最后一层")
	expect_false(stack.is_empty(), "根页取消后菜单栈仍有根会话")
	expect_same(
		stack.get_active_session() as Object,
		_get_controller(scene).get_page(&"root").get_cached_session() as Object,
		"根页取消后活动会话保持不变",
	)
	expect_not_null(presenter.get_view(&"open_settings"), "根页预放设置入口仍是当前视图")
	expect_not_null(presenter.get_view(&"open_help"), "根页普通帮助入口的视图仍然存在")
	expect_null(presenter.get_view(&"open_playground"), "取消不会创建其它页面的临时视图")
	expect_true(authored.visible, "根页取消防护后预放视图保持可见")
	expect_eq(_get_feedback(scene), feedback_before_cancel, "根页取消不会覆盖现有反馈")
	expect_eq(_get_last_intent(scene), "CANCEL", "根页取消仍记录为已路由意图")
	expect_true(stack.clear(), "调用公共 clear API 可以显式清空菜单栈")
	expect_eq(stack.get_depth(), 0, "显式 clear 后菜单栈为空")
	expect_true(stack.is_empty(), "显式 clear 后 is_empty 为真")
	expect_null(stack.get_active_session(), "空栈没有活动会话")
	expect_null(presenter.get_view(&"open_settings"), "空栈后原预放视图不再是当前视图")
	expect_null(presenter.get_view(&"open_help"), "空栈后临时视图从展示映射清除")
	expect_false(authored.visible, "空栈后预放视图隐藏")
	expect_eq(presenter.view_container.get_child_count(), 1, "空栈后容器只保留供复用的已隐藏预放节点")
	var stack_label: Label = scene.get_node("%StackLabel") as Label
	var focus_label: Label = scene.get_node("%FocusLabel") as Label
	expect_eq(stack_label.text, "STACK 0 / ", "空栈页眉显示零深度与空页面")
	expect_eq(focus_label.text, "FOCUS  —", "空栈焦点标签显示占位符")
	expect_true(_is_press_routed(scene, &"confirm"), "空栈接收确认输入不报错且仍算已路由")
	expect_eq(_get_last_intent(scene), "CONFIRM", "空栈输入仍经过路由器发出意图")
	expect_eq(stack.get_depth(), 0, "空栈确认不会创建页面")
	expect_true(_is_press_routed(scene, &"cancel"), "空栈再次取消保持稳定")
	expect_eq(stack.get_depth(), 0, "空栈取消后仍为空")
	expect_eq(presenter.view_container.get_child_count(), 1, "空栈后续输入不会产生临时视图")
	_unmount_scene(scene)


## 路由器禁用、未绑定动作与释放事件均被门控。[br]
## 恢复启用后同一真实场景可继续操作。
func test_router_gating_with_real_scene() -> void:
	var scene: Control = _mount_scene()
	var router: MenuInputRouter = _get_router(scene)
	var stack: MenuStack = _get_controller(scene).stack
	router.enabled = false
	expect_false(_is_press_routed(scene, &"confirm"), "路由器禁用时不生成意图")
	expect_eq(stack.get_depth(), 1, "路由器禁用时栈不变")
	expect_eq(_get_last_intent(scene), "none", "路由器禁用时不发 intent_generated")
	expect_false(router.route_event(null), "null 输入返回 false")
	router.enabled = true
	var release_event: InputEventAction = _make_action_event(&"confirm")
	release_event.pressed = false
	expect_false(router.route_event(release_event), "动作释放事件不生成意图")
	var unbound_event: InputEventAction = _make_action_event(&"not_a_menu_action")
	expect_false(router.route_event(unbound_event), "未绑定动作不生成意图")
	expect_eq(stack.get_depth(), 1, "被门控的输入不改变菜单")
	expect_eq(_get_last_intent(scene), "none", "被门控的输入不更新意图诊断")
	expect_true(_is_press_routed(scene, &"confirm"), "重新启用后确认事件正常路由")
	_expect_active_page(scene, &"settings", 2, "路由器恢复后进入设置页")
	_unmount_scene(scene)
