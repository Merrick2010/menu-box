@tool
@icon("res://addons/menu_box/icons/menu_entry_view.svg")
class_name MenuEntryView
extends PanelContainer


##
## 默认的菜单条目视图。
##
## 用标签、值文本、焦点箭头和配色表现 [MenuEntryState]，不读取输入也不修改状态。[br]
## 文本默认读取 metadata 的 label 和 value_text，缺省时使用条目 id 与字符串化的 value。[br]
## 需要自定义外观时可以继承本类或提供自己的 Control 工厂。
##


## 场景中可预设、运行时由 apply_state 更新的条目标识。
@export var entry_id: StringName = &"":
	set(p_value):
		entry_id = p_value
		_refresh_standalone_preview()

## 编辑器独立预览的标题。[br]
## 留空时依次回退为 entry_id 与默认提示文本。
@export var preview_label: String = "":
	set(p_value):
		preview_label = p_value
		_refresh_standalone_preview()

## 编辑器独立预览的值文本。[br]
## 置空时隐藏值标签。
@export var preview_value_text: String = "预览":
	set(p_value):
		preview_value_text = p_value
		_refresh_standalone_preview()

## 编辑器独立预览是否显示焦点外观。
@export var preview_focused: bool = true:
	set(p_value):
		preview_focused = p_value
		_refresh_standalone_preview()

## 编辑器独立预览是否显示为可用状态。
@export var preview_enabled: bool = true:
	set(p_value):
		preview_enabled = p_value
		_refresh_standalone_preview()


## 是否显示焦点表现。
var _is_focused: bool = false

## 是否显示为可用状态。
var _is_enabled: bool = true

## 未聚焦且可用时的面板样式。
var _normal_style: StyleBoxFlat

## 聚焦时的面板样式。
var _focused_style: StyleBoxFlat

## 禁用时的面板样式。
var _disabled_style: StyleBoxFlat

## 聚焦时显示的箭头标签。
var _arrow_label: Label

## 显示条目名称的标签。
var _name_label: Label

## 显示条目值的标签。
var _value_label: Label

## 是否已由展示器应用真实菜单状态。[br]
## 已应用时忽略独立预览属性变化。
var _has_applied_state: bool = false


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


## 读取条目状态并更新文本、可见性和可用性，不修改条目本身。[br]
## 传入 null 时忽略本次调用。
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


## 设置焦点表现。[br]
## 只改变视觉，不更改菜单状态中的焦点。
func set_focused(p_focused: bool) -> void:
	_is_focused = p_focused
	_refresh_visuals()


## 设置可用性表现。[br]
## 禁用时仍可保留焦点外观但文字变暗。
func set_enabled(p_enabled: bool) -> void:
	_is_enabled = p_enabled
	_refresh_visuals()


## 恢复仅由 preview_* 导出属性驱动的编辑器独立预览。[br]
## 展示器接管视图后可用本方法退出接管。[br]
## 运行时应直接调用 apply_state 与 set_focused。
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


## 返回最近一次应用的条目标识。
func get_entry_id() -> StringName:
	return entry_id


## 返回适用于任意条目类型的通配视图类型。
func get_view_kind() -> StringName:
	return &""


## 返回当前显示的名称文本。
func get_label_text() -> String:
	return _name_label.text


## 返回当前显示的值文本，没有值时为空白字符串。
func get_value_text() -> String:
	return _value_label.text


## 返回当前是否显示为聚焦状态。
func is_focused() -> bool:
	return _is_focused


## 返回当前是否显示为可用状态。
func is_enabled() -> bool:
	return _is_enabled


## 创建指定背景、边框和边框宽度的圆角面板样式。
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


## 从条目元数据解析名称文本，缺失时回退为条目 id。
func _resolve_label_text(p_entry: MenuEntryState) -> String:
	if p_entry.metadata.has(&"label"):
		return str(p_entry.metadata[&"label"])
	return String(p_entry.id)


## 从条目元数据解析值文本，缺失时回退为字符串化的 value。
func _resolve_value_text(p_entry: MenuEntryState) -> String:
	if p_entry.metadata.has(&"value_text"):
		return str(p_entry.metadata[&"value_text"])
	if p_entry.value == null:
		return ""
	return str(p_entry.value)


## 仅在编辑器中且尚未被展示器接管时，按导出属性刷新独立预览。
func _refresh_standalone_preview() -> void:
	if not Engine.is_editor_hint() or _has_applied_state:
		return
	if _name_label == null:
		return
	show_editor_preview()


## 根据焦点和可用性统一刷新面板、箭头与文字颜色。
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
