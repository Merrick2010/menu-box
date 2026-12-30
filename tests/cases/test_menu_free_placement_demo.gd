extends MenuTestCase


##
## 普通控件自由摆放演示的回归测试。
##
## 真实实例化第 09 个演示，通过根窗口注入键盘与鼠标：[br]
## 验证八张卡片都由普通 Button 承载、实际矩形可见且不重叠。[br]
## [br]
## 方向键读取屏幕几何而不是声明序号。[br]
## 确认写回按钮和会话。[br]
## [br]
## 切换错位坐标与稀疏网格只改位置。[br]
## 鼠标开关真正拦截与恢复原生交互。
##


## 普通控件自由摆放演示的路径。
const DEMO_PATH: String = "res://scenes/examples/menu_free_placement_demo/" \
	+ "menu_free_placement_demo.tscn"

## 演示总入口路径。
const HUB_PATH: String = "res://scenes/examples/menu_demo_hub/menu_demo_hub.tscn"

## 演示测试窗口尺寸，与工程的基准视口一致。
const TEST_WINDOW_SIZE: Vector2i = Vector2i(1536, 960)

## 工程基准视口，验证三列布局在默认窗口内收为双列而不溢出。
const COMPACT_WINDOW_SIZE: Vector2i = Vector2i(1280, 960)

## 八个条目的声明顺序。[br]
## 它刻意不等于视觉阅读顺序。
const CARD_IDS: Array[StringName] = [
	&"settings", &"map", &"profile", &"journal", &"play", &"camp", &"inventory", &"skills",
]

## 初始等待帧数：展示器创建视图、容器排序、延迟采集几何与右栏刷新。
const SETTLE_FRAMES: int = 6


## 等待指定数量的进程帧，让布局、样式与场景切换完成。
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
	await _wait_frames(tree, SETTLE_FRAMES)
	return instance


## 从根窗口移除并立即释放指定节点。
func _unmount_scene(p_scene: Node) -> void:
	if p_scene == null or not is_instance_valid(p_scene):
		return
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree.current_scene == p_scene:
		tree.current_scene = null
	if p_scene.get_parent() == tree.root:
		tree.root.remove_child(p_scene)
	p_scene.free()


## 构造真实键盘按下或释放事件。
func _key_event(p_key: int, p_pressed: bool) -> InputEventKey:
	var event: InputEventKey = InputEventKey.new()
	event.keycode = p_key as Key
	event.physical_keycode = p_key as Key
	event.pressed = p_pressed
	event.echo = false
	return event


## 向真实根窗口注入一次完整按键并等待刷新。
func _tap_key(p_tree: SceneTree, p_key: int) -> void:
	p_tree.root.push_input(_key_event(p_key, true))
	await p_tree.process_frame
	p_tree.root.push_input(_key_event(p_key, false))
	await _wait_frames(p_tree, 3)


## 向真实根窗口注入一次绝对坐标鼠标移动。
func _mouse_move(p_tree: SceneTree, p_position: Vector2) -> void:
	var event: InputEventMouseMotion = InputEventMouseMotion.new()
	event.position = p_position
	event.global_position = p_position
	p_tree.root.push_input(event)
	await _wait_frames(p_tree, 3)


## 在根窗口坐标完成移动、左键按下与释放，让原生 Button 自己发出点击。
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
	await _wait_frames(p_tree, 3)


## 按声明的 id 查找演示展示器持有的八个适配视图。
func _adapter_views(p_demo: Control) -> Dictionary[StringName, MenuEntryViewControl]:
	var views: Dictionary[StringName, MenuEntryViewControl] = {}
	var presenter: MenuPresenter = p_demo.get("_presenter") as MenuPresenter
	if presenter == null:
		return views
	for entry_id: StringName in CARD_IDS:
		var view: MenuEntryViewControl = presenter.get_view(entry_id) as MenuEntryViewControl
		if view != null:
			views[entry_id] = view
	return views


## 查找一张卡片内部真正的原生 Button。
func _raw_button(p_view: MenuEntryViewControl) -> Button:
	if p_view == null:
		return null
	return p_view.find_child("RawButton", true, false) as Button


## 断言两个矩形的位置与尺寸相同，显式给出条目信息便于定位。
func _expect_rect(p_actual: Rect2, p_expected: Rect2, p_message: String) -> void:
	expect_true(
		p_actual.position.is_equal_approx(p_expected.position)
		and p_actual.size.is_equal_approx(p_expected.size),
		"%s（期望：%s，实际：%s）" % [p_message, str(p_expected), str(p_actual)],
	)


## 八张卡片由原生 Button 组成，文字、几何和右栏初值应来自真实控件。
func test_native_buttons_geometry_and_initial_inspector() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var original_root_size: Vector2i = tree.root.size
	tree.root.size = TEST_WINDOW_SIZE
	var demo: Control = await _mount_scene(DEMO_PATH)
	expect_not_null(demo, "普通控件自由摆放演示应能实例化。")
	if demo == null:
		tree.root.size = original_root_size
		return
	var controller: MenuController = demo.get("_controller") as MenuController
	var layout: MenuPlacementLayout = demo.get("_layout") as MenuPlacementLayout
	var session: MenuSession = demo.get("_session") as MenuSession
	var title: Label = demo.find_child("FocusTitle", true, false) as Label
	var geometry: Label = demo.find_child("FocusGeometry", true, false) as Label
	expect_not_null(controller, "演示应使用真实菜单控制器。")
	expect_not_null(layout, "演示应使用真实摆放容器。")
	expect_not_null(session, "演示应有活动会话。")
	expect_not_null(title, "右栏应显示焦点条目标题。")
	expect_not_null(geometry, "右栏应显示实际几何。")
	if controller == null or layout == null or session == null or title == null or geometry == null:
		_unmount_scene(demo)
		tree.root.size = original_root_size
		return
	expect_true(session.policy is CoordinateNavigationPolicy, "演示使用读取真实矩形的坐标导航策略。")
	expect_eq(session.state.focus_id, &"play", "初始焦点固定在开始探索，而非声明首项。")
	expect_eq(layout.placement_mode, MenuPlacementLayout.PlacementMode.FREE_PIXELS, "初始是自由像素坐标模式。")
	expect_eq(layout.items.size(), CARD_IDS.size(), "八个摆放项全部登记到容器。")
	var views: Dictionary[StringName, MenuEntryViewControl] = _adapter_views(demo)
	expect_eq(views.size(), CARD_IDS.size(), "八张卡片都有受管适配视图。")
	var cards: Dictionary[StringName, Variant] = {}
	cards.assign(demo.get("CARDS") as Dictionary)
	var occupied: Array[Rect2] = []
	var board_rect: Rect2 = Rect2(Vector2.ZERO, layout.size)
	for entry_id: StringName in CARD_IDS:
		var view: MenuEntryViewControl = views.get(entry_id) as MenuEntryViewControl
		expect_not_null(view, "%s 应有适配视图。" % str(entry_id))
		if view == null:
			continue
		expect_eq(view.entry_id, entry_id, "%s 的适配标识正确。" % str(entry_id))
		var raw: Button = _raw_button(view)
		expect_not_null(raw, "%s 内部应是实际 Button。" % str(entry_id))
		if raw == null:
			continue
		expect_null(raw.get_script(), "%s 的 Button 不应挂自定义菜单脚本。" % str(entry_id))
		expect_true(raw.is_visible_in_tree(), "%s 的原生按钮应可见。" % str(entry_id))
		expect_true(raw.get_global_rect().has_area(), "%s 的原生按钮应有真实面积。" % str(entry_id))
		expect_true(
			view.get_global_rect().encloses(raw.get_global_rect()),
			"%s 的原生按钮应完整位于适配面板内。" % str(entry_id),
		)
		expect_eq(raw.text, "", "%s 的两行文字由按钮自己的 Label 子节点提供。" % str(entry_id))
		var title_label: Label = raw.get_node("Rows/Title") as Label
		var detail_label: Label = raw.get_node("Rows/Detail") as Label
		expect_not_null(title_label, "%s 应有原生标题标签。" % str(entry_id))
		expect_not_null(detail_label, "%s 应有原生说明标签。" % str(entry_id))
		if title_label != null and detail_label != null:
			var spec: Dictionary[StringName, Variant] = {}
			spec.assign(cards[entry_id] as Dictionary)
			expect_eq(title_label.text, String(spec[&"title"]), "%s 标题应与演示声明一致。" % str(entry_id))
			expect_eq(detail_label.text, String(spec[&"detail"]), "%s 初始摘要应完整可读。" % str(entry_id))
			expect_true(title_label.is_visible_in_tree(), "%s 标题应实际可见。" % str(entry_id))
			expect_true(detail_label.is_visible_in_tree(), "%s 摘要应实际可见。" % str(entry_id))
			expect_true(
				view.get_global_rect().encloses(detail_label.get_global_rect()),
				"%s 摘要不应溢出卡片或被裁剪。" % str(entry_id),
			)
		var view_rect: Rect2 = view.get_rect()
		var entry: MenuEntryState = session.state.find_entry(entry_id)
		expect_not_null(entry, "%s 应在会话状态中。" % str(entry_id))
		if entry != null:
			_expect_rect(entry.view_rect, view_rect, "%s 的会话矩形应采集自真实适配视图" % str(entry_id))
		_expect_rect(
			view_rect, layout.get_item_rect(entry_id),
			"%s 的真实控件矩形应与摆放容器的结果一致" % str(entry_id),
		)
		expect_true(board_rect.encloses(view_rect), "%s 应完整落在棋盘内。" % str(entry_id))
		expect_true(view_rect.has_area(), "%s 应有正宽高。" % str(entry_id))
		for previous: Rect2 in occupied:
			expect_false(previous.intersects(view_rect), "%s 不应与另一张卡片重叠。" % str(entry_id))
		occupied.append(view_rect)
	var play_rect: Rect2 = (session.state.find_entry(&"play") as MenuEntryState).view_rect
	expect_eq(title.text, "开始探索", "右栏初值对应真正的初始焦点。")
	expect_eq(
		geometry.text,
		"实际矩形  x:%d  y:%d  w:%d  h:%d\n会话值：%s" % [
			roundi(play_rect.position.x), roundi(play_rect.position.y),
			roundi(play_rect.size.x), roundi(play_rect.size.y), "就绪",
		],
		"右栏应显示延迟采集后的真实矩形，而非零尺寸占位。",
	)
	expect_true(play_rect.size.x > 0.0 and play_rect.size.y > 0.0, "初值中的几何必须已完成排版。")
	_unmount_scene(demo)
	tree.root.size = original_root_size


## 方向键从真实矩形计算同行同列候选，访问顺序不跟随条目声明顺序。
func test_direction_keys_follow_displayed_geometry() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var original_root_size: Vector2i = tree.root.size
	tree.root.size = TEST_WINDOW_SIZE
	var demo: Control = await _mount_scene(DEMO_PATH)
	expect_not_null(demo, "普通控件自由摆放演示应能实例化。")
	if demo == null:
		tree.root.size = original_root_size
		return
	var session: MenuSession = demo.get("_session") as MenuSession
	expect_not_null(session, "演示应有活动会话。")
	if session == null:
		_unmount_scene(demo)
		tree.root.size = original_root_size
		return
	expect_eq(session.state.focus_id, &"play", "初始焦点开始探索。")
	await _tap_key(tree, KEY_RIGHT)
	expect_eq(session.state.focus_id, &"inventory", "向右从开始探索到右上旅途行囊，不是声明下一项。")
	await _tap_key(tree, KEY_DOWN)
	expect_eq(session.state.focus_id, &"map", "向下从旅途行囊到正下方世界地图。")
	await _tap_key(tree, KEY_LEFT)
	expect_eq(session.state.focus_id, &"skills", "向左从世界地图到斜对齐最近的技能图谱。")
	await _tap_key(tree, KEY_DOWN)
	expect_eq(session.state.focus_id, &"journal", "向下从技能图谱到最近的任务手记，而非按行号顺序。")
	await _tap_key(tree, KEY_LEFT)
	expect_eq(session.state.focus_id, &"camp", "向左从任务手记到营火休整。")
	await _tap_key(tree, KEY_UP)
	expect_eq(session.state.focus_id, &"settings", "向上从营火休整到设置选项。")
	await _tap_key(tree, KEY_RIGHT)
	expect_eq(session.state.focus_id, &"skills", "向右从设置选项回到技能图谱。")
	await _tap_key(tree, KEY_UP)
	expect_eq(session.state.focus_id, &"play", "向上从技能图谱到开始探索。")
	await _tap_key(tree, KEY_ENTER)
	expect_eq(session.state.focus_id, &"play", "确认普通按钮不移动菜单焦点。")
	_unmount_scene(demo)
	tree.root.size = original_root_size


## 确认真实改变原生按钮文字与会话值。[br]
## 布局切换只改位置，状态与焦点保持。
func test_confirm_writeback_and_layout_switch_preserve_session() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var original_root_size: Vector2i = tree.root.size
	tree.root.size = TEST_WINDOW_SIZE
	var demo: Control = await _mount_scene(DEMO_PATH)
	expect_not_null(demo, "普通控件自由摆放演示应能实例化。")
	if demo == null:
		tree.root.size = original_root_size
		return
	var layout: MenuPlacementLayout = demo.get("_layout") as MenuPlacementLayout
	var session: MenuSession = demo.get("_session") as MenuSession
	var views: Dictionary[StringName, MenuEntryViewControl] = _adapter_views(demo)
	expect_not_null(layout, "演示应有真实布局。")
	expect_not_null(session, "演示应有活动会话。")
	if layout == null or session == null or views.size() != CARD_IDS.size():
		expect_eq(views.size(), CARD_IDS.size(), "应取得八张卡片以验证状态保持。")
		_unmount_scene(demo)
		tree.root.size = original_root_size
		return
	var headline: Label = demo.find_child("FeedbackHeadline", true, false) as Label
	var feedback_detail: Label = demo.find_child("FeedbackDetail", true, false) as Label
	var board_hint: Label = demo.find_child("BoardHint", true, false) as Label
	var layout_toggle: Button = demo.find_child("LayoutToggle", true, false) as Button
	expect_not_null(headline, "右栏应有反馈标题。")
	expect_not_null(feedback_detail, "右栏应有反馈说明。")
	expect_not_null(board_hint, "棋盘应显示当前布局说明。")
	expect_not_null(layout_toggle, "应有布局切换按钮。")
	if headline == null or feedback_detail == null or board_hint == null or layout_toggle == null:
		_unmount_scene(demo)
		tree.root.size = original_root_size
		return
	# 键盘从初始焦点进入设置并确认两次，验证开/关及按钮文字都是真实的。
	await _tap_key(tree, KEY_DOWN)
	await _tap_key(tree, KEY_LEFT)
	expect_eq(session.state.focus_id, &"settings", "开始探索向下再向左到设置选项。")
	var settings_raw: Button = _raw_button(views[&"settings"])
	expect_not_null(settings_raw, "设置选项应绑定真实原生按钮。")
	if settings_raw == null:
		_unmount_scene(demo)
		tree.root.size = original_root_size
		return
	var settings_title: Label = settings_raw.get_node("Rows/Title") as Label
	var settings_detail: Label = settings_raw.get_node("Rows/Detail") as Label
	await _tap_key(tree, KEY_ENTER)
	expect_eq(demo.get("_music_enabled"), false, "第一次确认把音乐开关从开切为关。")
	expect_eq(settings_detail.text, "音乐：关 · 动态效果：标准", "确认后原生按钮自己的说明文字改变。")
	expect_eq(session.state.find_entry(&"settings").value, "音乐：关", "确认通过会话 API 写回同一值。")
	expect_eq(headline.text, "已确认 · 设置选项", "右栏报告设置的真实确认。")
	expect_true(feedback_detail.text.contains("音乐已切换为「关」"), "反馈解释实际变化且不播放声音。")
	expect_eq(session.state.focus_id, &"settings", "确认不移动焦点。")
	await _tap_key(tree, KEY_ENTER)
	expect_eq(demo.get("_music_enabled"), true, "第二次确认切回音乐开。")
	expect_eq(settings_detail.text, "音乐：开 · 动态效果：标准", "原生按钮文字同步恢复。")
	expect_eq(session.state.find_entry(&"settings").value, "音乐：开", "会话值同步恢复。")
	expect_eq(headline.text, "已确认 · 设置选项", "再次确认仍报告同一选项。")
	# 下到营火，用普通 Button 累加两次。
	await _tap_key(tree, KEY_DOWN)
	expect_eq(session.state.focus_id, &"camp", "从设置选项向下到营火休整。")
	var camp_raw: Button = _raw_button(views[&"camp"])
	expect_not_null(camp_raw, "营火休整应绑定真实原生按钮。")
	if camp_raw == null:
		_unmount_scene(demo)
		tree.root.size = original_root_size
		return
	var camp_title: Label = camp_raw.get_node("Rows/Title") as Label
	var camp_detail: Label = camp_raw.get_node("Rows/Detail") as Label
	await _tap_key(tree, KEY_ENTER)
	await _tap_key(tree, KEY_ENTER)
	expect_eq(demo.get("_camp_count"), 2, "两次 Enter 只累计两次休整。")
	expect_eq(camp_detail.text, "已休整 2 次 · 状态良好", "原生按钮展示累计后的实际状态。")
	expect_eq(session.state.find_entry(&"camp").value, "已休整 2 次", "会话值只保存次数并与按钮同步。")
	expect_eq(headline.text, "已确认 · 营火休整", "反馈标题对应营火项。")
	var before_rects: Dictionary[StringName, Rect2] = {}
	for entry_id: StringName in CARD_IDS:
		before_rects[entry_id] = (views[entry_id] as MenuEntryViewControl).get_rect()
	layout.items.reverse()
	# 真实键盘 L 切换；声明顺序无关，焦点与值不重置。
	await _tap_key(tree, KEY_L)
	expect_eq(layout.placement_mode, MenuPlacementLayout.PlacementMode.SPARSE_GRID, "L 切到稀疏整数网格。")
	expect_eq(session.state.focus_id, &"camp", "切换布局不改变当前焦点。")
	expect_eq(demo.get("_camp_count"), 2, "切换布局不重置计数。")
	expect_eq(camp_detail.text, "已休整 2 次 · 状态良好", "切换后原生按钮仍保留实际文字。")
	expect_eq(session.state.find_entry(&"camp").value, "已休整 2 次", "切换后会话值仍是两次。")
	expect_eq(settings_detail.text, "音乐：开 · 动态效果：标准", "其他卡片的状态也不受重排影响。")
	expect_true(layout_toggle.text.contains("稀疏整数网格"), "模式按钮文案报告网格。")
	expect_true(board_hint.text.contains("310 × 84"), "棋盘提示写明网格单元格大小。")
	for entry_id: StringName in CARD_IDS:
		var view: MenuEntryViewControl = views[entry_id] as MenuEntryViewControl
		var entry: MenuEntryState = session.state.find_entry(entry_id)
		_expect_rect(entry.view_rect, view.get_rect(), "%s 重排后采集矩形应匹配真实控件。" % str(entry_id))
		expect_eq(
			entry.view_rect.position, entry.view_rect.position.round(),
			"%s 网格坐标应是整数。" % str(entry_id),
		)
		expect_true(entry.view_rect.has_area(), "%s 网格中仍应有正面积。" % str(entry_id))
	var camp_rect: Rect2 = (views[&"camp"] as MenuEntryViewControl).get_rect()
	expect_ne(camp_rect, before_rects[&"camp"], "营火卡片在网格中应确实移动到格位。")
	expect_eq(camp_rect.position, Vector2(0.0, 224.0), "营火卡片按第一列第三行整数格定位。")
	expect_eq(camp_title.text, "营火休整", "重排不重建或改写原生按钮标题。")
	await _tap_key(tree, KEY_RIGHT)
	expect_eq(session.state.focus_id, &"journal", "网格上仍以实际矩形向右到任务手记。")
	expect_eq(demo.get("_camp_count"), 2, "导航不会误触发确认。")
	await _tap_key(tree, KEY_L)
	expect_eq(layout.placement_mode, MenuPlacementLayout.PlacementMode.FREE_PIXELS, "再次 L 回到错位自由坐标。")
	expect_eq(session.state.focus_id, &"journal", "切回自由坐标仍保留焦点。")
	expect_eq(demo.get("_camp_count"), 2, "切回自由坐标仍保留计数。")
	expect_eq(session.state.find_entry(&"camp").value, "已休整 2 次", "切回后营火会话值仍在。")
	for entry_id: StringName in CARD_IDS:
		_expect_rect(
			(views[entry_id] as MenuEntryViewControl).get_rect(), before_rects[entry_id],
			"%s 切回自由坐标后恢复原摆放" % str(entry_id),
		)
	await _tap_key(tree, KEY_LEFT)
	expect_eq(session.state.focus_id, &"camp", "自由坐标下从任务手记向左回到营火休整。")
	await _tap_key(tree, KEY_ENTER)
	expect_eq(demo.get("_camp_count"), 3, "布局切换之前与之后的确认共用同一原生按钮状态。")
	expect_eq(camp_detail.text, "已休整 3 次 · 状态良好", "累加后的文字从二变三。")
	expect_eq(session.state.find_entry(&"camp").value, "已休整 3 次", "累加后的会话值从二变三。")
	_unmount_scene(demo)
	tree.root.size = original_root_size


## 真实 GUI 坐标的悬停只聚焦、松开左键才确认。[br]
## M 关闭后原生交互也被拦截，工具按钮可恢复。
func test_real_mouse_hover_click_and_permission_toggle() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var original_root_size: Vector2i = tree.root.size
	tree.root.size = TEST_WINDOW_SIZE
	var demo: Control = await _mount_scene(DEMO_PATH)
	expect_not_null(demo, "普通控件自由摆放演示应能实例化。")
	if demo == null:
		tree.root.size = original_root_size
		return
	var router: MenuInputRouter = demo.get("_router") as MenuInputRouter
	var session: MenuSession = demo.get("_session") as MenuSession
	var views: Dictionary[StringName, MenuEntryViewControl] = _adapter_views(demo)
	expect_not_null(router, "演示应有真实输入路由器。")
	expect_not_null(session, "演示应有活动会话。")
	if router == null or session == null or views.size() != CARD_IDS.size():
		expect_eq(views.size(), CARD_IDS.size(), "应取得八张卡片以验证鼠标操作。")
		_unmount_scene(demo)
		tree.root.size = original_root_size
		return
	var headline: Label = demo.find_child("FeedbackHeadline", true, false) as Label
	var mouse_toggle: Button = demo.find_child("MouseToggle", true, false) as Button
	expect_not_null(headline, "右栏应有反馈标题。")
	expect_not_null(mouse_toggle, "应有鼠标许可工具按钮。")
	if headline == null or mouse_toggle == null:
		_unmount_scene(demo)
		tree.root.size = original_root_size
		return
	expect_true(router.mouse_input_enabled, "新演示显式允许鼠标，原生控件默认关闭的规则不变。")
	var settings_raw: Button = _raw_button(views[&"settings"])
	var camp_raw: Button = _raw_button(views[&"camp"])
	expect_not_null(settings_raw, "设置卡片应有原生按钮。")
	expect_not_null(camp_raw, "营火卡片应有原生按钮。")
	if settings_raw == null or camp_raw == null:
		_unmount_scene(demo)
		tree.root.size = original_root_size
		return
	var settings_point: Vector2 = settings_raw.get_global_rect().get_center()
	var camp_point: Vector2 = camp_raw.get_global_rect().get_center()
	await _mouse_move(tree, settings_point)
	expect_eq(session.state.focus_id, &"settings", "悬停设置原生的真实区域只把焦点移到设置。")
	expect_eq(demo.get("_music_enabled"), true, "悬停不触发按钮确认，音乐保持开。")
	expect_eq(headline.text, "等待你的第一次选择", "尚未点击时右栏不伪造已确认结果。")
	await _click_at(tree, settings_point)
	expect_eq(demo.get("_music_enabled"), false, "一次完整左键点击原生 Button 只确认一次设置。")
	expect_eq(session.state.find_entry(&"settings").value, "音乐：关", "鼠标确认同样写回会话。")
	expect_eq(headline.text, "已确认 · 设置选项", "鼠标确认后右栏报告真实设置动作。")
	await _click_at(tree, settings_point)
	expect_eq(demo.get("_music_enabled"), true, "第二次鼠标确认切回音乐开，不重复触发。")
	expect_eq(session.state.find_entry(&"settings").value, "音乐：开", "第二次鼠标确认同步会话。")
	await _tap_key(tree, KEY_M)
	expect_false(router.mouse_input_enabled, "M 显式关闭演示的鼠标许可。")
	expect_true(mouse_toggle.text.contains("关闭"), "工具按钮文案同步显示鼠标输入关闭。")
	await _mouse_move(tree, camp_point)
	expect_eq(session.state.focus_id, &"settings", "关闭后悬停营火不能移动菜单焦点。")
	expect_eq(demo.get("_camp_count"), 0, "关闭后悬停不累计休整次数。")
	await _click_at(tree, camp_point)
	expect_eq(demo.get("_camp_count"), 0, "关闭后原生 Button 的点击被适配器拦截，不转发确认。")
	expect_eq(session.state.focus_id, &"settings", "关闭后的点击也不改变会话焦点。")
	expect_eq(session.state.find_entry(&"camp").value, "已休整 0 次", "关闭后的点击不修改营火会话值。")
	await _click_at(tree, mouse_toggle.get_global_rect().get_center())
	expect_true(router.mouse_input_enabled, "关闭鼠标时顶部工具按钮仍可用，左键点击重新允许。")
	expect_true(mouse_toggle.text.contains("开启"), "恢复后工具按钮报告鼠标输入开启。")
	await _click_at(tree, camp_point)
	expect_eq(session.state.focus_id, &"camp", "恢复后悬停把焦点移到营火。")
	expect_eq(demo.get("_camp_count"), 1, "恢复后一次左键点击只累计一次休整。")
	expect_eq(session.state.find_entry(&"camp").value, "已休整 1 次", "恢复后的鼠标确认写回会话。")
	expect_eq(headline.text, "已确认 · 营火休整", "恢复后的鼠标确认报告真实动作。")
	_unmount_scene(demo)
	tree.root.size = original_root_size


## 第九入口可由数字键打开。[br]
## 新演示的 Esc 返回总入口，旧状态全部释放。
func test_ninth_hub_entry_and_escape_return() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var original_root_size: Vector2i = tree.root.size
	tree.root.size = TEST_WINDOW_SIZE
	var hub: Control = await _mount_scene(HUB_PATH)
	expect_not_null(hub, "总入口应能实例化。")
	if hub == null:
		tree.root.size = original_root_size
		return
	var ninth: Button = hub.find_child("EntryButton9", true, false) as Button
	expect_not_null(ninth, "总入口应有第九个入口按钮。")
	if ninth == null:
		_unmount_scene(hub)
		tree.root.size = original_root_size
		return
	expect_true(ninth.text.contains("自由摆放") and ninth.text.contains("几何导航"), "第九入口写明演示类别。")
	expect_true(ninth.is_visible_in_tree() and ninth.get_global_rect().has_area(), "第九入口应完整可见。")
	tree.current_scene = hub
	await _tap_key(tree, KEY_9)
	await _wait_frames(tree, 6)
	var demo: Control = tree.current_scene as Control
	expect_not_null(demo, "数字键 9 应通过真实总入口打开演示。")
	if demo == null:
		tree.root.size = original_root_size
		return
	expect_eq(demo.scene_file_path, DEMO_PATH, "数字键 9 打开普通控件自由摆放演示。")
	var session: MenuSession = demo.get("_session") as MenuSession
	expect_not_null(session, "打开后的新演示应建立菜单会话。")
	if session != null:
		var views: Dictionary[StringName, MenuEntryViewControl] = _adapter_views(demo)
		expect_eq(views.size(), CARD_IDS.size(), "从总入口进入后八张卡片都实际创建。")
		await _tap_key(tree, KEY_L)
		var entered_layout: MenuPlacementLayout = demo.get("_layout") as MenuPlacementLayout
		expect_eq(
			entered_layout.placement_mode, MenuPlacementLayout.PlacementMode.SPARSE_GRID,
			"进入后的演示可以真实切换布局。",
		)
	await _tap_key(tree, KEY_ESCAPE)
	await _wait_frames(tree, 6)
	var returned: Node = tree.current_scene
	expect_not_null(returned, "演示按 Esc 应返回总入口。")
	if returned != null:
		expect_eq(returned.scene_file_path, HUB_PATH, "Esc 交给演示外壳返回总入口。")
		expect_false(is_instance_valid(demo), "切换场景后旧演示节点应已释放。")
		_unmount_scene(returned)
	tree.root.size = original_root_size


## 基准视口采用双列错位坐标，网格同样收为两列。[br]
## 改变窗口宽度保留会话与控件状态。
func test_baseline_viewport_compacts_layout_without_overflow() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var original_root_size: Vector2i = tree.root.size
	tree.root.size = COMPACT_WINDOW_SIZE
	var demo: Control = await _mount_scene(DEMO_PATH)
	expect_not_null(demo, "基准视口应能实例化普通控件自由摆放演示。")
	if demo == null:
		tree.root.size = original_root_size
		return
	var layout: MenuPlacementLayout = demo.get("_layout") as MenuPlacementLayout
	var session: MenuSession = demo.get("_session") as MenuSession
	var views: Dictionary[StringName, MenuEntryViewControl] = _adapter_views(demo)
	var geometry: Label = demo.find_child("FocusGeometry", true, false) as Label
	var headline: Label = demo.find_child("FeedbackHeadline", true, false) as Label
	var inspector: Control = demo.find_child("InspectorPanel", true, false) as Control
	var empty_slot_note: Label = demo.find_child("EmptySlotNote", true, false) as Label
	expect_not_null(layout, "紧凑布局仍由真实摆放容器负责。")
	expect_not_null(session, "紧凑布局应有活动会话。")
	expect_not_null(geometry, "紧凑布局应有实际矩形读数。")
	expect_not_null(headline, "紧凑布局应保留反馈栏。")
	expect_not_null(inspector, "紧凑布局应保留检查面板。")
	expect_not_null(empty_slot_note, "紧凑布局仍保留棋盘留白说明。")
	if layout == null or session == null or geometry == null or headline == null \
			or inspector == null or empty_slot_note == null or views.size() != CARD_IDS.size():
		_unmount_scene(demo)
		tree.root.size = original_root_size
		return
	_expect_rect(
		demo.get_rect(), Rect2(Vector2.ZERO, Vector2(COMPACT_WINDOW_SIZE)),
		"演示外壳不应被内容撑出基准视口。",
	)
	expect_true(demo.get("_compact_placement"), "基准视口选择双列错位坐标。")
	expect_eq(layout.placement_mode, MenuPlacementLayout.PlacementMode.FREE_PIXELS, "窄视口初始仍是自由像素模式。")
	expect_true(layout.size.x <= COMPACT_WINDOW_SIZE.x, "真实摆放容器不横向溢出窗口。")
	expect_true(demo.get_global_rect().encloses(inspector.get_global_rect()), "右栏检查面板完整留在演示视口内。")
	var board_rect: Rect2 = Rect2(Vector2.ZERO, layout.size)
	var occupied: Array[Rect2] = []
	for entry_id: StringName in CARD_IDS:
		var view: MenuEntryViewControl = views[entry_id]
		var view_rect: Rect2 = view.get_rect()
		var entry: MenuEntryState = session.state.find_entry(entry_id)
		expect_true(view.is_visible_in_tree(), "%s 在紧凑布局中可见。" % str(entry_id))
		expect_true(board_rect.encloses(view_rect), "%s 的完整矩形应落在紧凑棋盘内。" % str(entry_id))
		expect_true(
			demo.get_global_rect().encloses(view.get_global_rect()),
			"%s 应完整位于窗口内。" % str(entry_id),
		)
		expect_not_null(entry, "%s 应保留在会话中。" % str(entry_id))
		if entry != null:
			_expect_rect(entry.view_rect, view_rect, "%s 紧凑坐标也采集实际控件矩形。" % str(entry_id))
		for previous: Rect2 in occupied:
			expect_false(previous.intersects(view_rect), "%s 与其他卡片不应重叠。" % str(entry_id))
		occupied.append(view_rect)
	_expect_rect(
		(views[&"play"] as Control).get_rect(), Rect2(420.0, 12.0, 310.0, 104.0),
		"紧凑布局中主操作独立放在右列。",
	)
	expect_eq(geometry.text, "实际矩形  x:420  y:12  w:310  h:104\n会话值：就绪", "右栏初始几何来自紧凑的真实矩形。")
	_expect_rect(
		empty_slot_note.get_rect(), Rect2(295.0, 540.0, 170.0, 80.0),
		"紧凑自由布局把留白说明移到棋盘底部的空白处。",
	)
	expect_true(board_rect.encloses(empty_slot_note.get_rect()), "紧凑自由布局的留白说明不得被棋盘裁切。")
	for card_rect: Rect2 in occupied:
		expect_false(card_rect.intersects(empty_slot_note.get_rect()), "紧凑自由布局的装饰说明不得压住卡片。")
	# 仍按屏幕位置导航，双列错位并不等于声明顺序。
	await _tap_key(tree, KEY_DOWN)
	expect_eq(session.state.focus_id, &"inventory", "紧凑布局向下到右列的行囊。")
	await _tap_key(tree, KEY_DOWN)
	expect_eq(session.state.focus_id, &"map", "再向下到右列的世界地图。")
	await _tap_key(tree, KEY_DOWN)
	expect_eq(session.state.focus_id, &"journal", "再向下到右列底部任务手记。")
	await _tap_key(tree, KEY_LEFT)
	expect_eq(session.state.focus_id, &"camp", "向左由实际矩形回到左列营火。")
	await _tap_key(tree, KEY_UP)
	await _tap_key(tree, KEY_UP)
	await _tap_key(tree, KEY_UP)
	expect_eq(session.state.focus_id, &"profile", "沿左列向上依次经过技能、设置到旅者档案。")
	expect_eq(headline.text, "等待你的第一次选择", "浏览焦点不误确认原生按钮。")
	# 网格适配同一基准视口：两列四行，没有控件越界。
	await _tap_key(tree, KEY_L)
	expect_eq(layout.placement_mode, MenuPlacementLayout.PlacementMode.SPARSE_GRID, "紧凑布局可使用真实稀疏网格。")
	expect_eq(session.state.focus_id, &"profile", "切布局保留紧凑焦点。")
	occupied.clear()
	for entry_id: StringName in CARD_IDS:
		var view_rect: Rect2 = views[entry_id].get_rect()
		var entry: MenuEntryState = session.state.find_entry(entry_id)
		expect_true(board_rect.encloses(view_rect), "%s 应完整落在紧凑网格棋盘内。" % str(entry_id))
		if entry != null:
			_expect_rect(entry.view_rect, view_rect, "%s 的紧凑网格矩形应与会话一致。" % str(entry_id))
		for previous: Rect2 in occupied:
			expect_false(previous.intersects(view_rect), "%s 不应覆盖紧凑网格中的其他卡片。" % str(entry_id))
		occupied.append(view_rect)
	_expect_rect(
		(views[&"camp"] as Control).get_rect(), Rect2(0.0, 336.0, 264.0, 92.0),
		"窄视口网格中营火按第四行左侧格定位，并实际缩到声明的 264×92，不被自然尺寸撑回。",
	)
	_expect_rect(
		(views[&"play"] as Control).get_rect(), Rect2(326.0, 0.0, 310.0, 104.0),
		"窄视口网格中主操作仍占右列整格。",
	)
	expect_true(board_rect.encloses(empty_slot_note.get_rect()), "紧凑网格仍完整显示留白说明。")
	for card_rect: Rect2 in occupied:
		expect_false(card_rect.intersects(empty_slot_note.get_rect()), "紧凑网格的装饰说明不得压住卡片。")
	await _tap_key(tree, KEY_RIGHT)
	expect_eq(session.state.focus_id, &"play", "紧凑网格中向右读取真实矩形到开始探索。")
	await _tap_key(tree, KEY_DOWN)
	expect_eq(session.state.focus_id, &"inventory", "紧凑网格中向下到右列第二行行囊。")
	await _tap_key(tree, KEY_ENTER)
	expect_eq(headline.text, "已确认 · 旅途行囊", "紧凑布局确认仍由菜单适配器转发一次。")
	await _tap_key(tree, KEY_L)
	expect_eq(layout.placement_mode, MenuPlacementLayout.PlacementMode.FREE_PIXELS, "紧凑布局可以切回自由坐标。")
	expect_eq(session.state.focus_id, &"inventory", "切回紧凑自由坐标仍保留焦点。")
	expect_eq(headline.text, "已确认 · 旅途行囊", "重排不清除已确认显示或控件状态。")
	# 同一实例跨过宽度阈值自动换密度，再缩回后保持焦点和会话值。
	tree.root.size = TEST_WINDOW_SIZE
	await _wait_frames(tree, SETTLE_FRAMES)
	expect_false(demo.get("_compact_placement"), "窗口达到设计宽度时自动回到三列错位坐标。")
	board_rect = Rect2(Vector2.ZERO, layout.size)
	_expect_rect(
		(views[&"play"] as Control).get_rect(), Rect2(296.0, 12.0, 310.0, 104.0),
		"放宽后开始探索回到三列设计位置。",
	)
	_expect_rect(
		empty_slot_note.get_rect(), Rect2(716.0, 292.0, 170.0, 92.0),
		"放宽后留白说明回到三列设计的右下空格。",
	)
	expect_true(board_rect.encloses(empty_slot_note.get_rect()), "宽布局的留白说明也不越出棋盘。")
	expect_eq(session.state.focus_id, &"inventory", "窗口放宽不改变当前焦点。")
	expect_eq(headline.text, "已确认 · 旅途行囊", "窗口放宽不重建控件或清空交互状态。")
	tree.root.size = COMPACT_WINDOW_SIZE
	await _wait_frames(tree, SETTLE_FRAMES)
	expect_true(demo.get("_compact_placement"), "缩回基准视口后重新应用双列坐标。")
	board_rect = Rect2(Vector2.ZERO, layout.size)
	_expect_rect(
		(views[&"play"] as Control).get_rect(), Rect2(420.0, 12.0, 310.0, 104.0),
		"缩窄后开始探索回到紧凑位置。",
	)
	expect_true(board_rect.encloses(empty_slot_note.get_rect()), "缩回后留白说明重新完整放在棋盘内。")
	expect_eq(session.state.focus_id, &"inventory", "窗口缩窄仍不改变焦点。")
	expect_eq(session.state.find_entry(&"inventory").value, "就绪", "窗口密度变化保留会话值。")
	tree.current_scene = demo
	await _tap_key(tree, KEY_ESCAPE)
	await _wait_frames(tree, 6)
	var returned: Node = tree.current_scene
	expect_not_null(returned, "基准视口仍可通过演示外壳返回总入口。")
	expect_false(is_instance_valid(demo), "紧凑实例在返回总入口后应被释放，不残留键盘焦点。")
	if returned != null and returned != demo:
		expect_eq(returned.scene_file_path, HUB_PATH, "紧凑实例的 Esc 返回真实总入口。")
		_unmount_scene(returned)
	tree.root.size = original_root_size
