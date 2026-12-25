@tool
@icon("res://addons/menu_box/icons/navigation_policy.svg")
class_name PagedNavigationPolicy
extends WindowNavigationPolicy


##
## 按键翻页的菜单导航策略。
##
## 可见条目按真实布局建立行优先序列，再按 [member WindowNavigationPolicy.page_size]
## 等分成页。每次只显示焦点所在页，页内条目从左上重新排列，保留原布局的列数。[br]
## 在页内沿实际行列移动。在页首或页尾继续向对应方向移动时翻到相邻页，并聚焦新页的
## 最后一个或第一个可聚焦条目。没有相邻页时不移动，不回绕。[br]
## 禁用或不可聚焦条目仍占据网格位置，但移动时跳过它们。禁用条目能否停留由
## [member NavigationPolicy.can_focus_disabled] 决定。翻页只改变展示窗口，不修改状态值。
##


## 返回焦点所在页的 [member MenuEntryState.id] 列表，网页顺序就是重排后的显示顺序。[br]
## [param p_state] 为空或没有可见条目时返回空数组。焦点缺失、隐藏或不属于当前序列时
## 使用第一页。本方法只读状态和布局缓存，不修改焦点。
func get_presented_entry_ids(p_state: MenuState) -> Array[StringName]:
	var ids: Array[StringName] = []
	var ordered: Array[MenuEntryState] = get_ordered_entries(p_state)
	if ordered.is_empty():
		return ids
	var start: int = get_window_start(p_state)
	var count: int = _normalized_page_size()
	for index: int in range(start, mini(start + count, ordered.size())):
		ids.append(ordered[index].id)
	return ids


## 焦点所在页的起始全局索引，从 0 开始。[br]
## [param p_state] 为空或没有可见条目时返回 -1。焦点不在可见序列中时返回 0。
## 此方法不移动控件，也不产生信号。
func get_window_start(p_state: MenuState) -> int:
	var ordered: Array[MenuEntryState] = get_ordered_entries(p_state)
	if ordered.is_empty():
		return -1
	var index: int = _focused_index(p_state, ordered)
	if index < 0:
		return 0
	return floori(float(index) / float(_normalized_page_size())) * _normalized_page_size()


## 可见条目一共分成的页数。[br]
## [param p_state] 为空或没有可见条目时返回 0。每页数量小于 1 时按 1 计算。
func get_page_count(p_state: MenuState) -> int:
	var count: int = get_ordered_entries(p_state).size()
	if count == 0:
		return 0
	var size: int = _normalized_page_size()
	return ceili(float(count) / float(size))


## 当前焦点所在页的索引，从 0 开始。[br]
## [param p_state] 为空或没有可见条目时返回 -1。焦点缺失或隐藏时返回 0。
func get_page_index(p_state: MenuState) -> int:
	if get_window_start(p_state) < 0:
		return -1
	return floori(float(get_window_start(p_state)) / float(_normalized_page_size()))


## 在页内按真实重排后的行列寻找邻居，到页首或页尾再向可前进的方向翻页。[br]
## [param p_state] 是当前状态，[param p_from_entry] 是移动起点，
## [param p_direction] 必须是 [method NavigationPolicy.is_valid_direction] 接受的单位方向。[br]
## 横向移动要求原始布局至少有两列，纵向移动要求至少有两行。不匹配的方向直接返回 null。
## 页内先找同行或同列的可聚焦邻居，跳过不可聚焦条目。没有页内邻居且位于页的起始或末尾
## （忽略末尾不可聚焦条目）时，正向翻到下一页的第一个可聚焦条目，反向翻到上一页的最后一个。[br]
## 本方法只读取状态、布局缓存与可聚焦规则，返回候选 [MenuEntryState] 或 null，不移动焦点。
func find_candidate(
	p_state: MenuState,
	p_from_entry: MenuEntryState,
	p_direction: Vector2i,
) -> MenuEntryState:
	if not is_valid_move(p_state, p_from_entry, p_direction):
		return null
	var ordered: Array[MenuEntryState] = get_ordered_entries(p_state)
	var index: int = ordered.find(p_from_entry)
	if index < 0:
		return null
	var record: Dictionary = _ensure_layout(p_state)
	var cols: int = maxi(1, int(record["cols"]))
	var rows: int = maxi(1, int(record["rows"]))
	if p_direction.x != 0 and cols <= 1:
		return null
	if p_direction.y != 0 and rows <= 1:
		return null
	var size: int = _normalized_page_size()
	var page_start: int = floori(float(index) / float(size)) * size
	var page_end: int = mini(page_start + size - 1, ordered.size() - 1)
	var local: int = index - page_start
	var current_row: int = floori(float(local) / float(cols))
	var current_col: int = local % cols
	var best_index: int = -1
	var best_delta: int = 1 << 30
	var best_cross: int = 1 << 30
	for candidate_index: int in range(page_start, page_end + 1):
		if candidate_index == index:
			continue
		var candidate: MenuEntryState = ordered[candidate_index]
		if not can_focus_entry(p_state, candidate):
			continue
		var candidate_local: int = candidate_index - page_start
		var candidate_row: int = floori(float(candidate_local) / float(cols))
		var candidate_col: int = candidate_local % cols
		var delta: int = 0
		var cross: int = 0
		if p_direction.x != 0:
			if candidate_row != current_row:
				continue
			delta = (candidate_col - current_col) * p_direction.x
			if delta <= 0:
				continue
		else:
			if candidate_col != current_col:
				continue
			delta = (candidate_row - current_row) * p_direction.y
			if delta <= 0:
				continue
		if delta < best_delta or (delta == best_delta and cross < best_cross):
			best_index = candidate_index
			best_delta = delta
			best_cross = cross
	if best_index >= 0:
		return ordered[best_index]
	if p_direction.x > 0 or p_direction.y > 0:
		if _has_focusable_in_range(p_state, ordered, index + 1, page_end):
			return null
		return _find_focusable_in_range(p_state, ordered, index + 1, ordered.size() - 1, 1)
	if _has_focusable_in_range(p_state, ordered, page_start, index - 1):
		return null
	return _find_focusable_in_range(p_state, ordered, index - 1, 0, -1)


## 将导出的每页数量限制为至少一个。[br]
## 返回 [member WindowNavigationPolicy.page_size] 与 1 的较大值。不修改导出字段。
func _normalized_page_size() -> int:
	return maxi(1, page_size)


## 返回状态焦点在完整序列中的索引。[br]
## [param p_state] 可能为空，[param p_ordered] 是当前可见条目序列。
## 焦点为空、隐藏或找不到时返回 -1。否则返回非负索引。不修改焦点。
func _focused_index(p_state: MenuState, p_ordered: Array[MenuEntryState]) -> int:
	if p_state == null or p_state.focus_id == &"":
		return -1
	for index: int in range(p_ordered.size()):
		if p_ordered[index].id == p_state.focus_id:
			return index
	return -1


## 判断闭区间内是否有可聚焦条目。[br]
## [param p_state] 提供策略规则，[param p_ordered] 是完整序列，[param p_from] 与 [param p_to]
## 是包含在检查范围内的索引，允许起点大于终点。返回 true 表示至少找到一个可聚焦条目。
func _has_focusable_in_range(
	p_state: MenuState,
	p_ordered: Array[MenuEntryState],
	p_from: int,
	p_to: int,
) -> bool:
	if p_from > p_to:
		return false
	for index: int in range(p_from, p_to + 1):
		if can_focus_entry(p_state, p_ordered[index]):
			return true
	return false


## 沿完整序列从 [param p_from] 向 [param p_step] 搜索并返回第一个可聚焦条目。[br]
## [param p_state] 提供策略规则，[param p_ordered] 是完整序列，[param p_from] 是起始索引，
## [param p_to] 是含边界的终止索引，[param p_step] 只能为 1 或 -1。没有候选时返回 null。
func _find_focusable_in_range(
	p_state: MenuState,
	p_ordered: Array[MenuEntryState],
	p_from: int,
	p_to: int,
	p_step: int,
) -> MenuEntryState:
	var index: int = p_from
	while (p_step > 0 and index <= p_to) or (p_step < 0 and index >= p_to):
		if index >= 0 and index < p_ordered.size() and can_focus_entry(p_state, p_ordered[index]):
			return p_ordered[index]
		index += p_step
	return null
