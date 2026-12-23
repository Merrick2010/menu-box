@tool
@icon("res://addons/menu_box/icons/grid_navigation_policy.svg")
class_name GridNavigationPolicy
extends NavigationPolicy


##
## 网格菜单导航策略。
##
## 优先按 [MenuEntryState.view_rect] 的实际布局寻找同行或同列的方向邻居。[br]
## 条目没有运行时布局信息时，退回 [MenuEntryState.position] 的逻辑坐标。[br]
## 优先返回前方向上的最近条目，没有前向候选时才按回绕设置考虑后方条目。
##


## 没有前向候选时，是否从同一行或同一列的对侧回绕，默认 [code]true[/code]。[br]
## 为 true 时上方/左侧等后方候选参与回绕选择。为 false 时直接忽略它们。
## 回绕不会绕过当前条目本身、已禁用或不可聚焦的条目，也不能越过已存在的前向候选。
@export var wrap_navigation: bool = true

## 逻辑坐标模式下判断同行或同列时允许的交叉轴绝对误差，默认 [code]1.0[/code]。[br]
## 横向移动比较 [code]abs(offset.y)[/code]，纵向移动比较 [code]abs(offset.x)[/code]。
## 差值等于容差仍视为对齐，超过则排除。实际控件布局按交叉轴中心是否落入对方范围判断，不读取此值。[br]
## 应配置为非负数。负值会使包括完全对齐在内的全部候选被排除。
@export var alignment_tolerance: float = 1.0


## 返回同行或同列中沿指定方向最合适的可聚焦条目。[br]
## [param p_state] 是提供条目及布局信息的当前状态。为空，或不能按 id 找到
## [param p_from_entry] 本身时返回 null。[br]
## [param p_from_entry] 是移动起点，不要求可聚焦，也不会被返回。[br]
## [param p_direction] 必须是单位四方向。x 非零时横向查找，否则纵向查找，
## 其符号决定前向。方向不合法时返回 null。[br]
## 起点有非空的 [member MenuEntryState.view_rect] 时，按实际矩形找同行或同列的条目。[br]
## 移动方向的交叉轴上，一个矩形的中心落入另一个的范围即视为对齐。[br]
## 没有该信息的单个条目会被跳过。[br]
## 否则所有条目按 position 与 [member alignment_tolerance] 比较。[br]
## 先跳过隐藏、不可聚焦的条目。[br]
## 禁用条目只在 [member can_focus_disabled] 为 true 时保留。[br]
## 存在前向候选时取最近的，否则仅在 [member wrap_navigation] 为 true 时取后方候选里最靠近对侧的。[br]
## 当前条目永远不参与候选。[br]
## [b]返回：[/b]选中的 [MenuEntryState]。没有候选时返回 null。
## 本方法不修改状态、焦点或策略字段，也不发出信号。
func find_candidate(
	p_state: MenuState,
	p_from_entry: MenuEntryState,
	p_direction: Vector2i,
) -> MenuEntryState:
	if not is_valid_move(p_state, p_from_entry, p_direction):
		return null
	if _has_view_rect(p_from_entry):
		return _find_view_candidate(p_state, p_from_entry, p_direction)
	return _find_position_candidate(p_state, p_from_entry, p_direction)


## 判断条目是否有可用的运行时布局矩形。[br]
## [param p_entry] 是要检查的条目，调用方保证非 null。[br]
## 宽和高都大于 [code]0.0[/code] 才返回 [code]true[/code]，否则按尚无布局处理。
## 只读取 [member MenuEntryState.view_rect]，不修改条目。
func _has_view_rect(p_entry: MenuEntryState) -> bool:
	return p_entry.view_rect.size.x > 0.0 and p_entry.view_rect.size.y > 0.0


## 在具有实际布局矩形的条目中按方向查找候选。[br]
## [param p_state] 是当前菜单状态，[param p_from_entry] 是已有布局矩形的起点，
## [param p_direction] 是已校验的单位四方向。[br]
## 候选矩形须在交叉轴方向与起点矩形重叠，再按中心在移动轴上的距离选择。[br]
## 有前向候选时取最近的一个，否则在允许回绕时取后方候选里最靠近对侧的。[br]
## 隐藏、不可聚焦或没有有效矩形的条目会被跳过。[br]
## 只读，不修改任何对象。
func _find_view_candidate(
	p_state: MenuState,
	p_from_entry: MenuEntryState,
	p_direction: Vector2i,
) -> MenuEntryState:
	var is_horizontal: bool = p_direction.x != 0
	var current_rect: Rect2 = p_from_entry.view_rect
	var current_center: Vector2 = current_rect.get_center()
	var primary_sign: float = float(p_direction.x if is_horizontal else p_direction.y)
	var best_forward: MenuEntryState = null
	var best_forward_distance: float = INF
	var best_wrap: MenuEntryState = null
	var best_wrap_distance: float = 0.0
	for entry: MenuEntryState in p_state.entries:
		if entry == p_from_entry or not can_focus_entry(p_state, entry):
			continue
		var shares_axis: bool = _is_sharing_view_axis(
			current_rect, entry.view_rect, is_horizontal
		)
		if not _has_view_rect(entry) or not shares_axis:
			continue
		var center_offset: Vector2 = entry.view_rect.get_center() - current_center
		var offset_on_axis: float = center_offset.x if is_horizontal else center_offset.y
		var primary_distance: float = offset_on_axis * primary_sign
		if is_zero_approx(primary_distance):
			continue
		if primary_distance > 0.0:
			if best_forward == null or primary_distance < best_forward_distance:
				best_forward = entry
				best_forward_distance = primary_distance
		elif wrap_navigation:
			if best_wrap == null or primary_distance < best_wrap_distance:
				best_wrap = entry
				best_wrap_distance = primary_distance
	if best_forward != null:
		return best_forward
	return best_wrap


## 判断两个控件矩形在移动方向的交叉轴上是否有同行或同列关系。[br]
## [param p_first] 是起点矩形，[param p_second] 是待比较矩形，均须有非空尺寸。[br]
## [param p_is_horizontal] 为 true 时比较纵向中心是否落入对方的纵向范围。[br]
## 为 false 时比较横向中心是否落入对方的横向范围。[br]
## 两个中心各检查一次，允许同一行或同一列中高度、宽度不同的控件对齐。
## 只是边缘相接的相邻行或列不算重叠。只做浮点比较，不修改参数。
func _is_sharing_view_axis(p_first: Rect2, p_second: Rect2, p_is_horizontal: bool) -> bool:
	if p_is_horizontal:
		var first_center_y: float = p_first.get_center().y
		var second_center_y: float = p_second.get_center().y
		if first_center_y > p_second.position.y and first_center_y < p_second.end.y:
			return true
		return second_center_y > p_first.position.y and second_center_y < p_first.end.y
	var first_center_x: float = p_first.get_center().x
	var second_center_x: float = p_second.get_center().x
	if first_center_x > p_second.position.x and first_center_x < p_second.end.x:
		return true
	return second_center_x > p_first.position.x and second_center_x < p_first.end.x


## 在只有逻辑坐标的条目中按原有网格规则查找候选。[br]
## [param p_state] 是当前菜单状态，[param p_from_entry] 是起点，[param p_direction]
## 是已校验的单位四方向。其余规则与 [method find_candidate] 相同，只读取 position。
## 该方法不读取运行时矩形，只做计算，不修改状态或焦点。
func _find_position_candidate(
	p_state: MenuState,
	p_from_entry: MenuEntryState,
	p_direction: Vector2i,
) -> MenuEntryState:
	var is_horizontal: bool = p_direction.x != 0
	var best_forward: MenuEntryState = null
	var best_forward_distance: float = INF
	var best_wrap: MenuEntryState = null
	var best_wrap_distance: float = 0.0
	for entry: MenuEntryState in p_state.entries:
		if entry == p_from_entry or not can_focus_entry(p_state, entry):
			continue
		var offset: Vector2 = entry.position - p_from_entry.position
		var cross_distance: float = absf(offset.y) if is_horizontal else absf(offset.x)
		if cross_distance > alignment_tolerance:
			continue
		var primary_offset: float = offset.x if is_horizontal else offset.y
		var primary_direction: float = p_direction.x if is_horizontal else p_direction.y
		var primary_distance: float = primary_offset * primary_direction
		if is_zero_approx(primary_distance):
			continue
		if primary_distance > 0.0:
			if best_forward == null or primary_distance < best_forward_distance:
				best_forward = entry
				best_forward_distance = primary_distance
		elif wrap_navigation:
			if best_wrap == null or primary_distance < best_wrap_distance:
				best_wrap = entry
				best_wrap_distance = primary_distance
	if best_forward != null:
		return best_forward
	return best_wrap
