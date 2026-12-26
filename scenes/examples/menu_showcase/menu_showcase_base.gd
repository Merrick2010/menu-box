class_name MenuShowcaseBase
extends Control


##
## 菜单演示共用的深色界面外壳。
##
## 统一提供主题、渐变背景、页眉标题、页脚提示、返回总入口按钮和 Esc 处理。[br]
## 子类场景在节点树中组织界面，脚本只绑定引用和处理交互。
##


## 演示总入口场景路径。
const HUB_PATH: String = "res://scenes/examples/menu_demo_hub/menu_demo_hub.tscn"

## 页面主背景色。
const COLOR_BG: Color = Color("0b1120")

## 卡片与面板背景色。
const COLOR_SURFACE: Color = Color("141d30")

## 次级面板与悬停背景色。
const COLOR_SURFACE_ALT: Color = Color("1c2a43")

## 边框颜色。
const COLOR_BORDER: Color = Color("2b4062")

## 主要文字颜色。
const COLOR_TEXT: Color = Color("e8eefb")

## 次要说明文字颜色。
const COLOR_MUTED: Color = Color("9db0cf")

## 青色强调色。
const COLOR_ACCENT: Color = Color("5eead4")

## 青色强调的深色背景。
const COLOR_ACCENT_DEEP: Color = Color("0d3b3a")

## 黄色提示色。
const COLOR_WARN: Color = Color("fbbf24")

## 红色警示色。
const COLOR_DANGER: Color = Color("fb7185")


## 页脚返回总入口按钮。
var back_button: Button = null

## 页眉主标题标签。
var page_title_label: Label = null


## 进入场景树时应用统一主题，界面节点由各演示场景预先声明。
func _enter_tree() -> void:
	theme = create_theme()


## 按 Esc 返回总入口，子类可覆盖 [method _is_escape_handled] 让原生控件先消费退出键。
func _input(p_event: InputEvent) -> void:
	var key: InputEventKey = p_event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.keycode != KEY_ESCAPE and key.physical_keycode != KEY_ESCAPE:
		return
	if not _is_escape_handled():
		return
	get_viewport().set_input_as_handled()
	_return_to_hub()


## 返回当前是否把 Esc 交给本外壳返回总入口，默认总是处理。
func _is_escape_handled() -> bool:
	return true


## 创建演示统一使用的深色主题，覆盖按钮、输入框和弹窗等常用控件。
static func create_theme() -> Theme:
	var result: Theme = Theme.new()
	result.default_font_size = 19
	result.set_color("font_color", "Label", COLOR_TEXT)
	result.set_font_size("font_size", "Label", 19)
	var button_normal: StyleBoxFlat = _make_box(
		Color("1a2740"), 10, Color("324665"), 1, 16, 9
	)
	var button_hover: StyleBoxFlat = _make_box(
		Color("26395a"), 10, COLOR_ACCENT, 1, 16, 9
	)
	var button_pressed: StyleBoxFlat = _make_box(
		COLOR_ACCENT_DEEP, 10, COLOR_ACCENT, 1, 16, 9
	)
	var button_focus: StyleBoxFlat = _make_box(
		Color(0.0, 0.0, 0.0, 0.0), 12, COLOR_ACCENT, 2, 0, 0
	)
	button_focus.expand_margin_left = 2.0
	button_focus.expand_margin_right = 2.0
	button_focus.expand_margin_top = 2.0
	button_focus.expand_margin_bottom = 2.0
	var button_disabled: StyleBoxFlat = _make_box(
		Color("111a2b"), 10, Color("22324d"), 1, 16, 9
	)
	result.set_stylebox("normal", "Button", button_normal)
	result.set_stylebox("hover", "Button", button_hover)
	result.set_stylebox("pressed", "Button", button_pressed)
	result.set_stylebox("hover_pressed", "Button", button_pressed)
	result.set_stylebox("focus", "Button", button_focus)
	result.set_stylebox("disabled", "Button", button_disabled)
	result.set_color("font_color", "Button", COLOR_TEXT)
	result.set_color("font_hover_color", "Button", Color.WHITE)
	result.set_color("font_focus_color", "Button", Color.WHITE)
	result.set_color("font_pressed_color", "Button", COLOR_ACCENT)
	result.set_color("font_hover_pressed_color", "Button", COLOR_ACCENT)
	result.set_color("font_disabled_color", "Button", Color("61728f"))
	result.set_font_size("font_size", "Button", 19)
	for type_name: String in ["OptionButton", "CheckBox", "CheckButton"]:
		result.set_stylebox("normal", type_name, button_normal)
		result.set_stylebox("hover", type_name, button_hover)
		result.set_stylebox("pressed", type_name, button_pressed)
		result.set_stylebox("hover_pressed", type_name, button_pressed)
		result.set_stylebox("focus", type_name, button_focus)
		result.set_stylebox("disabled", type_name, button_disabled)
		result.set_color("font_color", type_name, COLOR_TEXT)
		result.set_color("font_hover_color", type_name, Color.WHITE)
		result.set_color("font_pressed_color", type_name, COLOR_ACCENT)
		result.set_color("font_hover_pressed_color", type_name, COLOR_ACCENT)
		result.set_color("font_focus_color", type_name, Color.WHITE)
		result.set_color("font_disabled_color", type_name, Color("61728f"))
		result.set_font_size("font_size", type_name, 18)
	var input_normal: StyleBoxFlat = _make_box(
		Color("0c1526"), 8, COLOR_BORDER, 1, 12, 8
	)
	var input_focus: StyleBoxFlat = _make_box(
		Color("0c1526"), 8, COLOR_ACCENT, 2, 12, 8
	)
	var input_read_only: StyleBoxFlat = _make_box(
		Color("101a2b"), 8, Color("22324d"), 1, 12, 8
	)
	for type_name: String in ["LineEdit", "TextEdit"]:
		result.set_stylebox("normal", type_name, input_normal)
		result.set_stylebox("focus", type_name, input_focus)
		result.set_stylebox("read_only", type_name, input_read_only)
		result.set_color("font_color", type_name, COLOR_TEXT)
		result.set_color("font_placeholder_color", type_name, Color("6f83a4"))
		result.set_color("font_readonly_color", type_name, COLOR_MUTED)
		result.set_color("caret_color", type_name, COLOR_ACCENT)
		result.set_color("selection_color", type_name, Color("2b6f78"))
		result.set_font_size("font_size", type_name, 18)
	result.set_stylebox("panel", "PopupMenu", _make_box(
		COLOR_SURFACE, 10, COLOR_BORDER, 1, 8, 8
	))
	result.set_stylebox("hover", "PopupMenu", _make_box(
		COLOR_ACCENT_DEEP, 6, COLOR_ACCENT, 1, 8, 6
	))
	result.set_color("font_color", "PopupMenu", COLOR_TEXT)
	result.set_color("font_hover_color", "PopupMenu", COLOR_ACCENT)
	result.set_color("font_disabled_color", "PopupMenu", Color("61728f"))
	result.set_font_size("font_size", "PopupMenu", 18)
	result.set_stylebox("background", "ProgressBar", _make_box(
		Color("0b1526"), 6, COLOR_BORDER, 1, 0, 0
	))
	result.set_stylebox("fill", "ProgressBar", _make_box(
		COLOR_ACCENT, 6, COLOR_ACCENT, 0, 0, 0
	))
	result.set_color("font_color", "ProgressBar", Color("062b28"))
	result.set_font_size("font_size", "ProgressBar", 16)
	var scroll_panel: StyleBoxEmpty = StyleBoxEmpty.new()
	scroll_panel.set_content_margin_all(0.0)
	result.set_stylebox("panel", "ScrollContainer", scroll_panel)
	return result


## 创建统一圆角样式盒，[param p_margin_h] 与 [param p_margin_v] 是水平、垂直内容边距。
static func _make_box(
	p_bg: Color,
	p_radius: int,
	p_border: Color,
	p_border_width: int,
	p_margin_h: int,
	p_margin_v: int,
) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = p_bg
	box.set_corner_radius_all(p_radius)
	box.border_color = p_border
	box.set_border_width_all(p_border_width)
	box.content_margin_left = float(p_margin_h)
	box.content_margin_right = float(p_margin_h)
	box.content_margin_top = float(p_margin_v)
	box.content_margin_bottom = float(p_margin_v)
	box.anti_aliasing = true
	return box


## 创建策略或皮肤切换标签按钮样式，激活态使用青色边框与深青底色。
static func set_tab_active(p_button: Button, p_active: bool) -> void:
	if p_active:
		p_button.add_theme_stylebox_override("normal", _make_box(
			COLOR_ACCENT_DEEP, 10, COLOR_ACCENT, 1, 12, 7
		))
		p_button.add_theme_stylebox_override("hover", _make_box(
			Color("14514c"), 10, COLOR_ACCENT, 1, 12, 7
		))
		p_button.add_theme_stylebox_override("pressed", _make_box(
			Color("14514c"), 10, COLOR_ACCENT, 1, 12, 7
		))
		p_button.add_theme_color_override("font_color", COLOR_ACCENT)
		p_button.add_theme_color_override("font_hover_color", Color.WHITE)
		p_button.add_theme_color_override("font_pressed_color", Color.WHITE)
	else:
		p_button.remove_theme_stylebox_override("normal")
		p_button.remove_theme_stylebox_override("hover")
		p_button.remove_theme_stylebox_override("pressed")
		p_button.remove_theme_color_override("font_color")
		p_button.remove_theme_color_override("font_hover_color")
		p_button.remove_theme_color_override("font_pressed_color")


## 立即切换到演示总入口场景。
func _return_to_hub() -> void:
	if not is_inside_tree():
		return
	get_tree().change_scene_to_file(HUB_PATH)
