extends MenuShowcaseBase


##
## 原生控件、富文本图标与声音预设说明演示。
##
## 页面、卡片、八个 MenuEntry 与皮肤都声明在主场景的节点和子资源里。脚本只绑定这些节点、
## 配置插件的原生视图工厂、刷新会话值的显示，并处理鼠标开关与两层 Esc 返回。[br]
## 展示器为每个条目创建的 MenuEntryViewNative（含它内部的真实控件）属于插件会话视图，
## 由展示器创建、复用和回收，不属于作者界面声明。[br]
## 方向键移动菜单焦点，Tab 在原生控件间切换。按 M 或右侧按钮切换鼠标许可。[br]
## 声音部分只展示空预设的静音行为与配置方法，不附带也不播放任何音效。
##


## 本演示的页面标识。
const PAGE_ID: StringName = &"native_demo"

## 富文本示例使用的内置图标路径（原始 16 × 16 像素）。
const ICON_PATH: String = "res://addons/menu_box/icons/menu_box.svg"

## 画质下拉框的三个选项。
const QUALITY_OPTIONS: Array[String] = ["精简", "均衡", "高画质"]


## 当前活动会话。
var _session: MenuSession = null

## 上一次刷新时各原生条目的格式化值，用于在写回会话后指出是哪个控件发生了变化。
var _last_values: Dictionary[StringName, String] = {}

## 是否已经记录过一次原生值基线，首次填充列表时不报告最近变化。
var _has_value_baseline: bool = false


## 菜单控制器（场景中的 MenuController）。
@onready var _controller: MenuController = $MenuController

## 菜单展示器（场景中的 MenuPresenter）。
@onready var _presenter: MenuPresenter = $MenuPresenter

## 键盘输入路由器。菜单条目与原生控件都受鼠标开关约束，M 键可切换。
@onready var _router: MenuInputRouter = $MenuInputRouter

## 面板外层的鼠标开关按钮。
@onready var _mouse_toggle: Button = get_node(
	"PageMargin/PageColumn/PageContent/MainRow/NativeValuesPanel/ValuesBox/MouseToggleButton"
)

## 面向用户说明鼠标许可状态的标签。
@onready var _mouse_status_label: Label = get_node(
	"PageMargin/PageColumn/PageContent/MainRow/NativeValuesPanel/ValuesBox/MouseStatusLabel"
)

## 富文本示例标签。
@onready var _rich_label: RichTextLabel = get_node(
	"PageMargin/PageColumn/PageContent/CardsRow/RichTextPanel/RichBox/RichTextSample"
)

## 图标原始尺寸说明标签。
@onready var _icon_size_label: Label = get_node(
	"PageMargin/PageColumn/PageContent/CardsRow/RichTextPanel/RichBox/IconSizeInfo"
)

## 声音预设说明标签。
@onready var _sound_label: Label = get_node(
	"PageMargin/PageColumn/PageContent/CardsRow/SoundPanel/SoundBox/SoundInfo"
)

## 当前所有原生值的摘要。
@onready var _values_label: Label = get_node(
	"PageMargin/PageColumn/PageContent/MainRow/NativeValuesPanel/ValuesBox/NativeValuesLabel"
)

## 最近一次变化或确认的反馈。
@onready var _feedback_label: Label = get_node(
	"PageMargin/PageColumn/PageContent/MainRow/NativeValuesPanel/ValuesBox/NativeFeedbackLabel"
)

## 页脚返回总入口按钮的节点路径（赋给共享外壳的 back_button）。
@onready var _back_to_hub: Button = $PageMargin/PageColumn/PageFooter/BackToHubButton

## 页眉主标题的节点路径（赋给共享外壳的 page_title_label）。
@onready var _page_title: Label = $PageMargin/PageColumn/HeaderRow/TitlesColumn/PageTitle


## 绑定场景声明与插件会话，随后刷新动态显示。
func _ready() -> void:
	back_button = _back_to_hub
	page_title_label = _page_title
	back_button.pressed.connect(_return_to_hub)
	_mouse_toggle.pressed.connect(_on_mouse_toggle_pressed)
	# 只有条目视图工厂仍由脚本提供：它返回的是 MenuPresenter 管理的内部原生视图。
	_presenter.entry_view_factory = _create_native_view
	if not _controller.setup():
		return
	_session = _controller.stack.get_active_session()
	if _session != null:
		_session.changed.connect(_on_session_changed)
	_controller.stack.action_rejected.connect(_on_action_rejected)
	_router.mouse_input_toggled.connect(_on_mouse_input_toggled)
	_on_mouse_input_toggled(_router.mouse_input_enabled)
	_update_icon_size_info()
	_on_session_changed()


## 依据内置图标的实际纹理刷新原始尺寸说明，找不到纹理时保留场景里预置的说明。
func _update_icon_size_info() -> void:
	var texture: Texture2D = load(ICON_PATH) as Texture2D
	if texture == null:
		return
	_icon_size_label.text = "图标原始尺寸：%d × %d px；[img] 标签按原尺寸绘制，不放大填充。" % [
		texture.get_width(),
		texture.get_height(),
	]


## 右侧按钮切换菜单与原生控件的鼠标许可。
func _on_mouse_toggle_pressed() -> void:
	if _router == null:
		return
	_router.mouse_input_enabled = not _router.mouse_input_enabled


## 同步按钮、状态与提示文字。拦截鼠标时键盘和自身带焦点的控件仍可操作。
func _on_mouse_input_toggled(p_enabled: bool) -> void:
	if _mouse_toggle != null:
		_mouse_toggle.text = "关闭鼠标输入  M" if p_enabled else "开启鼠标输入  M"
	if _mouse_status_label != null:
		if p_enabled:
			_mouse_status_label.text = "鼠标输入：已允许 · 可悬停/点击条目，直接编辑原生控件"
			_mouse_status_label.add_theme_color_override("font_color", COLOR_ACCENT)
		else:
			_mouse_status_label.text = "鼠标输入：已拦截（默认）· 键盘与已聚焦控件的按键仍可用"
			_mouse_status_label.add_theme_color_override("font_color", COLOR_WARN)


## M 键只在事件未被聚焦的原生输入控件消费时切换开关，避免干扰文本输入。
func _unhandled_key_input(p_event: InputEvent) -> void:
	var key: InputEventKey = p_event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.keycode != KEY_M and key.physical_keycode != KEY_M:
		return
	get_viewport().set_input_as_handled()
	_on_mouse_toggle_pressed()


## 为条目配置由 MenuPresenter 创建、复用和回收的内部原生视图。
## 这里不把视图加入节点树，也不创建任何作者界面控件。
func _create_native_view(p_entry: MenuEntryState) -> Control:
	var view: MenuEntryViewNative = MenuEntryViewNative.new()
	view.name = "Native_%s" % str(p_entry.id)
	match p_entry.kind:
		&"option_button":
			view.configure(p_entry.kind, 0.0, 2.0, 1.0, QUALITY_OPTIONS)
		&"slider":
			view.configure(&"slider", 0.0, 100.0, 5.0)
		&"spin_box":
			view.configure(&"spin_box", 1.0, 6.0, 1.0)
		&"progress_bar":
			view.configure(&"progress_bar", 0.0, 100.0, 1.0)
		_:
			view.configure(p_entry.kind)
	return view


## 会话值或焦点变化后重新渲染右侧快照。
func _on_session_changed() -> void:
	_refresh_values()


## 把单个原生条目换成易读文本。
func _format_value(p_entry: MenuEntryState) -> String:
	if p_entry == null:
		return "—"
	match p_entry.id:
		&"equip":
			return "携带火把：%s" % ("是" if bool(p_entry.value) else "否")
		&"sound":
			return "环境音：%s" % ("开" if bool(p_entry.value) else "关")
		&"quality":
			var index: int = clampi(int(p_entry.value), 0, QUALITY_OPTIONS.size() - 1)
			return "画质：%s" % QUALITY_OPTIONS[index]
		&"volume":
			return "音量：%d / 100" % int(p_entry.value)
		&"dice":
			return "骰子调整：%d" % int(p_entry.value)
		&"progress":
			return "行囊进度：%d%%" % int(p_entry.value)
		&"name":
			return "角色名：%s" % (str(p_entry.value) if not str(p_entry.value).is_empty() else "（空）")
		_:
			var note: String = str(p_entry.value).replace("\n", " / ")
			return "旅途备注：%s" % (note if not note.is_empty() else "（空）")


## 按会话声明的条目顺序刷新右侧全部值，并保持最近一次反馈文本不被覆盖。
func _refresh_values() -> void:
	if _session == null or _session.state == null or _values_label == null:
		return
	var lines: PackedStringArray = PackedStringArray()
	var current_values: Dictionary[StringName, String] = {}
	for entry: MenuEntryState in _session.state.entries:
		var formatted: String = _format_value(entry)
		current_values[entry.id] = formatted
		lines.append(formatted)
	_values_label.text = "\n".join(lines)
	if _has_value_baseline and _feedback_label != null:
		for entry: MenuEntryState in _session.state.entries:
			var changed_id: StringName = entry.id
			if current_values[changed_id] != _last_values.get(changed_id, ""):
				_feedback_label.text = "最近变化：%s → %s" % [
					_entry_label(changed_id), current_values[changed_id],
				]
				break
	_last_values = current_values
	_has_value_baseline = true


## 禁用条目确认被拒绝时显示原因。
func _on_action_rejected(p_entry_id: StringName, p_reason: MenuResult.RejectionReason) -> void:
	if _feedback_label == null:
		return
	var title: String = _entry_label(p_entry_id)
	var suffix: String = "原因：%s" % str(p_reason)
	if p_reason == MenuResult.RejectionReason.ENTRY_DISABLED:
		suffix = "原因：条目已停用"
	_feedback_label.text = "最近变化：%s 被拒绝 · %s" % [title, suffix]


## 原生控件持有键盘焦点时把 Esc 留给控件退出编辑，其余情况返回总入口。[br]
## 第一次 Esc 只释放原生控件的焦点，焦点回到菜单后再次按 Esc 才离开本演示。
func _is_escape_handled() -> bool:
	if _presenter == null or _session == null or _session.state == null:
		return true
	var focused_view: Control = _presenter.get_view(_session.state.focus_id)
	var native_view: MenuEntryViewNative = focused_view as MenuEntryViewNative
	return native_view == null or not native_view.has_native_focus()


## 取条目展示名（含控件种类说明时截去括号部分）。
func _entry_label(p_entry_id: StringName) -> String:
	if _session != null and _session.state != null:
		var entry: MenuEntryState = _session.get_entry(p_entry_id)
		if entry != null:
			return str(entry.metadata.get(&"label", str(p_entry_id)))
	return str(p_entry_id)
