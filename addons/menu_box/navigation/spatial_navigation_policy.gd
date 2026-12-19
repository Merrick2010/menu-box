@tool
@icon("res://addons/menu_box/icons/spatial_navigation_policy.svg")
class_name SpatialNavigationPolicy
extends NavigationPolicy


##
## 自由空间导航策略，适用于圆形、斜向或手绘等非规则布局。
##
## 继承 [NavigationPolicy]，用 [member MenuEntryState.position] 计算相对方向，
## 只接受 [method is_valid_move] 认可的单位四方向。[br]
## 令 [code]offset = entry.position - p_from_entry.position[/code]，
## 前向距离 [code]primary = offset.x * direction.x + offset.y * direction.y[/code]。
## 只保留 primary 严格大于 0 的前向半平面条目。[br]
## 横向距离 [code]cross = abs(offset.x * direction.y - offset.y * direction.x)[/code]，
## 锥形筛选要求 [code]cross <= primary * slope[/code]，
## 其中 [code]slope = max(cone_slope, 0.0)[/code]。[br]
## 通过筛选的条目按 [code]score = primary + cross * penalty[/code] 评分，
## [code]penalty = max(cross_penalty, 0.0)[/code]，取最低分。分数相同时
## 保留列表顺序中先出现的条目。[br]
## 该策略不提供回绕，只读取状态与自身配置，不修改焦点或发出信号。
##


## 候选允许的最大横向距离与前向距离之比，默认 [code]1.0[/code]。[br]
## 要求 [code]cross <= primary * max(cone_slope, 0.0)[/code]：
## 1 允许正前方左右各 45 度（含边界），0 只接受横向距离恰好为 0 的条目。[br]
## 负值在查找时按 0 处理而不改写字段。每次查找读取当前值。
@export var cone_slope: float = 1.0

## 候选评分中横向距离的权重，默认 [code]2.0[/code]。[br]
## [code]score = primary + cross * max(cross_penalty, 0.0)[/code]。
## 权重越大，横向偏移的代价越高，越偏好正对方向的条目。0 时评分只看前向距离。[br]
## 负值在查找时按 0 处理，不修改字段。该权重不参与锥形范围筛选。
@export var cross_penalty: float = 2.0


## 返回指定方向锥形范围内评分最低的可聚焦条目。[br]
## [param p_state] 是提供条目及其 position 的当前状态。为空，或不能按 id 找到
## [param p_from_entry] 本身时返回 null。[br]
## [param p_from_entry] 是移动起点，不要求可聚焦。它自身与坐标完全重合的条目
## 因前向距离不为正而被排除。[br]
## [param p_direction] 必须是单位四方向，用作前向投影和横向距离的基向量。
## 非法方向返回 null。[br]
## 跳过隐藏、不可聚焦的条目。禁用条目只在 [member can_focus_disabled]
## 为 true 时保留。再按 [member cone_slope] 筛选，并按 [member cross_penalty]
## 加权评分。同分时取列表中先出现的条目。[br]
## [b]返回：[/b]评分最低的 [MenuEntryState]。没有候选时返回 null。
## 本方法不回绕，不修改状态、焦点或策略字段，也不发出信号。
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
