@tool
@icon("res://addons/menu_box/icons/linear_navigation_policy.svg")
class_name LinearNavigationPolicy
extends NavigationPolicy


##
## 线性菜单导航策略。
##
## 按条目在状态列表中的顺序移动，适合纵向主菜单或横向标签栏。[br]
## 只会响应与排列方向同轴的方向键，其余方向没有候选。[br]
## 遍历时自动跳过隐藏、不可聚焦的条目，禁用条目是否可跳过由 [member can_focus_disabled] 决定。
##


## 排列轴。
enum LayoutAxis {
	HORIZONTAL, ## 横向排列，左方向向前、右方向向后。
	VERTICAL, ## 纵向排列，上方向向前、下方向向后。
}


## 条目的排列轴。
@export var layout_axis: LayoutAxis = LayoutAxis.VERTICAL

## 到达首尾后是否从另一端继续查找。
@export var wrap_navigation: bool = true


## 返回同轴上距离最近的可用条目。[br]
## 单向越界且未开启回绕时返回 null。[br]
## 回绕时会跳过无效条目且不会返回起始条目自身。
func find_candidate(
	p_state: MenuState,
	p_from_entry: MenuEntryState,
	p_direction: Vector2i,
) -> MenuEntryState:
	if not is_valid_move(p_state, p_from_entry, p_direction):
		return null
	var step: int = 0
	match layout_axis:
		LayoutAxis.HORIZONTAL:
			if p_direction.y != 0 or absi(p_direction.x) != 1:
				return null
			step = p_direction.x
		LayoutAxis.VERTICAL:
			if p_direction.x != 0 or absi(p_direction.y) != 1:
				return null
			step = p_direction.y
	var count: int = p_state.entries.size()
	var start_index: int = p_state.entries.find(p_from_entry)
	for offset: int in range(1, count):
		var index: int = start_index + step * offset
		if wrap_navigation:
			index = posmod(index, count)
		elif index < 0 or index >= count:
			break
		var candidate: MenuEntryState = p_state.entries[index]
		if can_focus_entry(p_state, candidate):
			return candidate
	return null
