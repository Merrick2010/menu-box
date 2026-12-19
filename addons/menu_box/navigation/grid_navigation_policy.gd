@tool
@icon("res://addons/menu_box/icons/grid_navigation_policy.svg")
class_name GridNavigationPolicy
extends NavigationPolicy


##
## 网格菜单导航策略。
##
## 根据条目 [member MenuEntryState.position] 判断行列关系，横向只匹配同一行，纵向只匹配同一列。[br]
## 每个方向先选该行或该列中最近的可用条目。[br]
## 没有前进方向的候选且开启回绕时，从同一行或同一列的另一端继续查找。[br]
## 不在同一行或同一列的条目不会被当作候选。[br]
##


## 到达行尾或列尾后是否从同一行或同一列的另一端继续查找。
@export var wrap_navigation: bool = true

## 判断两个条目是否处于同一行或同一列时允许的坐标误差。
@export var alignment_tolerance: float = 1.0


## 返回同一行或同一列中沿指定方向最近的可用条目。[br]
## 隐藏、不可聚焦以及按策略不可聚焦的禁用条目会被跳过。[br]
## 没有候选时返回 null。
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
