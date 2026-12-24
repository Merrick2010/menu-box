@tool
class_name MenuEntryViewNative
extends MenuEntryView


##
## 承载原生输入控件的菜单条目视图。
##
## 支持复选、开关、下拉、滑条、数值、进度、单行和多行文本。[br]
## 条目获得菜单焦点时把真实键盘焦点交给原生控件，取消键退出编辑后恢复菜单导航。
##


## 原生控件的值因用户操作发生变化时发出。[br]
## [param p_value] 是 Boolean、float、int 或 String，由控件种类决定。
signal native_value_changed(p_value: Variant)

## 原生控件收到真实焦点时发出，可用于把菜单焦点同步到该条目。
signal native_focus_requested


## 当前原生控件，尚未配置或为只读进度时为 null。
var _native_control: Control = null

## 当前控件种类标识。
var _native_kind: StringName = &"check_box"

## 包裹原生控件的边距容器。
var _margin: MarginContainer = null


## 初始化透明条目根节点和边距容器。[br]
## 未配置控件种类时以复选框外壳显示。
func _init() -> void:
	super()
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_PASS
	_margin = MarginContainer.new()
	_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_margin.add_theme_constant_override("margin_left", 18)
	_margin.add_theme_constant_override("margin_right", 18)
	_margin.add_theme_constant_override("margin_top", 6)
	_margin.add_theme_constant_override("margin_bottom", 6)
	add_child(_margin)
	configure(&"check_box")


## 按条目种类建立原生控件，并设置数值范围或下拉选项。[br]
## [param p_kind] 是控件种类：check_box、check_button、option_button、slider、spin_box、
## progress_bar、line_edit 或 text_edit。[br]
## [param p_minimum] 是数值控件最小值。[br]
## [param p_maximum] 是数值控件最大值。[br]
## [param p_step] 是滑条或数值框步长。[br]
## [param p_options] 是下拉选项文本。
func configure(
	p_kind: StringName,
	p_minimum: float = 0.0,
	p_maximum: float = 100.0,
	p_step: float = 1.0,
	p_options: PackedStringArray = PackedStringArray(),
) -> void:
	if _native_control != null:
		_margin.remove_child(_native_control)
		_native_control.queue_free()
		_native_control = null
	_native_kind = p_kind
	match p_kind:
		&"check_box":
			_native_control = _make_toggle(false)
		&"check_button":
			_native_control = _make_toggle(true)
		&"option_button":
			_native_control = _make_option(p_options)
		&"slider":
			var slider: HSlider = HSlider.new()
			slider.min_value = p_minimum
			slider.max_value = p_maximum
			slider.step = p_step
			slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_native_control = slider
			slider.value_changed.connect(_on_native_value_changed)
		&"spin_box":
			var spin: SpinBox = SpinBox.new()
			spin.min_value = p_minimum
			spin.max_value = p_maximum
			spin.step = p_step
			spin.update_on_text_changed = true
			spin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_native_control = spin
			spin.value_changed.connect(_on_native_value_changed)
		&"progress_bar":
			var progress: ProgressBar = ProgressBar.new()
			progress.min_value = p_minimum
			progress.max_value = p_maximum
			progress.step = p_step
			progress.show_percentage = true
			progress.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			progress.focus_mode = Control.FOCUS_NONE
			_native_control = progress
		&"line_edit":
			var line: LineEdit = LineEdit.new()
			line.select_all_on_focus = true
			line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_native_control = line
			line.text_changed.connect(_on_native_text_changed)
		&"text_edit":
			var editor: TextEdit = TextEdit.new()
			editor.custom_minimum_size = Vector2(420.0, 104.0)
			editor.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
			editor.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_native_control = editor
			editor.text_changed.connect(_on_native_text_edit_changed)
		_:
			_native_kind = &"check_box"
			_native_control = _make_toggle(false)
	_margin.add_child(_native_control)
	_native_control.gui_input.connect(_on_native_gui_input)
	_native_control.mouse_entered.connect(_on_native_mouse_entered)
	var focus_control: Control = _get_focus_control()
	if focus_control != _native_control:
		focus_control.gui_input.connect(_on_native_gui_input)
		focus_control.mouse_entered.connect(_on_native_mouse_entered)
	if focus_control.focus_mode != Control.FOCUS_NONE:
		focus_control.focus_entered.connect(_on_native_focus_entered)
	if _view_state != null:
		_render_entry_view(_view_state)


## 返回当前原生控件，未配置时为 null。
func get_native_control() -> Control:
	return _native_control


## 返回原生控件当前的用户值。[br]
## 复选和开关返回 bool，下拉返回选中索引，数值控件返回 float，文本控件返回 String。
func get_native_value() -> Variant:
	if _native_control == null:
		return null
	if _native_control is OptionButton:
		return (_native_control as OptionButton).selected
	if _native_control is BaseButton:
		return (_native_control as BaseButton).button_pressed
	if _native_control is Range:
		return (_native_control as Range).value
	if _native_control is LineEdit:
		return (_native_control as LineEdit).text
	if _native_control is TextEdit:
		return (_native_control as TextEdit).text
	return null


## 原生控件当前是否持有真实键盘焦点。
func has_native_focus() -> bool:
	var focus_control: Control = _get_focus_control()
	return focus_control != null and focus_control.has_focus()


## 把条目状态同步到原生控件，并在获得菜单焦点时接管键盘。[br]
## [param p_view_state] 是本次显示快照。
func _render_entry_view(p_view_state: MenuEntryViewState) -> void:
	if _native_control == null:
		return
	var desired_kind: StringName = p_view_state.kind
	if desired_kind == &"toggle":
		desired_kind = &"check_button"
	elif desired_kind == &"choice":
		desired_kind = &"option_button"
	elif desired_kind == &"counter":
		desired_kind = &"spin_box"
	if desired_kind != _native_kind:
		configure(desired_kind)
	_native_control.visible = p_view_state.visible
	if _native_control is OptionButton:
		var option: OptionButton = _native_control as OptionButton
		option.disabled = not p_view_state.enabled
		var index: int = clampi(int(p_view_state.value), 0, maxi(option.item_count - 1, 0))
		if option.selected != index:
			option.select(index)
	elif _native_control is BaseButton:
		var toggle: BaseButton = _native_control as BaseButton
		toggle.text = p_view_state.label
		toggle.disabled = not p_view_state.enabled
		var pressed: bool = bool(p_view_state.value)
		if toggle.button_pressed != pressed:
			toggle.set_pressed_no_signal(pressed)
	elif _native_control is SpinBox:
		var spin: SpinBox = _native_control as SpinBox
		spin.editable = p_view_state.enabled
		_set_range_value(spin, p_view_state.value)
	elif _native_control is Range:
		if _native_control is HSlider:
			(_native_control as HSlider).editable = p_view_state.enabled
		_set_range_value(_native_control as Range, p_view_state.value)
	elif _native_control is LineEdit:
		var line: LineEdit = _native_control as LineEdit
		line.editable = p_view_state.enabled
		line.placeholder_text = p_view_state.label
		var next_line_text: String = str(p_view_state.value)
		if line.text != next_line_text:
			line.text = next_line_text
	elif _native_control is TextEdit:
		var editor: TextEdit = _native_control as TextEdit
		editor.editable = p_view_state.enabled
		editor.placeholder_text = p_view_state.label
		var next_editor_text: String = str(p_view_state.value)
		if editor.text != next_editor_text:
			editor.text = next_editor_text
	var focus_control: Control = _get_focus_control()
	if focus_control.focus_mode != Control.FOCUS_NONE:
		if p_view_state.focused and p_view_state.enabled and is_inside_tree():
			if not focus_control.has_focus():
				focus_control.grab_focus.call_deferred()
		elif focus_control.has_focus():
			focus_control.release_focus()


## 返回承接键盘焦点的真实控件。[br]
## SpinBox 的焦点在内部 LineEdit 上，其他控件直接使用自身。
func _get_focus_control() -> Control:
	if _native_control is SpinBox:
		return (_native_control as SpinBox).get_line_edit()
	return _native_control


## 把状态中的值写入数值型原生控件，不发出值变化通知。[br]
## [param p_range] 是目标控件。[br]
## [param p_value] 是待转换的值。
func _set_range_value(p_range: Range, p_value: Variant) -> void:
	var next_value: float = clampf(float(p_value), p_range.min_value, p_range.max_value)
	if not is_equal_approx(p_range.value, next_value):
		p_range.set_value_no_signal(next_value)


## 创建复选或开关按钮并接入状态信号。[br]
## [param p_switch] 为 true 时创建 CheckButton，否则创建 CheckBox。
func _make_toggle(p_switch: bool) -> BaseButton:
	var toggle: BaseButton = CheckButton.new() if p_switch else CheckBox.new()
	toggle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	toggle.toggled.connect(_on_native_value_changed)
	return toggle


## 创建下拉按钮并填入选项。[br]
## [param p_options] 为空时使用三个示例选项。
func _make_option(p_options: PackedStringArray) -> OptionButton:
	var option: OptionButton = OptionButton.new()
	option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var items: PackedStringArray = p_options
	if items.is_empty():
		items = PackedStringArray(["标准", "性能", "画质"])
	for item: String in items:
		option.add_item(item)
	option.item_selected.connect(_on_native_value_changed)
	return option


## 转发原生控件的值变化。[br]
## [param p_value] 是控件发出的事件值，可能为值或索引。
func _on_native_value_changed(p_value: Variant) -> void:
	var output: Variant = p_value
	if _native_control is OptionButton:
		output = (_native_control as OptionButton).selected
	elif _native_control is BaseButton:
		output = (_native_control as BaseButton).button_pressed
	elif _native_control is Range:
		output = (_native_control as Range).value
	native_value_changed.emit(output)


## 转发单行文本变化。[br]
## [param p_text] 是控件中的新文本。
func _on_native_text_changed(p_text: String) -> void:
	native_value_changed.emit(p_text)


## 转发多行文本变化，无参数。
func _on_native_text_edit_changed() -> void:
	if _native_control is TextEdit:
		native_value_changed.emit((_native_control as TextEdit).text)


## 用户把真实焦点移到控件时请求菜单同步焦点，无参数。
func _on_native_focus_entered() -> void:
	if _is_focused:
		return
	native_focus_requested.emit()


## 鼠标进入真实控件时请求把菜单焦点同步到本条目，无返回值。[br]
## 已聚焦的条目不再请求，避免与展示器同步时形成重复派发。[br]
## 是否允许鼠标聚焦由路由器决定，控件自身仍保留原生交互。
func _on_native_mouse_entered() -> void:
	if _is_focused:
		return
	native_focus_requested.emit()


## 取消键退出原生编辑并把其余未处理方向键交还菜单路由器。[br]
## 按键被控件实际接受时播放当前样式的对应提示音，鼠标改值和值变化不发声。[br]
## [param p_event] 是原生控件收到的 GUI 输入。
func _on_native_gui_input(p_event: InputEvent) -> void:
	var key: InputEventKey = p_event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.keycode == KEY_ESCAPE:
		var focus_control: Control = _get_focus_control()
		if focus_control != null and focus_control.has_focus():
			_play_native_feedback(false)
			focus_control.release_focus()
		if _native_control != null:
			_native_control.accept_event()
		return
	if _is_native_confirm_key(key):
		_play_native_feedback(true)


## 判断按键是否由当前原生控件作为一次确认或数值操作接受。[br]
## 按钮族只把确认键算作操作，滑条和数值框只把实际调值的按键算作操作。[br]
## 文本输入与仅移动光标的按键返回 false，不因连续改值播放提示音。[br]
## [param p_key] 是按下且非回显的键盘事件。
func _is_native_confirm_key(p_key: InputEventKey) -> bool:
	if _native_control is OptionButton:
		return (
			p_key.is_action_pressed(&"ui_accept")
			or p_key.keycode == KEY_UP
			or p_key.keycode == KEY_DOWN
			or p_key.keycode == KEY_LEFT
			or p_key.keycode == KEY_RIGHT
		)
	if _native_control is BaseButton:
		return p_key.is_action_pressed(&"ui_accept")
	if _native_control is Range:
		return (
			p_key.keycode == KEY_LEFT
			or p_key.keycode == KEY_RIGHT
			or p_key.keycode == KEY_UP
			or p_key.keycode == KEY_DOWN
			or p_key.keycode == KEY_PAGEUP
			or p_key.keycode == KEY_PAGEDOWN
			or p_key.keycode == KEY_HOME
			or p_key.keycode == KEY_END
		)
	return false


## 用当前条目的样式播放一次原生键盘反馈。[br]
## [param p_confirm] 为 true 时按可用性选择确认或禁用确认音。[br]
## 为 false 时选择取消音。没有样式或对应槽位为空时静音，无返回值。
func _play_native_feedback(p_confirm: bool) -> void:
	if _skin_style == null or _skin_style.sound == null:
		return
	var sound: MenuSound = _skin_style.sound
	if not p_confirm:
		play_feedback_sound(sound.cancel_sound)
	elif _view_state != null and not _view_state.enabled:
		play_feedback_sound(sound.disabled_confirm_sound)
	else:
		play_feedback_sound(sound.confirm_sound)
