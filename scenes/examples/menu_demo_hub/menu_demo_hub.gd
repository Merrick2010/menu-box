extends MenuShowcaseBase


##
## 六个菜单能力演示的总入口。
##
## 六个入口按钮由标准 Godot Button 构成，鼠标点击、方向键加 Enter 或空格都能打开。[br]
## 数字键 1–6 可直接跳到对应演示，本页是项目主场景，各演示的页脚可返回这里。
##


## 入口顺序、标题、覆盖要点与目标场景路径。
const ENTRIES: Array[Dictionary] = [
	{
		"tag": "01",
		"title": "输入与鼠标开关",
		"coverage": "覆盖输入：默认拦截鼠标，显式开启后悬停与点击恢复，键盘始终可用",
		"path": "res://scenes/examples/menu_input_demo/menu_input_demo.tscn",
	},
	{
		"tag": "02",
		"title": "导航与翻页策略",
		"coverage": "覆盖翻页：一维与二维分页、居中滚动，以及统一中文预设驱动的线性、网格和空间导航",
		"path": "res://scenes/examples/menu_navigation_demo/menu_navigation_demo.tscn",
	},
	{
		"tag": "03",
		"title": "原生控件与富文本图标",
		"coverage": "覆盖原生：八种真实控件、RICH_TEXT 富文本与 [img] 图标、声音资源说明",
		"path": "res://scenes/examples/menu_native_demo/menu_native_demo.tscn",
	},
	{
		"tag": "04",
		"title": "皮肤与自定义样式",
		"coverage": "覆盖皮肤：blue 与 deltarune 预设切换、零值继承、id / kind 样式查找",
		"path": "res://scenes/examples/menu_skin_demo/menu_skin_demo.tscn",
	},
	{
		"tag": "05",
		"title": "多级嵌套与暂停策略",
		"coverage": "覆盖场景栈：真实 MenuSceneHost、冻结与仅拦输入、常驻可见、返回值与状态保留",
		"path": "res://scenes/examples/menu_nested_demo/menu_nested_demo.tscn",
	},
	{
		"tag": "06",
		"title": "综合完整业务",
		"coverage": "覆盖综合：行囊整理与确认返回多层、混合条目类型、真实值与键盘操作",
		"path": "res://scenes/examples/menu_complete_demo/menu_complete_demo.tscn",
	},
]


## 已发出的场景切换，用于避免连点重复加载。
var _opening: bool = false

## 按入口顺序保存的六个入口按钮。
var _buttons: Array[Button] = []


## 构建左侧说明与右侧两列三行入口卡片，并配置方向键循环邻接。
func _build_page() -> void:
	var margin: MarginContainer = MarginContainer.new()
	margin.name = "HubMargin"
	margin.add_theme_constant_override("margin_left", 36)
	margin.add_theme_constant_override("margin_right", 36)
	margin.add_theme_constant_override("margin_top", 24)
	margin.add_theme_constant_override("margin_bottom", 22)
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var row: HBoxContainer = make_hbox(28)
	margin.add_child(row)
	var hero: VBoxContainer = make_vbox(12)
	hero.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hero.size_flags_stretch_ratio = 0.82
	row.add_child(hero)
	hero.add_child(make_label("MENU BOX · INTERACTIVE SHOWCASE", 14, COLOR_ACCENT))
	page_title_label = make_label("Menu Box\n菜单演示总入口", 44, COLOR_TEXT)
	page_title_label.name = "HubTitle"
	hero.add_child(page_title_label)
	var intro: Label = make_label(
		"六个可独立 F6 运行的演示，均采用统一深色界面；"
		+ "从输入开关、导航翻页一路看到皮肤、场景栈与完整业务。",
		19,
		COLOR_MUTED,
		true,
	)
	intro.name = "HubIntro"
	hero.add_child(intro)
	var spacer: Control = Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hero.add_child(spacer)
	var tips: PanelContainer = make_panel(COLOR_SURFACE, COLOR_BORDER, 18, 16)
	tips.name = "HubTips"
	hero.add_child(tips)
	var tip_box: VBoxContainer = make_vbox(8)
	tips.add_child(tip_box)
	tip_box.add_child(make_label("操作提示", 18, COLOR_ACCENT))
	var tip_text: Label = make_label(
		"鼠标：点击右侧入口按钮\n"
		+ "键盘：方向键或 Tab 移动焦点，Enter / 空格打开\n"
		+ "数字键 1–6：直接打开对应演示\n"
		+ "各演示内按 Esc 或点「返回总入口」回到这里",
		17,
		COLOR_TEXT,
		true,
	)
	tip_text.add_theme_constant_override("line_spacing", 5)
	tip_box.add_child(tip_text)
	var grid: GridContainer = GridContainer.new()
	grid.name = "HubEntries"
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.size_flags_stretch_ratio = 1.18
	row.add_child(grid)
	for index: int in range(ENTRIES.size()):
		var item: Dictionary = ENTRIES[index]
		var card: VBoxContainer = make_vbox(6)
		card.name = "EntryCard%d" % (index + 1)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(card)
		var button: Button = make_button("", false)
		button.name = "EntryButton%d" % (index + 1)
		button.text = "%s  %s" % [str(item["tag"]), str(item["title"])]
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.custom_minimum_size = Vector2(0.0, 56.0)
		button.add_theme_font_size_override("font_size", 22)
		button.tooltip_text = str(item["coverage"])
		button.pressed.connect(_on_entry_pressed.bind(str(item["path"])))
		card.add_child(button)
		_buttons.append(button)
		var caption: Label = make_label(str(item["coverage"]), 15, COLOR_MUTED, true)
		caption.name = "EntryCaption%d" % (index + 1)
		card.add_child(caption)
	for index: int in range(_buttons.size()):
		var button: Button = _buttons[index]
		if index % 2 == 1:
			button.focus_neighbor_left = button.get_path_to(_buttons[index - 1])
		else:
			button.focus_neighbor_left = NodePath("")
		if index % 2 == 0 and index + 1 < _buttons.size():
			button.focus_neighbor_right = button.get_path_to(_buttons[index + 1])
		else:
			button.focus_neighbor_right = NodePath("")
		button.focus_neighbor_top = button.get_path_to(_buttons[(index + 4) % 6])
		button.focus_neighbor_bottom = button.get_path_to(_buttons[(index + 2) % 6])
	_buttons[0].grab_focus.call_deferred()


## 总入口无需再用 Esc 返回自身，使焦点留在当前按钮上。
func _is_escape_handled() -> bool:
	return false


## 数字键 1–6 直接打开对应演示。
func _unhandled_key_input(p_event: InputEvent) -> void:
	var key: InputEventKey = p_event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.keycode < KEY_1 or key.keycode > KEY_6:
		return
	get_viewport().set_input_as_handled()
	_on_entry_pressed(str(ENTRIES[key.keycode - KEY_1]["path"]))


## 打开入口按钮绑定的演示场景，切换失败时允许再次尝试。
func _on_entry_pressed(p_path: String) -> void:
	if _opening:
		return
	_opening = true
	var error_code: Error = get_tree().change_scene_to_file(p_path)
	if error_code != OK:
		_opening = false
		push_error("无法打开演示场景：%s（错误码 %d）" % [p_path, error_code])
