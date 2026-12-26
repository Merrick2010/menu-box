extends MenuTestCase


##
## 菜单导航策略测试，覆盖线性、网格与自由空间策略。
##


## 基础策略只校验方向，不提供任何候选。
func test_base_policy_has_no_candidate() -> void:
	var entries: Array[MenuEntryState] = [_make_entry(&"a"), _make_entry(&"b")]
	var state: MenuState = _make_state(entries)
	var policy: NavigationPolicy = NavigationPolicy.new()
	expect_null(
		policy.find_candidate(state, entries[0], Vector2i.DOWN),
		"基础策略不解析方向移动",
	)


## 方向校验只接受单位四方向。
func test_direction_validation() -> void:
	var policy: NavigationPolicy = NavigationPolicy.new()
	var valid_directions: Array[Vector2i] = [
		Vector2i.UP,
		Vector2i.DOWN,
		Vector2i.LEFT,
		Vector2i.RIGHT,
	]
	for direction: Vector2i in valid_directions:
		expect_true(policy.is_valid_direction(direction), "单位四方向应合法")
	var invalid_directions: Array[Vector2i] = [
		Vector2i.ZERO,
		Vector2i(1, 1),
		Vector2i(-1, -1),
		Vector2i(2, 0),
		Vector2i(0, -2),
	]
	for direction: Vector2i in invalid_directions:
		expect_false(policy.is_valid_direction(direction), "非单位四方向应非法")


## 纵向线性策略按数组顺序响应上下移动，不响应左右移动。
func test_linear_vertical_movement() -> void:
	var a: MenuEntryState = _make_entry(&"a")
	var b: MenuEntryState = _make_entry(&"b")
	var c: MenuEntryState = _make_entry(&"c")
	var entries: Array[MenuEntryState] = [a, b, c]
	var state: MenuState = _make_state(entries)
	var policy: LinearNavigationPolicy = LinearNavigationPolicy.new()
	policy.wrap_navigation = false
	expect_same(policy.find_candidate(state, a, Vector2i.DOWN), b, "a 向下到 b")
	expect_same(policy.find_candidate(state, b, Vector2i.UP), a, "b 向上到 a")
	expect_same(policy.find_candidate(state, b, Vector2i.DOWN), c, "b 向下到 c")
	expect_same(policy.find_candidate(state, c, Vector2i.UP), b, "c 向上到 b")
	expect_null(policy.find_candidate(state, a, Vector2i.UP), "首项向上越界无候选")
	expect_null(policy.find_candidate(state, c, Vector2i.DOWN), "末项向下越界无候选")
	expect_null(policy.find_candidate(state, b, Vector2i.LEFT), "纵向策略不响应左")
	expect_null(policy.find_candidate(state, b, Vector2i.RIGHT), "纵向策略不响应右")


## 纵向线性策略开启回绕后从首尾两端循环。
func test_linear_vertical_wrap() -> void:
	var entries: Array[MenuEntryState] = [_make_entry(&"a"), _make_entry(&"b"), _make_entry(&"c")]
	var state: MenuState = _make_state(entries)
	var policy: LinearNavigationPolicy = LinearNavigationPolicy.new()
	policy.wrap_navigation = true
	expect_same(
		policy.find_candidate(state, entries[2], Vector2i.DOWN),
		entries[0],
		"末项向下回绕到首项",
	)
	expect_same(
		policy.find_candidate(state, entries[0], Vector2i.UP),
		entries[2],
		"首项向上回绕到末项",
	)


## 横向线性策略响应左右移动，左方向向前、右方向向后。
func test_linear_horizontal_movement() -> void:
	var a: MenuEntryState = _make_entry(&"a")
	var b: MenuEntryState = _make_entry(&"b")
	var c: MenuEntryState = _make_entry(&"c")
	var entries: Array[MenuEntryState] = [a, b, c]
	var state: MenuState = _make_state(entries)
	var policy: LinearNavigationPolicy = LinearNavigationPolicy.new()
	policy.layout_axis = LinearNavigationPolicy.LayoutAxis.HORIZONTAL
	policy.wrap_navigation = false
	expect_same(policy.find_candidate(state, b, Vector2i.LEFT), a, "b 向左到 a")
	expect_same(policy.find_candidate(state, b, Vector2i.RIGHT), c, "b 向右到 c")
	expect_null(policy.find_candidate(state, a, Vector2i.LEFT), "首项向左越界无候选")
	expect_null(policy.find_candidate(state, c, Vector2i.RIGHT), "末项向右越界无候选")
	expect_null(policy.find_candidate(state, b, Vector2i.UP), "横向策略不响应上")
	expect_null(policy.find_candidate(state, b, Vector2i.DOWN), "横向策略不响应下")


## 线性策略跳过隐藏、不可聚焦与未允许聚焦的禁用条目。
func test_linear_skips_unavailable_entries() -> void:
	var a: MenuEntryState = _make_entry(&"a")
	var disabled: MenuEntryState = _make_entry(&"b")
	disabled.is_enabled = false
	var hidden: MenuEntryState = _make_entry(&"c")
	hidden.is_visible = false
	var unfocusable: MenuEntryState = _make_entry(&"d")
	unfocusable.can_focus = false
	var e: MenuEntryState = _make_entry(&"e")
	var entries: Array[MenuEntryState] = [a, disabled, hidden, unfocusable, e]
	var state: MenuState = _make_state(entries)
	var policy: LinearNavigationPolicy = LinearNavigationPolicy.new()
	policy.wrap_navigation = true
	expect_same(
		policy.find_candidate(state, a, Vector2i.DOWN),
		e,
		"默认跳过禁用、隐藏和不可聚焦条目",
	)
	policy.can_focus_disabled = true
	expect_same(
		policy.find_candidate(state, a, Vector2i.DOWN),
		disabled,
		"允许禁用焦点时优先落在禁用条目",
	)
	expect_same(
		policy.find_candidate(state, disabled, Vector2i.DOWN),
		e,
		"允许禁用焦点时仍跳过隐藏和不可聚焦条目",
	)


## 线性回绕不会把唯一可聚焦的当前条目当成移动结果。
func test_linear_wrap_skips_disabled_and_self() -> void:
	var a: MenuEntryState = _make_entry(&"a")
	var b: MenuEntryState = _make_entry(&"b")
	var c: MenuEntryState = _make_entry(&"c")
	b.is_enabled = false
	var entries: Array[MenuEntryState] = [a, b, c]
	var state: MenuState = _make_state(entries)
	var policy: LinearNavigationPolicy = LinearNavigationPolicy.new()
	policy.wrap_navigation = true
	expect_same(
		policy.find_candidate(state, a, Vector2i.DOWN),
		c,
		"向后查找时跳过禁用条目并回绕到 c",
	)
	expect_same(
		policy.find_candidate(state, c, Vector2i.DOWN),
		a,
		"从 c 回绕时跳过禁用条目到 a",
	)
	expect_true(state.remove_entry(&"c"), "移除 c 以只保留一个可用条目")
	expect_null(
		policy.find_candidate(state, a, Vector2i.DOWN),
		"没有其他可用条目时回绕返回 null 而不是自身",
	)
	policy.can_focus_disabled = true
	expect_same(policy.find_candidate(state, a, Vector2i.DOWN), b, "允许后落到禁用条目")


## 线性策略不修改状态，无效参数返回 null。
func test_linear_invalid_arguments_and_read_only() -> void:
	var a: MenuEntryState = _make_entry(&"a")
	var b: MenuEntryState = _make_entry(&"b")
	var entries: Array[MenuEntryState] = [a, b]
	var state: MenuState = _make_state(entries)
	var policy: LinearNavigationPolicy = LinearNavigationPolicy.new()
	expect_null(policy.find_candidate(null, a, Vector2i.DOWN), "空状态没有候选")
	expect_null(policy.find_candidate(state, null, Vector2i.DOWN), "空起始条目没有候选")
	var outsider: MenuEntryState = _make_entry(&"b")
	expect_null(policy.find_candidate(state, outsider, Vector2i.DOWN), "同标识但非状态内对象无效")
	expect_null(policy.find_candidate(state, a, Vector2i.ZERO), "零方向没有候选")
	expect_null(policy.find_candidate(state, a, Vector2i(1, 1)), "对角方向没有候选")
	expect_eq(state.focus_id, &"a", "查询候选不会改变当前焦点")
	expect_eq(state.get_entry_ids(), [&"a", &"b"] as Array[StringName], "条目顺序保持不变")


## 网格策略在未开启回绕时只沿同行或同列的前向移动。
func test_grid_forward_movement() -> void:
	var entries: Array[MenuEntryState] = _make_grid_entries()
	var state: MenuState = _make_state(entries)
	var policy: GridNavigationPolicy = GridNavigationPolicy.new()
	policy.wrap_navigation = false
	var b: MenuEntryState = state.find_entry(&"b")
	var c: MenuEntryState = state.find_entry(&"c")
	var f: MenuEntryState = state.find_entry(&"f")
	var a: MenuEntryState = state.find_entry(&"a")
	var e: MenuEntryState = state.find_entry(&"e")
	expect_same(policy.find_candidate(state, b, Vector2i.RIGHT), c, "同行向右到相邻列")
	expect_same(policy.find_candidate(state, b, Vector2i.LEFT), a, "同行向左到相邻列")
	expect_same(policy.find_candidate(state, b, Vector2i.DOWN), e, "同列向下到相邻行")
	expect_null(policy.find_candidate(state, b, Vector2i.UP), "顶行向上越界无候选")
	expect_same(policy.find_candidate(state, f, Vector2i.UP), c, "末行向上到同列上方条目")


## 网格策略默认在同行内左右回绕、在同列内上下回绕。
func test_grid_wrap_within_row_and_column() -> void:
	var entries: Array[MenuEntryState] = _make_grid_entries()
	var state: MenuState = _make_state(entries)
	var policy: GridNavigationPolicy = GridNavigationPolicy.new()
	policy.wrap_navigation = true
	var a: MenuEntryState = state.find_entry(&"a")
	var c: MenuEntryState = state.find_entry(&"c")
	var f: MenuEntryState = state.find_entry(&"f")
	expect_same(
		policy.find_candidate(state, c, Vector2i.RIGHT),
		a,
		"行尾向右回绕到同行最左条目",
	)
	expect_same(
		policy.find_candidate(state, a, Vector2i.LEFT),
		c,
		"行首向左回绕到同行最右条目",
	)
	expect_same(
		policy.find_candidate(state, f, Vector2i.DOWN),
		c,
		"列尾向下回绕到同列最上条目",
	)
	expect_same(
		policy.find_candidate(state, c, Vector2i.UP),
		f,
		"列首向上回绕到同列最下条目",
	)


## 网格策略不会选择不在同一行或同一列的条目。
func test_grid_ignores_diagonal_entries() -> void:
	var entries: Array[MenuEntryState] = [
		_make_entry(&"a", Vector2(0, 50)),
		_make_entry(&"b", Vector2(100, 100)),
		_make_entry(&"c", Vector2(0, 100)),
	]
	var state: MenuState = _make_state(entries)
	var policy: GridNavigationPolicy = GridNavigationPolicy.new()
	expect_null(
		policy.find_candidate(state, entries[0], Vector2i.RIGHT),
		"不同行且不同列不能向右移动",
	)
	expect_null(
		policy.find_candidate(state, entries[1], Vector2i.UP),
		"不同列且不同行不能向上移动",
	)
	expect_same(
		policy.find_candidate(state, entries[0], Vector2i.DOWN),
		entries[2],
		"同一列仍可向下移动",
	)


## 网格策略允许同一行或同一列存在容差内的坐标误差。
func test_grid_alignment_tolerance() -> void:
	var a: MenuEntryState = _make_entry(&"a", Vector2(0, 0))
	var b: MenuEntryState = _make_entry(&"b", Vector2(100, 0.5))
	var entries: Array[MenuEntryState] = [a, b]
	var state: MenuState = _make_state(entries)
	var policy: GridNavigationPolicy = GridNavigationPolicy.new()
	policy.wrap_navigation = false
	expect_eq(policy.alignment_tolerance, 1.0, "默认容差为一像素")
	expect_same(policy.find_candidate(state, a, Vector2i.RIGHT), b, "半像素误差在默认容差内")
	policy.alignment_tolerance = 0.25
	expect_null(
		policy.find_candidate(state, a, Vector2i.RIGHT),
		"缩小容差后不再视为同一行",
	)


## 网格策略跳过无效条目，并遵循禁用条目是否可聚焦的规则。
func test_grid_skips_unavailable_entries() -> void:
	var entries: Array[MenuEntryState] = _make_grid_entries()
	entries[1].is_enabled = false
	entries[4].is_visible = false
	var state: MenuState = _make_state(entries)
	var policy: GridNavigationPolicy = GridNavigationPolicy.new()
	var a: MenuEntryState = state.find_entry(&"a")
	var b: MenuEntryState = state.find_entry(&"b")
	var c: MenuEntryState = state.find_entry(&"c")
	var d: MenuEntryState = state.find_entry(&"d")
	var f: MenuEntryState = state.find_entry(&"f")
	expect_same(
		policy.find_candidate(state, a, Vector2i.RIGHT),
		c,
		"默认跳过禁用的 b 到 c",
	)
	expect_same(
		policy.find_candidate(state, f, Vector2i.LEFT),
		d,
		"向左越过隐藏的 e 到 d",
	)
	policy.can_focus_disabled = true
	expect_same(
		policy.find_candidate(state, a, Vector2i.RIGHT),
		b,
		"允许禁用焦点后最近候选为禁用的 b",
	)
	expect_same(
		policy.find_candidate(state, f, Vector2i.LEFT),
		d,
		"允许禁用焦点不会让隐藏的 e 重新可用",
	)


## 网格策略不修改状态，无效参数返回 null。
func test_grid_invalid_arguments_and_read_only() -> void:
	var entries: Array[MenuEntryState] = _make_grid_entries()
	var state: MenuState = _make_state(entries)
	var policy: GridNavigationPolicy = GridNavigationPolicy.new()
	expect_null(policy.find_candidate(null, entries[0], Vector2i.RIGHT), "空状态没有候选")
	expect_null(policy.find_candidate(state, null, Vector2i.RIGHT), "空起始条目没有候选")
	var outsider: MenuEntryState = _make_entry(&"b", Vector2(100, 50))
	expect_null(policy.find_candidate(state, outsider, Vector2i.RIGHT), "同标识的新对象不属于状态")
	expect_null(policy.find_candidate(state, entries[0], Vector2i.ZERO), "零方向没有候选")
	expect_null(policy.find_candidate(state, entries[0], Vector2i(1, 1)), "对角方向没有候选")
	expect_eq(state.focus_id, &"a", "查询候选不会改变当前焦点")
	expect_same(state.entries[5], entries[5], "条目对象与顺序保持不变")


## 自由空间策略选择指定方向锥形范围内评分最低的条目。
func test_spatial_selects_best_candidate() -> void:
	var entries: Array[MenuEntryState] = _make_spatial_entries()
	var state: MenuState = _make_state(entries)
	var policy: SpatialNavigationPolicy = SpatialNavigationPolicy.new()
	var center: MenuEntryState = state.find_entry(&"center")
	expect_same(
		policy.find_candidate(state, center, Vector2i.RIGHT),
		state.find_entry(&"right"),
		"向右优先正右方最近条目",
	)
	expect_same(
		policy.find_candidate(state, center, Vector2i.DOWN),
		state.find_entry(&"down"),
		"向下优先正下方最近条目",
	)
	expect_same(
		policy.find_candidate(state, center, Vector2i.LEFT),
		state.find_entry(&"left"),
		"向左选择左侧条目",
	)
	expect_null(
		policy.find_candidate(state, center, Vector2i.UP),
		"上方没有候选时返回 null",
	)


## 自由空间策略的横向偏移权重会改变评分结果。
func test_spatial_cross_penalty_changes_score() -> void:
	var entries: Array[MenuEntryState] = [
		_make_entry(&"center", Vector2(0, 0)),
		_make_entry(&"straight", Vector2(10, 0)),
		_make_entry(&"diagonal", Vector2(6, 4)),
	]
	var state: MenuState = _make_state(entries)
	var policy: SpatialNavigationPolicy = SpatialNavigationPolicy.new()
	expect_same(
		policy.find_candidate(state, entries[0], Vector2i.RIGHT),
		entries[1],
		"默认权重下正向更近的 straight 得分更低",
	)
	policy.cross_penalty = 0.5
	expect_same(
		policy.find_candidate(state, entries[0], Vector2i.RIGHT),
		entries[2],
		"降低横向惩罚后略微斜向的 diagonal 得分更低",
	)


## 自由空间策略按锥形斜率限制可选择的偏斜角度。
func test_spatial_cone_slope() -> void:
	var entries: Array[MenuEntryState] = [
		_make_entry(&"center", Vector2(0, 0)),
		_make_entry(&"off_axis", Vector2(2, 10)),
	]
	var state: MenuState = _make_state(entries)
	var policy: SpatialNavigationPolicy = SpatialNavigationPolicy.new()
	expect_null(
		policy.find_candidate(state, entries[0], Vector2i.RIGHT),
		"默认 45 度锥形范围不包含近乎竖直偏移的条目",
	)
	policy.cone_slope = 5.0
	expect_same(
		policy.find_candidate(state, entries[0], Vector2i.RIGHT),
		entries[1],
		"增大锥形斜率后接受该斜向条目",
	)


## 自由空间策略跳过隐藏条目，并按策略处理禁用条目。
func test_spatial_skips_unavailable_entries() -> void:
	var entries: Array[MenuEntryState] = [
		_make_entry(&"center", Vector2(0, 0)),
		_make_entry(&"disabled_right", Vector2(10, 0)),
		_make_entry(&"hidden_down", Vector2(0, 5)),
		_make_entry(&"far_right", Vector2(20, 0)),
		_make_entry(&"far_down", Vector2(0, 20)),
	]
	entries[1].is_enabled = false
	entries[2].is_visible = false
	var state: MenuState = _make_state(entries)
	var policy: SpatialNavigationPolicy = SpatialNavigationPolicy.new()
	var center: MenuEntryState = state.find_entry(&"center")
	expect_same(
		policy.find_candidate(state, center, Vector2i.RIGHT),
		state.find_entry(&"far_right"),
		"默认跳过近处禁用条目到 far_right",
	)
	expect_same(
		policy.find_candidate(state, center, Vector2i.DOWN),
		state.find_entry(&"far_down"),
		"隐藏条目始终被跳过",
	)
	policy.can_focus_disabled = true
	expect_same(
		policy.find_candidate(state, center, Vector2i.RIGHT),
		state.find_entry(&"disabled_right"),
		"允许禁用焦点后选择近处 disabled_right",
	)
	expect_same(
		policy.find_candidate(state, center, Vector2i.DOWN),
		state.find_entry(&"far_down"),
		"允许禁用焦点不会选中隐藏条目",
	)


## 自由空间策略评分相同时按条目列表顺序取先出现的条目。
func test_spatial_tie_uses_entry_order() -> void:
	var first: MenuEntryState = _make_entry(&"first", Vector2(10, -5))
	var second: MenuEntryState = _make_entry(&"second", Vector2(10, 5))
	var center: MenuEntryState = _make_entry(&"center")
	var forward_entries: Array[MenuEntryState] = [center, first, second]
	var forward_state: MenuState = _make_state(forward_entries)
	var forward_policy: SpatialNavigationPolicy = SpatialNavigationPolicy.new()
	expect_same(
		forward_policy.find_candidate(forward_state, center, Vector2i.RIGHT),
		first,
		"同分时取列表中先出现的 first",
	)
	var reverse_entries: Array[MenuEntryState] = [center, second, first]
	var reverse_state: MenuState = _make_state(reverse_entries)
	var reverse_policy: SpatialNavigationPolicy = SpatialNavigationPolicy.new()
	expect_same(
		reverse_policy.find_candidate(reverse_state, center, Vector2i.RIGHT),
		second,
		"交换顺序后取列表中先出现的 second",
	)


## 自由空间策略不修改状态，无效参数返回 null。
func test_spatial_invalid_arguments_and_read_only() -> void:
	var entries: Array[MenuEntryState] = _make_spatial_entries()
	var state: MenuState = _make_state(entries)
	var policy: SpatialNavigationPolicy = SpatialNavigationPolicy.new()
	expect_null(policy.find_candidate(null, entries[0], Vector2i.RIGHT), "空状态没有候选")
	expect_null(policy.find_candidate(state, null, Vector2i.RIGHT), "空起始条目没有候选")
	var outsider: MenuEntryState = _make_entry(&"right", Vector2(10, 0))
	expect_null(policy.find_candidate(state, outsider, Vector2i.RIGHT), "同标识的新对象不属于状态")
	expect_null(policy.find_candidate(state, entries[0], Vector2i.ZERO), "零方向没有候选")
	expect_null(policy.find_candidate(state, entries[0], Vector2i(2, 0)), "非单位方向没有候选")
	expect_eq(state.focus_id, &"center", "查询候选不会改变当前焦点")
	expect_eq(state.entries.size(), 6, "条目数量保持不变")


## 创建无位置数据的默认条目。
func _make_entry(p_id: StringName, p_position: Vector2 = Vector2.ZERO) -> MenuEntryState:
	var entry: MenuEntryState = MenuEntryState.new(p_id)
	entry.position = p_position
	return entry


## 使用指定条目创建测试状态。
func _make_state(p_entries: Array[MenuEntryState]) -> MenuState:
	return MenuState.new(&"test", p_entries)


## 创建按 a 至 f 排列的两行三列网格条目。
func _make_grid_entries() -> Array[MenuEntryState]:
	return [
		_make_entry(&"a", Vector2(0, 0)),
		_make_entry(&"b", Vector2(100, 0)),
		_make_entry(&"c", Vector2(200, 0)),
		_make_entry(&"d", Vector2(0, 50)),
		_make_entry(&"e", Vector2(100, 50)),
		_make_entry(&"f", Vector2(200, 50)),
	]


## 创建用于空间策略的六向条目集合。
func _make_spatial_entries() -> Array[MenuEntryState]:
	return [
		_make_entry(&"center", Vector2(0, 0)),
		_make_entry(&"right", Vector2(10, 0)),
		_make_entry(&"far_right", Vector2(30, 3)),
		_make_entry(&"diagonal", Vector2(8, 8)),
		_make_entry(&"down", Vector2(0, 10)),
		_make_entry(&"left", Vector2(-10, 0)),
	]
