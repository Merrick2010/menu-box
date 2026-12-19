@tool
@icon("res://addons/menu_box/icons/menu_entry_view.svg")
class_name MenuEntryView
extends PanelContainer


##
## 基于 [PanelContainer] 的默认菜单条目视图，由 [MenuPresenter] 驱动。
##
## [b]职责：[/b]把 [MenuEntryState] 的名称、值、可见性、可用性与焦点外观
## 呈现在自建面板中。名称和值读取 [member MenuEntryState.metadata] 的
## [code]label[/code] 与 [code]value_text[/code]。缺失时分别回退为条目 id
## 与字符串化的 [member MenuEntryState.value]。[br]
## [b]使用关系：[/b]展示器调用 [method apply_state] 同步条目，再用
## [method set_focused] 单独切换焦点外观。场景预放实例由展示器通过
## [method get_entry_id] 识别，[method get_view_kind] 返回空标识表示通配。[br]
## 本类不读取输入、不修改菜单状态，也不申请键盘焦点：内部标签不拦截鼠标，
## 自身以 STOP 接收鼠标信号，由展示器决定是否转成路由器意图。[br]
## [b]直接 Theme 覆盖：[/b][method _init] 固定写入字号、边距、间距覆盖，
## [method _refresh_visuals] 每次又写入面板样式与文字颜色覆盖。这些节点级覆盖
## 优先于外层 Theme 的同项设置，只修改 Theme 不会替换这些外观。[br]
## [b]编辑器预览：[/b]@tool 模式用 preview_* 属性绘制独立预览。收到真实状态后
## 忽略这些属性的变化，直到调用 [method show_editor_preview] 退出接管。
##


## 场景中预先设置、运行时由 [method apply_state] 更新的条目标识，默认 [code]&""[/code]。[br]
## [method show_editor_preview] 在 [member preview_label] 为空时用它作标题。
## 展示器扫描预放视图时通过 [method get_entry_id] 读取它，非空才可能被采用。[br]
## setter 只尝试刷新编辑器独立预览，且须处于编辑器并尚未接管真实状态。
## 运行时不触发界面更新，也不写入任何 [MenuEntryState]。
@export var entry_id: StringName = &"":
	set(p_value):
		entry_id = p_value
		_refresh_standalone_preview()

## 编辑器独立预览的标题，默认空字符串。[br]
## 非空时直接显示，不读取条目的 label。为空时依次回退到 [member entry_id]
## 的字符串形式和默认文本“菜单条目”。[br]
## setter 仅在编辑器且未接管真实状态时刷新预览，接管后只保存字段。
@export var preview_label: String = "":
	set(p_value):
		preview_label = p_value
		_refresh_standalone_preview()

## 编辑器独立预览的值文本，默认“预览”。[br]
## 原样用作值标签文本。设置为空字符串时隐藏值标签。[br]
## setter 仅在编辑器且未接管真实状态时刷新预览，不读取或改写真实条目的 value。
@export var preview_value_text: String = "预览":
	set(p_value):
		preview_value_text = p_value
		_refresh_standalone_preview()

## 编辑器独立预览是否显示焦点外观，默认 [code]true[/code]。[br]
## 只设置预览的本地聚焦标志，不写回会话焦点，也不改变可用性。[br]
## setter 仅在编辑器且未接管真实状态时刷新预览。
@export var preview_focused: bool = true:
	set(p_value):
		preview_focused = p_value
		_refresh_standalone_preview()

## 编辑器独立预览是否显示为可用状态，默认 [code]true[/code]。[br]
## 只设置预览的本地可用标志，不改变真实条目。禁用与聚焦同时为真时
## 仍使用聚焦面板与箭头字符，箭头和文字颜色则切为弱化色。[br]
## setter 仅在编辑器且未接管真实状态时刷新预览。
@export var preview_enabled: bool = true:
	set(p_value):
		preview_enabled = p_value
		_refresh_standalone_preview()


## 当前视觉是否按聚焦状态绘制，默认 [code]false[/code]。[br]
## 由 [method set_focused] 或预览写入。[method apply_state] 不改写而保留当前值。
## 只是视图显示状态，不代表会话焦点或键盘焦点。
var _is_focused: bool = false

## 当前视觉是否按可用状态绘制，默认 [code]true[/code]。[br]
## 由 [method apply_state]、[method set_enabled] 或预览写入，不是业务状态。
var _is_enabled: bool = true

## 未聚焦且可用时使用的面板样式。[br]
## 在 [method _init] 中创建为独立的 [StyleBoxFlat]。刷新时直接复用作 panel 覆盖。
var _normal_style: StyleBoxFlat

## 聚焦时使用的面板样式，优先于可用与禁用样式。[br]
## 在 [method _init] 中创建。即使条目被禁用，聚焦时仍复用本样式。
var _focused_style: StyleBoxFlat

## 未聚焦且禁用时使用的面板样式。[br]
## 在 [method _init] 中创建。仅在既未聚焦又不可用时写入 panel 覆盖。
var _disabled_style: StyleBoxFlat

## 显示焦点箭头的内部标签，在 [method _init] 中创建并加入行容器。[br]
## 聚焦时文本为 [code]">"[/code]，否则为一个空格。颜色由刷新逻辑直接覆盖。
var _arrow_label: Label

## 显示条目名称的内部标签，在 [method _init] 中创建并扩展占据中间空间。[br]
## 文本由 [method apply_state] 或预览写入，字号与颜色使用节点级覆盖。
var _name_label: Label

## 显示条目值的内部标签，在 [method _init] 中创建并右对齐。[br]
## 文本由 [method apply_state] 或预览写入。文本为空时隐藏，否则显示。
var _value_label: Label

## 是否已收到过真实条目状态，默认 [code]false[/code]。[br]
## [method apply_state] 接受非 null 参数后置为 true，导出属性的 setter
## 随即停止刷新独立预览。仅 [method show_editor_preview] 把它清回 false。[br]
## 它不验证调用者是否为展示器，也不表示绑定仍然有效。
var _has_applied_state: bool = false


## 初始化默认布局、三套面板样式与内部节点树，最后刷新视觉和独立预览。[br]
## 最小尺寸设为 [code](420, 56)[/code]，横向扩展填充。鼠标过滤器为 STOP，
## 光标为手形，键盘焦点模式为 FOCUS_NONE。[br]
## 通过 MarginContainer、HBoxContainer 及直接覆盖设置边距、间距和字号。
## 无参数、无返回值，子节点随本控件创建。
func _init() -> void:
	custom_minimum_size = Vector2(420.0, 56.0)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	focus_mode = Control.FOCUS_NONE
	_normal_style = _build_style(
		Color(0.08, 0.09, 0.14, 0.95),
		Color(0.35, 0.38, 0.48, 0.9),
		2,
	)
	_focused_style = _build_style(
		Color(0.19, 0.23, 0.38, 1.0),
		Color(1.0, 0.85, 0.35, 1.0),
		3,
	)
	_disabled_style = _build_style(
		Color(0.07, 0.08, 0.11, 0.7),
		Color(0.22, 0.24, 0.3, 0.7),
		2,
	)
	var margin: MarginContainer = MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_right", 18)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 10)
	var row: HBoxContainer = HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 12)
	_arrow_label = Label.new()
	_arrow_label.custom_minimum_size = Vector2(24.0, 0.0)
	_arrow_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_arrow_label.add_theme_font_size_override("font_size", 26)
	_name_label = Label.new()
	_name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_name_label.add_theme_font_size_override("font_size", 28)
	_value_label = Label.new()
	_value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_value_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_value_label.add_theme_font_size_override("font_size", 24)
	row.add_child(_arrow_label)
	row.add_child(_name_label)
	row.add_child(_value_label)
	margin.add_child(row)
	add_child(margin)
	_refresh_visuals()
	_refresh_standalone_preview()


## 用 [param p_entry] 同步条目的文本、可见性、可用性与标识，不修改条目本身。[br]
## [param p_entry] 是来源 [MenuEntryState]。为 null 时立即返回，不改变接管标志
## 或现有显示，也不重置焦点。[br]
## 有效调用先置接管标志为 true 并写入 [member entry_id]，再解析名称和值文本。
## 值文本为空时隐藏值标签，否则显示。[br]
## 随后按 [member MenuEntryState.is_visible] 设置自身 visible，
## 按 [member MenuEntryState.is_enabled] 设置本地可用标志并刷新配色。[br]
## 不读取 can_focus，不改变本地聚焦标志，也不发出信号。无返回值。
## 焦点外观须由展示器另行调用 [method set_focused]。
func apply_state(p_entry: MenuEntryState) -> void:
	if p_entry == null:
		return
	_has_applied_state = true
	entry_id = p_entry.id
	_name_label.text = _resolve_label_text(p_entry)
	_value_label.text = _resolve_value_text(p_entry)
	_value_label.visible = not _value_label.text.is_empty()
	_is_enabled = p_entry.is_enabled
	visible = p_entry.is_visible
	_refresh_visuals()


## 设置是否显示焦点外观，只改变本视图的视觉状态。[br]
## [param p_focused] 为 true 时使用聚焦面板并显示 [code]">"[/code]，
## 文字颜色仍由可用性决定。为 false 时箭头文本变为空格，面板按可用性
## 选择普通或禁用外观。[br]
## 不申请键盘焦点，不改变 visible、条目的启用状态或任何菜单状态。无返回值。
func set_focused(p_focused: bool) -> void:
	_is_focused = p_focused
	_refresh_visuals()


## 设置是否按可用状态显示本视图，只改变本地视觉。[br]
## [param p_enabled] 为 false 时把箭头、名称和值文字改为弱化色。
## 未聚焦时面板也切为禁用样式，已聚焦时仍保留聚焦面板与 [code]">"[/code]。[br]
## 为 true 时按可用条目的普通或聚焦配色刷新。不改变 visible 或条目状态，
## 真实可用性应通过 [method apply_state] 同步。无返回值。
func set_enabled(p_enabled: bool) -> void:
	_is_enabled = p_enabled
	_refresh_visuals()


## 退出真实状态接管，重建由 preview_* 属性和 entry_id 回退驱动的独立预览。[br]
## 清除接管标志。标题依次取 [member preview_label]、[member entry_id]
## 和默认文本“菜单条目”。值标签文本取 [member preview_value_text]，非空才显示。[br]
## 随后写入 [member preview_enabled]、[member preview_focused] 并刷新配色。[br]
## 不改变本视图的 visible，也不修改 entry_id 或菜单状态。编辑器和运行时均生效。[br]
## 展示器可在结束预览时调用。运行时应使用 apply_state 与 set_focused。
func show_editor_preview() -> void:
	_has_applied_state = false
	var label_text: String = preview_label
	if label_text.is_empty():
		label_text = String(entry_id) if not entry_id.is_empty() else "菜单条目"
	_name_label.text = label_text
	_value_label.text = preview_value_text
	_value_label.visible = not preview_value_text.is_empty()
	_is_enabled = preview_enabled
	_is_focused = preview_focused
	_refresh_visuals()


## 返回最近一次设置的条目标识，即 [member entry_id]。[br]
## 无参数。未设置时为 [code]&""[/code]。值来自场景预设或最近一次
## [method apply_state]，[method show_editor_preview] 不会改写它。
func get_entry_id() -> StringName:
	return entry_id


## 返回视图声明的条目 kind，供展示器判断预放视图是否兼容。[br]
## 无参数。默认 [code]&""[/code] 表示通配，可服务任意条目 kind。[br]
## 子类可覆写为非空的具体 kind。本方法只读，不影响动态创建视图的 kind 记录。
func get_view_kind() -> StringName:
	return &""


## 返回内部名称标签当前显示的文本，无参数。[br]
## 文本来自最近一次 [method apply_state] 或 [method show_editor_preview]，
## 不是实时查询元数据。名称标签始终存在，文本可为空字符串。
func get_label_text() -> String:
	return _name_label.text


## 返回内部值标签当前显示的文本，无参数。[br]
## 文本来自最近一次 [method apply_state] 或 [method show_editor_preview]。
## 为空时标签被隐藏并返回空字符串，非空时标签可见并返回该字符串。
## 本方法不重新读取条目值。
func get_value_text() -> String:
	return _value_label.text


## 返回本视图当前是否按聚焦状态绘制，无参数。[br]
## 反映本地视觉标志 [member _is_focused]，不代表会话焦点或 Godot 键盘焦点。
func is_focused() -> bool:
	return _is_focused


## 返回本视图当前是否按可用状态绘制，无参数。[br]
## 反映本地视觉标志 [member _is_enabled]，由状态应用、设置方法或预览写入，
## 并非实时读取条目的 [member MenuEntryState.is_enabled]。
func is_enabled() -> bool:
	return _is_enabled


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


## 从 [param p_entry] 的元数据解析名称文本。[br]
## [param p_entry] 是待展示条目，调用方保证非 null。[br]
## 只要元数据含有键 [code]&"label"[/code]，就返回该值的 [code]str[/code] 结果。
## 空字符串仍被采用，只有键缺失时才回退为 [code]String(p_entry.id)[/code]。[br]
## 只读且无其它副作用。返回最终用于名称标签的 String。
func _resolve_label_text(p_entry: MenuEntryState) -> String:
	if p_entry.metadata.has(&"label"):
		return str(p_entry.metadata[&"label"])
	return String(p_entry.id)


## 从 [param p_entry] 的元数据或值解析显示文本。[br]
## [param p_entry] 是待展示条目，调用方保证非 null。[br]
## 只要元数据含有键 [code]&"value_text"[/code]，就返回其 [code]str[/code] 结果，
## 即使为空字符串也不回退。否则 value 为 null 时返回空字符串，
## 非 null 时返回 [code]str(value)[/code]。[br]
## 只读且无其它副作用。返回 String，调用方按是否为空决定隐藏值标签。
func _resolve_value_text(p_entry: MenuEntryState) -> String:
	if p_entry.metadata.has(&"value_text"):
		return str(p_entry.metadata[&"value_text"])
	if p_entry.value == null:
		return ""
	return str(p_entry.value)


## 在满足编辑器独立预览条件时按 preview_* 属性重绘。[br]
## 只有处于编辑器、尚未接管真实状态且名称标签已经创建时才调用
## [method show_editor_preview]。运行时、接管后或节点尚未建好时直接返回。[br]
## 无参数、无返回值。由导出属性 setter 和 [method _init] 末尾触发，
## 不修改本视图的 visible 或任何菜单状态。
func _refresh_standalone_preview() -> void:
	if not Engine.is_editor_hint() or _has_applied_state:
		return
	if _name_label == null:
		return
	show_editor_preview()


## 根据本地聚焦与可用状态刷新面板样式、箭头字符和文字颜色。[br]
## 面板优先级为聚焦高于可用、可用高于禁用。聚焦且禁用时仍用聚焦面板和
## [code]">"[/code] 箭头。箭头聚焦时为 [code]">"[/code]，否则为空格。[br]
## 箭头颜色先设为固定金色。禁用时再把箭头、名称和值文字都覆盖为弱化色。
## 可用且聚焦与可用未聚焦分别使用对应的亮色文字。[br]
## 每次调用都通过 [code]add_theme_stylebox_override[/code] 与
## [code]add_theme_color_override[/code] 直接写入本节点及内部标签，
## 覆盖主题解析值而不重建节点。不读写条目状态，无返回值。
func _refresh_visuals() -> void:
	if _is_focused:
		add_theme_stylebox_override("panel", _focused_style)
	elif _is_enabled:
		add_theme_stylebox_override("panel", _normal_style)
	else:
		add_theme_stylebox_override("panel", _disabled_style)
	_arrow_label.text = ">" if _is_focused else " "
	_arrow_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.35))
	if not _is_enabled:
		_arrow_label.add_theme_color_override("font_color", Color(0.45, 0.48, 0.57))
		_name_label.add_theme_color_override("font_color", Color(0.45, 0.48, 0.57))
		_value_label.add_theme_color_override("font_color", Color(0.4, 0.44, 0.55))
	elif _is_focused:
		_name_label.add_theme_color_override("font_color", Color(1.0, 0.96, 0.8))
		_value_label.add_theme_color_override("font_color", Color(1.0, 0.9, 0.62))
	else:
		_name_label.add_theme_color_override("font_color", Color(0.93, 0.95, 1.0))
		_value_label.add_theme_color_override("font_color", Color(0.72, 0.8, 1.0))
