@tool
@icon("res://addons/menu_box/icons/navigation_policy.svg")
class_name NavigationPolicy
extends Resource


##
## 菜单导航策略基类。
##
## 导航策略只根据当前状态、起始条目与方向返回候选条目，不修改状态，也不关心输入设备。[br]
## 基类不支持任何方向移动，子类按布局实现具体的候选解析。
##


## 是否允许把焦点移到已禁用的条目上。[br]
## 禁用条目获得焦点后仍然不能确认，具体由会话控制器校验。
@export var can_focus_disabled: bool = false


## 返回沿指定方向移动时的候选条目。[br]
## 基类不提供候选，[param p_state] 或 [param p_from_entry] 无效时子类也应返回 null。
func find_candidate(
	p_state: MenuState,
	p_from_entry: MenuEntryState,
	p_direction: Vector2i,
) -> MenuEntryState:
	return null


## 判断方向是否为合法的单位四方向之一。
func is_valid_direction(p_direction: Vector2i) -> bool:
	return absi(p_direction.x) + absi(p_direction.y) == 1


## 结合本策略的禁用焦点规则，判断条目是否可以获得焦点。
func can_focus_entry(p_state: MenuState, p_entry: MenuEntryState) -> bool:
	if p_state == null:
		return false
	return p_state.can_focus_entry(p_entry, can_focus_disabled)


## 判断状态与起始条目是否可用于解析一次移动。
func is_valid_move(
	p_state: MenuState,
	p_from_entry: MenuEntryState,
	p_direction: Vector2i,
) -> bool:
	if p_state == null or p_from_entry == null:
		return false
	if p_state.find_entry(p_from_entry.id) != p_from_entry:
		return false
	return is_valid_direction(p_direction)
