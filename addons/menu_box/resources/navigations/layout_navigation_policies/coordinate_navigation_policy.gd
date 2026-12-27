@tool
@icon("res://addons/menu_box/icons/spatial_navigation_policy.svg")
class_name CoordinateNavigationPolicy
extends NavigationPolicy


##
## 按实际显示坐标选择的自由坐标导航策略。
##
## 与 [LayoutNavigationPolicy] 不同，本策略不要求同行或同列，适合手动摆放的控件、
## 任意位置组件以及不以入口顺序排列的菜单。[br]
## 候选来自 [member MenuEntryState.view_rect] 的几何中心。前向距离与横向偏移都按
## 中心距离计算，评分和方向锥与 [SpatialNavigationPolicy] 一致。[br]
## 本策略不移动控件、不修改条目位置或状态，只返回下一个候选。
##


@export_group("Candidate Scoring")
## 候选允许的最大横向距离与前向距离之比。[br]
## 要求 [code]cross <= primary * max(cone_slope, 0.0)[/code]。1 允许正前方左右各
## 45 度。[br]
## 更大的值允许更斜的摆放。0 只接受横坐标（左右移动）或纵坐标
## （上下移动）恰好相同的候选。[br]
## 负值在查找时按 0 处理而不改写字段。每次查找读取当前值。
@export var cone_slope: float = 1.0

## 候选评分中横向偏移的权重。[br]
## [code]score = primary + cross * max(cross_penalty, 0.0)[/code]。权重越大越偏好
## 正对方向的候选。[br]
## 0 时只看前向距离。负值在查找时按 0 处理而不改写字段。[br]
## 该权重不参与方向锥筛选。
@export var cross_penalty: float = 2.0


## 返回指定方向锥形范围内评分最低的可聚焦条目。[br]
## [param p_state] 是提供条目与已采集矩形的当前状态。为空，或不能按 id 找到
## [param p_from_entry] 本身时返回 null。[br]
## [param p_from_entry] 是移动起点，不要求可聚焦。[br]
## 它的 [member MenuEntryState.view_rect]
## 必须具有正的宽高。候选也必须有正宽高的 [member MenuEntryState.view_rect]，
## 尚未展示或尚未采集布局的条目不会参与本次查找。[br]
## [param p_direction] 必须是单位四方向，用作前向投影和横向距离的基向量。
## 非法方向返回 null。[br]
## 两个矩形中心重合的条目因前向距离不为正而排除。跳过隐藏、不可聚焦的条目。[br]
## 禁用条目只在 [member can_focus_disabled] 为 true 时保留。再按 [member cone_slope]
## 筛选，并按 [member cross_penalty] 加权评分。同分时取列表中先出现的条目。[br]
## [b]返回：[/b]评分最低的 [MenuEntryState]。没有候选时返回 null。
## 本方法不按顺序回绕，不修改控件、矩形、焦点或策略字段，也不发出信号。
func find_candidate(
	p_state: MenuState,
	p_from_entry: MenuEntryState,
	p_direction: Vector2i,
) -> MenuEntryState:
	if not is_valid_move(p_state, p_from_entry, p_direction):
		return null
	if not _has_valid_rect(p_from_entry.view_rect):
		return null
	var origin: Vector2 = p_from_entry.view_rect.get_center()
	var best_entry: MenuEntryState = null
	var best_score: float = INF
	var effective_slope: float = maxf(cone_slope, 0.0)
	var effective_penalty: float = maxf(cross_penalty, 0.0)
	for entry: MenuEntryState in p_state.entries:
		if entry == p_from_entry or not _has_valid_rect(entry.view_rect):
			continue
		if not can_focus_entry(p_state, entry):
			continue
		var offset: Vector2 = entry.view_rect.get_center() - origin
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


## 判断矩形是否已展示。[br]
## 空矩形、零宽或零高都不参与坐标导航。
func _has_valid_rect(p_rect: Rect2) -> bool:
	return p_rect.size.x > 0.0 and p_rect.size.y > 0.0
