extends MenuShowcaseBase


##
## 原生控件、富文本图标与声音预设说明演示。
##
## 八个条目分别使用真实的 CheckBox、CheckButton、OptionButton、HSlider、SpinBox、[br]
## ProgressBar、LineEdit 与 TextEdit，展示器把值写回会话，右侧展示真实快照。[br]
## 方向键移动菜单焦点，Tab 在原生控件间切换。按 M 或右侧按钮切换鼠标许可。[br]
## 声音部分只展示空预设的静音行为与配置方法，不附带也不播放任何音效。
##


## 本演示的页面标识。
const PAGE_ID: StringName = &"native_demo"

## 富文本示例使用的内置图标路径（原始 16 × 16 像素）。
const ICON_PATH: String = "res://addons/menu_box/icons/menu_box.svg"

## 画质下拉框的三个选项。
const QUALITY_OPTIONS: Array[String] = ["精简", "均衡", "高画质"]

## 原生条目配置表：依次为标识、种类、标签、初始值。
const NATIVE_ENTRIES: Array[Dictionary] = [
	{"id": &"equip", "kind": &"check_box", "label": "携带火把（CheckBox）", "value": true},
	{"id": &"sound", "kind": &"check_button", "label": "开启环境音（CheckButton）", "value": false},
	{"id": &"quality", "kind": &"option_button", "label": "画质（OptionButton）", "value": 1},
	{"id": &"volume", "kind": &"slider", "label": "音量（HSlider）", "value": 60.0},
	{"id": &"dice", "kind": &"spin_box", "label": "骰子调整（SpinBox）", "value": 3.0},
	{"id": &"progress", "kind": &"progress_bar", "label": "行囊进度（ProgressBar）", "value": 62.0},
	{"id": &"name", "kind": &"line_edit", "label": "角色名（LineEdit）", "value": "阿岚"},
	{"id": &"note", "kind": &"text_edit", "label": "旅途备注（TextEdit）", "value": "带火把、绳索与干粮。"},
]


## 菜单控制器。
var _controller: MenuController = null

## 菜单展示器。
var _presenter: MenuPresenter = null

## 键盘输入路由器。菜单条目与原生控件都受鼠标开关约束，M 键可切换。
var _router: MenuInputRouter = null

## 面板外层的鼠标开关按钮。
var _mouse_toggle: Button = null

## 面向用户说明鼠标许可状态的标签。
var _mouse_status_label: Label = null

## 当前活动会话。
var _session: MenuSession = null

## 富文本示例标签。
var _rich_label: RichTextLabel = null

## 图标原始尺寸说明标签。
var _icon_size_label: Label = null

## 声音预设说明标签。
var _sound_label: Label = null

## 当前所有原生值的摘要。
var _values_label: Label = null

## 最近一次变化或确认的反馈。
var _feedback_label: Label = null

## 每次新建原生视图时登记的条目状态：条目状态标识 → 配置字典。
var _entry_configs: Dictionary[StringName, Dictionary] = {}

## 上一次刷新时各原生条目的格式化值，用于在写回会话后指出是哪个控件发生了变化。
var _last_values: Dictionary[StringName, String] = {}

## 是否已经记录过一次原生值基线，首次填充列表时不报告最近变化。
var _has_value_baseline: bool = false


## 构建富文本卡片、原生控件面板与实时值面板。
func _build_page() -> void:
	var content: VBoxContainer = _add_shell(
		"03 / 06 · 原生与富文本 · NATIVE CONTROLS",
		"原生控件、富文本与声音",
		"这些不是仿制的标签：复选框、开关、下拉框、滑条、数值框、进度条和文本框都是真实 Godot 控件。",
	)
	var cards_row: HBoxContainer = make_hbox(14)
	content.add_child(cards_row)
	_build_rich_card(cards_row)
	_build_sound_card(cards_row)
	var main_row: HBoxContainer = make_hbox(16)
	main_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(main_row)
	_build_controls_panel(main_row)
	_build_values_panel(main_row)
	_refresh_values()


## 创建富文本卡片：包含颜色、加粗、图标与原始尺寸说明。
func _build_rich_card(p_parent: HBoxContainer) -> void:
	var panel: PanelContainer = make_panel(COLOR_SURFACE, COLOR_BORDER, 14, 16)
	panel.name = "RichTextPanel"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_stretch_ratio = 1.15
	p_parent.add_child(panel)
	var box: VBoxContainer = make_vbox(4)
	panel.add_child(box)
	box.add_child(make_label("富文本 DisplayMode.RICH_TEXT", 16, COLOR_MUTED))
	_rich_label = RichTextLabel.new()
	_rich_label.name = "RichTextSample"
	_rich_label.bbcode_enabled = true
	_rich_label.fit_content = true
	_rich_label.scroll_active = false
	_rich_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_rich_label.custom_minimum_size = Vector2(0.0, 34.0)
	_rich_label.add_theme_font_size_override("normal_font_size", 20)
	_rich_label.add_theme_font_size_override("bold_font_size", 20)
	_rich_label.text = (
		"[b][color=#5eead4]内置图标[/color][/b] [img]%s[/img] "
		+ "[color=#fbbf24]金色强调[/color] · [color=#fb7185]珊瑚提示[/color]"
	) % ICON_PATH
	box.add_child(_rich_label)
	var info: String = "图标原始尺寸：待读取"
	var texture: Texture2D = load(ICON_PATH) as Texture2D
	if texture != null:
		info = "图标原始尺寸：%d × %d px；[img] 标签按原尺寸绘制，不放大填充。" % [
			texture.get_width(),
			texture.get_height(),
		]
	_icon_size_label = make_label(info, 15, COLOR_MUTED, true)
	_icon_size_label.name = "IconSizeInfo"
	box.add_child(_icon_size_label)


## 创建声音说明卡片：只解释空预设与配置方法，不加入任何 AudioStreamPlayer。
func _build_sound_card(p_parent: HBoxContainer) -> void:
	var panel: PanelContainer = make_panel(COLOR_SURFACE, COLOR_BORDER, 14, 16)
	panel.name = "SoundPanel"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_stretch_ratio = 0.85
	p_parent.add_child(panel)
	var box: VBoxContainer = make_vbox(4)
	panel.add_child(box)
	box.add_child(make_label("声音预设 · 默认静音", 16, COLOR_MUTED))
	_sound_label = make_label("", 16, COLOR_WARN, true)
	_sound_label.name = "SoundInfo"
	_sound_label.text = (
		"当前音效：空预设（不播放）。MenuEntryStyle.sound 是 MenuSound，三个槽位 "
		+ "confirm_sound / cancel_sound / disabled_confirm_sound 默认均为 null（静音）。\n"
		+ "此演示不附带音频，也不恢复内置音效；如需提示音，请把自行准备的 WAV 赋给对应槽位。"
	)
	box.add_child(_sound_label)


## 创建承载八个原生条目的菜单面板。
func _build_controls_panel(p_parent: HBoxContainer) -> void:
	var left: PanelContainer = make_panel(COLOR_SURFACE, COLOR_BORDER, 14, 16)
	left.name = "NativeMenuPanel"
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.18
	p_parent.add_child(left)
	var box: VBoxContainer = make_vbox(8)
	left.add_child(box)
	box.add_child(make_label("真实控件 · 点击、Tab 或拖动即可编辑", 16, COLOR_ACCENT))
	var scroll: ScrollContainer = make_scroll()
	scroll.name = "NativeScroll"
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(scroll)
	var rows: VBoxContainer = VBoxContainer.new()
	rows.name = "NativeRowsHost"
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", 4)
	scroll.add_child(rows)
	_presenter = MenuPresenter.new()
	_presenter.name = "MenuPresenter"
	_presenter.view_container = rows
	_presenter.skin = _make_native_skin()
	_presenter.entry_view_factory = _create_native_view
	add_child(_presenter)
	_router = MenuInputRouter.new()
	_router.name = "MenuInputRouter"
	_router.mouse_input_enabled = false
	_router.confirm_action = &"confirm"
	_router.cancel_action = &"cancel"
	_router.move_up_action = &"move_up"
	_router.move_down_action = &"move_down"
	_router.move_left_action = &"move_left"
	_router.move_right_action = &"move_right"
	add_child(_router)
	var page: MenuPage = MenuPage.new()
	page.name = "NativePage"
	page.page_id = PAGE_ID
	page.initial_focus_id = &"equip"
	page.navigation_policy = LinearNavigationPolicy.new()
	for spec: Dictionary in NATIVE_ENTRIES:
		var entry: MenuEntry = MenuEntry.new()
		entry.name = "NativeEntry_%s" % str(spec["id"])
		entry.entry_id = spec["id"] as StringName
		entry.kind = spec["kind"] as StringName
		entry.label = str(spec["label"])
		entry.value = spec["value"]
		entry.extra[&"options"] = QUALITY_OPTIONS
		entry.extra[&"minimum"] = 0.0
		entry.extra[&"maximum"] = 100.0
		entry.extra[&"step"] = 1.0
		page.add_child(entry)
		var config: Dictionary = spec.duplicate()
		config["options"] = QUALITY_OPTIONS
		_entry_configs[entry.entry_id] = config
	_controller = MenuController.new()
	_controller.add_child(page)
	_controller.name = "MenuController"
	_controller.presenter = _presenter
	_controller.router = _router
	_controller.auto_setup = false
	_controller.initial_page_id = PAGE_ID
	add_child(_controller)
	_controller.setup()
	_session = _controller.stack.get_active_session()
	if _session != null:
		_session.changed.connect(_on_session_changed)
	_controller.stack.action_rejected.connect(_on_action_rejected)
	_router.mouse_input_toggled.connect(_on_mouse_input_toggled)
	_on_session_changed()


## 创建右侧实时值面板。
func _build_values_panel(p_parent: HBoxContainer) -> void:
	var right: PanelContainer = make_panel(COLOR_SURFACE, COLOR_BORDER, 16, 16)
	right.name = "NativeValuesPanel"
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_stretch_ratio = 0.82
	p_parent.add_child(right)
	var box: VBoxContainer = make_vbox(8)
	right.add_child(box)
	box.add_child(make_label("会话真实值 · 控件 → MenuSession", 16, COLOR_MUTED))
	_values_label = make_label("", 17, COLOR_TEXT, true)
	_values_label.name = "NativeValuesLabel"
	_values_label.add_theme_constant_override("line_spacing", 3)
	box.add_child(_values_label)
	_feedback_label = make_label("最近变化：等待编辑控件", 16, COLOR_ACCENT, true)
	_feedback_label.name = "NativeFeedbackLabel"
	box.add_child(_feedback_label)
	_mouse_toggle = make_button("开启鼠标输入  M", true)
	_mouse_toggle.name = "MouseToggleButton"
	_mouse_toggle.tooltip_text = "切换后可用鼠标悬停/点击菜单条目与编辑原生控件；键盘操作不受影响。"
	_mouse_toggle.custom_minimum_size = Vector2(0.0, 42.0)
	_mouse_toggle.pressed.connect(_on_mouse_toggle_pressed)
	box.add_child(_mouse_toggle)
	_mouse_status_label = make_label("", 15, COLOR_MUTED, true)
	_mouse_status_label.name = "MouseStatusLabel"
	box.add_child(_mouse_status_label)
	_on_mouse_input_toggled(_router.mouse_input_enabled)
	var hint: Label = make_label(
		"操作提示：默认拦截鼠标；按 M 或点上方按钮开启后可点击、拖动原生控件。\n"
		+ "键盘：Tab 在原生控件间切换，← → 移动菜单焦点；聚焦滑条时用方向键调值，亦可用 Tab 到文本框直接输入。\n"
		+ "编辑后的值由展示器的 native_value_changed 写回会话，右侧随之刷新。",
		15,
		COLOR_MUTED,
		true,
	)
	hint.name = "NativeHint"
	box.add_child(hint)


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


## 为原生条目生成带样式的视图配置：条目种类不同，数值范围或下拉选项不同。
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


## 原生条目在容器内的内边距与最小高度。
func _make_native_skin() -> MenuSkin:
	var style: MenuEntryStyle = MenuEntryStyle.new()
	style.minimum_size = Vector2(0.0, 46.0)
	style.padding_left = 8
	style.padding_right = 8
	style.padding_top = 2
	style.padding_bottom = 2
	var last_style: MenuEntryStyle = style.duplicate() as MenuEntryStyle
	last_style.minimum_size = Vector2(0.0, 112.0)
	var skin: MenuSkin = MenuSkin.new()
	skin.default_style = style
	skin.id_styles[&"note"] = last_style
	return skin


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


## 刷新右侧全部值，并保持最近一次反馈文本不被覆盖。
func _refresh_values() -> void:
	if _session == null or _session.state == null or _values_label == null:
		return
	var lines: PackedStringArray = PackedStringArray()
	var current_values: Dictionary[StringName, String] = {}
	for spec: Dictionary in NATIVE_ENTRIES:
		var entry_id: StringName = spec["id"] as StringName
		var formatted: String = _format_value(_session.get_entry(entry_id))
		current_values[entry_id] = formatted
		lines.append(formatted)
	_values_label.text = "\n".join(lines)
	if _has_value_baseline and _feedback_label != null:
		for spec: Dictionary in NATIVE_ENTRIES:
			var changed_id: StringName = spec["id"] as StringName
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
