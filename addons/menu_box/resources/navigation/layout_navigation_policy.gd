@tool
@icon("res://addons/menu_box/icons/layout_navigation_policy.svg")
class_name LayoutNavigationPolicy
extends GridNavigationPolicy


##
## 自动布局菜单导航策略。
##
## 由 [MenuSession] 默认使用，按 [MenuEntryState.view_rect] 的实际控件布局支持横向、
## 纵向和网格移动。尚未展示的会话退回按条目顺序纵向移动。[br]
## 回绕、跳过不可聚焦条目和禁用聚焦规则继承自 [GridNavigationPolicy]。
##


## 按实际控件布局返回指定方向的可聚焦邻居。[br]
## [param p_state] 是提供条目及布局信息的当前状态。为空，或不能按 id 找到
## [param p_from_entry] 本身时返回 null。[br]
## [param p_from_entry] 是移动起点。其 [member MenuEntryState.view_rect] 有效时，
## 四个方向都按控件矩形查找同行或同列的最近条目，支持横向、纵向和二维网格，
## 并沿方向跳过隐藏、禁用或不可聚焦的条目。[br]
## 起点尚未展示、没有有效矩形时，只接受上下方向，按条目顺序纵向移动。[br]
## 此时左右方向返回 null，回到线性纵向菜单的兼容行为。[br]
## [param p_direction] 必须是单位四方向，其余值返回 null。[br]
## [member wrap_navigation] 在两种模式下都适用，开启时仅从同一行、列或条目序列的另一端回绕。[br]
## 其余条目都不可聚焦时返回 null，绝不返回起点自身。[br]
## [b]返回：[/b]选中的 [MenuEntryState]。没有候选时返回 null。
## 本方法只读取状态，不修改焦点或发出信号。
func find_candidate(
	p_state: MenuState,
	p_from_entry: MenuEntryState,
	p_direction: Vector2i,
) -> MenuEntryState:
	if not is_valid_move(p_state, p_from_entry, p_direction):
		return null
	if _has_view_rect(p_from_entry):
		return _find_view_candidate(p_state, p_from_entry, p_direction)
	return _find_unpresented_candidate(p_state, p_from_entry, p_direction)


## 为尚未展示的会话按条目顺序纵向查找候选。[br]
## [param p_state] 提供有序条目，[param p_from_entry] 是已确认可找到的起点，
## [param p_direction] 是已校验的单位方向。[br]
## 左右方向没有候选。[br]
## 上下方向从相邻条目开始逐项检查，跳过不可聚焦条目。[br]
## [member wrap_navigation] 开启时在序列另一端继续，否则越界即停止。[br]
## 只读取状态，不修改任何对象。
func _find_unpresented_candidate(
	p_state: MenuState,
	p_from_entry: MenuEntryState,
	p_direction: Vector2i,
) -> MenuEntryState:
	if p_direction.y == 0:
		return null
	var count: int = p_state.entries.size()
	var start_index: int = p_state.entries.find(p_from_entry)
	for offset: int in range(1, count):
		var index: int = start_index + p_direction.y * offset
		if wrap_navigation:
			index = posmod(index, count)
		elif index < 0 or index >= count:
			break
		var candidate: MenuEntryState = p_state.entries[index]
		if can_focus_entry(p_state, candidate):
			return candidate
	return null
