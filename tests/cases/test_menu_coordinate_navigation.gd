extends MenuTestCase


##
## 自由坐标导航测试。[br]
## 验证实际显示矩形参与选路、方向锥与加权、非法查询无副作用，以及预设创建。
##


## 由标识、展示矩形和可选覆盖构造状态。[br]
## position 故意全部相同，证明策略不读逻辑坐标。
func _make_state() -> MenuState:
	var entries: Array[MenuEntryState] = []
	var rects: Dictionary[StringName, Rect2] = {
		&"origin": Rect2(100, 100, 100, 40),
		&"right_near": Rect2(220, 104, 100, 40),
		&"right_far": Rect2(450, 100, 100, 40),
		&"right_slanted": Rect2(170, 170, 100, 40),
		&"left": Rect2(0, 100, 60, 40),
	}
	for entry_id: StringName in [&"origin", &"right_near", &"right_far", &"right_slanted", &"left"]:
		var entry: MenuEntryState = MenuEntryState.new(entry_id)
		entry.view_rect = rects[entry_id]
		entry.position = Vector2(999, -999)
		entries.append(entry)
	return MenuState.new(&"coordinate_page", entries)


## 候选标识。[br]
## null 转换为空标识，便于写断言。
func _candidate(
	p_policy: NavigationPolicy, p_state: MenuState, p_from: StringName, p_direction: Vector2i
) -> StringName:
	var found: MenuEntryState = p_policy.find_candidate(
		p_state, p_state.find_entry(p_from), p_direction
	)
	return found.id if found != null else &""


## 方向锥按中心距离筛选并计分。[br]
## 等距候选取先出现项，clamp 不改写导出值。
func test_coordinate_policy_uses_view_rects_cone_and_penalty() -> void:
	var policy: CoordinateNavigationPolicy = CoordinateNavigationPolicy.new()
	var state: MenuState = _make_state()
	expect_eq(_candidate(policy, state, &"origin", Vector2i.RIGHT), &"right_near", "右侧最近的实际矩形优先")
	expect_eq(_candidate(policy, state, &"origin", Vector2i.LEFT), &"left", "左侧不受逻辑 position 干扰")
	expect_eq(_candidate(policy, state, &"origin", Vector2i.DOWN), &"right_slanted", "下方锥体选斜向可见项")
	policy.cone_slope = 0.0
	expect_eq(_candidate(policy, state, &"origin", Vector2i.DOWN), &"", "零锥只接受严格同列或同行")
	policy.cone_slope = -10.0
	policy.cross_penalty = -2.0
	expect_eq(_candidate(policy, state, &"origin", Vector2i.RIGHT), &"right_far", "负斜率只接受严格同行或同列")
	expect_eq(policy.cone_slope, -10.0, "查询不规范化导出字段")
	expect_eq(policy.cross_penalty, -2.0, "查询不规范化负权重")
	policy.cone_slope = 2.0
	expect_eq(_candidate(policy, state, &"origin", Vector2i.RIGHT), &"right_slanted", "负权重按零处理")
	policy.cone_slope = 1.0
	policy.cross_penalty = 100.0
	expect_eq(_candidate(policy, state, &"origin", Vector2i.DOWN), &"right_slanted", "高斜向惩罚仍仅在锥内选候选")


## 无效起点、方向、零面积矩形和不可用条目都跳过。[br]
## 结果不写状态与策略。
func test_coordinate_policy_rejects_invalid_queries_without_mutation() -> void:
	var policy: CoordinateNavigationPolicy = CoordinateNavigationPolicy.new()
	var state: MenuState = _make_state()
	var origin: MenuEntryState = state.find_entry(&"origin")
	expect_null(policy.find_candidate(null, origin, Vector2i.RIGHT), "空状态无候选")
	expect_null(policy.find_candidate(state, null, Vector2i.RIGHT), "空起点无候选")
	expect_null(
		policy.find_candidate(state, MenuEntryState.new(&"origin"), Vector2i.RIGHT),
		"同标识另一实例不冒充起点",
	)
	for direction: Vector2i in [Vector2i.ZERO, Vector2i(1, 1), Vector2i(2, 0)]:
		expect_null(policy.find_candidate(state, origin, direction), "非单位方向无候选")
	var invalid_rect: Rect2 = origin.view_rect
	origin.view_rect = Rect2(100, 100, 0, 40)
	expect_null(policy.find_candidate(state, origin, Vector2i.RIGHT), "零宽起点无候选")
	origin.view_rect = invalid_rect
	state.find_entry(&"right_near").is_visible = false
	expect_eq(_candidate(policy, state, &"origin", Vector2i.RIGHT), &"right_slanted", "隐藏项被跳过")
	state.find_entry(&"right_slanted").is_enabled = false
	expect_eq(_candidate(policy, state, &"origin", Vector2i.RIGHT), &"right_far", "禁用项默认跳过")
	policy.can_focus_disabled = true
	policy.cone_slope = 20.0
	expect_eq(_candidate(policy, state, &"origin", Vector2i.RIGHT), &"right_slanted", "允许禁用时可作为候选")
	state.find_entry(&"right_near").is_visible = true
	state.find_entry(&"right_near").can_focus = false
	policy.can_focus_disabled = false
	expect_eq(_candidate(policy, state, &"origin", Vector2i.RIGHT), &"right_far", "不可聚焦项跳过")
	expect_eq(state.focus_id, &"origin", "策略查询不写焦点")


## 最近同向项目在锥内评分。[br]
## 相同评分时按声明顺序稳定返回，且不按列表回绕。
func test_coordinate_policy_scoring_and_tie_order() -> void:
	var state: MenuState = _make_state()
	var policy: CoordinateNavigationPolicy = CoordinateNavigationPolicy.new()
	var tied: MenuEntryState = MenuEntryState.new(&"right_tied")
	tied.view_rect = Rect2(220, 104, 100, 40)
	state.upsert_entry(tied)
	expect_eq(_candidate(policy, state, &"origin", Vector2i.RIGHT), &"right_near", "等分先声明项优先")
	state.replace_entries([
		state.find_entry(&"right_tied"), state.find_entry(&"right_far"), state.find_entry(&"origin"),
	])
	expect_eq(_candidate(policy, state, &"origin", Vector2i.RIGHT), &"right_tied", "声明顺序改变后等分选择新首项")
	expect_eq(_candidate(policy, state, &"right_far", Vector2i.RIGHT), &"", "最右项不绕回最左项")
	policy.cross_penalty = 0.0
	policy.cone_slope = 3.0
	expect_eq(_candidate(policy, state, &"origin", Vector2i.UP), &"", "同分不改变前序过滤与无回绕")


## 预设 Mode.COORDINATE 创建独立策略并透传禁用聚焦开关。
func test_coordinate_preset_factory() -> void:
	var preset: MenuNavigationPreset = MenuNavigationPreset.new()
	preset.mode = MenuNavigationPreset.Mode.COORDINATE
	preset.can_focus_disabled = true
	var first: NavigationPolicy = preset.create_policy()
	var second: NavigationPolicy = preset.create_policy()
	expect_true(first is CoordinateNavigationPolicy, "坐标预设应创建 CoordinateNavigationPolicy")
	expect_true(first != second, "每次工厂调用应返回新实例")
	expect_true((first as CoordinateNavigationPolicy).can_focus_disabled, "禁用聚焦开关应透传")
	var preset_path: String = "res://addons/menu_box/resources/navigations/" \
		+ "navigation_presets/coordinate_layout.tres"
	var saved: MenuNavigationPreset = load(preset_path) as MenuNavigationPreset
	expect_not_null(saved, "随插件提供坐标布局预设资源")
	if saved != null:
		expect_eq(saved.mode, MenuNavigationPreset.Mode.COORDINATE, "坐标布局预设选择 COORDINATE")
		expect_true(saved.create_policy() is CoordinateNavigationPolicy, "资源预设可直接创建策略")
