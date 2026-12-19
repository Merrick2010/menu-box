@tool
@icon("res://addons/menu_box/icons/grid_navigation_policy.svg")
class_name GridNavigationPolicy
extends NavigationPolicy


##
## 网格菜单导航策略，按 [member MenuEntryState.position] 的行列关系移动。
##
## 继承 [NavigationPolicy]，只用逻辑坐标判断相对位置，不按条目列表索引决定远近。[br]
## 横向移动只考虑纵坐标差不超过 [member alignment_tolerance] 的条目，
## 纵向移动只考虑横坐标差不超过该容差的条目。容差比较包含边界。[br]
## 对每个候选计算主距离
## [code]primary_distance = primary_offset * direction_component[/code]，
## 其中横向取 x 轴、纵向取 y 轴。主距离近似为零的条目被排除，不返回起点自身。[br]
## 先在前向候选（primary_distance 大于 0）中选主距离最小者。只要存在前向候选，
## 就不会因后方候选更近而回绕。[br]
## 没有前向候选且 [member wrap_navigation] 为 true 时，才在后方候选中选
## primary_distance 最小者。负值越小表示越靠近另一端边缘，也就是从对侧回绕。[br]
## 同距离时取列表中先出现的条目。没有候选时返回 null。
## 策略只读取状态与位置，不修改焦点或发出信号。
##


## 没有前向候选时，是否从同一行或同一列的对侧回绕，默认 [code]true[/code]。[br]
## 为 true 时上方/左侧等后方候选参与回绕选择。为 false 时直接忽略它们。
## 回绕不会放宽 [member alignment_tolerance]，也不能越过已存在的前向候选。
@export var wrap_navigation: bool = true

## 判断同行或同列时允许的交叉轴绝对误差，默认 [code]1.0[/code]。[br]
## 横向移动比较 [code]abs(offset.y)[/code]，纵向移动比较 [code]abs(offset.x)[/code]。
## 差值等于容差仍视为对齐，超过则排除。[br]
## 应配置为非负数。负值会使包括完全对齐在内的全部候选被排除。
@export var alignment_tolerance: float = 1.0


## 返回同行或同列中沿指定方向最合适的可聚焦条目。[br]
## [param p_state] 是提供条目及其 position 的当前状态。为空，或不能按 id 找到
## [param p_from_entry] 本身时返回 null。[br]
## [param p_from_entry] 是移动起点，不要求可聚焦，也不会被返回。[br]
## [param p_direction] 必须是单位四方向。x 非零时横向查找，否则纵向查找，
## 其符号决定前向。方向不合法时返回 null。[br]
## 先跳过隐藏、不可聚焦的条目。禁用条目只在 [member can_focus_disabled]
## 为 true 时保留。随后按容差过滤、按主距离选择：存在前向候选时取最近的，
## 否则仅在 [member wrap_navigation] 为 true 时取后方候选里最靠近对侧的。[br]
## [b]返回：[/b]选中的 [MenuEntryState]。没有候选时返回 null。
## 本方法不修改状态、焦点或策略字段，也不发出信号。
func find_candidate(
	p_state: MenuState,
	p_from_entry: MenuEntryState,
	p_direction: Vector2i,
) -> MenuEntryState:
	if not is_valid_move(p_state, p_from_entry, p_direction):
		return null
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
