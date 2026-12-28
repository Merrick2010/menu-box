@tool
@icon("res://addons/menu_box/icons/menu_entry_view_default.svg")
class_name MenuEntryViewDefault
extends MenuEntryView


##
## 内置的通用条目视图。
##
## 展示焦点标记、标题和值，并应用匹配到的条目样式。
## 支持普通文本、完整 BBCode 和内嵌原尺寸图标。
##


## 标题与值的显示模式。
enum DisplayMode {
	PLAIN_TEXT, ## 按普通文本显示，仅识别成对的 [code][img]路径[/img][/code] 图标标记。
	RICH_TEXT, ## 按 Godot BBCode 解析完整富文本，内嵌图片保持其原始尺寸。
}


## 自定义标记的只读几何测量与距离钳制。
const MenuEntryMarkerGeometry = preload(
	"res://addons/menu_box/resources/menu_entry_styles/menu_entry_marker_geometry.gd"
)


@export_group("Display")
## 标题与值的显示方式。[br]
## 纯文本模式不解析其它 BBCode 标签，[code][b]加粗[/b][/code] 会原样显示。[br]
## 富文本模式完整启用 BBCode，可用颜色、粗体、对齐及图片等标签。[br]
## 两种模式都支持 [code][img]res://图标路径[/img][/code]，
## 省略宽高时按纹理原始尺寸显示。修改后立即重绘当前快照。
@export var display_mode: DisplayMode = DisplayMode.PLAIN_TEXT:
	set(p_value):
		if display_mode == p_value:
			return
		display_mode = p_value
		if _view_state != null:
			_render_entry_view(_view_state)

@export_group("Focus Marker")
## 指向视图中已有标记节点的路径，相对本视图解析。[br]
## 叶子节点可以是 [Sprite2D]、[AnimatedSprite2D] 或 [Control]，优先于皮肤贴图和文字。[br]
## 带子节点的子树根优先于皮肤的 [member MenuEntryStyle.focus_marker_scene]。[br]
## 只有该条目聚焦时显示，失焦只隐藏，不销毁、不恢复原始位置。更换路径时恢复原节点状态。
@export var focus_marker_node_path: NodePath = ^"":
	set(p_value):
		if focus_marker_node_path == p_value:
			return
		focus_marker_node_path = p_value
		if _row != null:
			_refresh_visuals()


## 未匹配到皮肤或样式未提供对应面板时使用的普通面板。
var _normal_style: StyleBoxFlat

## 未匹配到皮肤或样式未提供对应面板时使用的焦点面板。
var _focused_style: StyleBoxFlat

## 未匹配到皮肤或样式未提供对应面板时使用的禁用面板。
var _disabled_style: StyleBoxFlat

## 皮肤关闭面板绘制时使用的透明样式。
var _empty_style: StyleBoxEmpty

## 包裹整行的边距容器，用于应用 MenuEntryStyle 的内边距。
var _margin: MarginContainer

## 不参与最小尺寸计算的二维内容宿主。[br]
## 内容由外层视图裁切，外层可用任意较小的尺寸显示条目。
var _content_host: Node2D = null

## 横向排列焦点标记、标题和值的行容器。
var _row: HBoxContainer

## 显示焦点标记的标签。[br]
## 皮肤把 focus_marker 设为空时隐藏。
var _arrow_label: Label

## 显示焦点图标并替代文字标记的纹理矩形。
var _focus_icon: TextureRect

## 显示标题文本的标签。
var _name_label: Label

## 显示右侧值文本的标签。
var _value_label: Label

## 富文本或内嵌图标模式显示标题的控件。[br]
## 普通纯文本模式隐藏本控件，继续使用 [member _name_label]。
var _rich_name_label: RichTextLabel

## 富文本或内嵌图标模式显示值的控件。[br]
## 普通纯文本模式隐藏本控件，继续使用 [member _value_label]。
var _rich_value_label: RichTextLabel

## 摆放项是否覆盖固定焦点标记区域。
var _placement_marker_override: bool = false

## 摆放项给出的固定焦点标记矩形。[br]
## 尺寸为零表示关闭固定区域。
var _placement_marker_rect: Rect2 = Rect2()

## MenuSkin 传入的全局最小尺寸限制。
var _global_minimum_limit: Vector2 = Vector2.ZERO

## MenuSkin 传入的全局最大尺寸限制，零分量不限制。
var _global_maximum_limit: Vector2 = Vector2.ZERO

## 本视图最近一次写入的最小尺寸，用来识别外部直接设置的覆盖。
var _managed_minimum_size: Vector2 = Vector2.ZERO

## 外部是否直接设置过最小尺寸；直接设置后持续生效，直到显式清除。
var _has_minimum_size_override: bool = false

## 外部直接设置的最小尺寸，未锚定上下限前的原始值。
var _minimum_size_override: Vector2 = Vector2.ZERO

## 当前生效的固定焦点标记矩形。[br]
## 空矩形表示仍使用行内标记。
var _active_marker_rect: Rect2 = Rect2()

## 固定标记模式下为标题让出横向空间的占位节点。
var _marker_spacer: Control

## 固定标记当前使用的文字，与行内标记共享皮肤值。
var _marker_text: String = ""

## 固定标记当前使用的图标。[br]
## 非 null 时优先于文字。
var _marker_icon: Texture2D = null

## 固定标记当前使用的颜色，禁用时取禁用标记色。
var _marker_color: Color = Color.WHITE

## 固定标记当前使用的字体，null 表示主题默认字体。
var _marker_font: Font = null

## 固定标记当前使用的字号，零表示内置字号。
var _marker_font_size: int = 26

## 按布局创建的场景标记宿主，未用到自定义标记时不创建。
var _marker_overlay: Node2D = null

## 当前皮肤场景创建的唯一运行时实例。
var _marker_scene_instance: Node = null

## 产生当前实例的场景资源，用来在样式更换时释放旧实例。
var _marker_scene_source: PackedScene = null

## 当前场景根相对标记宿主的本机视觉边界。
var _marker_scene_bounds: Rect2 = Rect2()

## 当前接管的既有标记节点。
var _existing_marker: CanvasItem = null

## 接管前标记的可见性，释放时恢复。
var _existing_marker_visible: bool = true

## 接管前标记的本机位置，释放时恢复。
var _existing_marker_position: Vector2 = Vector2.ZERO

## 最近一次布局时对行内文字或贴图施加的水平位移。
var _inline_marker_offset: float = 0.0

## 行内位移对应的控件，容器重新排序时据此重新计算。
var _inline_marker_control: Control = null

## 容器排版给出的标记基准横坐标。
var _inline_marker_base_x: float = 0.0

## 最近实际施加到行内标记的横坐标，用于在重排时复原。
var _inline_marker_applied_x: float = 0.0

## 是否已经排队等待布局刷新，避免同一帧重复计算。
var _marker_layout_queued: bool = false


## 构建子节点并刷新一次运行时或编辑器外观。
func _init() -> void:
	super()
	custom_minimum_size = Vector2(420.0, 56.0)
	_managed_minimum_size = custom_minimum_size
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	focus_mode = Control.FOCUS_NONE
	_normal_style = _build_style(
		Color(0.12, 0.12, 0.12, 0.95),
		Color(0.38, 0.38, 0.38, 0.9),
		2,
	)
	_focused_style = _build_style(
		Color(0.22, 0.22, 0.22, 1.0),
		Color(0.9, 0.9, 0.9, 1.0),
		3,
	)
	_disabled_style = _build_style(
		Color(0.08, 0.08, 0.08, 0.7),
		Color(0.25, 0.25, 0.25, 0.7),
		2,
	)
	_empty_style = StyleBoxEmpty.new()
	_margin = MarginContainer.new()
	_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_margin.add_theme_constant_override("margin_left", 18)
	_margin.add_theme_constant_override("margin_right", 18)
	_margin.add_theme_constant_override("margin_top", 10)
	_margin.add_theme_constant_override("margin_bottom", 10)
	_row = HBoxContainer.new()
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_row.add_theme_constant_override("separation", 12)
	_marker_spacer = Control.new()
	_marker_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marker_spacer.visible = false
	_arrow_label = Label.new()
	_arrow_label.custom_minimum_size = Vector2(24.0, 0.0)
	_arrow_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_arrow_label.add_theme_font_size_override("font_size", 26)
	_focus_icon = TextureRect.new()
	_focus_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_focus_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_focus_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_focus_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_focus_icon.visible = false
	_name_label = Label.new()
	_name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_name_label.add_theme_font_size_override("font_size", 28)
	_value_label = Label.new()
	_value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_value_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_value_label.add_theme_font_size_override("font_size", 24)
	_row.add_child(_focus_icon)
	_row.add_child(_arrow_label)
	_row.add_child(_name_label)
	_row.add_child(_value_label)
	_row.sort_children.connect(_schedule_marker_layout)
	tree_entered.connect(_schedule_marker_layout)
	_margin.add_child(_row)
	# PanelContainer 只把 Control 子节点计入自然尺寸。这里用 Node2D 作为
	# 内容宿主，使外层可以低于内部文字和控件的自然尺寸，再由视图裁切内容。
	_content_host = Node2D.new()
	_content_host.name = &"ContentHost"
	_content_host.add_child(_margin)
	add_child(_content_host)
	clip_contents = true
	resized.connect(_sync_content_layout)
	_sync_content_layout()
	_refresh_visuals()
	_refresh_standalone_preview()


## 返回当前面板样式的四边内容内缩：x 左、y 上、z 右、w 下。[br]
## 未显式设置内容边距时，StyleBox 会按自身边框宽度自动留边。
func _panel_content_margins() -> Vector4:
	var panel_style: StyleBox = get_theme_stylebox(&"panel")
	if panel_style == null:
		return Vector4.ZERO
	return Vector4(
		maxf(panel_style.get_margin(SIDE_LEFT), 0.0),
		maxf(panel_style.get_margin(SIDE_TOP), 0.0),
		maxf(panel_style.get_margin(SIDE_RIGHT), 0.0),
		maxf(panel_style.get_margin(SIDE_BOTTOM), 0.0),
	)


## 把排版容器固定到当前外框的有效显示区。[br]
## 容器仍按内容自然尺寸计算自身大小。小于自然尺寸时由外层裁切，不溢出。
func _sync_content_layout() -> void:
	if _margin == null or _content_host == null:
		return
	var inset: Vector4 = _panel_content_margins()
	_content_host.position = Vector2.ZERO
	_margin.position = Vector2(inset.x, inset.y)
	_margin.size = Vector2(
		maxf(size.x - inset.x - inset.z, 0.0),
		maxf(size.y - inset.y - inset.w, 0.0),
	)


## 返回不计尺寸上限约束时的内容自然尺寸，供自由摆放布局自动决定宽高。[br]
## 实际控件可被强制缩小到自然尺寸以下。本方法只读，不改变当前大小。
func get_natural_size() -> Vector2:
	var inset: Vector4 = _panel_content_margins()
	var natural: Vector2 = _margin.get_combined_minimum_size() + Vector2(
		inset.x + inset.z, inset.y + inset.w
	)
	if _skin_style != null:
		return natural.max(_skin_style.minimum_size)
	return natural.max(Vector2(420.0, 56.0))


## 保存展示器给定的样式，重新布置三个文本标签，再按当前快照重绘。[br]
## [param p_style] 为 null 时恢复内置外观。
func apply_skin_style(p_style: MenuEntryStyle) -> void:
	_skin_style = p_style
	_apply_skin_layout()
	if _view_state != null:
		_render_entry_view(_view_state)


## 把快照中的标题与值写入对应模式的控件，并按当前皮肤决定是否显示值。[br]
## [param p_view_state] 是基类刚生成的快照，保证非 null。[br]
## 富文本模式使用 RichTextLabel 解析 BBCode。纯文本模式通常使用 Label，[br]
## 只有文本含有效内嵌图标标记时才改用 RichTextLabel，其余标签仍按字面显示。
func _render_entry_view(p_view_state: MenuEntryViewState) -> void:
	var use_rich_name: bool = (
		display_mode == DisplayMode.RICH_TEXT
		or _has_inline_icon(p_view_state.label)
	)
	var use_rich_value: bool = (
		display_mode == DisplayMode.RICH_TEXT
		or _has_inline_icon(p_view_state.value_text)
	)
	if use_rich_name or use_rich_value:
		_ensure_rich_labels()
	_name_label.visible = not use_rich_name
	_name_label.text = p_view_state.label if not use_rich_name else ""
	if _rich_name_label != null:
		_rich_name_label.visible = use_rich_name
		_rich_name_label.text = ""
		if use_rich_name:
			_rich_name_label.text = _format_display_text(p_view_state.label)
	var should_show_value: bool = not p_view_state.value_text.is_empty()
	if _skin_style != null:
		should_show_value = should_show_value and _skin_style.show_value
	_value_label.visible = should_show_value and not use_rich_value
	_value_label.text = p_view_state.value_text if not use_rich_value else ""
	if _rich_value_label != null:
		_rich_value_label.visible = should_show_value and use_rich_value
		_rich_value_label.text = ""
		if should_show_value and use_rich_value:
			_rich_value_label.text = _format_display_text(p_view_state.value_text)
	_refresh_visuals()


## 创建一个不抢焦点、不滚动且随内容调整高度的富文本控件。[br]
## 鼠标事件交给外层面板处理，字体、字号和颜色由布局刷新统一设置。
func _create_rich_label() -> RichTextLabel:
	var label: RichTextLabel = RichTextLabel.new()
	label.bbcode_enabled = true
	label.fit_content = true
	label.scroll_active = false
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.selection_enabled = false
	label.context_menu_enabled = false
	label.shortcut_keys_enabled = false
	label.focus_mode = Control.FOCUS_NONE
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	label.visible = false
	return label


## 按需创建并加入标题与值的富文本控件，无返回值。[br]
## 普通纯文本视图不创建额外子节点，保持原有布局与节点数量。[br]
## 只在第一次进入富文本或含图标显示时创建，此后复用到纯文本模式隐藏。
func _ensure_rich_labels() -> void:
	var created: bool = false
	if _rich_name_label == null:
		_rich_name_label = _create_rich_label()
		_rich_name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_row.add_child(_rich_name_label)
		_row.move_child(_rich_name_label, _name_label.get_index() + 1)
		created = true
	if _rich_value_label == null:
		_rich_value_label = _create_rich_label()
		_rich_value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_row.add_child(_rich_value_label)
		_row.move_child(_rich_value_label, _value_label.get_index() + 1)
		created = true
	if created:
		_apply_skin_layout()


## 判断纯文本是否含有成对且路径非空的 [code][img]路径[/img][/code]。[br]
## [param p_text] 是待显示的原始文本。仅在纯文本模式下用于决定是否启用富文本控件。
func _has_inline_icon(p_text: String) -> bool:
	var start: int = p_text.find("[img]")
	if start < 0:
		return false
	var end: int = p_text.find("[/img]", start + 5)
	if end < 0:
		return false
	var path: String = p_text.substr(start + 5, end - start - 5)
	return not path.is_empty() and not path.contains("[") and not path.contains("]")


## 按当前显示模式生成控件文本。[br]
## [param p_text] 是条目标题或值的原始字符串。[br]
## 富文本模式原样返回。纯文本模式转义所有标签，仅把有效图片标记转换为 BBCode。
func _format_display_text(p_text: String) -> String:
	if display_mode == DisplayMode.RICH_TEXT:
		return p_text
	var output: String = ""
	var cursor: int = 0
	while cursor < p_text.length():
		var start: int = p_text.find("[img]", cursor)
		if start < 0:
			break
		var end: int = p_text.find("[/img]", start + 5)
		if end < 0:
			break
		var path: String = p_text.substr(start + 5, end - start - 5)
		if path.is_empty() or path.contains("[") or path.contains("]"):
			output += p_text.substr(cursor, start + 5 - cursor).replace("[", "[lb]")
			cursor = start + 5
			continue
		output += p_text.substr(cursor, start - cursor).replace("[", "[lb]")
		output += "[img]" + path + "[/img]"
		cursor = end + 6
	output += p_text.substr(cursor).replace("[", "[lb]")
	return output


## 把当前样式的布局与字体写到内部容器和标签。[br]
## 无皮肤时逐项恢复内置外观。[br]
## 只修改本实例的节点级覆盖和最小尺寸。
func _apply_skin_layout() -> void:
	var min_size: Vector2 = Vector2(420.0, 56.0)
	var left: int = 18
	var right: int = 18
	var top: int = 10
	var bottom: int = 10
	var separation: int = 12
	var marker: String = ">"
	var marker_width: float = 24.0
	var icon_texture: Texture2D = null
	var icon_extent: Vector2 = Vector2(24.0, 24.0)
	var name_align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT
	var value_align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_RIGHT
	var name_font: Font = null
	var value_font: Font = null
	var marker_font: Font = null
	var name_size: int = 28
	var value_size: int = 24
	var marker_size: int = 26
	if _skin_style != null:
		min_size = _skin_style.minimum_size
		left = _skin_style.padding_left
		right = _skin_style.padding_right
		top = _skin_style.padding_top
		bottom = _skin_style.padding_bottom
		separation = _skin_style.content_separation
		marker = _skin_style.focus_marker
		marker_width = _skin_style.marker_min_width
		icon_texture = _skin_style.focus_icon
		icon_extent = _skin_style.focus_icon_size
		name_align = _skin_style.name_alignment
		value_align = _skin_style.value_alignment
		name_font = _skin_style.name_font
		value_font = _skin_style.value_font
		marker_font = _skin_style.marker_font
		name_size = _skin_style.name_font_size
		value_size = _skin_style.value_font_size
		marker_size = _skin_style.marker_font_size
	var fixed_rect: Rect2 = _resolve_marker_rect()
	var fixed_enabled: bool = fixed_rect.size.x > 0.0 and fixed_rect.size.y > 0.0
	_active_marker_rect = fixed_rect if fixed_enabled else Rect2()
	_marker_spacer.visible = fixed_enabled
	if fixed_enabled and _marker_spacer.get_parent() == null:
		_row.add_child(_marker_spacer)
		_row.move_child(_marker_spacer, 0)
	elif not fixed_enabled and _marker_spacer.get_parent() == _row:
		_row.remove_child(_marker_spacer)
	_marker_spacer.custom_minimum_size = Vector2(
		maxf(fixed_rect.end.x - float(left), 0.0) if fixed_enabled else 0.0,
		0.0,
	)
	_apply_custom_size_limits(min_size)
	_margin.add_theme_constant_override("margin_left", left)
	_margin.add_theme_constant_override("margin_right", right)
	_margin.add_theme_constant_override("margin_top", top)
	_margin.add_theme_constant_override("margin_bottom", bottom)
	_row.add_theme_constant_override("separation", separation)
	_arrow_label.custom_minimum_size = Vector2(marker_width, 0.0)
	_focus_icon.texture = icon_texture
	_focus_icon.visible = not fixed_enabled and icon_texture != null
	_focus_icon.custom_minimum_size = Vector2(maxf(icon_extent.x, 0.0), maxf(icon_extent.y, 0.0))
	_arrow_label.visible = not fixed_enabled and not _focus_icon.visible and not marker.is_empty()
	_name_label.horizontal_alignment = name_align
	_value_label.horizontal_alignment = value_align
	_apply_label_font(_arrow_label, marker_font, marker_size)
	_apply_label_font(_name_label, name_font, name_size)
	_apply_label_font(_value_label, value_font, value_size)
	if _rich_name_label != null:
		_apply_rich_font(_rich_name_label, name_font, name_size)
		_rich_name_label.horizontal_alignment = name_align
	if _rich_value_label != null:
		_apply_rich_font(_rich_value_label, value_font, value_size)
		_rich_value_label.horizontal_alignment = value_align


## 为 [param p_label] 设置字体与字号。[br]
## 字体为 null 时移除字体覆盖。[br]
## [param p_size] 为正数时写入标签覆盖项，否则移除字号覆盖并继承外层主题。
func _apply_label_font(p_label: Label, p_font: Font, p_size: int) -> void:
	if p_font == null:
		p_label.remove_theme_font_override("font")
	else:
		p_label.add_theme_font_override("font", p_font)
	if p_size > 0:
		p_label.add_theme_font_size_override("font_size", p_size)
	else:
		p_label.remove_theme_font_size_override("font_size")


## 为 [param p_label] 设置普通文字使用的字体与字号。[br]
## 字体为 null 时移除字体覆盖。[br]
## [param p_size] 为正数时写入富文本控件的普通字号，不改变 BBCode 内的字号标签，否则移除普通字号覆盖。
func _apply_rich_font(p_label: RichTextLabel, p_font: Font, p_size: int) -> void:
	if p_font == null:
		p_label.remove_theme_font_override("normal_font")
	else:
		p_label.add_theme_font_override("normal_font", p_font)
	if p_size > 0:
		p_label.add_theme_font_size_override("normal_font_size", p_size)
	else:
		p_label.remove_theme_font_size_override("normal_font_size")


## 创建一套新的圆角面板样式，供 [method _init] 初始化三种状态使用。[br]
## [param p_background] 是背景色，写入 [member StyleBoxFlat.bg_color]。[br]
## [param p_border] 是四边边框颜色，写入 [member StyleBoxFlat.border_color]。[br]
## [param p_border_width] 同时用作上、下、左、右四条边框的宽度。[br]
## 四角圆角半径固定为 8，不读取 Theme。无信号或其它状态副作用。[br]
## [b]返回：[/b]每次调用都新建的独立 [StyleBoxFlat]，调用方负责其生命周期。
func _build_style(
	p_background: Color,
	p_border: Color,
	p_border_width: int,
) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = p_background
	style.border_color = p_border
	style.border_width_left = p_border_width
	style.border_width_top = p_border_width
	style.border_width_right = p_border_width
	style.border_width_bottom = p_border_width
	style.corner_radius_top_left = 8
	style.corner_radius_top_right = 8
	style.corner_radius_bottom_left = 8
	style.corner_radius_bottom_right = 8
	return style


## 根据本地焦点、可用状态和当前皮肤刷面板、标记与文字颜色。[br]
## 无皮肤时保持原有配色。[br]
## 有皮肤时读取 MenuEntryStyle，未设置面板样式则回退内置样式。
## 每次调用只更新节点覆盖项，不重建节点，也不改菜单状态。
func _refresh_visuals() -> void:
	var show_panel: bool = true
	if _skin_style != null:
		show_panel = _skin_style.show_panel
	if not show_panel:
		add_theme_stylebox_override("panel", _empty_style)
	elif _skin_style != null and _is_focused and _skin_style.focused_panel != null:
		add_theme_stylebox_override("panel", _skin_style.focused_panel)
	elif _skin_style != null and _is_enabled and _skin_style.normal_panel != null:
		add_theme_stylebox_override("panel", _skin_style.normal_panel)
	elif _skin_style != null and not _is_enabled and _skin_style.disabled_panel != null:
		add_theme_stylebox_override("panel", _skin_style.disabled_panel)
	elif _is_focused:
		add_theme_stylebox_override("panel", _focused_style)
	elif _is_enabled:
		add_theme_stylebox_override("panel", _normal_style)
	else:
		add_theme_stylebox_override("panel", _disabled_style)
	var marker: String = ">"
	var marker_color: Color = Color(0.85, 0.85, 0.85)
	var name_color: Color = Color(0.92, 0.92, 0.92)
	var value_color: Color = Color(0.72, 0.72, 0.72)
	if _skin_style != null:
		marker = _skin_style.focus_marker
		marker_color = _skin_style.marker_color
		name_color = _skin_style.name_color
		value_color = _skin_style.value_color
	var marker_kind: StringName = _marker_source_kind()
	_sync_existing_marker()
	_sync_marker_scene(marker_kind)
	var fixed_marker: bool = _active_marker_rect.size.x > 0.0 and _active_marker_rect.size.y > 0.0
	var base_marker_width: float = 24.0
	if _skin_style != null:
		base_marker_width = _skin_style.marker_min_width
	_arrow_label.custom_minimum_size.x = base_marker_width
	if fixed_marker:
		_focus_icon.visible = false
		_arrow_label.visible = false
	elif marker_kind == &"texture":
		_focus_icon.visible = true
		_arrow_label.visible = false
	elif marker_kind == &"text":
		_focus_icon.visible = false
		_arrow_label.visible = true
	elif marker_kind == &"scene" or marker_kind == &"node" or marker_kind == &"subtree":
		_focus_icon.visible = false
		if (
			marker_kind == &"scene"
			and _marker_scene_instance != null
			and _marker_scene_bounds.size.x > 0.0
		):
			_arrow_label.custom_minimum_size.x = maxf(base_marker_width, _marker_scene_bounds.size.x)
		# 空文字的可见标签只占位，不显示内置箭头。
		_arrow_label.visible = _arrow_label.custom_minimum_size.x > 0.0
	else:
		_focus_icon.visible = false
		_arrow_label.visible = false
	if _focus_icon.visible:
		_focus_icon.modulate = Color(1.0, 1.0, 1.0, 1.0 if _is_focused else 0.0)
		_arrow_label.text = ""
	elif marker_kind == &"text":
		_arrow_label.text = marker if _is_focused else " "
	else:
		_arrow_label.text = ""
	if not _is_enabled:
		marker_color = Color(0.45, 0.45, 0.45)
		name_color = Color(0.45, 0.45, 0.45)
		value_color = Color(0.4, 0.4, 0.4)
		if _skin_style != null:
			marker_color = _skin_style.marker_disabled_color
			name_color = _skin_style.name_disabled_color
			value_color = _skin_style.value_disabled_color
	elif _is_focused:
		name_color = Color(1.0, 1.0, 1.0)
		value_color = Color(0.9, 0.9, 0.9)
		if _skin_style != null:
			name_color = _skin_style.name_focused_color
			value_color = _skin_style.value_focused_color
	_arrow_label.add_theme_color_override("font_color", marker_color)
	_name_label.add_theme_color_override("font_color", name_color)
	_value_label.add_theme_color_override("font_color", value_color)
	if _rich_name_label != null:
		_rich_name_label.add_theme_color_override("default_color", name_color)
	if _rich_value_label != null:
		_rich_value_label.add_theme_color_override("default_color", value_color)
	_marker_text = marker
	_marker_icon = _skin_style.focus_icon if _skin_style != null else null
	_marker_font = _skin_style.marker_font if _skin_style != null else null
	_marker_font_size = 26
	if _skin_style != null and _skin_style.marker_font_size > 0:
		_marker_font_size = _skin_style.marker_font_size
	_marker_color = marker_color
	_schedule_marker_layout()
	_sync_content_layout()
	queue_redraw()


## 接收展示器的皮肤全局尺寸限制，局部样式可逐轴覆盖。[br]
## [param p_minimum] 与 [param p_maximum] 的零分量分别表示不设下限、没有上限。
func apply_control_size_limits(p_minimum: Vector2, p_maximum: Vector2) -> void:
	_global_minimum_limit = Vector2(maxf(p_minimum.x, 0.0), maxf(p_minimum.y, 0.0))
	_global_maximum_limit = Vector2(maxf(p_maximum.x, 0.0), maxf(p_maximum.y, 0.0))
	_apply_skin_layout()
	if _view_state != null:
		_render_entry_view(_view_state)


## 返回解析了局部样式与皮肤全局值后的控件最小宽高，零分量不设下限。
func get_control_size_minimum() -> Vector2:
	var local: Vector2 = _skin_style.control_min_size if _skin_style != null else Vector2.ZERO
	var standalone: bool = _skin_style != null and _skin_style.override_control_size_limits
	return Vector2(
		maxf(local.x if standalone else (local.x if local.x > 0.0 else _global_minimum_limit.x), 0.0),
		maxf(local.y if standalone else (local.y if local.y > 0.0 else _global_minimum_limit.y), 0.0),
	)


## 返回解析了局部样式与皮肤全局值后的控件最大宽高，零分量无上限。
func get_control_size_maximum() -> Vector2:
	var local: Vector2 = _skin_style.control_max_size if _skin_style != null else Vector2.ZERO
	var standalone: bool = _skin_style != null and _skin_style.override_control_size_limits
	return Vector2(
		maxf(local.x if standalone else (local.x if local.x > 0.0 else _global_maximum_limit.x), 0.0),
		maxf(local.y if standalone else (local.y if local.y > 0.0 else _global_maximum_limit.y), 0.0),
	)


## 由摆放项传入固定标记覆盖。[br]
## [param p_rect] 宽高非正时等同关闭固定区域。
func apply_focus_marker_override(p_enabled: bool, p_rect: Rect2) -> void:
	if _placement_marker_override == p_enabled and _placement_marker_rect == p_rect:
		return
	_placement_marker_override = p_enabled
	_placement_marker_rect = p_rect
	_apply_skin_layout()


## 清除摆放项的固定标记覆盖，恢复当前皮肤或内置行内标记。
func clear_focus_marker_override() -> void:
	if not _placement_marker_override:
		return
	_placement_marker_override = false
	_placement_marker_rect = Rect2()
	_apply_skin_layout()


## 返回摆放项或皮肤选定的固定标记矩形。[br]
## 没有启用时为空矩形。
func _resolve_marker_rect() -> Rect2:
	if _placement_marker_override:
		if _placement_marker_rect.size.x > 0.0 and _placement_marker_rect.size.y > 0.0:
			return _placement_marker_rect
		return Rect2()
	if _skin_style != null:
		return _skin_style.focus_marker_rect
	return Rect2()


## 把基础最小尺寸夹取到最终上下限。[br]
## 上限优先于下限，零上限不限制。
## 调用方直接设置的最小尺寸优先于样式基础值，仍受全局与局部控件限制约束。[br]
## 展示器重复应用相同或不同的样式、改变焦点与全局限制都不会丢失该外部设置。
func _apply_custom_size_limits(p_base_minimum: Vector2) -> void:
	if not custom_minimum_size.is_equal_approx(_managed_minimum_size):
		_minimum_size_override = custom_minimum_size
		_has_minimum_size_override = true
	var floor_size: Vector2 = (
		_minimum_size_override if _has_minimum_size_override else p_base_minimum
	)
	var minimum_limit: Vector2 = get_control_size_minimum()
	var maximum_limit: Vector2 = get_control_size_maximum()
	floor_size.x = maxf(floor_size.x, minimum_limit.x)
	floor_size.y = maxf(floor_size.y, minimum_limit.y)
	if maximum_limit.x > 0.0:
		floor_size.x = minf(floor_size.x, maximum_limit.x)
	if maximum_limit.y > 0.0:
		floor_size.y = minf(floor_size.y, maximum_limit.y)
	custom_minimum_size = Vector2(maxf(floor_size.x, 0.0), maxf(floor_size.y, 0.0))
	_managed_minimum_size = custom_minimum_size


## 清除通过 [member Control.custom_minimum_size] 直接设置的最小尺寸覆盖。[br]
## 清除后立即恢复当前样式的基础值，并继续服从全局与局部控件限制。
func clear_minimum_size_override() -> void:
	if not _has_minimum_size_override:
		return
	_has_minimum_size_override = false
	_minimum_size_override = Vector2.ZERO
	_apply_skin_layout()


## 返回当前最高优先级的标记来源。[br]
## 顺序为文字、贴图、单个已有节点、[PackedScene]、已有子树根。后列覆盖前列。
func _marker_source_kind() -> StringName:
	var existing: CanvasItem = _resolve_existing_marker()
	if existing != null and existing.get_child_count() > 0:
		return &"subtree"
	if _skin_style != null and _skin_style.focus_marker_scene != null:
		return &"scene"
	if existing != null:
		return &"node"
	if _skin_style != null and _skin_style.focus_icon != null:
		return &"texture"
	var text: String = _skin_style.focus_marker if _skin_style != null else ">"
	return &"text" if not text.is_empty() else &"none"


## 解析视图内已有的自定义标记。拒绝空路径、非画布节点和视图祖先，避免反向控制自身。
func _resolve_existing_marker() -> CanvasItem:
	if focus_marker_node_path.is_empty():
		return null
	var node: Node = get_node_or_null(focus_marker_node_path)
	if node == null or node == self or not (node is CanvasItem):
		return null
	if node.is_ancestor_of(self):
		return null
	return node as CanvasItem


## 接管或释放已有标记，记录其原始可见性和位置。[br]
## 聚焦时显示于原位置，失焦隐藏但不销毁。路径更换后恢复先前节点。
func _sync_existing_marker() -> void:
	var candidate: CanvasItem = _resolve_existing_marker()
	if candidate != _existing_marker:
		_restore_existing_marker()
		_existing_marker = candidate
		if candidate != null:
			_existing_marker_visible = candidate.visible
			_existing_marker_position = candidate.position
	if _existing_marker == null:
		return
	_existing_marker.visible = _is_focused
	if not _is_focused:
		return
	_existing_marker.position = _existing_marker_position


## 恢复被接管节点的原始位置和可见性。没有接管节点时不做事。
func _restore_existing_marker() -> void:
	if _existing_marker == null or not is_instance_valid(_existing_marker):
		_existing_marker = null
		return
	_existing_marker.position = _existing_marker_position
	_existing_marker.visible = _existing_marker_visible
	_existing_marker = null


## 按需创建或释放 PackedScene 标记实例。[br]
## 只有来源真正选中且本视图已聚焦时实例化。同一个视图、同一个场景始终复用。
func _sync_marker_scene(p_kind: StringName) -> void:
	var target_scene: PackedScene = null
	if _skin_style != null:
		target_scene = _skin_style.focus_marker_scene
	if target_scene != _marker_scene_source:
		_dispose_marker_scene()
		_marker_scene_source = target_scene
	elif _marker_scene_instance != null and not is_instance_valid(_marker_scene_instance):
		_marker_scene_instance = null
	if target_scene == null:
		return
	if p_kind == &"scene" and _is_focused and _marker_scene_instance == null:
		_ensure_marker_overlay()
		var instance: Node = target_scene.instantiate()
		if instance != null:
			_marker_scene_instance = instance
			_marker_overlay.add_child(instance)
			_marker_scene_bounds = MenuEntryMarkerGeometry.visual_bounds(instance, self)
			_marker_overlay.visible = true
	if _marker_overlay != null:
		_marker_overlay.visible = _is_focused and p_kind == &"scene" and _marker_scene_instance != null


## 延迟创建运行时宿主，不把它写入原场景。
func _ensure_marker_overlay() -> void:
	if _marker_overlay != null and is_instance_valid(_marker_overlay):
		return
	_marker_overlay = Node2D.new()
	_marker_overlay.name = &"FocusMarkerOverlay"
	add_child(_marker_overlay)


## 释放当前场景实例。它只属于当前视图，不触碰磁盘资源。
func _dispose_marker_scene() -> void:
	if _marker_scene_instance != null and is_instance_valid(_marker_scene_instance):
		if _marker_scene_instance.get_parent() != null:
			_marker_scene_instance.get_parent().remove_child(_marker_scene_instance)
		_marker_scene_instance.queue_free()
	_marker_scene_instance = null
	_marker_scene_source = null
	_marker_scene_bounds = Rect2()
	if _marker_overlay != null and is_instance_valid(_marker_overlay):
		_marker_overlay.visible = false


## 把标记真实边界应用到标题和布局。同一帧只排队一次。
func _schedule_marker_layout() -> void:
	if _marker_layout_queued or not is_inside_tree():
		return
	_marker_layout_queued = true
	call_deferred("_update_marker_layout")


## 取得标题实际可见文字的局部矩形，忽略填充空白供距离钳制使用。[br]
## 文本为空或不可见时返回空矩形，禁用状态不影响测量。
func _title_visual_rect() -> Rect2:
	if _rich_name_label != null and _rich_name_label.visible:
		var rich_rect: Rect2 = _control_rect_in_self(_rich_name_label)
		var rich_width: float = clampf(float(_rich_name_label.get_content_width()), 0.0, rich_rect.size.x)
		if rich_width <= 0.0:
			return Rect2()
		var extra: float = rich_rect.size.x - rich_width
		var rich_left: float = rich_rect.position.x
		if _rich_name_label.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER:
			rich_left += extra * 0.5
		elif _rich_name_label.horizontal_alignment == HORIZONTAL_ALIGNMENT_RIGHT:
			rich_left += extra
		return Rect2(rich_left, rich_rect.position.y, rich_width, rich_rect.size.y)
	if _name_label.visible and not _name_label.text.is_empty():
		var label_rect: Rect2 = _control_rect_in_self(_name_label)
		var font: Font = _name_label.get_theme_font("font")
		var font_size: int = _name_label.get_theme_font_size("font_size")
		var text_width: float = minf(
			font.get_string_size(_name_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x,
			label_rect.size.x,
		)
		if text_width <= 0.0:
			return Rect2()
		var left: float = label_rect.position.x
		var trailing: float = label_rect.size.x - text_width
		if _name_label.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER:
			left += trailing * 0.5
		elif _name_label.horizontal_alignment == HORIZONTAL_ALIGNMENT_RIGHT:
			left += trailing
		return Rect2(left, label_rect.position.y, text_width, label_rect.size.y)
	return Rect2()


## 把控件全局矩形换算到本视图局部坐标。
func _control_rect_in_self(p_control: Control) -> Rect2:
	if p_control == null or not p_control.is_inside_tree() or not is_inside_tree():
		return Rect2()
	var inverse: Transform2D = get_global_transform().affine_inverse()
	return MenuEntryMarkerGeometry.transform_rect(inverse, p_control.get_global_rect())


## 计算标记相对当前标题的水平钳制位移。零限制表示该方向不限。
func _marker_clamp_delta(p_marker_rect: Rect2) -> float:
	if _skin_style == null or not _is_focused:
		return 0.0
	return MenuEntryMarkerGeometry.clamp_offset(
		p_marker_rect,
		_title_visual_rect(),
		_skin_style.marker_max_distance_left,
		_skin_style.marker_max_distance_right,
	)


## 把行内文字或贴图的上一次手动位移还原，容器重排后由下一次布局重新计算。
func _restore_inline_marker() -> void:
	if _inline_marker_control != null and is_instance_valid(_inline_marker_control):
		if is_equal_approx(_inline_marker_control.position.x, _inline_marker_applied_x):
			_inline_marker_control.position.x = _inline_marker_base_x
	_inline_marker_control = null
	_inline_marker_offset = 0.0


## 取得行内标记实际绘制的局部矩形。文字量字宽，贴图量等比缩放后的范围。
func _inline_marker_visual_rect(p_control: Control, p_kind: StringName) -> Rect2:
	var rect: Rect2 = _control_rect_in_self(p_control)
	if p_kind == &"text":
		var font: Font = p_control.get_theme_font("font")
		var font_size: int = p_control.get_theme_font_size("font_size")
		var width: float = minf(
			font.get_string_size(_arrow_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x,
			rect.size.x,
		)
		if width <= 0.0:
			return Rect2()
		var alignment: HorizontalAlignment = _arrow_label.horizontal_alignment
		var left: float = rect.position.x
		if alignment == HORIZONTAL_ALIGNMENT_CENTER:
			left += (rect.size.x - width) * 0.5
		elif alignment == HORIZONTAL_ALIGNMENT_RIGHT:
			left += rect.size.x - width
		return Rect2(left, rect.position.y, width, rect.size.y)
	if p_kind == &"texture" and _focus_icon.texture != null:
		var texture: Texture2D = _focus_icon.texture
		var source_size: Vector2 = texture.get_size()
		if source_size.x > 0.0 and source_size.y > 0.0 and rect.size.x > 0.0 and rect.size.y > 0.0:
			var factor: float = minf(rect.size.x / source_size.x, rect.size.y / source_size.y)
			var visible_size: Vector2 = source_size * factor
			return Rect2(rect.position + (rect.size - visible_size) * 0.5, visible_size)
	return rect


## 每帧布局完成后测量可见标记，把过远的行内标记推近，并摆放自定义实例。
func _update_marker_layout() -> void:
	_marker_layout_queued = false
	if not is_inside_tree():
		return
	var kind: StringName = _marker_source_kind()
	var fixed: bool = _active_marker_rect.size.x > 0.0 and _active_marker_rect.size.y > 0.0
	var inline_marker: Control = null
	if _is_focused and not fixed and (kind == &"text" or kind == &"texture"):
		inline_marker = _arrow_label if kind == &"text" else _focus_icon
	if inline_marker != _inline_marker_control:
		_restore_inline_marker()
		_inline_marker_control = inline_marker
		if inline_marker != null:
			_inline_marker_base_x = inline_marker.position.x
			_inline_marker_applied_x = inline_marker.position.x
	if inline_marker != null:
		if not is_equal_approx(inline_marker.position.x, _inline_marker_applied_x):
			_inline_marker_base_x = inline_marker.position.x
		inline_marker.position.x = _inline_marker_base_x
		var delta: float = _marker_clamp_delta(_inline_marker_visual_rect(inline_marker, kind))
		inline_marker.position.x = _inline_marker_base_x + delta
		_inline_marker_offset = delta
		_inline_marker_applied_x = inline_marker.position.x
	elif fixed:
		_restore_inline_marker()
	if _existing_marker != null and is_instance_valid(_existing_marker):
		if _is_focused and (kind == &"node" or kind == &"subtree"):
			_existing_marker.position = _existing_marker_position
			var existing_bounds: Rect2 = MenuEntryMarkerGeometry.visual_bounds(_existing_marker, self)
			_existing_marker.position.x += _marker_clamp_delta(existing_bounds)
	if _marker_scene_instance != null and is_instance_valid(_marker_scene_instance):
		_update_marker_scene_layout(kind, fixed)
	if fixed:
		queue_redraw()


## 把场景根居中放到固定矩形或行内占位，再将实际边界钳制到标题附近。[br]
## 首次实例化后尺寸不变，动画帧更新不会重复创建。
func _update_marker_scene_layout(p_kind: StringName, p_fixed: bool) -> void:
	if not _is_focused or p_kind != &"scene" or _marker_overlay == null:
		if _marker_overlay != null:
			_marker_overlay.visible = false
		return
	_marker_overlay.position = Vector2.ZERO
	_marker_overlay.visible = true
	var bounds: Rect2 = MenuEntryMarkerGeometry.visual_bounds(_marker_scene_instance, _marker_overlay)
	if bounds.size.x <= 0.0 or bounds.size.y <= 0.0:
		return
	var target: Rect2 = _active_marker_rect
	if not p_fixed:
		target = _control_rect_in_self(_arrow_label)
		if target.size.x <= 0.0 or target.size.y <= 0.0:
			return
	# 以占位中心对齐，保留场景自身的旋转、缩放和内部布局。
	var centered: Rect2 = Rect2(target.get_center() - bounds.size * 0.5, bounds.size)
	var clamped: Rect2 = centered
	clamped.position.x += _marker_clamp_delta(centered)
	_marker_scene_instance.position += clamped.position - bounds.position


## 返回固定文字或贴图经过左右距离钳制后的绘制矩形。
func _clamped_fixed_marker_rect() -> Rect2:
	var clamped: Rect2 = _active_marker_rect
	clamped.position.x += _marker_clamp_delta(_active_marker_rect)
	return clamped


## 在固定矩形内居中绘制聚焦标记。[br]
## 图标等比缩放后居中，不越过边界。[br]
## 文字超过高度时逐级缩小字号，宽度超过时裁剪。[br]
## 仅在聚焦、启用固定矩形且最高优先级来源为文字或贴图时绘制。[br]
## 自定义节点与场景由独立绘制层显示，本视图不重复绘制底层标记。
func _draw() -> void:
	if not _is_focused or _active_marker_rect.size.x <= 0.0 or _active_marker_rect.size.y <= 0.0:
		return
	var kind: StringName = _marker_source_kind()
	if kind != &"texture" and kind != &"text":
		return
	var rect: Rect2 = _clamped_fixed_marker_rect()
	if kind == &"texture":
		var texture_size: Vector2 = _marker_icon.get_size()
		if texture_size.x > 0.0 and texture_size.y > 0.0:
			var factor: float = minf(rect.size.x / texture_size.x, rect.size.y / texture_size.y)
			var fitted: Vector2 = texture_size * factor
			var draw_rect: Rect2 = Rect2(rect.position + (rect.size - fitted) * 0.5, fitted)
			draw_texture_rect(_marker_icon, draw_rect, false, Color.WHITE)
		return
	if _marker_text.is_empty():
		return
	var font: Font = _marker_font if _marker_font != null else get_theme_default_font()
	var font_size: int = _marker_font_size
	while font_size > 1 and font.get_height(font_size) > rect.size.y:
		font_size -= 1
	var text_height: float = font.get_height(font_size)
	var baseline: Vector2 = Vector2(
		rect.position.x,
		rect.position.y + (rect.size.y - text_height) * 0.5 + font.get_ascent(font_size),
	)
	draw_string(
		font, baseline, _marker_text, HORIZONTAL_ALIGNMENT_CENTER,
		rect.size.x, font_size, _marker_color,
	)
