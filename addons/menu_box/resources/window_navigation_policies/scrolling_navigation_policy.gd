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
## 重排只改变可见窗口及子节点顺序，不修改条目状态。
##


## 返回当前滚动窗口的 [member MenuEntryState.id] 列表，顺序就是显示顺序。[br]
## [param p_state] 为空或没有可见条目时返回空数组。焦点缺失或隐藏时窗口从开头开始。
func get_presented_entry_ids(p_state: MenuState) -> Array[StringName]:
	var ids: Array[StringName] = []
	var ordered: Array[MenuEntryState] = get_ordered_entries(p_state)
	if ordered.is_empty():
		return ids
	var start: int = get_window_start(p_state)
	var count: int = mini(maxi(1, page_size), ordered.size())
	for index: int in range(start, start + count):
		ids.append(ordered[index].id)
	return ids


## 当前滚动窗口的起始全局索引，从 0 开始。[br]
## [param p_state] 为空或没有可见条目时返回 -1。焦点缺失或隐藏时返回 0。
## 本方法只按焦点索引计算位置，不读取屏幕实际坐标，也不移动控件。
func get_window_start(p_state: MenuState) -> int:
	var ordered: Array[MenuEntryState] = get_ordered_entries(p_state)
	if ordered.is_empty():
		return -1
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


## 按完整布局的几何关系移动焦点，并让下一帧窗口跟随焦点滚动。[br]
## [param p_state] 是当前状态，[param p_from_entry] 是移动起点，
## [param p_direction] 必须是单位方向，对角线或较长向量返回 null。[br]
## 有效矩形建立后只沿同方向最近的实际邻居移动，不因重排后的临时坐标跳过条目。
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
	var record: Dictionary = _ensure_layout(p_state)
	if bool(record["geometry"]):
		var rects: Dictionary = record["rects"] as Dictionary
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
