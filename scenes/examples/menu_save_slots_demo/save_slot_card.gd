extends MenuEntryViewEmbedded


##
## 存档槽位卡片的静态展示视图。
##
## 待机时已经完整显示槽位标题、章节、地点与游玩时间，三张卡片都保持展开，不隐藏摘要。[br]
## 被选中后才在摘要下方追加“确认进入 / 取消”区域，选中期间仍保留原摘要供用户核对。
## 分层高亮、内层实例化与键盘操作全部由 [MenuEntryViewEmbedded] 按配置驱动。
## 本脚本只同步静态标签与卡片高度，不在运行时创建任何界面节点。
##


## 待机时的卡片高度：完整显示标题与存档摘要，并留出呼吸空间。
const IDLE_MIN_HEIGHT: float = 112.0

## 确认区出现后的卡片高度：保留摘要并容纳两行确认控件。
const ACTIVE_MIN_HEIGHT: float = 304.0

## 待机标题颜色。
const TITLE_IDLE_COLOR: Color = Color(0.909804, 0.933333, 0.984314, 1.0)

## 选中并等待确认时的标题颜色。
const TITLE_ACTIVE_COLOR: Color = Color(1.0, 1.0, 1.0, 1.0)


## 作者场景里的标题 Label，只保存引用。
var _title_label: Label = null

## 作者场景里的存档摘要 Label，始终可见。
var _summary_label: Label = null

## 作者场景里的操作徽标 Label，随选中状态切换提示。
var _badge_label: Label = null

## 已经安排延迟显形的确认区根节点，用于识别同一个实例，避免重复隐藏。
var _gated_root: Control = null


func _init() -> void:
	super._init()
	# 静态卡片需要自己接收 presenter 连接的 mouse_entered / gui_input。
	mouse_filter = Control.MOUSE_FILTER_STOP


## 渲染钩子：把条目标题与 value_text 写回静态 Label，并同步卡片高度。
func _render_entry_view(p_state: MenuEntryViewState) -> void:
	super._render_entry_view(p_state)
	_cache_labels()
	if _title_label != null:
		_title_label.text = p_state.label
	if _summary_label != null:
		_summary_label.text = p_state.value_text
	_sync_card_layout()


## 刷新钩子：基类更新视觉后，再按是否选中同步卡片高度与徽标。
func _refresh_visuals() -> void:
	super._refresh_visuals()
	_gate_confirmation_until_layout()
	_sync_card_layout()


## 新确认区先完全透明地参与排版，两帧后尺寸稳定再显示，避免第一帧出现巨型折行标签。[br]
## 只约束本示例的卡片外观，不改动插件基类的激活时机或通用内嵌语义。
func _gate_confirmation_until_layout() -> void:
	var root: Control = get_embedded_root()
	if root == null or not is_instance_valid(root):
		_gated_root = null
		return
	if root == _gated_root:
		return
	_gated_root = root
	root.self_modulate.a = 0.0
	_reveal_confirmation.call_deferred(root)


## 等待容器完成两轮排版后恢复不透明度，实例已替换或释放时忽略旧回调。
func _reveal_confirmation(p_root: Control) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_instance_valid(self) or not is_instance_valid(p_root):
		return
	if p_root == get_embedded_root():
		p_root.self_modulate.a = 1.0


## 只读取作者场景的静态子节点引用，不创建控件。
func _cache_labels() -> void:
	if _title_label == null or not is_instance_valid(_title_label):
		_title_label = get_node_or_null("SlotHeader/SlotText/SlotTitle") as Label
	if _summary_label == null or not is_instance_valid(_summary_label):
		_summary_label = get_node_or_null("SlotHeader/SlotText/SlotSummary") as Label
	if _badge_label == null or not is_instance_valid(_badge_label):
		_badge_label = get_node_or_null("SlotHeader/SlotBadge") as Label


## 始终保留完整摘要。选中只改变徽标、标题颜色与高度，让确认区出现在摘要下方。[br]
## 同时立即写入高度，避免容器延迟排版时新出现的确认控件先以畸形尺寸绘制一帧。
func _sync_card_layout() -> void:
	_cache_labels()
	var expanded: bool = is_embedded_active()
	if _summary_label != null:
		_summary_label.visible = true
	if _title_label != null:
		_title_label.add_theme_color_override(
			"font_color", TITLE_ACTIVE_COLOR if expanded else TITLE_IDLE_COLOR
		)
	if _badge_label != null:
		_badge_label.text = "已选中 · 等待确认" if expanded else "ENTER · 选择"
		_badge_label.add_theme_color_override(
			"font_color",
			Color(0.984314, 0.74902, 0.141176, 1.0) if expanded
			else Color(0.368627, 0.917647, 0.831373, 1.0),
		)
	var target_height: float = ACTIVE_MIN_HEIGHT if expanded else IDLE_MIN_HEIGHT
	custom_minimum_size = Vector2(0.0, target_height)
	if not is_equal_approx(size.y, target_height):
		size.y = target_height
