# meta-name: 自定义导航策略
# meta-description: 继承 NavigationPolicy，在 find_candidate() 中按方向选择条目。
@tool
extends NavigationPolicy


##
## 自定义菜单导航策略。
##


## 返回沿 [param p_direction] 从 [param p_from_entry] 移动时要聚焦的候选条目。
## [param p_state] 提供当前页面状态。[br]
## 暂无合适候选时返回 [code]null[/code]。
func find_candidate(
	p_state: MenuState,
	p_from_entry: MenuEntryState,
	p_direction: Vector2i,
) -> MenuEntryState:
	return null
