@tool
@icon("res://addons/menu_box/icons/navigation_policy.svg")
class_name WindowNavigationPolicy
extends NavigationPolicy


##
## 基于可见窗口的菜单导航策略基类。
##
## 把可见条目整理为一个稳定的行优先序列，并按 [member page_size] 划成一个连续窗口。
## 子类负责决定窗口从哪里开始，以及在哪些方向、哪些边界条件下把焦点交给邻居或翻页。
## 实际布局决定条目的行列。矩形有效的可见条目按从上到下、同一行从左到右排列，没有有效矩形时
## 退回 [member MenuState.entries] 的声明顺序，并视为单列。[br]
## 隐藏条目既不占位置也不显示。不可聚焦条目仍占位置，但两个内置子类不会把焦点移给它。
## [member NavigationPolicy.can_focus_disabled] 为 true 时可以停在禁用但仍可聚焦的条目上。[br]
## 窗口只改变哪些条目被展示，以及它们进入容器的先后。翻页不修改条目的值、可用性或 metadata。
##


@export_group("Viewport")
## 每个窗口包含的条目数量。小于 1 的值按 1 处理。[br]
## 该数量包含隐藏以外的全部可见条目，包括禁用或不可聚焦、因而仅占位的条目。
@export var page_size: int = 5

## 二维显示区域的行数。设为大于零的值，并同时设置 [member viewport_columns] 后，
## 分页与滚动都会按原始布局的二维区块工作。任一项为零时保持一维列表行为。[br]
## 实际显示不会超过原始布局，行数不足时保留全部原始行。只改变展示范围，不改变条目。
@export var viewport_rows: int = 0

## 二维显示区域的列数。仅在 [member viewport_rows] 也大于零时启用二维规则。[br]
## 分页每次显示一个原始区块。滚动显示以焦点为中心的二维窗口。零表示禁用二维窗口。
@export var viewport_columns: int = 0


## 每个状态最近一次建立的行优先布局缓存。[br]
## 键为 [method Object.get_instance_id]，值为含有签名、顺序、矩形、行列与准备标记的字典。
var _layout_cache: Dictionary[int, LayoutRecord] = {}


## 单个状态的完整布局记录。[br]
## 由策略在建立或刷新布局时创建，保存排序依据、几何快照和窗口计算所需信息。
class LayoutRecord:
	## 可见条目实例与声明顺序组成的缓存签名。
	var signature: String = ""

	## 按行优先排序的可见条目标识。
	var ids: Array[StringName] = []

	## 有效条目的原始矩形快照，键为条目标识。
	var rects: Dictionary[StringName, Rect2] = {}

	## 是否所有可见条目都提供了有效矩形。
	var geometry: bool = false

	## 原始布局的行数，没有可见条目时为零。
	var rows: int = 0

	## 原始布局的列数，没有可见条目时为零。
	var cols: int = 0

	## 条目在原始网格中的列行坐标，键为条目标识。
	var positions: Dictionary[StringName, Vector2i] = {}

	## 是否已经可以按稳定布局裁出窗口。
	var ready: bool = false


## 是否启用了固定行数与列数的二维显示区域。[br]
## 返回 true 表示两个显示区域属性都大于零，分页与滚动子类会使用二维规则。
## 此方法不读取状态，也不创建缓存。
func has_grid_viewport() -> bool:
	return viewport_rows > 0 and viewport_columns > 0


## 返回二维显示区域实际可用的列数，供展示器同步网格容器的列数。[br]
## [param p_state] 为空、没有可见条目或未启用二维显示区域时返回 0。
## 配置的列数超过原始布局时返回原始列数，不会凭配置增加网格的列。
func get_viewport_columns(p_state: MenuState) -> int:
	return get_viewport_size(p_state).x


## 返回二维显示区域的实际大小，横轴是可用列数，纵轴是可用行数。[br]
## [param p_state] 为空、没有可见条目或未启用二维显示区域时返回零向量。
## 两个分量分别不超过原始布局的列数与行数。只读布局缓存，不移动焦点。
func get_viewport_size(p_state: MenuState) -> Vector2i:
	if p_state == null or not has_grid_viewport():
		return Vector2i.ZERO
	var record: LayoutRecord = _ensure_layout(p_state)
	if record.ids.is_empty():
		return Vector2i.ZERO
	var columns: int = mini(viewport_columns, maxi(1, record.cols))
	var rows: int = mini(viewport_rows, maxi(1, record.rows))
	return Vector2i(columns, rows)


## 返回当前二维窗口左上角的原始网格坐标，横轴是列、纵轴是行。[br]
## [param p_state] 为空、没有可见条目或未启用二维显示区域时返回 -1、-1 的无效坐标。
## 基类返回无效坐标，内置子类按焦点给出当前区块或摄像机窗口的原点。
func get_window_origin(_p_state: MenuState) -> Vector2i:
	return Vector2i(-1, -1)


## 返回 [param p_state] 中全部可见条目组成的稳定行优先排列。[br]
## [param p_state] 为空时返回空数组。签名只包含可见条目的实例与声明顺序。状态初次有有效矩形时
## 按矩形排序，没有时按声明顺序。以后矩形被缩放或窗口重排，不再改变这份完整序列。[br]
## 缓存按状态实例分别保存，不修改状态。返回数组的条目引用与状态中相同。
func get_ordered_entries(p_state: MenuState) -> Array[MenuEntryState]:
	var ordered: Array[MenuEntryState] = []
	if p_state == null:
		return ordered
	var record: LayoutRecord = _ensure_layout(p_state)
	var by_id: Dictionary[StringName, MenuEntryState] = {}
	for entry: MenuEntryState in p_state.entries:
		if entry != null and not by_id.has(entry.id):
			by_id[entry.id] = entry
	for entry_id: StringName in record.ids:
		var entry: MenuEntryState = by_id.get(entry_id) as MenuEntryState
		if entry != null:
			ordered.append(entry)
	return ordered


## 供展示器读取本次窗口应当显示的条目标识，顺序就是容器的子节点顺序。[br]
## [param p_state] 为空时返回空数组。基类只返回空窗口，子类按焦点选择页或滚动窗口。
## 本方法只读缓存与状态，不修改焦点。
func get_presented_entry_ids(_p_state: MenuState) -> Array[StringName]:
	var ids: Array[StringName] = []
	return ids


## 当前窗口起点的全局索引，从 0 开始。没有可见条目时返回 -1。[br]
## 基类始终返回 -1。子类提供对应窗口的起点，便于宿主绘制页码或无动画滚动条。
func get_window_start(_p_state: MenuState) -> int:
	return -1


## 布局缓存是否已经记录过原始完整矩形。[br]
## [param p_state] 为空时返回 false。展示器在结果无效时先显示全部可见条目，
## 等布局完成并调用 [method remember_layout] 后再裁出第一页或窗口。[br]
## 第一次查询尚未记录的控件矩形通常全为零，因此会返回 false。请不要在此时隐藏条目。
func is_layout_ready(p_state: MenuState) -> bool:
	if p_state == null:
		return false
	return _ensure_layout(p_state).ready


## 以当前可见条目及其控件矩形重新建立完整布局缓存。[br]
## [param p_state] 为空时直接返回。必须在全部可见视图已经得到有效位置后调用。
## 若仍有矩形无效，则按声明顺序作为单列保存，并把缓存标为已准备，之后不再自动重排。[br]
## 此方法只写策略缓存，不改变控件、焦点或任何信号。
func remember_layout(p_state: MenuState) -> void:
	if p_state == null:
		return
	var visible: Array[MenuEntryState] = _collect_visible(p_state)
	_layout_cache[p_state.get_instance_id()] = _build_layout(p_state, visible, true)


## 擦除布局缓存，使后续查询重新读取状态。[br]
## [param p_state] 为 null 时擦除全部状态，否则只擦除该状态的记录。
## 当宿主手动移动控件、改变状态条目顺序或需重新测量布局时调用。
func invalidate_layout_cache(p_state: MenuState = null) -> void:
	if p_state == null:
		_layout_cache.clear()
	else:
		_layout_cache.erase(p_state.get_instance_id())


## 供子类读取完整序列的布局信息，同时确认缓存未过期。[br]
## [param p_state] 是调用方已经确认非空的状态。返回的字典包含标识、矩形、几何与行列信息。[br]
## 此方法只处理缓存，不移动焦点。不要修改返回的字典。
func _ensure_layout(p_state: MenuState) -> LayoutRecord:
	var state_key: int = p_state.get_instance_id()
	var visible: Array[MenuEntryState] = _collect_visible(p_state)
	var signature: String = _make_signature(p_state, visible)
	var cached: LayoutRecord = _layout_cache.get(state_key) as LayoutRecord
	if cached != null and cached.signature == signature:
		return cached
	var record: LayoutRecord = _build_layout(p_state, visible, false)
	_layout_cache[state_key] = record
	return record


## 构建一个状态的布局记录。[br]
## [param p_state] 是当前状态，[param p_visible] 是按声明顺序收集的可见条目。[br]
## [param p_forced_ready] 为 true 时即使没有有效矩形也把记录标为已准备。为 false 时只有
## 所有可见条目都有有效矩形才准备，否则留待展示器完成一次布局后再保存。[br]
## 返回包含签名、标识、矩形、几何标记、行列与准备标记的新布局记录。
func _build_layout(
	p_state: MenuState,
	p_visible: Array[MenuEntryState],
	p_forced_ready: bool,
) -> LayoutRecord:
	var signature: String = _make_signature(p_state, p_visible)
	var rects: Dictionary[StringName, Rect2] = {}
	var declaration_index: Dictionary[StringName, int] = {}
	var geometry: bool = not p_visible.is_empty()
	for index: int in range(p_visible.size()):
		var entry: MenuEntryState = p_visible[index]
		declaration_index[entry.id] = index
		var rect: Rect2 = entry.view_rect
		if rect.size.x <= 0.0 or rect.size.y <= 0.0:
			geometry = false
		else:
			rects[entry.id] = rect
	var ordered: Array[MenuEntryState] = p_visible.duplicate()
	if geometry:
		ordered.sort_custom(
			func(p_left: MenuEntryState, p_right: MenuEntryState) -> bool:
				return _is_rect_before(p_left, p_right, rects, declaration_index)
		)
	var rows: int = p_visible.size()
	var cols: int = 1 if not p_visible.is_empty() else 0
	var positions: Dictionary[StringName, Vector2i] = {}
	if geometry:
		var row_tops: Array[float] = _collect_axis_values(p_visible, rects, false)
		var col_lefts: Array[float] = _collect_axis_values(p_visible, rects, true)
		rows = maxi(1, row_tops.size())
		cols = maxi(1, col_lefts.size())
		for entry: MenuEntryState in p_visible:
			var rect: Rect2 = rects.get(entry.id, Rect2()) as Rect2
			positions[entry.id] = Vector2i(
				_axis_index(col_lefts, rect.position.x),
				_axis_index(row_tops, rect.position.y),
			)
	else:
		for index: int in range(p_visible.size()):
			positions[p_visible[index].id] = Vector2i(0, index)
	var ids: Array[StringName] = []
	for entry: MenuEntryState in ordered:
		ids.append(entry.id)
	var record: LayoutRecord = LayoutRecord.new()
	record.signature = signature
	record.ids = ids
	record.rects = rects
	record.geometry = geometry
	record.rows = rows
	record.cols = cols
	record.positions = positions
	record.ready = geometry or p_forced_ready
	return record


## 收集原始布局各行的顶边或各列的左边，返回升序的不同坐标。[br]
## [param p_entries] 是可见条目，[param p_rects] 是矩形快照。[br]
## [param p_horizontal] 为 true 取左边，为 false 取顶边。相差不超过 1 像素归为一项。
func _collect_axis_values(
	p_entries: Array[MenuEntryState],
	p_rects: Dictionary[StringName, Rect2],
	p_horizontal: bool,
) -> Array[float]:
	var values: Array[float] = []
	for entry: MenuEntryState in p_entries:
		var rect: Rect2 = p_rects.get(entry.id, Rect2()) as Rect2
		var coordinate: float = rect.position.x if p_horizontal else rect.position.y
		var found: bool = false
		for existing: float in values:
			if absf(existing - coordinate) <= 1.0:
				found = true
				break
		if not found:
			values.append(coordinate)
	values.sort()
	return values


## 在有序坐标中查找与 [param p_coordinate] 对应的下标。[br]
## [param p_values] 是升序的不同行列坐标，差值不超过 1 像素视为同一项。
## 没有匹配时返回 0，调用方只在布局有效且坐标来自原始矩形时使用。
func _axis_index(p_values: Array[float], p_coordinate: float) -> int:
	for index: int in range(p_values.size()):
		if absf(p_values[index] - p_coordinate) <= 1.0:
			return index
	return 0


## 返回焦点条目在完整原始网格中的坐标，缺失或隐藏时返回负值。[br]
## [param p_state] 提供焦点 id，[param p_ordered] 是完整序列，[param p_record] 是布局缓存。
## 坐标为横轴列、纵轴行，均从零开始。只读，不修改状态或焦点。
func _focused_grid_position(
	p_state: MenuState,
	p_ordered: Array[MenuEntryState],
	p_record: LayoutRecord,
) -> Vector2i:
	if p_state == null or p_state.focus_id == &"":
		return Vector2i(-1, -1)
	for entry: MenuEntryState in p_ordered:
		if entry.id != p_state.focus_id:
			continue
		var positions: Dictionary[StringName, Vector2i] = p_record.positions
		if positions.has(entry.id):
			return positions.get(entry.id, Vector2i(-1, -1)) as Vector2i
		return Vector2i(-1, -1)
	return Vector2i(-1, -1)


## 按声明顺序收集可见且非空的条目，不修改状态。[br]
## [param p_state] 是调用方已经确认非空的状态。重复 id 之后的条目不再进入缓存，
## 返回新的 [MenuEntryState] 引用数组。
func _collect_visible(p_state: MenuState) -> Array[MenuEntryState]:
	var visible: Array[MenuEntryState] = []
	var seen: Dictionary[StringName, bool] = {}
	for entry: MenuEntryState in p_state.entries:
		if entry == null or not entry.is_visible or seen.has(entry.id):
			continue
		seen[entry.id] = true
		visible.append(entry)
	return visible


## 生成缓存签名，区分可见条目的替换、隐藏、显示与声明顺序变化。[br]
## [param p_state] 是当前状态，[param p_visible] 是已经筛好的可见条目。[br]
## [param _p_state] 在签名中只保留调用形态，状态内容由条目本身决定。返回逗号分隔的实例编号串。
func _make_signature(_p_state: MenuState, p_visible: Array[MenuEntryState]) -> String:
	var parts: PackedStringArray = []
	for entry: MenuEntryState in p_visible:
		parts.append(str(entry.get_instance_id()))
	return ",".join(parts)


## 比较两个条目的原始矩形是否应按行优先排列在前。[br]
## [param p_left]、[param p_right] 是待比较条目，[param p_rects] 是本次建立的矩形快照，
## [param p_declaration_index] 记录声明顺序。[br]
## 先比较上边，再比较左边。完全相同时取声明靠前者。顶部间距小于 1 像素视为同一行。
func _is_rect_before(
	p_left: MenuEntryState,
	p_right: MenuEntryState,
	p_rects: Dictionary[StringName, Rect2],
	p_declaration_index: Dictionary[StringName, int],
) -> bool:
	var left: Rect2 = p_rects.get(p_left.id, Rect2()) as Rect2
	var right: Rect2 = p_rects.get(p_right.id, Rect2()) as Rect2
	if absf(left.position.y - right.position.y) > 1.0:
		return left.position.y < right.position.y
	if not is_equal_approx(left.position.x, right.position.x):
		return left.position.x < right.position.x
	return int(p_declaration_index[p_left.id]) < int(p_declaration_index[p_right.id])


## 计算原始布局中从上到下有多少行不同顶边。[br]
## [param p_entries] 是可见条目，[param p_rects] 是矩形快照。相差不超过 1 像素视为同一行。
## 返回至少为 1 的行数。调用方只在条目非空且几何有效时调用。
func _count_rows(
	p_entries: Array[MenuEntryState],
	p_rects: Dictionary[StringName, Rect2],
) -> int:
	var tops: Array[float] = []
	for entry: MenuEntryState in p_entries:
		var top: float = (p_rects.get(entry.id, Rect2()) as Rect2).position.y
		var found: bool = false
		for existing: float in tops:
			if absf(existing - top) <= 1.0:
				found = true
				break
		if not found:
			tops.append(top)
	return maxi(1, tops.size())


## 计算原始布局中从左到右有多少列不同左边。[br]
## [param p_entries] 是可见条目，[param p_rects] 是矩形快照。相差不超过 1 像素视为同一列。
## 返回至少为 1 的列数。横向容器每项不同左边，纵向容器只有一列。
func _count_columns(
	p_entries: Array[MenuEntryState],
	p_rects: Dictionary[StringName, Rect2],
) -> int:
	var lefts: Array[float] = []
	for entry: MenuEntryState in p_entries:
		var left: float = (p_rects.get(entry.id, Rect2()) as Rect2).position.x
		var found: bool = false
		for existing: float in lefts:
			if absf(existing - left) <= 1.0:
				found = true
				break
		if not found:
			lefts.append(left)
	return maxi(1, lefts.size())


## 按完整布局的原始矩形查找一个相邻候选，不把窗口边界当成墙。[br]
## [param p_entries] 是允许返回的条目范围，[param p_rects] 是对应的原始矩形快照。[br]
## [param p_from_entry] 是焦点起点，[param p_direction] 是归一化的单位方向。[br]
## 仅考虑与起点在主方向投影更远、交叉轴范围相交的条目，取主方向距离最近者。距离相同取交叉轴
## 距离更近者。返回可返回的 [MenuEntryState]，没有时返回 null。滚动策略使用本方法，
## 分页策略使用页内重排后的逻辑坐标，不直接调用它。
func _find_rect_candidate(
	p_state: MenuState,
	p_entries: Array[MenuEntryState],
	p_rects: Dictionary[StringName, Rect2],
	p_from_entry: MenuEntryState,
	p_direction: Vector2i,
) -> MenuEntryState:
	var from_rect: Rect2 = p_rects.get(p_from_entry.id, Rect2()) as Rect2
	var best: MenuEntryState = null
	var best_distance: float = INF
	for entry: MenuEntryState in p_entries:
		if entry == p_from_entry or not can_focus_entry(p_state, entry):
			continue
		var rect: Rect2 = p_rects.get(entry.id, Rect2()) as Rect2
		var primary: float = 0.0
		var cross: float = 0.0
		var aligned: bool = false
		if p_direction.x != 0:
			primary = (rect.position.x - from_rect.position.x) * p_direction.x
			aligned = rect.position.y < from_rect.end.y and rect.end.y > from_rect.position.y
			cross = absf(
				rect.position.y + rect.size.y * 0.5 - from_rect.position.y - from_rect.size.y * 0.5
			)
		else:
			primary = (rect.position.y - from_rect.position.y) * p_direction.y
			aligned = rect.position.x < from_rect.end.x and rect.end.x > from_rect.position.x
			cross = absf(
				rect.position.x + rect.size.x * 0.5 - from_rect.position.x - from_rect.size.x * 0.5
			)
		if not aligned or primary <= 0.0:
			continue
		if primary < best_distance or (
			is_equal_approx(primary, best_distance)
			and _is_better_tie(entry, best, p_rects, p_direction, from_rect, cross)
		):
			best = entry
			best_distance = primary
	return best


## 判断主方向距离相同的候选是否比当前候选更靠近交叉轴中心。[br]
## [param p_entry] 是新候选，[param p_best] 是当前最佳，[param p_rects] 是原始矩形。[br]
## [param p_direction] 是移动方向，[param p_from_rect] 是起点矩形，[param p_cross] 是新候选的交叉轴偏差。
## 返回 true 表示应替换。当前最佳为空时也返回 true。
func _is_better_tie(
	p_entry: MenuEntryState,
	p_best: MenuEntryState,
	p_rects: Dictionary[StringName, Rect2],
	p_direction: Vector2i,
	p_from_rect: Rect2,
	p_cross: float,
) -> bool:
	if p_best == null:
		return true
	var best_rect: Rect2 = p_rects.get(p_best.id, Rect2()) as Rect2
	var best_cross: float = 0.0
	if p_direction.x != 0:
		best_cross = absf(
			best_rect.position.y + best_rect.size.y * 0.5 - p_from_rect.position.y
			- p_from_rect.size.y * 0.5
		)
	else:
		best_cross = absf(
			best_rect.position.x + best_rect.size.x * 0.5 - p_from_rect.position.x
			- p_from_rect.size.x * 0.5
		)
	return p_cross < best_cross
