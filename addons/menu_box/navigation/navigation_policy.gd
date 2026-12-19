@tool
@icon("res://addons/menu_box/icons/navigation_policy.svg")
class_name NavigationPolicy
extends Resource


##
## 菜单导航策略基类，供 [MenuSession] 在方向移动时解析候选条目。
##
## 策略是可作为资源配置的只读算法：只依据 [MenuState] 的条目集合、起始条目、
## 单位四方向和焦点规则返回一个候选，不修改状态或视图，也不读取输入设备。[br]
## 候选只是建议。会话仍会校验方向、当前焦点和目标能否获得焦点，
## 导航策略本身不提交移动、不发出信号。[br]
## 基类不解析任何方向，[method find_candidate] 总是返回 null。
## 子类按线性、网格或自由空间布局实现具体候选规则。[br]
## 默认跳过禁用条目。需要让禁用条目可获焦时可开启 [member can_focus_disabled]，
## 但确认操作仍由会话拒绝禁用条目。
##


## 是否允许把焦点移到已禁用的条目上，默认 [code]false[/code]。[br]
## 为 [code]true[/code] 时，[method can_focus_entry] 只放宽启用状态。
## 条目仍须可见且 [member MenuEntryState.can_focus] 为真。[br]
## 策略只把本设置用于候选与焦点校验，不直接移动焦点。
## 禁用条目即使获得焦点也仍不能确认，由 [MenuSession] 校验。
@export var can_focus_disabled: bool = false


## 返回沿 [param p_direction] 从 [param p_from_entry] 移动时的候选条目。[br]
## 基类不提供候选，始终返回 [code]null[/code]。本方法不修改状态或发出信号。[br]
## [param p_state] 是提供当前条目集合的页面状态。约定子类要求它非 null，
## 且能在其中找到 [param p_from_entry] 同一对象，否则返回 null。[br]
## [param p_from_entry] 是移动起点，不要求当前可聚焦，但必须是状态中的条目实例。[br]
## [param p_direction] 是单位四方向向量。约定子类用 [method is_valid_move] 校验，
## 方向不合法时返回 null。
func find_candidate(
	p_state: MenuState,
	p_from_entry: MenuEntryState,
	p_direction: Vector2i,
) -> MenuEntryState:
	return null


## 判断 [param p_direction] 是否为合法的单位四方向之一。[br]
## 仅当 [code]abs(x) + abs(y) == 1[/code] 时返回 [code]true[/code]，
## 即只接受上、下、左、右四个单位向量。零向量、斜向和长度不为 1 的向量
## 均返回 [code]false[/code]。[br]
## 只检查向量形状，不读取或修改菜单状态，也不发出信号。
func is_valid_direction(p_direction: Vector2i) -> bool:
	return absi(p_direction.x) + absi(p_direction.y) == 1


## 按本策略的禁用焦点规则判断 [param p_entry] 能否获得焦点。[br]
## [param p_state] 为 null 时返回 [code]false[/code]。否则委托
## [method MenuState.can_focus_entry]，由 [member can_focus_disabled]
## 决定是否接纳禁用条目。[br]
## [param p_entry] 为 null、隐藏或不可聚焦时返回 false。为 true 时还要求它已启用，
## 或本策略允许禁用条目获得焦点。本方法不要求条目已登记在状态中。[br]
## [b]返回：[/b]满足上述条件时返回 [code]true[/code]，否则返回 [code]false[/code]。
## 只读取参数与策略字段，不修改焦点。
func can_focus_entry(p_state: MenuState, p_entry: MenuEntryState) -> bool:
	if p_state == null:
		return false
	return p_state.can_focus_entry(p_entry, can_focus_disabled)


## 判断状态、起始条目与方向是否足以解析一次移动。[br]
## [param p_state] 不能为 null。[br]
## [param p_from_entry] 不能为 null，且 [param p_state] 必须按 id 找到它本身。
## 只与另一个同 id 的条目相等不算有效，起点也不要求可聚焦。[br]
## [param p_direction] 必须通过 [method is_valid_direction]。[br]
## [b]返回：[/b]三项均满足时返回 [code]true[/code]，否则返回 [code]false[/code]。
## 本方法只做校验，不修改状态、不移动焦点，也不发出信号。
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
