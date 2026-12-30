extends MenuTestCase


##
## 分页与滚动导航策略的规则测试。[br]
## 覆盖线性和二维布局、边界、页内跳过、隐藏条目、动态尺寸及原矩形失效后的回退顺序。
##


## 生成指定数量、连续命名的条目状态。[br]
## [param p_count] 是条目数量。返回按 e0、e1 顺序声明的新数组，不设置几何。
func _entries(p_count: int) -> Array[MenuEntryState]:
	var result: Array[MenuEntryState] = []
	for index: int in range(p_count):
		result.append(MenuEntryState.new(StringName("e%d" % index)))
	return result


## 把给定条目放入新状态并聚焦首项。[br]
## [param p_entries] 是新状态的全部条目，[param p_focus_id] 是初始焦点标识。
## 返回新状态，不创建会话。调用方保证焦点条目存在且可聚焦。
func _state(p_entries: Array[MenuEntryState], p_focus_id: StringName = &"e0") -> MenuState:
	var state: MenuState = MenuState.new(&"window_test", p_entries)
	expect_true(state.set_focus(p_focus_id, true), "测试初始焦点应可设置")
	return state


## 按先行后列设置等大小矩形。[br]
## [param p_entries] 与 [param p_columns] 分别是条目和列数。每个矩形宽 80、高 40，间隔 10。
## 不改条目声明顺序，不改变状态或策略。
func _place_grid(p_entries: Array[MenuEntryState], p_columns: int) -> void:
	for index: int in range(p_entries.size()):
		var row: int = floori(float(index) / float(p_columns))
		var col: int = index % p_columns
		p_entries[index].view_rect = Rect2(col * 90.0, row * 50.0, 80.0, 40.0)


## 返回策略在指定起点和方向的候选标识。[br]
## [param p_policy] 是待查询策略，[param p_state] 是状态，[param p_from_id] 是起点，
## [param p_direction] 是单位方向。无候选时返回空标识。
func _candidate(
	p_policy: NavigationPolicy,
	p_state: MenuState,
	p_from_id: StringName,
	p_direction: Vector2i,
) -> StringName:
	var from_entry: MenuEntryState = p_state.find_entry(p_from_id)
	var candidate: MenuEntryState = p_policy.find_candidate(p_state, from_entry, p_direction)
	return candidate.id if candidate != null else &""


## 断言策略从给定起点和方向返回指定候选。[br]
## [param p_message] 是失败时的场景说明。其余参数传给 [method _candidate] 并比较标识。
func _expect_candidate(
	p_policy: NavigationPolicy,
	p_state: MenuState,
	p_from_id: StringName,
	p_direction: Vector2i,
	p_expected: StringName,
	p_message: String,
) -> void:
	expect_eq(
		_candidate(p_policy, p_state, p_from_id, p_direction),
		p_expected,
		p_message,
	)


## 返回窗口策略当前展示的标识。[br]
## [param p_policy] 是策略，[param p_state] 是状态。返回新数组，便于直接比较顺序。
func _shown(p_policy: WindowNavigationPolicy, p_state: MenuState) -> Array[StringName]:
	return p_policy.get_presented_entry_ids(p_state)


## 纵向分页：页内逐项移动，页尾向下到下一页第一项，页首向上到上一页最后一项。[br]
## 使用 9 项、每页 3 项，首尾越界均无候选。
func test_paged_vertical_boundaries() -> void:
	var entries: Array[MenuEntryState] = _entries(9)
	_place_grid(entries, 1)
	var state: MenuState = _state(entries, &"e4")
	var policy: PagedNavigationPolicy = PagedNavigationPolicy.new()
	policy.page_size = 3
	expect_eq(_shown(policy, state), [&"e3", &"e4", &"e5"], "中间页显示其连续三项")
	expect_eq(policy.get_page_count(state), 3, "九项每页三项共三页")
	expect_eq(policy.get_page_index(state), 1, "e4 位于第二页")
	expect_eq(policy.get_window_start(state), 3, "中间页从索引三开始")
	_expect_candidate(policy, state, &"e3", Vector2i.UP, &"e2", "页首向上到上一页末尾")
	_expect_candidate(policy, state, &"e5", Vector2i.DOWN, &"e6", "页尾向下到下一页开头")
	_expect_candidate(policy, state, &"e4", Vector2i.UP, &"e3", "页内向上逐项移动")
	_expect_candidate(policy, state, &"e4", Vector2i.DOWN, &"e5", "页内向下逐项移动")
	expect_eq(_candidate(policy, state, &"e4", Vector2i.RIGHT), &"", "单列不响应向右")
	expect_eq(_candidate(policy, state, &"e4", Vector2i.LEFT), &"", "单列不响应向左")
	expect_eq(_candidate(policy, state, &"e0", Vector2i.UP), &"", "首页首项不回绕")
	expect_eq(_candidate(policy, state, &"e8", Vector2i.DOWN), &"", "末页末项不回绕")
	_expect_candidate(policy, state, &"e2", Vector2i.DOWN, &"e3", "非焦点页尾仍可查询下一页")
	_expect_candidate(policy, state, &"e6", Vector2i.UP, &"e5", "末页页首可返回上一页尾部")


## 横向分页：左右对应前进和后退，上下不响应，尾页不足一页仍正常显示。[br]
## 使用 5 项、每页 2 项，检查页映射、翻页边界和页内左右邻居。
func test_paged_horizontal_boundaries() -> void:
	var entries: Array[MenuEntryState] = _entries(5)
	_place_grid(entries, 5)
	var state: MenuState = _state(entries, &"e1")
	var policy: PagedNavigationPolicy = PagedNavigationPolicy.new()
	policy.page_size = 2
	expect_eq(_shown(policy, state), [&"e0", &"e1"], "横向首屏只显示两项")
	_expect_candidate(policy, state, &"e0", Vector2i.RIGHT, &"e1", "页内向右")
	_expect_candidate(policy, state, &"e1", Vector2i.RIGHT, &"e2", "页尾向右到下一页开头")
	_expect_candidate(policy, state, &"e2", Vector2i.LEFT, &"e1", "页首向左到上一页末尾")
	_expect_candidate(policy, state, &"e1", Vector2i.LEFT, &"e0", "页内向左")
	expect_eq(_candidate(policy, state, &"e0", Vector2i.LEFT), &"", "首页首项向左不回绕")
	expect_eq(_candidate(policy, state, &"e4", Vector2i.RIGHT), &"", "尾页末项向右不回绕")
	expect_eq(_candidate(policy, state, &"e1", Vector2i.DOWN), &"", "单行不响应向下")
	expect_eq(_candidate(policy, state, &"e1", Vector2i.UP), &"", "单行不响应向上")
	expect_true(state.set_focus(&"e4", true), "可以把焦点移到尾页")
	expect_eq(_shown(policy, state), [&"e4"], "五项按两项分组的尾页只剩一项")
	expect_eq(policy.get_page_count(state), 3, "五项每页两项共三页")
	expect_eq(policy.get_window_start(state), 4, "尾页从索引四开始")
	_expect_candidate(policy, state, &"e4", Vector2i.LEFT, &"e3", "不足一页的尾页可向左回前页末项")


## 三列网格分页：每页六项按两行重排，并在四方向页界翻转。[br]
## 使用十四项、三列、每页六项，检查完整页和末页两项。
func test_paged_grid_reflows_and_flips_on_all_axes() -> void:
	var entries: Array[MenuEntryState] = _entries(14)
	_place_grid(entries, 3)
	var state: MenuState = _state(entries, &"e4")
	var policy: PagedNavigationPolicy = PagedNavigationPolicy.new()
	policy.page_size = 6
	expect_eq(policy.get_page_count(state), 3, "十四项每页六项共三页")
	expect_eq(policy.get_window_start(state), 0, "e4 位于第一页")
	expect_eq(_shown(policy, state), [&"e0", &"e1", &"e2", &"e3", &"e4", &"e5"], "页内保持行优先")
	_expect_candidate(policy, state, &"e0", Vector2i.RIGHT, &"e1", "重排第一行向右")
	_expect_candidate(policy, state, &"e1", Vector2i.DOWN, &"e4", "重排后同列向下")
	_expect_candidate(policy, state, &"e4", Vector2i.UP, &"e1", "重排后同列向上")
	_expect_candidate(policy, state, &"e4", Vector2i.LEFT, &"e3", "重排第二行向左")
	_expect_candidate(policy, state, &"e5", Vector2i.RIGHT, &"e6", "页尾向右到下一页首项")
	_expect_candidate(policy, state, &"e5", Vector2i.DOWN, &"e6", "页尾向下也到下一页首项")
	_expect_candidate(policy, state, &"e6", Vector2i.LEFT, &"e5", "下一页首项向左回前页末项")
	_expect_candidate(policy, state, &"e6", Vector2i.UP, &"e5", "下一页首项向上回前页末项")
	_expect_candidate(policy, state, &"e6", Vector2i.RIGHT, &"e7", "下一页首行向右")
	_expect_candidate(policy, state, &"e7", Vector2i.DOWN, &"e10", "下一页第二列向下跨行")
	_expect_candidate(policy, state, &"e11", Vector2i.DOWN, &"e12", "第二页末尾向下到末页")
	expect_eq(_candidate(policy, state, &"e7", Vector2i.UP), &"", "非首项向上没有页内邻居且不翻页")
	expect_eq(_candidate(policy, state, &"e2", Vector2i.RIGHT), &"", "首行末列不会穿过重排行")
	expect_true(state.set_focus(&"e12", true), "可以聚焦末页首项")
	expect_eq(_shown(policy, state), [&"e12", &"e13"], "末页只显示剩余两项")
	_expect_candidate(policy, state, &"e12", Vector2i.RIGHT, &"e13", "末页同行向右")
	_expect_candidate(policy, state, &"e13", Vector2i.LEFT, &"e12", "末页同行向左")
	expect_eq(_candidate(policy, state, &"e13", Vector2i.RIGHT), &"", "末页末项向右无反应")
	expect_eq(_candidate(policy, state, &"e13", Vector2i.DOWN), &"", "末页末项向下无反应")
	_expect_candidate(policy, state, &"e12", Vector2i.LEFT, &"e11", "末页首项向左返回前一页")


## 隐藏条目既不占索引也不显示，声明顺序与几何顺序不一致时以实际矩形为准。[br]
## 把六项声明为几何顺序的任意排列，再隐藏其中一项，检查页清单和移动。
func test_paged_uses_geometry_and_excludes_hidden_entries() -> void:
	var entries: Array[MenuEntryState] = _entries(6)
	_place_grid(entries, 3)
	var declared: Array[MenuEntryState] = [
		entries[4], entries[0], entries[5], entries[2], entries[1], entries[3],
	]
	declared[1].is_visible = false
	var state: MenuState = _state(declared, &"e1")
	var policy: PagedNavigationPolicy = PagedNavigationPolicy.new()
	policy.page_size = 2
	var ordered: Array[MenuEntryState] = policy.get_ordered_entries(state)
	var ordered_ids: Array[StringName] = []
	for entry: MenuEntryState in ordered:
		ordered_ids.append(entry.id)
	expect_eq(ordered_ids, [&"e1", &"e2", &"e3", &"e4", &"e5"], "按矩形行优先且不包含隐藏 e0")
	expect_true(policy.is_layout_ready(state), "有效矩形可直接建立布局")
	expect_eq(_shown(policy, state), [&"e1", &"e2"], "首个可见项开始第一页")
	_expect_candidate(policy, state, &"e1", Vector2i.RIGHT, &"e2", "几何重排后第一页向右")
	_expect_candidate(policy, state, &"e2", Vector2i.RIGHT, &"e3", "隐藏项不占第二页位置")
	expect_eq(policy.get_page_count(state), 3, "五个可见项每页两项共三页")


## 不可聚焦条目占位但被跳过，禁用条目是否可停留由策略开关决定。[br]
## 使用纵向五项、每页三项，分别检查页内跳过、页间跳过及禁用开关。
func test_paged_skips_unfocusable_and_honors_disabled_focus() -> void:
	var entries: Array[MenuEntryState] = _entries(5)
	_place_grid(entries, 1)
	entries[1].is_enabled = false
	var state: MenuState = _state(entries, &"e0")
	var policy: PagedNavigationPolicy = PagedNavigationPolicy.new()
	policy.page_size = 3
	expect_eq(_shown(policy, state), [&"e0", &"e1", &"e2"], "禁用条目仍然占页内位置")
	_expect_candidate(policy, state, &"e0", Vector2i.DOWN, &"e2", "默认跳过禁用的 e1 到页内 e2")
	expect_false(state.set_focus(&"e1", policy.can_focus_disabled), "默认不能把焦点设为禁用项")
	policy.can_focus_disabled = true
	_expect_candidate(policy, state, &"e0", Vector2i.DOWN, &"e1", "允许禁用焦点后可停在禁用项")
	_expect_candidate(policy, state, &"e1", Vector2i.DOWN, &"e2", "从禁用项继续向下到可聚焦项")
	entries[2].can_focus = false
	expect_true(state.set_focus(&"e1", true), "禁用焦点开启时可聚焦 e1")
	_expect_candidate(policy, state, &"e1", Vector2i.DOWN, &"e3", "页尾只剩不可聚焦项时仍可进入下一页")
	_expect_candidate(policy, state, &"e1", Vector2i.UP, &"e0", "页内向上优先于向前翻页")
	entries[2].can_focus = true
	entries[1].is_enabled = true
	_expect_candidate(policy, state, &"e1", Vector2i.DOWN, &"e2", "恢复可用后继续访问页内邻居")


## 每页数量为零或负数时等效于一，给定块之外保留空页逻辑不改变状态。[br]
## 用三项检查 page_size=0、负数及动态改大，页数、展示和可移动性及时更新。
func test_paged_page_size_normalization_and_dynamic_change() -> void:
	var entries: Array[MenuEntryState] = _entries(3)
	_place_grid(entries, 1)
	var state: MenuState = _state(entries, &"e0")
	var policy: PagedNavigationPolicy = PagedNavigationPolicy.new()
	policy.page_size = 0
	expect_eq(policy.get_page_count(state), 3, "每页零项按一项计算")
	expect_eq(_shown(policy, state), [&"e0"], "每页一项只显示焦点项")
	_expect_candidate(policy, state, &"e0", Vector2i.DOWN, &"e1", "每页一项逐项翻页")
	policy.page_size = -8
	expect_eq(policy.get_page_count(state), 3, "负数按一项计算")
	expect_true(state.set_focus(&"e2", true), "聚焦最后一项")
	_expect_candidate(policy, state, &"e2", Vector2i.UP, &"e1", "单页模式向上回到前页")
	policy.page_size = 5
	expect_eq(policy.get_page_count(state), 1, "每页数量超过条目数只有一页")
	expect_eq(_shown(policy, state), [&"e0", &"e1", &"e2"], "扩大每页数量后显示全部")
	expect_eq(_candidate(policy, state, &"e0", Vector2i.UP), &"", "单页首项向上无反应")
	expect_eq(_candidate(policy, state, &"e2", Vector2i.DOWN), &"", "单页末项向下无反应")


## 滚动窗口在奇数窗口尺寸下以 ceil(N/2) 项为中心，首尾逐步解除固定。[br]
## 使用九项、每页五项，检查索引零、一、二、三、四、五、八的窗口起点。
func test_scrolling_odd_window_centering_and_unpinning() -> void:
	var entries: Array[MenuEntryState] = _entries(9)
	_place_grid(entries, 1)
	var state: MenuState = _state(entries, &"e0")
	var policy: ScrollingNavigationPolicy = ScrollingNavigationPolicy.new()
	policy.page_size = 5
	var expected_starts: Dictionary[int, int] = {0: 0, 1: 0, 2: 0, 3: 1, 4: 2, 5: 3, 8: 4}
	for index: int in expected_starts.keys():
		expect_true(state.set_focus(StringName("e%d" % index), true), "聚焦第 %d 项" % index)
		expect_eq(policy.get_window_start(state), expected_starts[index], "第 %d 项滚动起点" % index)
	expect_true(state.set_focus(&"e4", true), "回到窗口中心")
	expect_eq(_shown(policy, state), [&"e2", &"e3", &"e4", &"e5", &"e6"], "中心项始终位于第三显示位")
	_expect_candidate(policy, state, &"e3", Vector2i.DOWN, &"e4", "首屏内向下到中心项")
	_expect_candidate(policy, state, &"e4", Vector2i.DOWN, &"e5", "中心项向下")
	expect_true(state.set_focus(&"e0", true), "聚焦首项")
	expect_eq(_shown(policy, state), [&"e0", &"e1", &"e2", &"e3", &"e4"], "顶部窗口贴住首项")
	expect_eq(_candidate(policy, state, &"e0", Vector2i.UP), &"", "首项向上无反应")
	_expect_candidate(policy, state, &"e1", Vector2i.UP, &"e0", "第二项向上到首项")
	expect_true(state.set_focus(&"e8", true), "聚焦末项")
	expect_eq(_shown(policy, state), [&"e4", &"e5", &"e6", &"e7", &"e8"], "底部窗口贴住末项")
	expect_eq(_candidate(policy, state, &"e8", Vector2i.DOWN), &"", "末项向下无反应")
	_expect_candidate(policy, state, &"e7", Vector2i.DOWN, &"e8", "倒数第二项向下到末项")
	expect_eq(_candidate(policy, state, &"e0", Vector2i.RIGHT), &"", "单列不响应向右")
	expect_eq(_candidate(policy, state, &"e4", Vector2i.LEFT), &"", "单列不响应向左")


## 偶数窗口也使用向上取整的中间位置，尺寸一和超过条目数仍稳定。[br]
## 检查四项每页四项时中间为第二显示位、每页一项时只显示焦点及全量不足一屏。
func test_scrolling_even_single_and_oversized_windows() -> void:
	var entries: Array[MenuEntryState] = _entries(8)
	_place_grid(entries, 1)
	var state: MenuState = _state(entries, &"e3")
	var policy: ScrollingNavigationPolicy = ScrollingNavigationPolicy.new()
	policy.page_size = 4
	expect_eq(policy.get_window_start(state), 2, "四项窗口的中间为第二个显示位")
	expect_eq(_shown(policy, state), [&"e2", &"e3", &"e4", &"e5"], "偶数窗口显示焦点居中")
	policy.page_size = 1
	expect_eq(policy.get_window_start(state), 3, "单项窗口从焦点开始")
	expect_eq(_shown(policy, state), [&"e3"], "单项窗口只显示焦点")
	_expect_candidate(policy, state, &"e3", Vector2i.DOWN, &"e4", "单项窗口仍能向下移动")
	policy.page_size = 20
	expect_eq(policy.get_window_start(state), 0, "超过条目数时窗口从零开始")
	expect_eq(_shown(policy, state).size(), 8, "超过条目数时显示全部八项")
	expect_eq(_candidate(policy, state, &"e7", Vector2i.DOWN), &"", "整屏末项向下无反应")
	policy.page_size = 0
	expect_eq(policy.get_window_start(state), 3, "零按一项处理")
	expect_eq(_shown(policy, state), [&"e3"], "零按一项处理后只显示焦点项")


## 滚动网格沿完整原始几何跨行跨列移动，窗口只取连续五行，不把重排版当边界。[br]
## 使用四行三列十二项、每页五项，检查水平与垂直邻居及首尾窗口。
func test_scrolling_grid_geometry_and_windows() -> void:
	var entries: Array[MenuEntryState] = _entries(12)
	_place_grid(entries, 3)
	var state: MenuState = _state(entries, &"e4")
	var policy: ScrollingNavigationPolicy = ScrollingNavigationPolicy.new()
	policy.page_size = 5
	expect_eq(_shown(policy, state), [&"e2", &"e3", &"e4", &"e5", &"e6"], "二维网格也按连续五项窗口")
	_expect_candidate(policy, state, &"e4", Vector2i.RIGHT, &"e5", "沿原始行向右")
	_expect_candidate(policy, state, &"e4", Vector2i.LEFT, &"e3", "沿原始行向左")
	_expect_candidate(policy, state, &"e4", Vector2i.DOWN, &"e7", "沿原始列向下，即使 e7 当前未显示")
	_expect_candidate(policy, state, &"e4", Vector2i.UP, &"e1", "沿原始列向上，即使 e1 当前已滚出")
	expect_eq(_candidate(policy, state, &"e2", Vector2i.RIGHT), &"", "原始首行最右没有向右候选")
	expect_eq(_candidate(policy, state, &"e0", Vector2i.LEFT), &"", "原始首行最左没有向左候选")
	expect_eq(_candidate(policy, state, &"e0", Vector2i.UP), &"", "首行向上没有候选")
	expect_eq(_candidate(policy, state, &"e11", Vector2i.DOWN), &"", "末行向下没有候选")
	expect_eq(_candidate(policy, state, &"e11", Vector2i.RIGHT), &"", "末行最右没有候选")
	expect_true(state.set_focus(&"e7", true), "移动到下一行")
	expect_eq(_shown(policy, state), [&"e5", &"e6", &"e7", &"e8", &"e9"], "焦点保持连续窗口的第三项")
	expect_true(state.set_focus(&"e11", true), "移动到末项")
	expect_eq(_shown(policy, state), [&"e7", &"e8", &"e9", &"e10", &"e11"], "到达末尾后窗口贴底")
	expect_true(state.set_focus(&"e0", true), "回到首项")
	expect_eq(_shown(policy, state), [&"e0", &"e1", &"e2", &"e3", &"e4"], "到达开头后窗口贴顶")


## 横向滚动按真实行列响应左右、忽略上下，并且不为窗口重排而改变原始方向关系。[br]
## 使用一行六项、每页三项，检查滚动起点和方向。
func test_scrolling_horizontal_layout() -> void:
	var entries: Array[MenuEntryState] = _entries(6)
	_place_grid(entries, 6)
	var state: MenuState = _state(entries, &"e2")
	var policy: ScrollingNavigationPolicy = ScrollingNavigationPolicy.new()
	policy.page_size = 3
	expect_eq(policy.get_window_start(state), 1, "横向焦点居中时从一位置开始")
	expect_eq(_shown(policy, state), [&"e1", &"e2", &"e3"], "横向连续三项")
	_expect_candidate(policy, state, &"e2", Vector2i.RIGHT, &"e3", "横向向右")
	_expect_candidate(policy, state, &"e2", Vector2i.LEFT, &"e1", "横向向左")
	expect_eq(_candidate(policy, state, &"e2", Vector2i.DOWN), &"", "单行不响应向下")
	expect_eq(_candidate(policy, state, &"e2", Vector2i.UP), &"", "单行不响应向上")
	expect_eq(_candidate(policy, state, &"e0", Vector2i.LEFT), &"", "横向首项向左无候选")
	expect_eq(_candidate(policy, state, &"e5", Vector2i.RIGHT), &"", "横向末项向右无候选")


## 滚动在几何候选上跳过不可聚焦条目，禁用项由开关决定是否可停留。[br]
## 使用三行三列九项，把第二行中列禁用，检查上下自动寻找同列下一行及开关效果。
func test_scrolling_skips_unavailable_and_honors_disabled_focus() -> void:
	var entries: Array[MenuEntryState] = _entries(9)
	_place_grid(entries, 3)
	entries[4].is_enabled = false
	var state: MenuState = _state(entries, &"e1")
	var policy: ScrollingNavigationPolicy = ScrollingNavigationPolicy.new()
	policy.page_size = 5
	_expect_candidate(policy, state, &"e1", Vector2i.DOWN, &"e7", "跳过禁用的 e4 到同列可聚焦的 e7")
	entries[7].is_visible = false
	expect_eq(_candidate(policy, state, &"e1", Vector2i.DOWN), &"", "再隐藏 e7 后同列没有可聚焦项")
	expect_eq(_shown(policy, state), [&"e0", &"e1", &"e2", &"e3", &"e4"], "隐藏 e7 后禁用 e4 仍占窗口位置")
	policy.can_focus_disabled = true
	_expect_candidate(policy, state, &"e1", Vector2i.DOWN, &"e4", "允许禁用焦点后禁用项可作候选")


## 原矩形失效时滚动退回声明单列。重新测量并保存后恢复真实二维几何。[br]
## 以三个未布局条目验证上下移动、水平无效，再设置矩形并用缓存重记接口刷新。
func test_scrolling_fallback_and_layout_cache_refresh() -> void:
	var entries: Array[MenuEntryState] = _entries(3)
	var state: MenuState = _state(entries, &"e1")
	var policy: ScrollingNavigationPolicy = ScrollingNavigationPolicy.new()
	policy.page_size = 2
	expect_false(policy.is_layout_ready(state), "零矩形不计为已准备布局")
	expect_eq(_shown(policy, state), [&"e1", &"e2"], "两项窗口的中间为第一显示位")
	_expect_candidate(policy, state, &"e1", Vector2i.DOWN, &"e2", "未布局时按声明顺序向下")
	expect_eq(_candidate(policy, state, &"e1", Vector2i.RIGHT), &"", "未布局时仅支持上下")
	_place_grid(entries, 3)
	expect_false(policy.is_layout_ready(state), "已有旧缓存不随条目矩形自动重建")
	policy.remember_layout(state)
	expect_true(policy.is_layout_ready(state), "显式重新测量后缓存已准备")
	expect_eq(policy.get_window_start(state), 1, "焦点仍是索引一且两项窗口从该位置开始")
	expect_eq(_candidate(policy, state, &"e1", Vector2i.RIGHT), &"e2", "重新测量后按真实行向右")
	expect_eq(_candidate(policy, state, &"e1", Vector2i.DOWN), &"", "单行重新测量后不响应向下")
	expect_eq(policy.get_ordered_entries(state).size(), 3, "完整序列包含所有可见条目")
	for entry: MenuEntryState in entries:
		entry.view_rect = Rect2()
	policy.invalidate_layout_cache(state)
	expect_false(policy.is_layout_ready(state), "失效并清空矩形后重新测量为未准备")
	policy.remember_layout(state)
	expect_true(policy.is_layout_ready(state), "重新测量可再次建立缓存")
	entries[2].is_visible = false
	expect_eq(_shown(policy, state), [&"e0", &"e1"], "隐藏后窗口不再包含被隐藏条目")
	expect_eq(policy.get_ordered_entries(state).size(), 2, "隐藏使完整序列重新计算")
	policy.invalidate_layout_cache()
	expect_false(policy.is_layout_ready(state), "无参失效清除所有状态缓存")
