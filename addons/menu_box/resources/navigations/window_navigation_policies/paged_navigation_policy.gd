@tool
@icon("res://addons/menu_box/icons/navigation_policy.svg")
class_name PagedNavigationPolicy
extends WindowNavigationPolicy


##
## 按键翻页的菜单导航策略。
##
## 可见条目按真实布局建立行优先序列。未启用二维显示区域时，按
## [member WindowNavigationPolicy.page_size] 等分成连续页，每次只显示焦点所在页。
## 二维显示区域启用后，改为按 [member WindowNavigationPolicy.viewport_rows] 行和
## [member WindowNavigationPolicy.viewport_columns] 列切成规则区块，每次显示焦点所在区块。[br]
## 一维模式在页内沿实际行列移动。页首或页尾继续移动时翻到相邻页的首个或末个可聚焦条目。
## 二维模式在区块内沿原始行列移动。越过区块边界时转到该方向相邻区块，保持区块内相对行列，
## 目标格缺失时贴到相邻区块的有效边缘。末端区块向总区域外不转移，两种模式都不回绕。[br]
## 禁用或不可聚焦条目仍占据网格位置，但移动时跳过。禁用条目能否停留由
## [member NavigationPolicy.can_focus_disabled] 决定。翻页只改变展示窗口，不修改状态值。
##


## 返回焦点所在窗口的 [member MenuEntryState.id] 列表，顺序就是显示顺序。[br]
## [param p_state] 为空或没有可见条目时返回空数组。一维模式返回连续页，二维模式返回
## 原始区块内的条目，均保持完整布局的行优先顺序。焦点缺失时使用第一个窗口。
## 本方法只读状态和布局缓存，不修改焦点。
func get_presented_entry_ids(p_state: MenuState) -> Array[StringName]:
	var ids: Array[StringName] = []
	var ordered: Array[MenuEntryState] = get_ordered_entries(p_state)
	if ordered.is_empty():
		return ids
	if has_grid_viewport():
		var record: WindowNavigationPolicy.LayoutRecord = _ensure_layout(p_state)
		var origin: Vector2i = get_window_origin(p_state)
		var area: Vector2i = get_viewport_size(p_state)
		var positions: Dictionary[StringName, Vector2i] = record.positions
		for entry: MenuEntryState in ordered:
			var position: Vector2i = positions.get(entry.id, Vector2i(-99, -99)) as Vector2i
			if (
				position.x >= origin.x and position.x < origin.x + area.x
				and position.y >= origin.y and position.y < origin.y + area.y
			):
				ids.append(entry.id)
		return ids
	var start: int = get_window_start(p_state)
	var count: int = _normalized_page_size()
	for index: int in range(start, mini(start + count, ordered.size())):
		ids.append(ordered[index].id)
	return ids


## 当前窗口起点的全局行优先索引，从 0 开始。[br]
## [param p_state] 为空或没有可见条目时返回 -1。一维模式返回当前页首个索引。
## 二维模式返回当前区块左上角原始网格位置的线性索引，等于行乘原始列数再加列。
## 焦点缺失或隐藏时返回第一页或第一个区块的起点。此方法不移动控件，也不产生信号。
func get_window_start(p_state: MenuState) -> int:
	var ordered: Array[MenuEntryState] = get_ordered_entries(p_state)
	if ordered.is_empty():
		return -1
	if has_grid_viewport():
		var record: WindowNavigationPolicy.LayoutRecord = _ensure_layout(p_state)
		var origin: Vector2i = get_window_origin(p_state)
		return origin.y * maxi(1, record.cols) + origin.x
	var index: int = _focused_index(p_state, ordered)
	if index < 0:
		return 0
	return floori(float(index) / float(_normalized_page_size())) * _normalized_page_size()


## 返回当前二维区块左上角的原始网格坐标，横轴是列、纵轴是行。[br]
## [param p_state] 为空、没有可见条目或未启用二维显示区域时返回 -1、-1。
## 焦点缺失或隐藏时返回 0、0。坐标按显示区域的实际行数和列数对齐，不修改焦点或视图。
func get_window_origin(p_state: MenuState) -> Vector2i:
	if not has_grid_viewport():
		return Vector2i(-1, -1)
	var ordered: Array[MenuEntryState] = get_ordered_entries(p_state)
	if ordered.is_empty():
		return Vector2i(-1, -1)
	var record: WindowNavigationPolicy.LayoutRecord = _ensure_layout(p_state)
	var position: Vector2i = _focused_grid_position(p_state, ordered, record)
	var area: Vector2i = get_viewport_size(p_state)
	if position.x < 0 or area.x <= 0 or area.y <= 0:
		return Vector2i.ZERO
	return Vector2i(floori(float(position.x) / float(area.x)) * area.x,
		floori(float(position.y) / float(area.y)) * area.y)


## 可见条目一共分成的页数或区块数。[br]
## [param p_state] 为空或没有可见条目时返回 0。一维模式每页数量小于 1 时按 1 计算。
## 二维模式按显示区域的行数与列数向上取整为区块网格，返回区块总数。
func get_page_count(p_state: MenuState) -> int:
	var ordered: Array[MenuEntryState] = get_ordered_entries(p_state)
	if ordered.is_empty():
		return 0
	if has_grid_viewport():
		var record: WindowNavigationPolicy.LayoutRecord = _ensure_layout(p_state)
		var area: Vector2i = get_viewport_size(p_state)
		var block_columns: int = ceili(float(record.cols) / float(area.x))
		var block_rows: int = ceili(float(record.rows) / float(area.y))
		return block_columns * block_rows
	var size: int = _normalized_page_size()
	return ceili(float(ordered.size()) / float(size))


## 当前焦点所在页或区块的索引，从 0 开始。[br]
## [param p_state] 为空或没有可见条目时返回 -1。焦点缺失或隐藏时返回 0。
## 一维模式按每页数量编号。二维模式从左上开始按区块行优先编号，每行区块数向上取整。
func get_page_index(p_state: MenuState) -> int:
	if get_window_start(p_state) < 0:
		return -1
	if has_grid_viewport():
		var record: WindowNavigationPolicy.LayoutRecord = _ensure_layout(p_state)
		var origin: Vector2i = get_window_origin(p_state)
		var area: Vector2i = get_viewport_size(p_state)
		var block_columns: int = ceili(float(record.cols) / float(area.x))
		return floori(float(origin.y) / float(area.y)) * block_columns + floori(
			float(origin.x) / float(area.x)
		)
	return floori(float(get_window_start(p_state)) / float(_normalized_page_size()))


## 按完整布局的行列寻找邻居，二维模式在区块边界转入相邻区块。[br]
## [param p_state] 是当前状态，[param p_from_entry] 是移动起点，
## [param p_direction] 必须是 [method NavigationPolicy.is_valid_direction] 接受的单位方向。[br]
## 横向移动要求原始布局至少有两列，纵向移动要求至少有两行。不匹配的方向直接返回 null。
## 先找同行或同列的可聚焦邻居，跳过不可聚焦条目。一维模式到页边界后正向翻到下一页首个、
## 反向翻到上一页末个可聚焦条目。二维模式越过边界后保持区块内相对行列，目标缺失时贴边，
## 优先返回离目标最近的可聚焦条目。已到总区域外或新区块没有可聚焦条目时返回 null。[br]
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
	var record: WindowNavigationPolicy.LayoutRecord = _ensure_layout(p_state)
	var cols: int = maxi(1, record.cols)
	var rows: int = maxi(1, record.rows)
	if p_direction.x != 0 and cols <= 1:
		return null
	if p_direction.y != 0 and rows <= 1:
		return null
	if has_grid_viewport():
		return _find_grid_candidate(p_state, ordered, record, p_from_entry, p_direction)
	return _find_linear_candidate(p_state, ordered, index, cols, p_direction)


## 在一维模式的页内寻找同行或同列邻居，页边界外翻到相邻页。[br]
## [param p_state] 是当前状态，[param p_ordered] 是完整序列，[param p_index] 是焦点索引，
## [param p_cols] 是页内重排的列数，[param p_direction] 是单位方向。无候选时返回 null。
func _find_linear_candidate(
	p_state: MenuState,
	p_ordered: Array[MenuEntryState],
	p_index: int,
	p_cols: int,
	p_direction: Vector2i,
) -> MenuEntryState:
	var index: int = p_index
	var size: int = _normalized_page_size()
	var page_start: int = floori(float(index) / float(size)) * size
	var page_end: int = mini(page_start + size - 1, p_ordered.size() - 1)
	var local: int = index - page_start
	var current_row: int = floori(float(local) / float(p_cols))
	var current_col: int = local % p_cols
	var best_index: int = -1
	var best_delta: int = 1 << 30
	for candidate_index: int in range(page_start, page_end + 1):
		if candidate_index == index:
			continue
		var candidate: MenuEntryState = p_ordered[candidate_index]
		if not can_focus_entry(p_state, candidate):
			continue
		var candidate_local: int = candidate_index - page_start
		var candidate_row: int = floori(float(candidate_local) / float(p_cols))
		var candidate_col: int = candidate_local % p_cols
		var delta: int = 0
		if p_direction.x != 0:
			if candidate_row != current_row:
				continue
			delta = (candidate_col - current_col) * p_direction.x
		else:
			if candidate_col != current_col:
				continue
			delta = (candidate_row - current_row) * p_direction.y
		if delta <= 0:
			continue
		if delta < best_delta:
			best_index = candidate_index
			best_delta = delta
	if best_index >= 0:
		return p_ordered[best_index]
	if p_direction.x > 0 or p_direction.y > 0:
		if _has_focusable_in_range(p_state, p_ordered, index + 1, page_end):
			return null
		return _find_focusable_in_range(p_state, p_ordered, index + 1, p_ordered.size() - 1, 1)
	if _has_focusable_in_range(p_state, p_ordered, page_start, index - 1):
		return null
	return _find_focusable_in_range(p_state, p_ordered, index - 1, 0, -1)


## 在二维规则区块内寻找方向邻居，越过边界后转入对应方向的相邻区块。[br]
## [param p_state] 提供聚焦规则，[param p_ordered] 是完整序列，[param p_record] 是布局缓存，
## [param p_from_entry] 是起点，[param p_direction] 是单位方向。返回候选或 null。
## 区块内沿用原始行列，跳过不可聚焦条目。相邻区块保持相对行列，缺失时夹到有效边缘，
## 再选该区块中离目标格最近的可聚焦条目。目标区块越出总区域时立即返回 null。
func _find_grid_candidate(
	p_state: MenuState,
	p_ordered: Array[MenuEntryState],
	p_record: WindowNavigationPolicy.LayoutRecord,
	p_from_entry: MenuEntryState,
	p_direction: Vector2i,
) -> MenuEntryState:
	var positions: Dictionary[StringName, Vector2i] = p_record.positions
	if not positions.has(p_from_entry.id):
		return null
	var from_position: Vector2i = positions[p_from_entry.id] as Vector2i
	var area: Vector2i = get_viewport_size(p_state)
	var origin: Vector2i = get_window_origin(p_state)
	var rows: int = maxi(1, p_record.rows)
	var cols: int = maxi(1, p_record.cols)
	var inside: MenuEntryState = _find_in_block(
		p_state, p_ordered, positions, from_position, p_direction, origin, origin + area
	)
	if inside != null:
		return inside
	var next_origin: Vector2i = origin + Vector2i(
		p_direction.x * area.x, p_direction.y * area.y
	)
	if (
		next_origin.x < 0 or next_origin.y < 0 or next_origin.x >= cols
		or next_origin.y >= rows
	):
		return null
	var next_end: Vector2i = Vector2i(
		mini(next_origin.x + area.x, cols), mini(next_origin.y + area.y, rows)
	)
	var local: Vector2i = from_position - origin
	var target: Vector2i = Vector2i(
		mini(next_origin.x + local.x, next_end.x - 1),
		mini(next_origin.y + local.y, next_end.y - 1)
	)
	return _find_nearest_in_block(p_state, p_ordered, positions, target, next_origin, next_end)


## 从起点沿方向在当前区块中逐格扫描可聚焦条目。[br]
## [param p_state] 提供聚焦规则，[param p_ordered] 是完整序列，[param p_positions] 是坐标映射，
## [param p_from] 是起点坐标，[param p_direction] 是单位方向。[br]
## [param p_origin] 与 [param p_end] 是区块含起不含止的列行边界。返回最近的候选或 null。
func _find_in_block(
	p_state: MenuState,
	p_ordered: Array[MenuEntryState],
	p_positions: Dictionary[StringName, Vector2i],
	p_from: Vector2i,
	p_direction: Vector2i,
	p_origin: Vector2i,
	p_end: Vector2i,
) -> MenuEntryState:
	var probe: Vector2i = p_from + p_direction
	while (
		probe.x >= p_origin.x and probe.y >= p_origin.y and probe.x < p_end.x
		and probe.y < p_end.y
	):
		for entry: MenuEntryState in p_ordered:
			if p_positions.get(entry.id, Vector2i(-99, -99)) == probe:
				if can_focus_entry(p_state, entry):
					return entry
				break
		probe += p_direction
	return null


## 在目标区块内选出离目标格最近的可聚焦条目。[br]
## [param p_state] 提供聚焦规则，[param p_ordered] 是完整序列，[param p_positions] 是坐标映射，
## [param p_target] 是期望坐标，[param p_origin] 与 [param p_end] 是区块含起不含止的边界。[br]
## 距离是行列坐标的绝对差之和，相同时取更靠上、再更靠左、最后声明更前的条目。没有候选时返回 null。
func _find_nearest_in_block(
	p_state: MenuState,
	p_ordered: Array[MenuEntryState],
	p_positions: Dictionary[StringName, Vector2i],
	p_target: Vector2i,
	p_origin: Vector2i,
	p_end: Vector2i,
) -> MenuEntryState:
	var best: MenuEntryState = null
	var best_distance: int = 1 << 30
	for entry: MenuEntryState in p_ordered:
		if not can_focus_entry(p_state, entry):
			continue
		var position: Vector2i = p_positions.get(entry.id, Vector2i(-99, -99)) as Vector2i
		if (
			position.x < p_origin.x or position.y < p_origin.y or position.x >= p_end.x
			or position.y >= p_end.y
		):
			continue
		var distance: int = absi(position.x - p_target.x) + absi(position.y - p_target.y)
		if distance < best_distance:
			best = entry
			best_distance = distance
	return best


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
