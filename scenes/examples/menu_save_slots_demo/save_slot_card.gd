extends MenuEntryViewEmbedded


##
## 存档槽位卡片的静态视图。
##
## 只把外层条目状态写回静态子节点（标题与摘要），并在内层展开时为共用决策场景让出高度。
## 分层高亮、内层实例化、焦点、确认与折叠全部由 MenuEntryViewEmbedded 按配置驱动。
## 本脚本不改插件行为，也不在运行时创建任何界面节点。
##


## 待机时的卡片最小高度：标题加一行存档摘要。
const IDLE_MIN_HEIGHT: float = 88.0

## 内层展开后的卡片最小高度：标题下方容纳共用决策场景。
const ACTIVE_MIN_HEIGHT: float = 276.0

## 待机标题颜色。
const TITLE_IDLE_COLOR: Color = Color(0.909804, 0.933333, 0.984314, 1.0)

## 内层展开时的标题颜色。
const TITLE_ACTIVE_COLOR: Color = Color(1, 1, 1, 1)


## 作者场景里的标题 Label，由 _ensure_labels 延迟取引用。
var _title_label: Label = null

## 作者场景里的存档摘要 Label，进入内层时隐藏。
var _summary_label: Label = null


func _init() -> void:
	super._init()
	# MenuEntryViewEmbedded 默认把自身设为 IGNORE（供节点源自动展开的旧演示使用）。
	# 纯静态卡片需要自己接收 presenter 连接的 mouse_entered / gui_input，才能悬停聚焦与点击进入。
	mouse_filter = Control.MOUSE_FILTER_STOP


## 渲染钩子：把条目标题与 value_text 写回静态 Label，并同步待机/展开高度。
func _render_entry_view(p_state: MenuEntryViewState) -> void:
	super._render_entry_view(p_state)
	_ensure_labels()
	if _title_label != null:
		_title_label.text = p_state.label
	if _summary_label != null:
		_summary_label.text = p_state.value_text
	_sync_card_layout()


## 刷新钩子：基类刷新视觉后，再按内层是否活动同步卡片高度与摘要可见性。
func _refresh_visuals() -> void:
	super._refresh_visuals()
	_sync_card_layout()


## 静态子节点由作者场景提供，这里只取引用，不创建控件。
func _ensure_labels() -> void:
	if _title_label == null or not is_instance_valid(_title_label):
		_title_label = get_node_or_null("SlotHeader/SlotText/SlotTitle") as Label
	if _summary_label == null or not is_instance_valid(_summary_label):
		_summary_label = get_node_or_null("SlotHeader/SlotText/SlotSummary") as Label


## 待机只显示标题和摘要，内层活动时隐藏摘要并把卡片撑高，给内层静态实例留出空间。
func _sync_card_layout() -> void:
	_ensure_labels()
	var expanded: bool = is_embedded_active()
	if _summary_label != null:
		_summary_label.visible = not expanded
	if _title_label != null:
		_title_label.add_theme_color_override(
			"font_color", TITLE_ACTIVE_COLOR if expanded else TITLE_IDLE_COLOR
		)
	custom_minimum_size = Vector2(0.0, ACTIVE_MIN_HEIGHT if expanded else IDLE_MIN_HEIGHT)
