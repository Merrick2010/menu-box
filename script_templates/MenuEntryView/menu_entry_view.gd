# meta-name: 自定义条目视图
# meta-description: 继承 MenuEntryView，在 _render_entry_view() 中更新条目显示。
@tool
extends MenuEntryView


##
## 自定义菜单条目视图。
##


## 绘制一个菜单条目，按 [param p_view_state] 更新节点或自绘。[br]
## 重写本方法，按快照更新自定义节点或发起自绘。
func _render_entry_view(p_view_state: MenuEntryViewState) -> void:
	pass
