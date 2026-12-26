extends MenuTestCase


##
## 嵌套演示与内嵌演示的回归测试。
##
## 覆盖静态场景壳、两个窗口尺寸下的等比缩放、嵌入场景栈逐级 Esc。[br]
## 覆盖 PackedScene 与 existing-node（embedded_source）两条内层路径的确认、取消、根 Esc。[br]
## 覆盖外层焦点恢复、返回值文本、全程不变暗，以及真实鼠标事件贯通的内嵌全路径。
##


## 总入口场景路径。
const HUB_PATH: String = "res://scenes/examples/menu_demo_hub/menu_demo_hub.tscn"

## 嵌套演示场景路径。
const NESTED_PATH: String = "res://scenes/examples/menu_nested_demo/menu_nested_demo.tscn"

## 内嵌演示场景路径。
const EMBEDDED_PATH: String = "res://scenes/examples/menu_embedded_demo/menu_embedded_demo.tscn"

## 嵌套演示中承载静态场景实例的宿主节点路径。
const NESTED_HOST_PATH: String = "NestedMargin/NestedColumn/StackDemoHost"

## 嵌套演示内嵌场景的设计尺寸。
const NESTED_DESIGN_SIZE: Vector2 = Vector2(1152.0, 648.0)

## 演示测试使用的桌面窗口尺寸。
const TEST_WINDOW_SIZE: Vector2i = Vector2i(1280, 960)


## 等待指定数量的进程帧，让布局、焦点、视图激活与延迟释放完成。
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


## 从根窗口移除并立即释放指定节点，同时清理它占据的当前场景引用。
func _unmount_scene(p_scene: Node) -> void:
	if p_scene == null or not is_instance_valid(p_scene):
		return
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree.current_scene == p_scene:
		tree.current_scene = null
	if p_scene.get_parent() == tree.root:
		tree.root.remove_child(p_scene)
	p_scene.free()


## 构造一个真实键盘按下或释放事件，同时设置物理键码。
func _key_event(p_key: int, p_pressed: bool) -> InputEventKey:
	var event: InputEventKey = InputEventKey.new()
	event.keycode = p_key as Key
	event.physical_keycode = p_key as Key
	event.pressed = p_pressed
	event.echo = false
	return event


## 向真实根窗口注入一次完整按键，按下和释放后各等一帧，释放后再多等一帧让焦点稳定。
func _tap_key(p_tree: SceneTree, p_key: int) -> void:
	p_tree.root.push_input(_key_event(p_key, true))
	await p_tree.process_frame
	p_tree.root.push_input(_key_event(p_key, false))
	await p_tree.process_frame
	await p_tree.process_frame


## 向真实根窗口注入一次绝对坐标鼠标移动事件。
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


## 递归收集节点树中的 Label 文本，供可见标签刷新断言使用。
func _collect_labels(p_node: Node, p_out: PackedStringArray) -> void:
	if p_node is Label:
		p_out.append((p_node as Label).text)
	for child: Node in p_node.get_children():
		_collect_labels(child, p_out)


## 把一张菜单视图的全部 Label 文本连成可检索字符串。
func _menu_text(p_view: Control) -> String:
	if p_view == null:
		return ""
	var parts: PackedStringArray = PackedStringArray()
	_collect_labels(p_view, parts)
	return " | ".join(parts)


## 记录稳定外壳与两张外层视图自身的 modulate，插件内部动态宿主不纳入快照。
func _collect_modulates(p_node: Node, p_out: Dictionary[int, Color]) -> void:
	if p_node is CanvasItem:
		p_out[p_node.get_instance_id()] = (p_node as CanvasItem).modulate
	if p_node is MenuEntryViewEmbedded:
		return
	for child: Node in p_node.get_children():
		_collect_modulates(child, p_out)


## 获取稳定外壳与两张内嵌视图的初始 modulate 快照。
func _snapshot_modulates(p_node: Node) -> Dictionary[int, Color]:
	var snapshot: Dictionary[int, Color] = {}
	_collect_modulates(p_node, snapshot)
	return snapshot


## 检查快照中的节点仍有效且 modulate 与初始值逐通道一致。
func _has_unchanged_modulates(p_snapshot: Dictionary[int, Color]) -> bool:
	for node_id: int in p_snapshot.keys():
		var node: Variant = instance_from_id(node_id)
		if node == null or not is_instance_valid(node) or not (node is CanvasItem):
			return false
		if (node as CanvasItem).modulate != p_snapshot[node_id]:
			return false
	return true


## 断言嵌套宿主在指定窗口尺寸下保持设计尺寸、等比缩放并居中。
func _assert_scaled_and_centered(
	p_host: Control, p_embedded: Control, p_tag: String,
) -> void:
	var available: Vector2 = p_host.size
	var expected_factor: float = minf(
		available.x / NESTED_DESIGN_SIZE.x, available.y / NESTED_DESIGN_SIZE.y,
	)
	var expected_position: Vector2 = (
		available - NESTED_DESIGN_SIZE * expected_factor
	) * 0.5
	expect_true(available.x > 0.0 and available.y > 0.0, "%s：宿主应有可见空间。" % p_tag)
	expect_true(expected_factor > 0.0, "%s：宿主应有正缩放因子。" % p_tag)
	expect_true(
		is_equal_approx(p_embedded.scale.x, expected_factor)
			and is_equal_approx(p_embedded.scale.y, expected_factor),
		"%s：嵌入实例应按宿主与设计尺寸的较小比值等比缩放。" % p_tag,
	)
	expect_true(
		p_embedded.scale.x > 0.0
			and is_equal_approx(p_embedded.scale.x, p_embedded.scale.y),
		"%s：嵌入实例应保持横纵等比。" % p_tag,
	)
	expect_true(
		p_embedded.size.is_equal_approx(NESTED_DESIGN_SIZE),
		"%s：缩放不应改写嵌入实例的逻辑尺寸。" % p_tag,
	)
	expect_true(
		p_embedded.position.distance_to(expected_position) < 0.75,
		"%s：嵌入实例应在宿主内居中。" % p_tag,
	)


## 从活动会话的条目元数据读取内嵌配置，缺失时返回 null。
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


## 返回菜单栈顶层活动会话当前的焦点条目 id，无法读取时返回哨兵。
func _active_focus(p_stack: MenuStack) -> StringName:
	var session: MenuSession = p_stack.get_active_session()
	if session == null or session.state == null:
		return &"<none>"
	return session.state.focus_id


## 返回菜单栈顶层活动会话当前的页面 id，无法读取时返回哨兵。
func _active_page_id(p_stack: MenuStack) -> StringName:
	var session: MenuSession = p_stack.get_active_session()
	if session == null or session.state == null:
		return &"<none>"
	return session.state.page_id


## 断言内嵌视图未施加外层变暗，并检查自身与兄弟视图的 alpha 保持不透明。
func _assert_no_dim(p_view: MenuEntryViewEmbedded, p_tag: String) -> void:
	if p_view == null:
		expect_not_null(p_view, "%s：内嵌视图应存在。" % p_tag)
		return
	expect_true(
		is_zero_approx(float(p_view.get("_effective_dim_outer"))),
		"%s：解析后的 dim_outer 应为 0，不启用遮暗。" % p_tag,
	)
	expect_true(
		(p_view.get("_outer_dim_modulates") as Dictionary).is_empty(),
		"%s：不得对任何外层兄弟视图施加或记录变暗 modulate。" % p_tag,
	)
	expect_true(
		is_equal_approx(p_view.modulate.a, 1.0)
			and is_equal_approx(p_view.self_modulate.a, 1.0),
		"%s：内嵌视图自身 modulate 与 self_modulate 应保持完全不透明。" % p_tag,
	)


## 在内外层都收起时发送真实 Esc，断言基类切换到总入口并清理解除后的场景。
func _expect_outer_escape_returns_to_hub(
	p_tree: SceneTree, p_demo: Control, p_tag: String,
) -> void:
	p_tree.current_scene = p_demo
	await _tap_key(p_tree, KEY_ESCAPE)
	await _wait_frames(p_tree, 6)
	var scene_after: Node = p_tree.current_scene
	expect_not_null(scene_after, "%s：最外层 Esc 后应存在总入口场景。" % p_tag)
	if scene_after == null:
		_unmount_scene(p_demo)
		return
	expect_ne(scene_after, p_demo, "%s：最外层 Esc 应替换演示场景。" % p_tag)
	expect_eq(
		scene_after.scene_file_path, HUB_PATH,
		"%s：最外层 Esc 应切换到总入口。" % p_tag,
	)
	_unmount_scene(scene_after)
	p_tree.current_scene = null


## 嵌套演示在两种窗口尺寸下等比缩放，三层嵌入栈逐级 Esc，根层 Esc 回总入口。
func test_nested_demo_scales_and_pops_every_escape_level() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var original_root_size: Vector2i = tree.root.size
	tree.root.size = TEST_WINDOW_SIZE
	var demo: Control = await _mount_scene(NESTED_PATH)
	expect_not_null(demo, "嵌套演示场景应能实例化并挂载。")
	if demo == null:
		tree.root.size = original_root_size
		return
	var host: Control = demo.get_node_or_null(NESTED_HOST_PATH) as Control
	var embedded: Control = null
	if host != null:
		embedded = host.get_node_or_null("MenuSceneStackTest") as Control
	expect_not_null(host, "嵌套演示的舞台宿主应静态存在。")
	expect_not_null(embedded, "menu_scene_stack_test 应以静态场景实例嵌入。")
	if host == null or embedded == null:
		_unmount_scene(demo)
		tree.root.size = original_root_size
		return
	expect_true(embedded.owner == demo, "嵌入实例应属于演示 tscn，而非运行时 new 的控件。")
	expect_true(host.clip_contents, "舞台宿主应裁剪超出设计画布的内容。")
	var title: Label = demo.get("page_title_label") as Label
	var back_button: Button = demo.get("back_button") as Button
	expect_not_null(title, "嵌套演示应绑定页标题。")
	expect_not_null(back_button, "嵌套演示应绑定返回总入口按钮。")
	if title != null:
		expect_true(title.text.contains("多级嵌套"), "页标题应保留多级嵌套主题。")
	if back_button != null:
		expect_true(back_button.text.contains("返回"), "返回按钮应带清楚的中文标签。")
	var router: MenuInputRouter = embedded.get_node_or_null("MenuInputRouter") as MenuInputRouter
	var controller: MenuController = embedded.get_node_or_null("MenuController") as MenuController
	expect_not_null(router, "嵌入场景应带真实输入路由器。")
	expect_not_null(controller, "嵌入场景应带真实菜单控制器。")
	if router == null or controller == null or controller.stack == null:
		_unmount_scene(demo)
		tree.root.size = original_root_size
		return
	tree.root.size = Vector2i(1152, 648)
	await _wait_frames(tree, 4)
	_assert_scaled_and_centered(host, embedded, "嵌套演示 1152×648")
	tree.root.size = TEST_WINDOW_SIZE
	await _wait_frames(tree, 4)
	_assert_scaled_and_centered(host, embedded, "嵌套演示 1280×960")
	var stack: MenuStack = controller.stack
	expect_eq(stack.get_depth(), 1, "嵌入栈应从根页开始。")
	expect_eq(router.cancel_key, KEY_ESCAPE, "演示只为嵌入路由器补充 Esc 取消绑定。")
	await _tap_key(tree, KEY_ENTER)
	expect_true(stack.get_depth() > 1, "真实 Enter 应从嵌入根页进入设置子页。")
	for _move_index: int in range(5):
		await _tap_key(tree, KEY_DOWN)
	expect_eq(
		_active_focus(stack), &"open_settings_nested",
		"设置页连续下移五格应到递归打开设置入口。",
	)
	await _tap_key(tree, KEY_ENTER)
	expect_eq(stack.get_depth(), 3, "再次 Enter 应压入第三层设置页。")
	var popped_steps: int = 0
	var guard: int = 0
	while stack.get_depth() > 1 and guard < 16:
		var depth_before_escape: int = stack.get_depth()
		await _tap_key(tree, KEY_ESCAPE)
		var depth_after_escape: int = stack.get_depth()
		expect_eq(
			depth_after_escape, depth_before_escape - 1,
			"子页 Esc 每次只应弹回紧邻上一层。",
		)
		if depth_after_escape < depth_before_escape:
			popped_steps += 1
		guard += 1
	expect_eq(stack.get_depth(), 1, "子页 Esc 最终应回到嵌入根页。")
	expect_eq(popped_steps, 2, "三层设置页应恰好逐级回退两层到根页。")
	expect_false(bool(demo.get("_leaving")), "子页 Esc 不应触发外层演示壳返回。")
	await _expect_outer_escape_returns_to_hub(tree, demo, "嵌套演示")
	await _wait_frames(tree, 2)
	tree.root.size = original_root_size


## PackedScene 内嵌入口：改值后取消不覆盖，再次确认后保存并带回，根 Esc 取消且可得回总入口。
func test_embedded_demo_packed_scene_confirm_cancel_and_root_escape() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var original_root_size: Vector2i = tree.root.size
	tree.root.size = TEST_WINDOW_SIZE
	var demo: Control = await _mount_scene(EMBEDDED_PATH)
	expect_not_null(demo, "内嵌演示场景应能实例化并挂载。")
	if demo == null:
		tree.root.size = original_root_size
		return
	var router: MenuInputRouter = demo.get("_router") as MenuInputRouter
	var controller: MenuController = demo.get("_controller") as MenuController
	var presenter: MenuPresenter = demo.get("_presenter") as MenuPresenter
	var return_value: Label = demo.get("_return_value") as Label
	var stack: MenuStack = controller.stack if controller != null else null
	var scene_view: MenuEntryViewEmbedded = null
	var source_view: MenuEntryViewEmbedded = null
	if presenter != null:
		scene_view = presenter.get_view(&"scene_option") as MenuEntryViewEmbedded
		source_view = presenter.get_view(&"source_option") as MenuEntryViewEmbedded
	if (
		router == null or controller == null or presenter == null or return_value == null
		or stack == null or scene_view == null or source_view == null
	):
		_unmount_scene(demo)
		tree.root.size = original_root_size
		return
	expect_eq(
		(demo.get("_views") as Dictionary).size(), 2,
		"Presenter 应为两个入口各生成一张内嵌视图。",
	)
	expect_true(router.mouse_input_enabled, "内嵌演示默认应启用可用的鼠标输入。")
	expect_eq(_active_focus(stack), &"scene_option", "初始外层焦点应在 PackedScene 入口。")
	expect_true(scene_view.is_embedded_active(), "PackedScene 视图应在初始焦点下激活。")
	expect_false(source_view.is_embedded_active(), "节点来源视图初始不应激活。")
	var scene_config: MenuEmbeddedConfig = _entry_config(stack, &"scene_option")
	var source_config: MenuEmbeddedConfig = _entry_config(stack, &"source_option")
	expect_not_null(scene_config, "PackedScene 条目应声明 MenuEmbeddedConfig。")
	expect_not_null(source_config, "节点来源条目应声明 MenuEmbeddedConfig。")
	if scene_config != null:
		expect_true(is_zero_approx(scene_config.dim_outer), "PackedScene 配置的 dim_outer 应为 0。")
		expect_not_null(scene_config.scene, "PackedScene 入口应指向真实子场景资源。")
	if source_config != null:
		expect_true(is_zero_approx(source_config.dim_outer), "节点来源配置的 dim_outer 应为 0。")
		expect_null(source_config.scene, "节点来源入口不应依赖派生 PackedScene。")
	_assert_no_dim(scene_view, "PackedScene 首次激活")
	_assert_no_dim(source_view, "PackedScene 激活时暂停的节点来源视图")
	var shell: Node = demo.get_node("PageMargin")
	var shell_modulates: Dictionary[int, Color] = _snapshot_modulates(shell)
	var inner: MenuController = scene_view.get_inner_controller()
	expect_not_null(inner, "PackedScene 入口应创建可交互的内层控制器。")
	if inner == null or inner.stack == null or inner.presenter == null or inner.router == null:
		_unmount_scene(demo)
		tree.root.size = original_root_size
		return
	var inner_stack: MenuStack = inner.stack
	expect_eq(inner_stack.get_depth(), 1, "PackedScene 内层初始应在根页。")
	expect_eq(_active_page_id(inner_stack), &"scene_root", "内层初始 page_id 应为 scene_root。")
	expect_eq(
		_active_focus(inner_stack), &"scene_edit_light",
		"内层初始焦点应在光线编辑入口。",
	)
	expect_true(inner.router.mouse_input_enabled, "内层路由器应继承已启用鼠标设置。")
	# 第一轮：打开子页，改冷色草稿，显式取消；保存值仍是暖色。
	await _tap_key(tree, KEY_ENTER)
	expect_eq(inner_stack.get_depth(), 2, "内层 Enter 应打开光线子页。")
	expect_eq(_active_page_id(inner_stack), &"scene_light_page", "应进入 scene_light_page。")
	expect_eq(_active_focus(inner_stack), &"scene_lighting", "光线选项应首先获焦。")
	expect_eq(_active_focus(stack), &"scene_option", "子页交互时外层焦点应保持不变。")
	expect_eq(stack.get_depth(), 1, "子页交互时外层栈应仍停在根页。")
	_assert_no_dim(scene_view, "PackedScene 光线子页展开")
	expect_true(_has_unchanged_modulates(shell_modulates), "PackedScene 子页展开时外壳 modulate 不应变化。")
	await _tap_key(tree, KEY_ENTER)
	var inner_session: MenuSession = inner_stack.get_active_session()
	expect_eq(
		str(inner_session.get_entry(&"scene_lighting").value), "冷色",
		"真实 Enter 应把光线草稿从暖色循环到冷色。",
	)
	expect_true(
		_menu_text(inner.presenter.get_view(&"scene_lighting")).contains("冷色"),
		"光线子页的可见标签应刷新为冷色。",
	)
	await _tap_key(tree, KEY_DOWN)
	expect_eq(_active_focus(inner_stack), &"scene_apply", "下移应到确认修改。")
	await _tap_key(tree, KEY_DOWN)
	expect_eq(_active_focus(inner_stack), &"scene_discard", "再下移应到取消修改。")
	await _tap_key(tree, KEY_ENTER)
	expect_eq(inner_stack.get_depth(), 1, "显式取消只应弹回内层根页。")
	expect_eq(_active_focus(inner_stack), &"scene_edit_light", "取消子页应恢复根页原焦点。")
	inner_session = inner_stack.get_active_session()
	expect_eq(_active_page_id(inner_stack), &"scene_root", "取消后应回到 scene_root。")
	expect_eq(
		str(inner_session.get_entry(&"scene_edit_light").value), "暖色",
		"取消草稿不应覆盖已保存的暖色。",
	)
	expect_true(
		_menu_text(inner.presenter.get_view(&"scene_edit_light")).contains("暖色"),
		"取消后根条目标签应仍显示暖色。",
	)
	expect_true(scene_view.is_embedded_active(), "取消子页后内层根菜单应仍保持打开。")
	_assert_no_dim(scene_view, "PackedScene 取消子页后")
	# 第二轮：再次打开并改冷色，显式确认；根条目保存冷色并保持内层根页。
	await _tap_key(tree, KEY_ENTER)
	expect_eq(inner_stack.get_depth(), 2, "再次 Enter 应重新打开光线子页。")
	await _tap_key(tree, KEY_ENTER)
	inner_session = inner_stack.get_active_session()
	expect_eq(
		str(inner_session.get_entry(&"scene_lighting").value), "冷色",
		"新草稿再次循环应得到冷色。",
	)
	await _tap_key(tree, KEY_DOWN)
	expect_eq(_active_focus(inner_stack), &"scene_apply", "确认前焦点应在 scene_apply。")
	await _tap_key(tree, KEY_ENTER)
	expect_eq(inner_stack.get_depth(), 1, "确认修改后应弹回内层根页。")
	inner_session = inner_stack.get_active_session()
	expect_eq(_active_focus(inner_stack), &"scene_edit_light", "确认返回应恢复根页焦点。")
	expect_eq(
		str(inner_session.get_entry(&"scene_edit_light").value), "冷色",
		"确认后根条目应保存冷色。",
	)
	expect_true(
		_menu_text(inner.presenter.get_view(&"scene_edit_light")).contains("冷色"),
		"确认后根条目标签应显示冷色。",
	)
	expect_true(scene_view.is_embedded_active(), "确认子页后应停在内层根菜单。")
	_assert_no_dim(scene_view, "PackedScene 确认修改后")
	# 内层根页显式返回外层：回收内层、恢复外层面板高度与焦点并更新结果文本。
	await _tap_key(tree, KEY_DOWN)
	expect_eq(_active_focus(inner_stack), &"scene_return", "内层根页下移应到返回外层。")
	await _tap_key(tree, KEY_ENTER)
	expect_false(scene_view.is_embedded_active(), "内层根页显式返回后应停用并收起。")
	expect_eq(_active_focus(stack), &"scene_option", "返回外层后焦点应恢复在 PackedScene 入口。")
	expect_eq(stack.get_depth(), 1, "返回外层不应改变外层栈深度。")
	expect_null(scene_view.get_inner_controller(), "收起后应释放旧内层控制器和副本。")
	expect_true(
		is_zero_approx(scene_view.custom_minimum_size.y),
		"收起后外层面板应折叠，不残留舞台空白。",
	)
	expect_false(source_view.is_embedded_active(), "返回不应误激活节点来源入口。")
	var scene_return_text: String = return_value.text
	expect_true(scene_return_text.contains("① 画面工坊"), "PackedScene 返回值应标明画面工坊来源。")
	expect_true(scene_return_text.contains("光线「冷色」"), "PackedScene 返回值应显示确认后的冷色。")
	expect_true(scene_return_text.contains("子页已确认"), "PackedScene 返回值应标明子页已确认。")
	expect_true(scene_return_text.contains("外层焦点已恢复"), "返回值说明应指出外层焦点已恢复。")
	_assert_no_dim(scene_view, "PackedScene 返回外层后")
	_assert_no_dim(source_view, "PackedScene 返回外层后暂停的节点来源视图")
	expect_true(
		_has_unchanged_modulates(shell_modulates),
		"PackedScene 首轮取消、确认与返回全程外壳 modulate 不应变化。",
	)
	# 内层根页 Esc 是取消而不是回总入口：先离开并重新进入，让插件重建内层根页。
	await _tap_key(tree, KEY_DOWN)
	expect_eq(_active_focus(stack), &"source_option", "外层下移应先到节点来源入口。")
	expect_true(source_view.is_embedded_active(), "移到节点来源入口后其内层应接管输入。")
	expect_false(scene_view.is_embedded_active(), "焦点移走后 PackedScene 内层应停用。")
	await _tap_key(tree, KEY_ESCAPE)
	expect_eq(_active_focus(stack), &"source_option", "取消节点来源内层后外层焦点应回到该入口。")
	expect_false(source_view.is_embedded_active(), "内层根 Esc 应取消并收起节点来源内层。")
	await _tap_key(tree, KEY_UP)
	expect_eq(_active_focus(stack), &"scene_option", "离开再回来应仍把外层焦点放在 PackedScene 入口。")
	expect_true(scene_view.is_embedded_active(), "重新进入应再次激活 PackedScene 内层。")
	expect_false(source_view.is_embedded_active(), "回到 PackedScene 后节点来源内层应停用。")
	inner = scene_view.get_inner_controller()
	expect_not_null(inner, "重新进入应重建可交互内层控制器。")
	if inner == null or inner.stack == null:
		_unmount_scene(demo)
		tree.root.size = original_root_size
		return
	inner_stack = inner.stack
	expect_eq(inner_stack.get_depth(), 1, "重新进入应从内层根页开始。")
	expect_eq(_active_focus(inner_stack), &"scene_edit_light", "重新进入的根页应恢复默认编辑焦点。")
	await _tap_key(tree, KEY_ESCAPE)
	expect_false(scene_view.is_embedded_active(), "内层第 1 层 Esc 应取消并收起 PackedScene 内层。")
	expect_eq(_active_focus(stack), &"scene_option", "内层根 Esc 取消后外层焦点应仍在 scene_option。")
	var root_escape_text: String = return_value.text
	expect_true(root_escape_text.contains("① 画面工坊"), "内层根 Esc 返回值应标明画面工坊来源。")
	expect_true(root_escape_text.contains("已取消（Esc）"), "内层根 Esc 返回值应标明 Esc 取消。")
	expect_true(root_escape_text.contains("没有带回值"), "内层根 Esc 返回值应说明没有带回数据。")
	expect_true(root_escape_text.contains("外层焦点已恢复"), "内层根 Esc 返回值说明应指出焦点恢复。")
	_assert_no_dim(scene_view, "PackedScene 内层根 Esc 取消后")
	_assert_no_dim(source_view, "PackedScene 内层根 Esc 取消后暂停的节点来源视图")
	expect_true(
		_has_unchanged_modulates(shell_modulates),
		"PackedScene 再入与根 Esc 取消全程外壳 modulate 不应变化。",
	)
	await _expect_outer_escape_returns_to_hub(tree, demo, "PackedScene 内嵌演示")
	await _wait_frames(tree, 2)
	tree.root.size = original_root_size


## embedded_source 节点来源入口：子页确认/取消均不越权，返回展示保存值和结果，根 Esc 回总入口。
func test_embedded_demo_node_source_confirm_cancel_and_no_dim() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var original_root_size: Vector2i = tree.root.size
	tree.root.size = TEST_WINDOW_SIZE
	var demo: Control = await _mount_scene(EMBEDDED_PATH)
	expect_not_null(demo, "内嵌演示场景应能实例化并挂载。")
	if demo == null:
		tree.root.size = original_root_size
		return
	var router: MenuInputRouter = demo.get("_router") as MenuInputRouter
	var controller: MenuController = demo.get("_controller") as MenuController
	var presenter: MenuPresenter = demo.get("_presenter") as MenuPresenter
	var return_value: Label = demo.get("_return_value") as Label
	var stack: MenuStack = controller.stack if controller != null else null
	var scene_view: MenuEntryViewEmbedded = null
	var source_view: MenuEntryViewEmbedded = null
	if presenter != null:
		scene_view = presenter.get_view(&"scene_option") as MenuEntryViewEmbedded
		source_view = presenter.get_view(&"source_option") as MenuEntryViewEmbedded
	if (
		router == null or controller == null or presenter == null or return_value == null
		or stack == null or scene_view == null or source_view == null
	):
		_unmount_scene(demo)
		tree.root.size = original_root_size
		return
	var source_config: MenuEmbeddedConfig = _entry_config(stack, &"source_option")
	expect_not_null(source_config, "节点来源条目应声明共享 MenuEmbeddedConfig。")
	if source_config != null:
		expect_true(is_zero_approx(source_config.dim_outer), "节点来源的 dim_outer 应为 0。")
		expect_null(source_config.scene, "节点来源条目应通过 embedded_source 而非 PackedScene 提供内容。")
	_assert_no_dim(scene_view, "节点来源交互前暂停的 PackedScene 视图")
	_assert_no_dim(source_view, "节点来源交互前")
	var shell: Node = demo.get_node("PageMargin")
	var shell_modulates: Dictionary[int, Color] = _snapshot_modulates(shell)
	await _tap_key(tree, KEY_ESCAPE)
	expect_eq(_active_focus(stack), &"scene_option", "取消 PackedScene 内层后外层焦点应留在原入口。")
	expect_false(scene_view.is_embedded_active(), "根页 Esc 应取消并收起 PackedScene 内层。")
	await _tap_key(tree, KEY_DOWN)
	expect_eq(_active_focus(stack), &"source_option", "外层 Down 应切换到现有节点来源入口。")
	expect_true(source_view.is_embedded_active(), "节点来源入口应激活自己的内嵌内层。")
	expect_false(scene_view.is_embedded_active(), "焦点移走后 PackedScene 内层应停用。")
	var source_inner: MenuController = source_view.get_inner_controller()
	expect_not_null(source_inner, "节点来源入口应创建可交互的内层控制器。")
	if (
		source_inner == null or source_inner.stack == null
		or source_inner.presenter == null or source_inner.router == null
	):
		_unmount_scene(demo)
		tree.root.size = original_root_size
		return
	var source_stack: MenuStack = source_inner.stack
	expect_eq(source_stack.get_depth(), 1, "节点来源内层初始应在根页。")
	expect_eq(_active_page_id(source_stack), &"publish_root", "节点来源内层初始应为 publish_root。")
	expect_eq(
		_active_focus(source_stack), &"publish_edit_audience",
		"节点来源内层初始焦点应在可见范围编辑入口。",
	)
	expect_true(source_inner.router.mouse_input_enabled, "节点来源内层应继承鼠标启用设置。")
	# 证明内层内容来自现有节点树 embedded_source 的独立副本，不是另一份 PackedScene。
	var template_node: Control = demo.get_node_or_null(
		"EmbeddedSourceLibrary/PublicationWorkshopSource",
	) as Control
	var copied_root: Control = source_view.get_embedded_root()
	expect_not_null(template_node, "演示中应静态声明 embedded_source 的现有节点树模板。")
	expect_not_null(copied_root, "节点来源内层应存在复制出的场景根。")
	if template_node != null and copied_root != null:
		expect_ne(copied_root, template_node, "内层应使用独立副本而不是移动或复用原模板。")
		expect_true(copied_root.is_ancestor_of(source_inner), "内层控制器应属于复制出的场景根。")
		expect_false(source_inner.is_ancestor_of(template_node), "原始模板不应挂在内层视图宿主下。")
		var template_controller: MenuController = template_node.get_node_or_null(
			"MenuController",
		) as MenuController
		var copied_controller: MenuController = copied_root.get_node_or_null(
			"MenuController",
		) as MenuController
		expect_not_null(template_controller, "隐藏模板应保留自己的静态控制器节点。")
		expect_not_null(copied_controller, "复制副本应带自己的控制器节点。")
		if template_controller != null and copied_controller != null:
			expect_false(template_controller.is_setup(), "隐藏模板的控制器应保持未装配。")
			expect_true(copied_controller.is_setup(), "可见副本的控制器应自动装配完成。")
			expect_ne(copied_controller, template_controller, "副本与模板应使用不同控制器实例。")
		expect_false(template_node.is_visible_in_tree(), "原始模板应隐藏为不可见的来源资源库。")
	_assert_no_dim(source_view, "节点来源内层激活")
	_assert_no_dim(scene_view, "节点来源激活时暂停的 PackedScene 视图")
	expect_true(_has_unchanged_modulates(shell_modulates), "节点来源入口激活时外壳 modulate 不应变化。")
	# 第一轮：进入可见范围子页，改同好圈草案，按 Esc 放弃并恢复根页焦点。
	await _tap_key(tree, KEY_ENTER)
	expect_eq(source_stack.get_depth(), 2, "节点来源 Enter 应打开可见范围子页。")
	expect_eq(_active_page_id(source_stack), &"publish_audience_page", "应进入 publish_audience_page。")
	expect_eq(_active_focus(source_stack), &"publish_audience", "可见范围选项应首先获焦。")
	expect_eq(_active_focus(stack), &"source_option", "子页 Esc 之前外层焦点应仍为 source_option。")
	expect_eq(stack.get_depth(), 1, "节点来源子页不应改变外层栈深度。")
	_assert_no_dim(source_view, "节点来源可见范围子页展开")
	expect_true(_has_unchanged_modulates(shell_modulates), "节点来源子页展开时外壳 modulate 不应变化。")
	var source_session: MenuSession = source_stack.get_active_session()
	await _tap_key(tree, KEY_ENTER)
	expect_eq(
		str(source_session.get_entry(&"publish_audience").value), "同好圈",
		"真实 Enter 应把可见范围草稿从仅好友循环到同好圈。",
	)
	expect_true(
		_menu_text(source_inner.presenter.get_view(&"publish_audience")).contains("同好圈"),
		"可见范围子页的可见标签应刷新为同好圈。",
	)
	await _tap_key(tree, KEY_ESCAPE)
	expect_eq(source_stack.get_depth(), 1, "子页 Esc 应只弹回节点来源内层根页。")
	expect_eq(_active_page_id(source_stack), &"publish_root", "Esc 后节点来源内层应回到 publish_root。")
	expect_eq(_active_focus(source_stack), &"publish_edit_audience", "Esc 后应恢复根页编辑焦点。")
	source_session = source_stack.get_active_session()
	expect_eq(
		str(source_session.get_entry(&"publish_edit_audience").value), "仅好友",
		"Esc 退出子页不应保存同好圈草稿。",
	)
	expect_true(source_view.is_embedded_active(), "子页 Esc 后节点来源内层应保持打开。")
	expect_eq(_active_focus(stack), &"source_option", "子页 Esc 不应把外层焦点切回 PackedScene。")
	_assert_no_dim(source_view, "节点来源子页 Esc 后")
	# 第二轮：再次进入并更新为同好圈，按确认修改保存。
	await _tap_key(tree, KEY_ENTER)
	expect_eq(source_stack.get_depth(), 2, "再次 Enter 应重新打开可见范围子页。")
	await _tap_key(tree, KEY_ENTER)
	source_session = source_stack.get_active_session()
	expect_eq(
		str(source_session.get_entry(&"publish_audience").value), "同好圈",
		"新草稿再次循环应得到同好圈。",
	)
	await _tap_key(tree, KEY_DOWN)
	expect_eq(_active_focus(source_stack), &"publish_apply", "确认前焦点应在 publish_apply。")
	await _tap_key(tree, KEY_ENTER)
	expect_eq(source_stack.get_depth(), 1, "确认修改后应弹回节点来源内层根页。")
	expect_eq(_active_focus(source_stack), &"publish_edit_audience", "确认返回应恢复根页编辑焦点。")
	expect_eq(_active_page_id(source_stack), &"publish_root", "确认返回后应回到 publish_root。")
	source_session = source_stack.get_active_session()
	expect_eq(
		str(source_session.get_entry(&"publish_edit_audience").value), "同好圈",
		"确认后节点来源根条目应保存同好圈。",
	)
	expect_true(
		_menu_text(source_inner.presenter.get_view(&"publish_edit_audience")).contains("同好圈"),
		"确认后节点来源根条目标签应显示同好圈。",
	)
	expect_true(source_view.is_embedded_active(), "确认子页后应停在节点来源内层根页。")
	_assert_no_dim(source_view, "节点来源确认修改后")
	# 第三轮：再改所有人，指定取消修改；保存值与根标签仍为同好圈。
	await _tap_key(tree, KEY_ENTER)
	expect_eq(source_stack.get_depth(), 2, "第三次 Enter 应重新打开可见范围子页。")
	await _tap_key(tree, KEY_ENTER)
	source_session = source_stack.get_active_session()
	expect_eq(
		str(source_session.get_entry(&"publish_audience").value), "所有人",
		"新草稿从同好圈再次循环应得到所有人。",
	)
	await _tap_key(tree, KEY_DOWN)
	await _tap_key(tree, KEY_DOWN)
	expect_eq(_active_focus(source_stack), &"publish_discard", "连续两次下移应到取消修改。")
	await _tap_key(tree, KEY_ENTER)
	expect_eq(source_stack.get_depth(), 1, "显式取消后应弹回节点来源内层根页。")
	source_session = source_stack.get_active_session()
	expect_eq(_active_focus(source_stack), &"publish_edit_audience", "显式取消后应恢复根页编辑焦点。")
	expect_eq(
		str(source_session.get_entry(&"publish_edit_audience").value), "同好圈",
		"显式取消应保留已保存的同好圈，而非所有人草稿。",
	)
	expect_true(
		_menu_text(source_inner.presenter.get_view(&"publish_edit_audience")).contains("同好圈"),
		"显式取消后节点来源根条目标签应仍显示同好圈。",
	)
	expect_true(source_view.is_embedded_active(), "显式取消子页后应仍在节点来源内层根页。")
	# 根页显式返回外层：带回已保存的同好圈，同时结果文本标明最近子页取消。
	await _tap_key(tree, KEY_DOWN)
	expect_eq(_active_focus(source_stack), &"publish_return", "节点来源根页下移应到返回外层。")
	await _tap_key(tree, KEY_ENTER)
	expect_false(source_view.is_embedded_active(), "节点来源根页显式返回后应停用并收起。")
	expect_eq(_active_focus(stack), &"source_option", "返回外层后焦点应恢复在节点来源入口。")
	expect_eq(stack.get_depth(), 1, "节点来源返回不应改变外层栈深度。")
	expect_null(source_view.get_inner_controller(), "收起后应释放旧节点来源内层控制器和副本。")
	expect_true(
		is_zero_approx(source_view.custom_minimum_size.y),
		"节点来源收起后外层面板应折叠，不残留舞台空白。",
	)
	var source_return_text: String = return_value.text
	expect_true(source_return_text.contains("② 发布工坊"), "节点来源返回值应标明发布工坊来源。")
	expect_true(
		source_return_text.contains("可见范围「同好圈」"),
		"节点来源返回值应显示已保存的同好圈。",
	)
	expect_true(source_return_text.contains("子页取消，保留原值"), "返回值应说明最近子页取消且保留原值。")
	expect_true(source_return_text.contains("外层焦点已恢复"), "节点来源返回值说明应指出外层焦点已恢复。")
	_assert_no_dim(source_view, "节点来源返回外层后")
	_assert_no_dim(scene_view, "节点来源返回外层后暂停的 PackedScene 视图")
	expect_true(
		_has_unchanged_modulates(shell_modulates),
		"节点来源子页 Esc、确认、显式取消与返回全程外壳 modulate 不应变化。",
	)
	await _expect_outer_escape_returns_to_hub(tree, demo, "节点来源内嵌演示")
	await _wait_frames(tree, 2)
	tree.root.size = original_root_size


## 真实鼠标事件从外层②标签进入节点来源内层，依次点选/改值/确认/返回，并核对无变暗。
func test_embedded_demo_real_mouse_full_path() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var original_root_size: Vector2i = tree.root.size
	tree.root.size = TEST_WINDOW_SIZE
	var demo: Control = await _mount_scene(EMBEDDED_PATH)
	expect_not_null(demo, "内嵌演示场景应能实例化并挂载。")
	if demo == null:
		tree.root.size = original_root_size
		return
	var controller: MenuController = demo.get("_controller") as MenuController
	var presenter: MenuPresenter = demo.get("_presenter") as MenuPresenter
	var return_value: Label = demo.get("_return_value") as Label
	var source_tab: Button = demo.get("_source_tab") as Button
	var stack: MenuStack = controller.stack if controller != null else null
	var scene_view: MenuEntryViewEmbedded = null
	var source_view: MenuEntryViewEmbedded = null
	if presenter != null:
		scene_view = presenter.get_view(&"scene_option") as MenuEntryViewEmbedded
		source_view = presenter.get_view(&"source_option") as MenuEntryViewEmbedded
	if (
		controller == null or presenter == null or return_value == null or source_tab == null
		or stack == null or scene_view == null or source_view == null
	):
		_unmount_scene(demo)
		tree.root.size = original_root_size
		return
	var shell: Node = demo.get_node("PageMargin")
	var shell_modulates: Dictionary[int, Color] = _snapshot_modulates(shell)
	await _click_at(tree, source_tab.get_global_rect().get_center())
	await _wait_frames(tree, 4)
	expect_eq(_active_focus(stack), &"source_option", "鼠标点击②标签应把外层焦点切到节点来源入口。")
	expect_true(source_view.is_embedded_active(), "鼠标切换后节点来源视图应激活。")
	expect_false(scene_view.is_embedded_active(), "鼠标切换后 PackedScene 视图应停用。")
	var mouse_inner: MenuController = source_view.get_inner_controller()
	expect_not_null(mouse_inner, "鼠标切换后节点来源内层应被创建。")
	if (
		mouse_inner == null or mouse_inner.stack == null
		or mouse_inner.presenter == null
	):
		_unmount_scene(demo)
		tree.root.size = original_root_size
		return
	var mouse_stack: MenuStack = mouse_inner.stack
	var edit_row: Control = mouse_inner.presenter.get_view(&"publish_edit_audience") as Control
	expect_not_null(edit_row, "鼠标应能定位内层根条目 publish_edit_audience。")
	if edit_row == null or not edit_row.is_visible_in_tree():
		_unmount_scene(demo)
		tree.root.size = original_root_size
		return
	await _click_at(tree, edit_row.get_global_rect().get_center())
	await _wait_frames(tree, 3)
	expect_eq(mouse_stack.get_depth(), 2, "鼠标点击根条目应进入可见范围子页。")
	expect_eq(_active_focus(mouse_stack), &"publish_audience", "鼠标打开子页后焦点应在可见范围选项。")
	_assert_no_dim(source_view, "鼠标打开可见范围子页")
	expect_true(_has_unchanged_modulates(shell_modulates), "鼠标打开子页时外壳 modulate 不应变化。")
	var audience_row: Control = mouse_inner.presenter.get_view(&"publish_audience") as Control
	expect_not_null(audience_row, "鼠标应能定位子页选项 publish_audience。")
	if audience_row == null or not audience_row.is_visible_in_tree():
		_unmount_scene(demo)
		tree.root.size = original_root_size
		return
	await _click_at(tree, audience_row.get_global_rect().get_center())
	await _wait_frames(tree, 2)
	var mouse_root_session: MenuSession = mouse_stack.get_active_session()
	expect_eq(
		str(mouse_root_session.get_entry(&"publish_audience").value), "同好圈",
		"鼠标点击可见范围选项应把草稿循环为同好圈。",
	)
	var apply_row: Control = mouse_inner.presenter.get_view(&"publish_apply") as Control
	expect_not_null(apply_row, "鼠标应能定位子页确认项 publish_apply。")
	if apply_row == null or not apply_row.is_visible_in_tree():
		_unmount_scene(demo)
		tree.root.size = original_root_size
		return
	await _click_at(tree, apply_row.get_global_rect().get_center())
	await _wait_frames(tree, 3)
	expect_eq(mouse_stack.get_depth(), 1, "鼠标点击确认修改应回内层根页。")
	expect_true(
		_active_focus(mouse_stack) in [&"publish_edit_audience", &"publish_return"],
		"鼠标确认后内层根页焦点应停在本页有效条目（悬停可改变停留项）。",
	)
	expect_eq(
		str(mouse_stack.get_active_session().get_entry(&"publish_edit_audience").value), "同好圈",
		"鼠标确认后根条目应已保存同好圈。",
	)
	_assert_no_dim(source_view, "鼠标确认修改后")
	expect_true(_has_unchanged_modulates(shell_modulates), "鼠标确认后外壳 modulate 不应变化。")
	var return_row: Control = mouse_inner.presenter.get_view(&"publish_return") as Control
	expect_not_null(return_row, "鼠标应能定位根页返回项 publish_return。")
	if return_row == null or not return_row.is_visible_in_tree():
		_unmount_scene(demo)
		tree.root.size = original_root_size
		return
	await _click_at(tree, return_row.get_global_rect().get_center())
	await _wait_frames(tree, 4)
	expect_false(source_view.is_embedded_active(), "鼠标点击返回外层后节点来源内层应收起。")
	expect_eq(_active_focus(stack), &"source_option", "鼠标返回后外层焦点应仍在节点来源入口。")
	var mouse_return_text: String = return_value.text
	expect_true(mouse_return_text.contains("② 发布工坊"), "鼠标流程返回值应标明发布工坊来源。")
	expect_true(mouse_return_text.contains("可见范围「同好圈」"), "鼠标流程返回值应显示同好圈。")
	expect_true(mouse_return_text.contains("子页已确认"), "鼠标流程返回值应标明子页已确认。")
	expect_true(mouse_return_text.contains("外层焦点已恢复"), "鼠标流程返回值说明应指出外层焦点已恢复。")
	_assert_no_dim(source_view, "鼠标返回外层后节点来源视图")
	_assert_no_dim(scene_view, "鼠标返回外层后暂停的 PackedScene 视图")
	expect_true(
		_has_unchanged_modulates(shell_modulates),
		"真实鼠标从标签进入、确认、带回与返回全程外壳 modulate 不应变化。",
	)
	await _expect_outer_escape_returns_to_hub(tree, demo, "真实鼠标内嵌演示")
	await _wait_frames(tree, 2)
	tree.root.size = original_root_size
