extends MenuEntryViewBase


##
## 用于验证条目视图回调的测试视图，不包含具体游戏业务。
##
## 每次绘制都会记录次数与收到的皮肤样式，并显示状态快照中的核心字段。
##


## 收到绘制的次数。
var render_count: int = 0

## 最近一次绘制时收到的皮肤样式。
var received_style: MenuEntryStyle = null


## 记录本次绘制并按统一快照更新一个测试标签。
func _render_entry_view(p_view_state: MenuEntryViewState) -> void:
	render_count += 1
	received_style = _skin_style
	var text_label: Label = get_node_or_null("TextLabel") as Label
	if text_label == null:
		text_label = Label.new()
		text_label.name = "TextLabel"
		add_child(text_label)
	text_label.text = "%s|%s|%s|%s|%s" % [
		p_view_state.label,
		p_view_state.value_text,
		str(p_view_state.focused),
		str(p_view_state.enabled),
		str(p_view_state.using_preview),
	]
