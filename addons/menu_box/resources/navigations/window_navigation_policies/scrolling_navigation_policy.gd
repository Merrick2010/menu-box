@tool
@icon("res://addons/menu_box/icons/navigation_policy.svg")
class_name ScrollingNavigationPolicy
extends WindowNavigationPolicy


##
## 焦点居中并连续滚动的菜单导航策略。
##
## 可见条目按真实布局建立行优先序列。每次显示以焦点为中心、最多
## [member WindowNavigationPolicy.page_size] 项的一个连续窗口，并按原布局重新排列，
## 不播放补间动画。正常移动时焦点保持在窗口中间位置：[br]
## 中间位置（从 1 数）为 [code]ceil(page_size / 2)[/code]，窗口起点为
## [code]clamp(focus_index - (middle - 1), 0, max(0, count - page_size))[/code]。[br]
## 前后条目不足一屏时窗口贴住首尾，焦点不再固定在中间。前后都没有邻居时不移动，不回绕。[br]
## 方向键读取完整原始布局的几何关系，因此仍按二维行列寻找上下左右邻居，跳过不可聚焦条目。
## 设置 [member WindowNavigationPolicy.viewport_rows] 与 [member viewport_columns] 后，
## 改为同时横向和纵向跟随的二维摄像机：焦点到中点前窗口贴住起始边，随后各轴独立居中，
## 每次只移动一行或一列。末端窗口贴住末边，焦点解除固定，继续越界不移动。[br]
## 二维窗口的中点是列取左中、行取上中，即从 1 数第 [code]ceil(列数 / 2)[/code] 列和
## 第 [code]ceil(行数 / 2)[/code] 行。行或列为偶数时，分别取中间两行或两列中靠上或靠左的一项。
## 重排只改变可见窗口及子节点顺序，不修改条目状态。
##


## 返回当前滚动窗口的 [member MenuEntryState.id] 列表，顺序就是显示顺序。[br]
## [param p_state] 为空或没有可见条目时返回空数组。焦点缺失或隐藏时窗口从开头开始。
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
	var count: int = mini(maxi(1, page_size), ordered.size())
	for index: int in range(start, start + count):
		ids.append(ordered[index].id)
	return ids


## 当前滚动窗口的起始全局索引，从 0 开始。[br]
## [param p_state] 为空或没有可见条目时返回 -1。焦点缺失或隐藏时返回 0。
## 一维模式只按焦点索引计算位置。二维模式返回窗口左上角的原始网格位置的线性索引，
## 等于行乘原始列数再加列。本方法不读取屏幕实际坐标，也不移动控件。
func get_window_start(p_state: MenuState) -> int:
	var ordered: Array[MenuEntryState] = get_ordered_entries(p_state)
	if ordered.is_empty():
		return -1
	if has_grid_viewport():
		var record: WindowNavigationPolicy.LayoutRecord = _ensure_layout(p_state)
		var origin: Vector2i = get_window_origin(p_state)
		return origin.y * maxi(1, record.cols) + origin.x
	var count: int = ordered.size()
	var size: int = maxi(1, page_size)
	var start: int = 0
	for index: int in range(count):
		if ordered[index].id == p_state.focus_id:
			var middle: int = ceili(float(size) / 2.0)
			var maximum_start: int = maxi(0, count - size)
			start = clampi(index - (middle - 1), 0, maximum_start)
			break
	return start


## 返回当前二维摄像机窗口左上角的原始网格坐标，横轴是列、纵轴是行。[br]
## [param p_state] 为空、没有可见条目或未启用二维显示区域时返回 -1、-1。
## 焦点缺失或隐藏时返回 0、0。窗口大小取配置与实际布局的较小值，各轴独立跟随焦点：
## 起点为焦点坐标减去 [code](窗口大小 - 1) / 2[/code] 的整数商，再夹在有效的滚动范围内。
## 因此焦点在起点之前时贴近 0，到达或越过中点后保持居中，到末边时贴近末端。只读，不改状态。
func get_window_origin(p_state: MenuState) -> Vector2i:
	if not has_grid_viewport():
		return Vector2i(-1, -1)
	var ordered: Array[MenuEntryState] = get_ordered_entries(p_state)
	if ordered.is_empty():
		return Vector2i(-1, -1)
	var record: WindowNavigationPolicy.LayoutRecord = _ensure_layout(p_state)
	var focus_position: Vector2i = _focused_grid_position(p_state, ordered, record)
	if focus_position.x < 0 or focus_position.y < 0:
		return Vector2i.ZERO
	var area: Vector2i = get_viewport_size(p_state)
	var columns: int = maxi(1, record.cols)
	var rows: int = maxi(1, record.rows)
	var column_offset: int = floori(float(area.x - 1) / 2.0)
	var row_offset: int = floori(float(area.y - 1) / 2.0)
	return Vector2i(
		clampi(focus_position.x - column_offset, 0, maxi(0, columns - area.x)),
		clampi(focus_position.y - row_offset, 0, maxi(0, rows - area.y)),
	)


## 按完整布局的几何关系移动焦点，并让下一帧窗口跟随焦点滚动。[br]
## [param p_state] 是当前状态，[param p_from_entry] 是移动起点，
## [param p_direction] 必须是单位方向，对角线或较长向量返回 null。[br]
## 有效矩形建立后只沿同方向最近的实际邻居移动，不因重排后的临时坐标跳过条目。二维模式
## 同样按原始网格移动，越过当前可见窗口不算越界，只由完整布局的真实边缘阻挡。
## 控件的原始矩形都无效、只能按声明顺序布局时，把序列当作单列，仅支持上下移动。[br]
## 没有候选或候选不可聚焦时返回 null。不修改状态、焦点或窗口，也不发出信号。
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
	if record.geometry:
		var rects: Dictionary[StringName, Rect2] = record.rects
		var rect_candidate: MenuEntryState = _find_rect_candidate(
			p_state, ordered, rects, p_from_entry, p_direction
		)
		if rect_candidate != null:
			return rect_candidate
		return null
	if p_direction.y == 0:
		return null
	var next_index: int = index + (1 if p_direction.y > 0 else -1)
	while next_index >= 0 and next_index < ordered.size():
		if can_focus_entry(p_state, ordered[next_index]):
			return ordered[next_index]
		next_index += 1 if p_direction.y > 0 else -1
	return null
