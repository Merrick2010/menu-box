@tool
@icon("res://addons/menu_box/icons/linear_navigation_policy.svg")
class_name LinearNavigationPolicy
extends NavigationPolicy


##
## 线性菜单导航策略，适合纵向主菜单或横向标签栏等单轴列表。
##
## 继承 [NavigationPolicy]。按 [member MenuState.entries] 的存储顺序移动，
## 不使用 [member MenuEntryState.position] 计算距离。[br]
## [member layout_axis] 决定可解析的轴：横向只接受左、右，纵向只接受上、下。
## 另一轴的方向和斜向均没有候选。[br]
## 从起点沿方向逐个检查索引，跳过隐藏、不可聚焦的条目。已禁用条目默认跳过，
## [member can_focus_disabled] 为 true 时可作为候选，但确认仍由会话校验。[br]
## 遇到首个可聚焦条目就返回。开启 [member wrap_navigation] 时沿环形索引查找
## 其余条目，绝不返回起点自身。关闭时在越过首尾后停止。[br]
## 无候选时返回 null。策略只读取状态与自身配置，不修改焦点或发出信号。
##


## 排列轴。
enum LayoutAxis {
	HORIZONTAL, ## 横向排列。左移向索引小处，右移向索引大处。
	VERTICAL, ## 纵向排列。上移向索引小处，下移向索引大处。
}


## 条目的排列轴，默认 [constant LayoutAxis.VERTICAL]。[br]
## 决定哪些单位方向有效，以及方向分量如何转换为索引步长。每次查找时读取当前值。
@export var layout_axis: LayoutAxis = LayoutAxis.VERTICAL

## 到达首尾后是否环回继续查找，默认 [code]true[/code]。[br]
## 开启时用 [code]posmod[/code] 将越界索引折回另一端，仍跳过起点自身。
## 关闭时在首个越界索引处停止，前方没有候选即返回 null。
@export var wrap_navigation: bool = true


## 沿 [param p_direction] 按列表索引顺序返回首个可聚焦条目。[br]
## [param p_state] 是提供有序条目的当前状态。为空，或不能按 id 找到
## [param p_from_entry] 本身时返回 null。[br]
## [param p_from_entry] 是移动起点，不要求可聚焦。查找从相邻索引开始，
## 不会返回起点自身。[br]
## [param p_direction] 必须是通过 [method is_valid_move] 的单位方向，且与
## [member layout_axis] 同轴。索引步长为横向的 x 分量或纵向的 y 分量。
## 不合法、跨轴或斜向时返回 null。[br]
## 逐个检查候选并跳过隐藏、不可聚焦的条目。禁用条目只在
## [member can_focus_disabled] 为 true 时可被返回。[br]
## [member wrap_navigation] 为 true 时沿环形索引检查其余条目。
## 为 false 时只检查前进方向上未越界的条目。[br]
## [b]返回：[/b]首个可聚焦的 [MenuEntryState]。没有候选时返回 null。
## 本方法只读取状态，不修改焦点或发出信号。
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
