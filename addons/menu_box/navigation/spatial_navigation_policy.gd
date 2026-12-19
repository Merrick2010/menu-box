@tool
@icon("res://addons/menu_box/icons/spatial_navigation_policy.svg")
class_name SpatialNavigationPolicy
extends NavigationPolicy


##
## 自由空间导航策略。
##
## 适用于不按规则行列摆放的菜单，例如圆形菜单、斜向按钮或手绘界面。[br]
## 每次移动从条目 [member MenuEntryState.position] 的前向半平面中筛选位于锥形范围内的候选，
## 再优先选择前向距离短、横向偏移小的条目。[br]
## 该策略不提供越界回绕。
##


## 候选允许的最大横向偏移与前向距离之比。[br]
## 值为 1 时允许到正前方向左右各 45 度，值为 0 时只允许完全同向的条目。
@export var cone_slope: float = 1.0

## 横向偏移在候选评分中的权重，值越大越偏好方向更正中的条目。
@export var cross_penalty: float = 2.0


## 返回指定方向锥形范围内评分最低的可用条目。[br]
## 评分相同时按条目列表顺序取先出现的条目。[br]
## 没有候选时返回 null。
func find_candidate(
	p_state: MenuState,
	p_from_entry: MenuEntryState,
	p_direction: Vector2i,
) -> MenuEntryState:
	if not is_valid_move(p_state, p_from_entry, p_direction):
		return null
	var best_entry: MenuEntryState = null
	var best_score: float = INF
	var effective_slope: float = maxf(cone_slope, 0.0)
	var effective_penalty: float = maxf(cross_penalty, 0.0)
	for entry: MenuEntryState in p_state.entries:
		if entry == p_from_entry or not can_focus_entry(p_state, entry):
			continue
		var offset: Vector2 = entry.position - p_from_entry.position
		var primary_distance: float = offset.x * p_direction.x + offset.y * p_direction.y
		if primary_distance <= 0.0:
			continue
		var cross_distance: float = absf(
			offset.x * p_direction.y - offset.y * p_direction.x,
		)
		if cross_distance > primary_distance * effective_slope:
			continue
		var score: float = primary_distance + cross_distance * effective_penalty
		if best_entry == null or score < best_score:
			best_entry = entry
			best_score = score
	return best_entry
