extends MenuTestCase


##
## 场景式子菜单演示场景的端到端测试。
##
## 直接挂载真实的 [code]menu_scene_stack_test.tscn[/code]，通过同一个路由器发送输入，
## 验证独立场景层、共享栈、状态冻结与恢复、返回数据、复用、递归打开和三级嵌套。
## 所有用例同步执行，每个用例结束时立即释放场景。
##


## 被测的真实演示场景。
const TEST_SCENE: PackedScene = preload(
	"res://scenes/examples/menu_scene_stack_test/menu_scene_stack_test.tscn"
)

## 根页标识。
const PAGE_ROOT: StringName = &"root"

## 设置页标识。
const PAGE_SETTINGS: StringName = &"settings"

## 档案页标识。
const PAGE_PROFILE: StringName = &"profile"

## 高级选项页标识。
const PAGE_ADVANCED: StringName = &"advanced"


## 实例化演示场景并加入当前 SceneTree，让全部子节点同步完成 _ready。
func _mount_scene() -> Control:
	var scene: Control = TEST_SCENE.instantiate() as Control
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	tree.root.add_child(scene)
	return scene


## 立即从 SceneTree 摘除并释放演示场景。
func _unmount_scene(p_scene: Control) -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if p_scene.get_parent() == tree.root:
		tree.root.remove_child(p_scene)
	p_scene.free()


## 返回场景使用的控制器。
func _get_controller(p_scene: Control) -> MenuController:
	return p_scene.call("get_controller_for_test") as MenuController


## 返回场景使用的宿主。
func _get_host(p_scene: Control) -> MenuSceneHost:
	return p_scene.call("get_scene_host_for_test") as MenuSceneHost


## 返回场景使用的共享栈。
func _get_stack(p_scene: Control) -> MenuStack:
	return _get_controller(p_scene).stack


## 返回场景输入路由器。
func _get_router(p_scene: Control) -> MenuInputRouter:
	return p_scene.get_node("MenuInputRouter") as MenuInputRouter


## 构造指定物理键、按下状态和回显标记的键盘事件。
func _make_key_event(p_keycode: Key, p_pressed: bool, p_echo: bool) -> InputEventKey:
	var event: InputEventKey = InputEventKey.new()
	event.physical_keycode = p_keycode
	event.pressed = p_pressed
	event.echo = p_echo
	return event


## 构造左键按下或释放的鼠标事件。
func _make_left_click_event(p_pressed: bool) -> InputEventMouseButton:
	var event: InputEventMouseButton = InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = p_pressed
	return event


## 返回根页展示器。
func _get_root_presenter(p_scene: Control) -> MenuPresenter:
	return p_scene.get_node("MenuPresenter") as MenuPresenter


## 返回菜单栈当前活动会话。
func _get_active_session(p_scene: Control) -> MenuSession:
	return _get_stack(p_scene).get_active_session()


## 返回当前活动会话的页面标识。
func _get_active_page(p_scene: Control) -> StringName:
	var session: MenuSession = _get_active_session(p_scene)
	if session == null or session.state == null:
		return &""
	return session.state.page_id


## 返回当前活动会话的焦点条目标识。
func _get_active_focus(p_scene: Control) -> StringName:
	var session: MenuSession = _get_active_session(p_scene)
	if session == null or session.state == null:
		return &""
	return session.state.focus_id


## 返回共享栈自底向上的页面标识列表。
func _get_stack_pages(p_scene: Control) -> Array[StringName]:
	var pages: Array[StringName] = []
	for session: MenuSession in _get_stack(p_scene).get_sessions():
		pages.append(session.state.page_id)
	return pages


## 返回指定会话的宿主场景根。[br]
## 根页或已释放会话返回 null。
func _get_layer_root(p_scene: Control, p_session: MenuSession) -> Control:
	return _get_host(p_scene).get_layer_root(p_session)


## 断言活动页面、栈深度与底层页面排列。
func _expect_stack(
	p_scene: Control,
	p_active_page: StringName,
	p_pages: Array[StringName],
	p_label: String,
) -> void:
	expect_eq(_get_stack(p_scene).get_depth(), p_pages.size(), "%s：栈深度" % p_label)
	expect_eq(_get_stack_pages(p_scene), p_pages, "%s：共享栈页面顺序" % p_label)
	expect_eq(_get_active_page(p_scene), p_active_page, "%s：顶层页面" % p_label)


## 挂载场景并断言自动 setup 成功。
func _mount_ready_scene() -> Control:
	var scene: Control = _mount_scene()
	var controller: MenuController = _get_controller(scene)
	expect_not_null(controller, "演示场景能取得 MenuController")
	expect_not_null(_get_host(scene), "演示场景能取得 MenuSceneHost")
	if controller != null:
		expect_true(controller.is_setup(), "根脚本显式调用 setup 后控制器就绪")
	return scene


## 场景挂载后应保留根页基础层，并完成三个子场景的注册。
func test_scene_mounts_with_root_base_layer_and_submenus() -> void:
	var scene: Control = _mount_ready_scene()
	expect_not_null(scene, "场景实例存在")
	if scene == null:
		return
	var controller: MenuController = _get_controller(scene)
	var host: MenuSceneHost = _get_host(scene)
	expect_false(controller.auto_setup, "演示场景关闭自动 setup，先把 base_layer 赋给宿主")
	expect_true(host.is_attached(), "宿主已接入控制器")
	expect_same(controller.scene_host as Object, host as Object, "控制器与演示场景共用同一宿主")
	expect_eq(host.get_layer_count(PAGE_SETTINGS), 0, "初始没有设置场景层")
	expect_eq(host.get_layer_count(PAGE_PROFILE), 0, "初始没有档案场景层")
	expect_eq(host.get_layer_count(PAGE_ADVANCED), 0, "初始没有高级选项场景层")
	expect_true(host.get_input_blocker() != null, "宿主已准备输入拦截层")
	if host.get_input_blocker() != null:
		expect_false(host.get_input_blocker().visible, "只有基础层时不显示输入拦截层")
	_expect_stack(scene, PAGE_ROOT, [PAGE_ROOT] as Array[StringName], "挂载后")
	expect_eq(_get_active_focus(scene), &"open_settings", "根页初始焦点")
	expect_eq(
		_get_controller(scene).get_page(PAGE_SETTINGS) != null,
		false,
		"settings 由宿主提供场景工厂，不再声明为根控制器下的 MenuPage",
	)
	var root_presenter: MenuPresenter = _get_root_presenter(scene)
	expect_true(root_presenter.is_pinned_to(_get_active_session(scene)), "根展示器默认固定根会话")
	expect_eq(
		root_presenter.view_container.get_child_count(),
		4,
		"根页四个预置视图全部保留",
	)
	var stack_label: Label = scene.get_node("%StackLabel") as Label
	expect_eq(stack_label.text, "STACK 1 · root", "标题栏显示初始栈状态")
	_unmount_scene(scene)


## 从根页确认设置项后，应创建独立场景并冻结基础层，根视图与焦点仍保留。
func test_open_settings_creates_scene_layer_and_freezes_base() -> void:
	var scene: Control = _mount_ready_scene()
	if scene == null:
		return
	var controller: MenuController = _get_controller(scene)
	var host: MenuSceneHost = _get_host(scene)
	var router: MenuInputRouter = _get_router(scene)
	var root_presenter: MenuPresenter = _get_root_presenter(scene)
	var root_session: MenuSession = _get_active_session(scene)
	var base_layer: Control = scene.get_node("BaseLayer") as Control
	var original_base_mode: Node.ProcessMode = base_layer.process_mode
	var original_root_focus: StringName = _get_active_focus(scene)
	expect_true(router.route_intent(MenuIntent.confirm()), "路由确认根页首项")
	_expect_stack(
		scene,
		PAGE_SETTINGS,
		[PAGE_ROOT, PAGE_SETTINGS] as Array[StringName],
		"打开设置后",
	)
	expect_eq(host.get_layer_count(PAGE_SETTINGS), 1, "设置页拥有一个活动场景实例")
	var settings_session: MenuSession = _get_active_session(scene)
	expect_ne(settings_session as Object, null, "设置页会话存在")
	expect_false(is_same(settings_session as Object, root_session as Object), "子页拥有独立会话")
	var settings_root: Control = _get_layer_root(scene, settings_session)
	expect_not_null(settings_root, "宿主能按设置会话取得场景根")
	if settings_root == null:
		_unmount_scene(scene)
		return
	expect_true(settings_root.is_inside_tree(), "设置场景根位于场景树")
	expect_true(settings_root.visible, "设置场景根可见")
	expect_false(settings_root.process_mode == Node.PROCESS_MODE_DISABLED, "顶层场景未被禁用")
	var root_layer_after_open: Control = _get_layer_root(scene, root_session)
	expect_null(root_layer_after_open, "根会话不映射为子场景")
	expect_same(root_presenter.get_presented_session() as Object, root_session as Object, "父展示器仍固定根会话")
	expect_eq(_get_active_focus(scene), &"volume", "新设置场景使用自己的初始焦点")
	expect_true(root_session.get_entry(&"open_settings").is_enabled, "根会话状态保持有效")
	expect_eq(root_session.state.focus_id, original_root_focus, "根会话焦点保留在 open_settings")
	expect_eq(host.get_layer_count(PAGE_ROOT), 0, "根页不计入宿主场景实例")
	expect_true(base_layer.visible, "冻结时基础层仍然可见")
	expect_eq(base_layer.process_mode, Node.PROCESS_MODE_DISABLED, "默认 FROZEN 模式暂停基础层")
	expect_ne(base_layer.process_mode, original_base_mode, "基础层处理模式确实发生变化")
	var blocker: Control = host.get_input_blocker()
	expect_not_null(blocker, "存在输入拦截层")
	if blocker != null:
		expect_true(blocker.visible, "叠加子场景时拦截层可见")
		expect_eq(blocker.get_parent(), host, "输入拦截层由宿主直接持有")
		var blocker_index: int = blocker.get_index()
		expect_eq(settings_root.get_index(), blocker_index + 1, "场景根紧邻并位于拦截层上方")
	var payload: Variant = settings_root.call("get_received_payload")
	expect_true(payload is Dictionary, "设置场景收到根动作传入的 Dictionary 载荷")
	if payload is Dictionary:
		var payload_dict: Dictionary[String, Variant] = {}
		payload_dict.assign(payload)
		expect_eq(payload_dict.get("from"), "根页", "载荷保留来源文本")
		expect_eq(payload_dict.get("focus"), "volume", "载荷保留请求的焦点提示")
	expect_true(settings_root.get_node("%PayloadLabel") is Label, "设置场景拥有载荷反馈标签")
	var payload_label: Label = settings_root.get_node("%PayloadLabel") as Label
	expect_true(payload_label.text.contains("根页"), "场景内标签展示首次创建载荷")
	expect_eq(
		root_presenter.view_container.get_child_count(),
		4,
		"压入子场景后根页四个视图仍留在容器中",
	)
	for view: Node in root_presenter.view_container.get_children():
		expect_true((view as CanvasItem).visible, "根页预置视图保持可见")
	expect_true(root_presenter.is_pinned_to(root_session), "根展示器不会改绑子会话")
	expect_true(router.stack == controller.stack, "输入路由器仍指向唯一共享栈")
	_unmount_scene(scene)


## 设置页修改值后确认返回应携带快照。[br]
## 再次打开应恢复同一场景、会话、值与焦点。
func test_cached_settings_preserve_scene_session_values_and_focus() -> void:
	var scene: Control = _mount_ready_scene()
	if scene == null:
		return
	var controller: MenuController = _get_controller(scene)
	var host: MenuSceneHost = _get_host(scene)
	var router: MenuInputRouter = _get_router(scene)
	router.mouse_input_enabled = true
	var stack: MenuStack = _get_stack(scene)
	router.route_intent(MenuIntent.confirm())
	var first_session: MenuSession = _get_active_session(scene)
	var first_root: Control = _get_layer_root(scene, first_session)
	expect_eq(_get_active_focus(scene), &"volume", "首次打开设置聚焦 volume")
	router.route_intent(MenuIntent.confirm())
	var volume_state: MenuEntryState = first_session.get_entry(&"volume")
	expect_eq(int(volume_state.value), 70, "确认 volume 后 60 增加到 70")
	expect_eq(str(volume_state.metadata.get(&"value_text")), "70%", "volume 文本同步为 70%")
	router.route_intent(MenuIntent.move(Vector2i.DOWN))
	router.route_intent(MenuIntent.confirm())
	var music_state: MenuEntryState = first_session.get_entry(&"music")
	expect_false(bool(music_state.value), "music 从 ON 翻转为 false")
	expect_eq(str(music_state.metadata.get(&"value_text")), "OFF", "music 文本同步为 OFF")
	expect_true(router.activate_entry(&"confirm_settings"), "直接激活确认按钮")
	_expect_stack(scene, PAGE_ROOT, [PAGE_ROOT] as Array[StringName], "设置确认返回后")
	expect_eq(scene.call("get_last_return_from"), PAGE_SETTINGS, "返回通知来自 settings")
	expect_false(bool(scene.call("is_last_return_cancelled")), "确认动作不是取消")
	expect_eq(int(scene.call("get_return_count")), 1, "收到一次返回通知")
	var first_return: Variant = scene.call("get_last_return_value")
	expect_true(first_return is Dictionary, "确认返回携带 Dictionary")
	if first_return is Dictionary:
		var result: Dictionary[String, Variant] = {}
		result.assign(first_return)
		expect_eq(result.get("saved"), true, "返回值 saved=true")
		expect_eq(result.get("source"), "settings", "返回值标记来源 settings")
		expect_eq(result.get("volume"), 70, "返回值包含最新 volume")
		expect_eq(result.get("music"), false, "返回值包含最新 music")
		expect_eq(result.get("reduce_motion"), false, "返回值包含未改动的 reduce_motion")
	expect_eq(host.get_layer_count(PAGE_SETTINGS), 1, "确认返回后设置场景进入空闲缓存")
	expect_true(is_instance_valid(first_root), "复用缓存的场景节点未被释放")
	expect_false(first_root.visible, "缓存的设置场景被隐藏")
	expect_eq(first_root.process_mode, Node.PROCESS_MODE_DISABLED, "缓存的设置场景暂停处理")
	expect_eq(_get_active_focus(scene), &"open_settings", "返回后根页焦点仍是打开设置前的条目")
	var return_label: Label = scene.get_node("%ReturnValueLabel") as Label
	expect_true(return_label.text.contains("确认返回"), "右侧返回栏显示确认返回")
	expect_true(return_label.text.contains("70"), "右侧返回栏展示返回值内容")
	expect_true(router.activate_entry(&"open_settings_again"), "根页通过动作再次打开 settings")
	_expect_stack(
		scene,
		PAGE_SETTINGS,
		[PAGE_ROOT, PAGE_SETTINGS] as Array[StringName],
		"第二次打开设置后",
	)
	var second_session: MenuSession = _get_active_session(scene)
	var second_root: Control = _get_layer_root(scene, second_session)
	expect_same(second_session as Object, first_session as Object, "空闲设置会话被复用")
	expect_same(second_root as Object, first_root as Object, "空闲设置场景实例被复用")
	expect_eq(host.get_layer_count(PAGE_SETTINGS), 1, "复用一个实例后仍只有一个设置场景")
	expect_true(second_root.visible, "复用的设置场景重新显示")
	expect_ne(second_root.process_mode, Node.PROCESS_MODE_DISABLED, "重新成为顶层后恢复处理")
	expect_eq(int(second_session.get_entry(&"volume").value), 70, "复用保留了 volume 值")
	expect_false(bool(second_session.get_entry(&"music").value), "复用保留了 music 值")
	expect_eq(_get_active_focus(scene), &"confirm_settings", "复用保留了上次退出时的焦点")
	expect_eq(stack.get_depth(), 2, "再次打开后深度仍为 2")
	var payload: Variant = second_root.call("get_received_payload")
	if payload is Dictionary:
		var original_payload: Dictionary[String, Variant] = {}
		original_payload.assign(payload)
		expect_eq(original_payload.get("from"), "根页", "复用已有会话不重新应用新载荷")
	expect_eq(
		scene.get_node("%StackLabel").text,
		"STACK 2 · settings",
		"标题栏状态同步更新",
	)
	router.activate_entry(&"cancel_settings")
	_expect_stack(scene, PAGE_ROOT, [PAGE_ROOT] as Array[StringName], "取消设置返回后")
	expect_true(bool(scene.call("is_last_return_cancelled")), "cancel_requested 被报告为取消")
	var cancel_value: Variant = scene.call("get_last_return_value")
	expect_true(cancel_value is Dictionary, "取消按钮也可携带返回数据")
	if cancel_value is Dictionary:
		var cancel_dict: Dictionary[String, Variant] = {}
		cancel_dict.assign(cancel_value)
		expect_eq(cancel_dict.get("saved"), false, "取消返回值 saved=false")
		expect_eq(cancel_dict.get("source"), "settings", "取消返回值同样标明来源")
	expect_eq(host.get_layer_count(PAGE_SETTINGS), 1, "取消返回后设置场景同样进入缓存")
	_unmount_scene(scene)


## 档案页 reuse_session=false，因此返回即释放，重新打开得到全新场景与会话。
func test_profile_scene_is_released_and_recreated_fresh() -> void:
	var scene: Control = _mount_ready_scene()
	if scene == null:
		return
	var host: MenuSceneHost = _get_host(scene)
	var router: MenuInputRouter = _get_router(scene)
	router.mouse_input_enabled = true
	router.activate_entry(&"open_profile")
	_expect_stack(scene, PAGE_PROFILE, [PAGE_ROOT, PAGE_PROFILE] as Array[StringName], "打开档案后")
	var first_session: MenuSession = _get_active_session(scene)
	var first_root: Control = _get_layer_root(scene, first_session)
	expect_not_null(first_root, "档案场景已实例化")
	var first_instance_id: int = first_root.get_instance_id() if first_root != null else 0
	expect_eq(host.get_layer_count(PAGE_PROFILE), 1, "一个活动档案场景")
	expect_eq(_get_active_focus(scene), &"public_profile", "档案初始焦点")
	router.route_intent(MenuIntent.confirm())
	router.route_intent(MenuIntent.move(Vector2i.DOWN))
	router.route_intent(MenuIntent.confirm())
	expect_false(bool(first_session.get_entry(&"public_profile").value), "档案开关已翻转")
	expect_eq(int(first_session.get_entry(&"profile_visibility").value), 50, "档案滑条从 40 变为 50")
	expect_true(router.activate_entry(&"save_profile"), "激活保存并返回")
	_expect_stack(scene, PAGE_ROOT, [PAGE_ROOT] as Array[StringName], "档案保存返回后")
	expect_eq(host.get_layer_count(PAGE_PROFILE), 0, "不缓存的档案层被宿主移除计数")
	expect_null(_get_layer_root(scene, first_session), "宿主不再映射已释放档案会话")
	if first_root != null:
		expect_false(first_root.is_inside_tree(), "档案场景节点已立即移出场景树")
		expect_null(first_root.get_parent(), "档案场景节点已从宿主摘除，等待延迟释放")
	var saved: Variant = scene.call("get_last_return_value")
	expect_true(saved is Dictionary, "档案返回值是 Dictionary")
	if saved is Dictionary:
		var saved_dict: Dictionary[String, Variant] = {}
		saved_dict.assign(saved)
		expect_eq(saved_dict.get("source"), "profile", "返回值来源 profile")
		expect_eq(saved_dict.get("public_profile"), false, "返回值包含 public_profile")
		expect_eq(saved_dict.get("profile_visibility"), 50, "返回值包含 profile_visibility")
	router.activate_entry(&"open_profile")
	_expect_stack(scene, PAGE_PROFILE, [PAGE_ROOT, PAGE_PROFILE] as Array[StringName], "重新打开档案后")
	var second_session: MenuSession = _get_active_session(scene)
	var second_root: Control = _get_layer_root(scene, second_session)
	expect_false(is_same(second_session as Object, first_session as Object), "档案重新创建全新会话")
	expect_not_null(second_root, "新档案场景已创建")
	expect_ne(second_root.get_instance_id(), first_instance_id, "档案重新创建全新场景节点")
	expect_true(bool(second_session.get_entry(&"public_profile").value), "新档案恢复默认 true")
	expect_eq(int(second_session.get_entry(&"profile_visibility").value), 40, "新档案恢复默认 40")
	expect_eq(_get_active_focus(scene), &"public_profile", "新档案恢复默认焦点")
	expect_eq(host.get_layer_count(PAGE_PROFILE), 1, "此时仅有一个档案实例")
	router.activate_entry(&"open_advanced")
	_expect_stack(
		scene,
		PAGE_ADVANCED,
		[PAGE_ROOT, PAGE_PROFILE, PAGE_ADVANCED] as Array[StringName],
		"从档案打开高级选项后",
	)
	expect_eq(host.get_layer_count(PAGE_PROFILE), 1, "三级时父档案场景仍保留")
	expect_eq(host.get_layer_count(PAGE_ADVANCED), 1, "三级时高级选项场景创建")
	router.activate_entry(&"cancel_advanced")
	_expect_stack(scene, PAGE_PROFILE, [PAGE_ROOT, PAGE_PROFILE] as Array[StringName], "高级选项取消后")
	expect_eq(host.get_layer_count(PAGE_PROFILE), 1, "父档案场景仍使用同一实例")
	expect_eq(host.get_layer_count(PAGE_ADVANCED), 1, "高级选项场景空闲保留")
	_expect_active_session_same(scene, second_session, "从高级选项返回后恢复原档案会话")
	expect_eq(_get_active_focus(scene), &"open_advanced", "恢复档案层时保留离开时的焦点")
	router.activate_entry(&"open_advanced")
	var reopened_advanced: MenuSession = _get_active_session(scene)
	var advanced_root: Control = _get_layer_root(scene, reopened_advanced)
	expect_not_null(advanced_root, "再次进入高级选项复用缓存场景")
	_expect_stack(
		scene,
		PAGE_ADVANCED,
		[PAGE_ROOT, PAGE_PROFILE, PAGE_ADVANCED] as Array[StringName],
		"再次打开高级选项后",
	)
	expect_true(router.activate_entry(&"confirm_advanced"), "确认高级选项并返回")
	_expect_stack(scene, PAGE_PROFILE, [PAGE_ROOT, PAGE_PROFILE] as Array[StringName], "确认高级选项后")
	expect_false(bool(scene.call("is_last_return_cancelled")), "高级选项确认不是取消")
	var advanced_value: Variant = scene.call("get_last_return_value")
	if advanced_value is Dictionary:
		var advanced_dict: Dictionary[String, Variant] = {}
		advanced_dict.assign(advanced_value)
		expect_eq(advanced_dict.get("source"), "advanced", "返回结果显示高级选项来源")
		expect_eq(advanced_dict.get("diagnostic_mode"), false, "确认时诊断模式仍为 false")
	router.activate_entry(&"cancel_profile")
	_expect_stack(scene, PAGE_ROOT, [PAGE_ROOT] as Array[StringName], "档案取消后回到根页")
	expect_true(bool(scene.call("is_last_return_cancelled")), "档案取消请求标记 cancelled")
	expect_eq(host.get_layer_count(PAGE_PROFILE), 0, "档案取消后仍立即释放")
	expect_eq(host.get_layer_count(PAGE_ADVANCED), 1, "根页时高级选项仍留在空闲缓存")
	_unmount_scene(scene)


## 三级叠加时应冻结下方场景与基础层，逐层返回后恢复处理模式、焦点和输入拦截。
func test_three_levels_freeze_and_restore_in_order() -> void:
	var scene: Control = _mount_ready_scene()
	if scene == null:
		return
	var host: MenuSceneHost = _get_host(scene)
	var router: MenuInputRouter = _get_router(scene)
	router.mouse_input_enabled = true
	var base_layer: Control = scene.get_node("BaseLayer") as Control
	var base_mode: Node.ProcessMode = base_layer.process_mode
	var root_session: MenuSession = _get_active_session(scene)
	router.activate_entry(&"open_profile")
	var profile_session: MenuSession = _get_active_session(scene)
	var profile_root: Control = _get_layer_root(scene, profile_session)
	var profile_mode: Node.ProcessMode = profile_root.process_mode
	expect_ne(profile_mode, Node.PROCESS_MODE_DISABLED, "档案层在顶层时未暂停")
	router.activate_entry(&"open_advanced")
	_expect_stack(
		scene,
		PAGE_ADVANCED,
		[PAGE_ROOT, PAGE_PROFILE, PAGE_ADVANCED] as Array[StringName],
		"三级叠加后",
	)
	var advanced_session: MenuSession = _get_active_session(scene)
	var advanced_root: Control = _get_layer_root(scene, advanced_session)
	expect_not_null(advanced_root, "取得高级选项场景根")
	expect_true(advanced_root.visible, "顶层高级选项可见")
	expect_ne(advanced_root.process_mode, Node.PROCESS_MODE_DISABLED, "顶层高级选项启用处理")
	expect_true(profile_root.visible, "被覆盖的档案层默认保持可见")
	expect_eq(profile_root.process_mode, Node.PROCESS_MODE_DISABLED, "被覆盖的档案层完全冻结")
	expect_eq(base_layer.process_mode, Node.PROCESS_MODE_DISABLED, "三级时基础层仍冻结")
	var blocker: Control = host.get_input_blocker()
	expect_true(blocker.visible, "三级时输入拦截层可见")
	expect_eq(advanced_root.get_index(), blocker.get_index() + 1, "高级选项场景位于拦截层上方")
	expect_true(profile_root.get_index() < blocker.get_index(), "档案层位于拦截层下方")
	expect_false(root_session == null, "栈中仍有根会话")
	var profile_presenter: MenuPresenter = profile_root.get_node("MenuPresenter") as MenuPresenter
	expect_true(profile_presenter.is_pinned_to(profile_session), "档案展示器固定自己的会话")
	expect_eq(profile_presenter.get_presented_session(), profile_session, "档案展示器不会观察顶层高级选项")
	router.route_intent(MenuIntent.confirm())
	expect_true(bool(advanced_session.get_entry(&"diagnostic_mode").value), "确认顶层开关只改高级选项")
	expect_true(bool(profile_session.get_entry(&"public_profile").value), "下层档案值未被输入穿透修改")
	expect_true(router.activate_entry(&"confirm_advanced"), "高级选项确认返回")
	_expect_stack(scene, PAGE_PROFILE, [PAGE_ROOT, PAGE_PROFILE] as Array[StringName], "弹出高级选项后")
	expect_true(_get_active_session(scene) == profile_session, "活动会话恢复为原档案会话")
	expect_eq(profile_root.process_mode, profile_mode, "档案场景恢复进入前处理模式")
	expect_true(profile_root.visible, "档案场景仍可见")
	expect_eq(base_layer.process_mode, Node.PROCESS_MODE_DISABLED, "返回至子菜单时基础层仍冻结")
	expect_eq(_get_active_focus(scene), &"open_advanced", "档案层焦点保留在离开的按钮")
	var advanced_root_after: Control = _get_layer_root(scene, advanced_session)
	expect_true(is_instance_valid(advanced_root_after), "reuse_session=true 的高级选项场景保留")
	expect_false(advanced_root_after.visible, "空出的高级选项场景隐藏")
	expect_eq(host.get_layer_count(PAGE_ADVANCED), 1, "高级选项层成为空闲缓存")
	var advanced_value: Variant = scene.call("get_last_return_value")
	if advanced_value is Dictionary:
		var advanced_dict: Dictionary[String, Variant] = {}
		advanced_dict.assign(advanced_value)
		expect_eq(advanced_dict.get("diagnostic_mode"), true, "高级选项返回修改后的 true")
	expect_true(router.activate_entry(&"save_profile"), "档案确认返回根页")
	_expect_stack(scene, PAGE_ROOT, [PAGE_ROOT] as Array[StringName], "全部退出后")
	expect_true(_get_active_session(scene) == root_session, "恢复最初根会话对象")
	expect_eq(base_layer.process_mode, base_mode, "根页重新激活后基础层处理模式复原")
	expect_eq(_get_active_focus(scene), &"open_profile", "根页焦点保留在 open_profile")
	expect_false(host.get_input_blocker().visible, "没有活动子场景时输入拦截层隐藏")
	expect_eq(host.get_layer_count(PAGE_ADVANCED), 1, "被覆盖过的高级选项仍缓存")
	_unmount_scene(scene)


## 从设置页递归打开同一场景时应创建第二组实例与会话，互不覆盖。
func test_recursive_settings_creates_second_instance_and_restores_parent() -> void:
	var scene: Control = _mount_ready_scene()
	if scene == null:
		return
	var host: MenuSceneHost = _get_host(scene)
	var router: MenuInputRouter = _get_router(scene)
	router.mouse_input_enabled = true
	router.activate_entry(&"open_settings")
	var parent_session: MenuSession = _get_active_session(scene)
	var parent_root: Control = _get_layer_root(scene, parent_session)
	router.route_intent(MenuIntent.confirm())
	expect_eq(int(parent_session.get_entry(&"volume").value), 70, "父设置层 volume 改为 70")
	router.activate_entry(&"open_settings_nested")
	_expect_stack(
		scene,
		PAGE_SETTINGS,
		[PAGE_ROOT, PAGE_SETTINGS, PAGE_SETTINGS] as Array[StringName],
		"设置递归打开后",
	)
	var child_session: MenuSession = _get_active_session(scene)
	var child_root: Control = _get_layer_root(scene, child_session)
	expect_false(is_same(child_session as Object, parent_session as Object), "递归层不是正在使用的父会话")
	expect_not_null(child_root, "递归层拥有第二个场景根")
	expect_false(is_same(child_root as Object, parent_root as Object), "递归层实例化第二个场景对象")
	expect_eq(host.get_layer_count(PAGE_SETTINGS), 2, "同一 page_id 同时存在两个活动实例")
	expect_true(parent_root.visible, "父设置场景保持可见")
	expect_eq(parent_root.process_mode, Node.PROCESS_MODE_DISABLED, "父设置场景冻结处理")
	expect_ne(child_root.process_mode, Node.PROCESS_MODE_DISABLED, "子设置场景处理输入")
	expect_eq(int(child_session.get_entry(&"volume").value), 60, "新设置会话从默认 60 开始")
	expect_eq(_get_active_focus(scene), &"volume", "新设置会话从默认焦点开始")
	var child_payload: Variant = child_root.call("get_received_payload")
	if child_payload is Dictionary:
		var child_dict: Dictionary[String, Variant] = {}
		child_dict.assign(child_payload)
		expect_eq(child_dict.get("from"), "settings 内部递归", "递归层收到自己的新载荷")
	router.route_intent(MenuIntent.confirm())
	expect_eq(int(child_session.get_entry(&"volume").value), 70, "子设置层 volume 独立变为 70")
	router.route_intent(MenuIntent.confirm())
	expect_eq(int(child_session.get_entry(&"volume").value), 80, "子设置层 volume 继续变为 80")
	expect_true(router.activate_entry(&"confirm_settings"), "子设置层确认并返回")
	_expect_stack(
		scene,
		PAGE_SETTINGS,
		[PAGE_ROOT, PAGE_SETTINGS] as Array[StringName],
		"递归子设置返回后",
	)
	expect_true(_get_active_session(scene) == parent_session, "恢复父设置会话对象")
	var nested_value: Variant = scene.call("get_last_return_value")
	if nested_value is Dictionary:
		var nested_dict: Dictionary[String, Variant] = {}
		nested_dict.assign(nested_value)
		expect_eq(nested_dict.get("volume"), 80, "父界面收到嵌套层的原始返回值")
	expect_eq(int(parent_session.get_entry(&"volume").value), 70, "父设置层 volume 仍为 70")
	expect_eq(_get_active_focus(scene), &"open_settings_nested", "父设置焦点仍保留在递归入口")
	expect_false(child_root.visible, "弹出的子设置场景隐藏为空闲实例")
	expect_eq(host.get_layer_count(PAGE_SETTINGS), 2, "空闲与活动两个实例均保留")
	var child_payload_after: Variant = child_root.call("get_received_payload")
	if child_payload_after is Dictionary:
		var after_dict: Dictionary[String, Variant] = {}
		after_dict.assign(child_payload_after)
		expect_eq(after_dict.get("from"), "settings 内部递归", "子场景缓存保留自己的原始载荷")
	router.activate_entry(&"cancel_settings")
	_expect_stack(scene, PAGE_ROOT, [PAGE_ROOT] as Array[StringName], "父设置取消后")
	expect_eq(host.get_layer_count(PAGE_SETTINGS), 2, "返回根页后两个设置实例都进入空闲池")
	expect_true(bool(scene.call("is_last_return_cancelled")), "父设置使用取消结果返回")
	router.activate_entry(&"open_settings")
	_expect_stack(
		scene,
		PAGE_SETTINGS,
		[PAGE_ROOT, PAGE_SETTINGS] as Array[StringName],
		"从两个空闲实例中再次打开设置",
	)
	var reused_session: MenuSession = _get_active_session(scene)
	expect_true(
		reused_session == child_session or reused_session == parent_session,
		"再次打开从空闲池复用已存在会话，不创建第三组",
	)
	expect_eq(host.get_layer_count(PAGE_SETTINGS), 2, "再次打开没有增加实例数量")
	_unmount_scene(scene)


## 取消路由只应由顶层处理。[br]
## 直接清空返回记录只影响根界面，不改动共享栈。
func test_cancel_routing_and_clear_log_keep_stack_consistent() -> void:
	var scene: Control = _mount_ready_scene()
	if scene == null:
		return
	var router: MenuInputRouter = _get_router(scene)
	router.mouse_input_enabled = true
	var stack: MenuStack = _get_stack(scene)
	expect_true(router.activate_entry(&"open_profile"), "打开档案子菜单")
	expect_true(router.route_intent(MenuIntent.cancel()), "X / Esc 等价的路由取消由顶层处理")
	_expect_stack(scene, PAGE_ROOT, [PAGE_ROOT] as Array[StringName], "顶层收到路由取消后")
	expect_true(bool(scene.call("is_last_return_cancelled")), "路由取消被标记为 cancelled")
	expect_null(scene.call("get_last_return_value"), "没有业务返回值的路由取消携带 null")
	expect_false(stack.is_empty(), "子菜单取消不会清空共享栈")
	expect_true(router.activate_entry(&"open_settings"), "再打开设置以产生带值返回")
	expect_true(router.activate_entry(&"confirm_settings"), "确认设置并携带字典返回")
	expect_eq(int(scene.call("get_return_count")), 2, "累计返回次数为 2")
	expect_true(router.activate_entry(&"clear_return_log"), "根页执行本地清空记录动作")
	_expect_stack(scene, PAGE_ROOT, [PAGE_ROOT] as Array[StringName], "清空记录不改变栈")
	expect_eq(int(scene.call("get_return_count")), 0, "清空后返回次数归零")
	expect_null(scene.call("get_last_return_value"), "清空后返回值恢复 null")
	expect_eq(scene.call("get_last_return_from"), &"", "清空后来源恢复空标识")
	expect_false(bool(scene.call("is_last_return_cancelled")), "清空后取消标记复位")
	var return_label: Label = scene.get_node("%ReturnValueLabel") as Label
	expect_true(return_label.text.contains("尚未从子菜单返回"), "清空后返回栏恢复占位提示")
	expect_eq(_get_active_page(scene), PAGE_ROOT, "清空返回记录后仍停留根页")
	expect_eq(_get_stack(scene).get_depth(), 1, "清空记录不改变栈深度")
	_unmount_scene(scene)


## 仅键盘模式对根页与所有场景子层统一生效，键盘仍可跨层操作且恢复鼠标后会重新生效。
func test_mouse_input_toggle_across_scene_layers_keeps_keyboard_working() -> void:
	var scene: Control = _mount_ready_scene()
	if scene == null:
		return
	var host: MenuSceneHost = _get_host(scene)
	var router: MenuInputRouter = _get_router(scene)
	var root_presenter: MenuPresenter = _get_root_presenter(scene)
	var root_session: MenuSession = _get_active_session(scene)
	var settings_view: MenuEntryViewDefault = (
		root_presenter.get_view(&"open_settings") as MenuEntryViewDefault
	)
	var profile_view: MenuEntryViewDefault = (
		root_presenter.get_view(&"open_profile") as MenuEntryViewDefault
	)
	expect_false(router.mouse_input_enabled, "场景栈演示默认关闭鼠标操作")
	router.mouse_input_enabled = true
	router.mouse_input_enabled = false
	profile_view.mouse_entered.emit()
	settings_view.gui_input.emit(_make_left_click_event(true))
	expect_eq(_get_active_focus(scene), &"open_settings", "关闭鼠标后根页悬停与点击不改变焦点")
	expect_eq(_get_stack_pages(scene), [PAGE_ROOT] as Array[StringName], "关闭鼠标后根页点击不压入场景")
	_expect_stack(scene, PAGE_ROOT, [PAGE_ROOT] as Array[StringName], "根页仅键盘模式")
	expect_eq(host.get_layer_count(PAGE_SETTINGS), 0, "关闭鼠标后点击不创建设置场景")
	expect_true(router.route_event(_make_key_event(KEY_DOWN, true, false)), "根页方向键在仅键盘模式可用")
	expect_eq(_get_active_focus(scene), &"open_profile", "根页方向键聚焦档案入口")
	expect_true(router.route_event(_make_key_event(KEY_Z, true, false)), "根页 Z 键在仅键盘模式可用")
	_expect_stack(
		scene,
		PAGE_PROFILE,
		[PAGE_ROOT, PAGE_PROFILE] as Array[StringName],
		"根页键盘确认打开档案子场景",
	)
	expect_eq(host.get_layer_count(PAGE_PROFILE), 1, "键盘打开创建一个档案场景层")
	var profile_session: MenuSession = _get_active_session(scene)
	var profile_root: Control = _get_layer_root(scene, profile_session)
	expect_not_null(profile_root, "键盘打开的档案场景可定位")
	if profile_root == null:
		_unmount_scene(scene)
		return
	var profile_presenter: MenuPresenter = profile_root.get_node("MenuPresenter") as MenuPresenter
	var public_view: MenuEntryViewDefault = (
		profile_presenter.get_view(&"public_profile") as MenuEntryViewDefault
	)
	var visibility_view: MenuEntryViewDefault = (
		profile_presenter.get_view(&"profile_visibility") as MenuEntryViewDefault
	)
	var save_view: MenuEntryViewDefault = (
		profile_presenter.get_view(&"save_profile") as MenuEntryViewDefault
	)
	expect_eq(profile_session.state.focus_id, &"public_profile", "档案场景使用自己的初始焦点")
	visibility_view.mouse_entered.emit()
	public_view.gui_input.emit(_make_left_click_event(true))
	expect_eq(profile_session.state.focus_id, &"public_profile", "子场景悬停与点击不改变焦点")
	expect_true(bool(profile_session.get_entry(&"public_profile").value), "子场景点击不切换开关值")
	expect_eq(_get_stack_pages(scene), [PAGE_ROOT, PAGE_PROFILE] as Array[StringName], "子场景点击不改栈")
	expect_true(router.route_event(_make_key_event(KEY_DOWN, true, false)), "子场景方向键在仅键盘模式可用")
	expect_eq(profile_session.state.focus_id, &"profile_visibility", "子场景方向键聚焦公开范围")
	expect_true(router.route_event(_make_key_event(KEY_Z, true, false)), "子场景 Z 键在仅键盘模式可用")
	expect_eq(int(profile_session.get_entry(&"profile_visibility").value), 50, "键盘确认修改档案场景值")
	var visibility_after: MenuEntryViewDefault = (
		profile_presenter.get_view(&"profile_visibility") as MenuEntryViewDefault
	)
	expect_eq(visibility_after.get_value_text(), "50%", "档案视图刷新为 50%")
	expect_true(router.route_event(_make_key_event(KEY_DOWN, true, false)), "键盘从公开范围下移到保存")
	expect_true(router.route_event(_make_key_event(KEY_DOWN, true, false)), "键盘从保存下移到取消")
	expect_true(router.route_event(_make_key_event(KEY_DOWN, true, false)), "键盘从取消下移到高级选项")
	expect_eq(profile_session.state.focus_id, &"open_advanced", "键盘聚焦打开高级选项")
	expect_true(router.route_event(_make_key_event(KEY_Z, true, false)), "键盘确认打开第三层场景")
	_expect_stack(
		scene,
		PAGE_ADVANCED,
		[PAGE_ROOT, PAGE_PROFILE, PAGE_ADVANCED] as Array[StringName],
		"仅键盘模式可继续叠加第三层",
	)
	expect_eq(host.get_layer_count(PAGE_ADVANCED), 1, "键盘打开一个高级选项场景层")
	expect_true(router.route_event(_make_key_event(KEY_Z, true, false)), "第三层键盘确认可用")
	var advanced_session: MenuSession = _get_active_session(scene)
	expect_true(bool(advanced_session.get_entry(&"diagnostic_mode").value), "第三层键盘确认修改了值")
	expect_true(router.route_event(_make_key_event(KEY_X, true, false)), "第三层键盘取消可用")
	_expect_stack(
		scene,
		PAGE_PROFILE,
		[PAGE_ROOT, PAGE_PROFILE] as Array[StringName],
		"第三层键盘取消返回档案层",
	)
	expect_eq(_get_active_session(scene), profile_session, "返回后恢复档案会话")
	expect_eq(profile_session.state.focus_id, &"open_advanced", "返回后档案焦点仍保留")
	expect_eq(int(profile_session.get_entry(&"profile_visibility").value), 50, "返回后档案值仍保留")
	save_view.gui_input.emit(_make_left_click_event(true))
	_expect_stack(
		scene,
		PAGE_PROFILE,
		[PAGE_ROOT, PAGE_PROFILE] as Array[StringName],
		"关闭鼠标时点击保存不会弹出档案层",
	)
	expect_eq(profile_session.state.focus_id, &"open_advanced", "被拦截的保存点击不改档案焦点")
	expect_true(router.route_event(_make_key_event(KEY_X, true, false)), "档案层键盘取消可用")
	_expect_stack(scene, PAGE_ROOT, [PAGE_ROOT] as Array[StringName], "档案层键盘取消返回根页")
	expect_eq(_get_active_session(scene), root_session, "返回后恢复最初根会话")
	expect_eq(root_session.state.focus_id, &"open_profile", "返回后根焦点仍保留在档案入口")
	router.mouse_input_enabled = true
	settings_view.mouse_entered.emit()
	expect_eq(root_session.state.focus_id, &"open_settings", "重新允许鼠标后根页悬停恢复")
	settings_view.gui_input.emit(_make_left_click_event(true))
	_expect_stack(
		scene,
		PAGE_SETTINGS,
		[PAGE_ROOT, PAGE_SETTINGS] as Array[StringName],
		"重新允许鼠标后根页点击打开设置场景",
	)
	expect_eq(host.get_layer_count(PAGE_SETTINGS), 1, "恢复后的鼠标点击创建真实设置场景")
	_unmount_scene(scene)


## 断言当前活动会话就是指定对象。
func _expect_active_session_same(
	p_scene: Control,
	p_expected: MenuSession,
	p_label: String,
) -> void:
	expect_true(_get_active_session(p_scene) == p_expected, p_label)
