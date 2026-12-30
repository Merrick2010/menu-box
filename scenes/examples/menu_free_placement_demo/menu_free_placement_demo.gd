extends MenuShowcaseBase


##
## 自由摆放、实际几何导航与普通控件适配的可交互测试台。[br]
## 每张卡片都是场景外代码创建的普通 [Button]，由 [MenuEntryViewControl] 包装成菜单视图，
## 再交给 [MenuPlacementLayout] 摆放。方向键按控件的实际矩形选路，不读取声明顺序。[br]
## L 在错位像素坐标与稀疏整数网格之间切换，M 或工具按钮切换鼠标许可，Esc 返回总入口。
##


## 演示页面标识，也是动作注册和测试查询使用的名字。
const PAGE_ID: StringName = &"free_placement_demo"

## 初始焦点，故意不放在声明顺序的第一个条目上。
const INITIAL_FOCUS: StringName = &"play"

## 卡片声明顺序。[br]
## 与画面位置故意不同，用来发现仍按列表顺序导航的实现。
const CARD_ORDER: Array[StringName] = [
	&"settings", &"map", &"profile", &"journal",
	&"play", &"camp", &"inventory", &"skills",
]

## 保持三列错位设计所需的最小画布宽度。[br]
## 窄视口改用双列紧凑坐标。
const WIDE_LAYOUT_MIN_WIDTH: float = 1480.0

## 工程基准视口下的双列错位坐标。[br]
## 每张卡片仍由独立像素位置决定。
const COMPACT_POSITIONS: Dictionary[StringName, Vector2] = {
	&"profile": Vector2(16, 24),
	&"play": Vector2(420, 12),
	&"inventory": Vector2(438, 150),
	&"settings": Vector2(24, 162),
	&"skills": Vector2(18, 288),
	&"map": Vector2(436, 280),
	&"camp": Vector2(26, 416),
	&"journal": Vector2(414, 404),
}

## 基准视口的稀疏整数网格坐标。[br]
## 保持双列四行并把 Entry 的实际矩形用作选路依据。
const COMPACT_GRID_POSITIONS: Dictionary[StringName, Vector2i] = {
	&"profile": Vector2i(0, 0),
	&"play": Vector2i(1, 0),
	&"inventory": Vector2i(1, 1),
	&"settings": Vector2i(0, 1),
	&"skills": Vector2i(0, 2),
	&"map": Vector2i(1, 2),
	&"camp": Vector2i(0, 3),
	&"journal": Vector2i(1, 3),
}

## 八张卡片的声明、像素布局、网格坐标、自然尺寸与配色类型。
const CARDS: Dictionary[StringName, Variant] = {
	&"profile": {
		&"title": "旅者档案",
		&"detail": "Lv.12 · 赤焰剑士",
		&"pos": Vector2(16, 24),
		&"grid": Vector2i(0, 0),
		&"size": Vector2(260, 88),
		&"tone": &"standard",
	},
	&"play": {
		&"title": "开始探索",
		&"detail": "新旅程 · 从营地出发",
		&"pos": Vector2(296, 12),
		&"grid": Vector2i(1, 0),
		&"size": Vector2(310, 104),
		&"tone": &"primary",
	},
	&"inventory": {
		&"title": "旅途行囊",
		&"detail": "8 件道具 · 3 枚徽章",
		&"pos": Vector2(646, 34),
		&"grid": Vector2i(2, 0),
		&"size": Vector2(238, 88),
		&"tone": &"standard",
	},
	&"settings": {
		&"title": "设置选项",
		&"detail": "音乐：开 · 动态效果：标准",
		&"pos": Vector2(34, 164),
		&"grid": Vector2i(0, 1),
		&"size": Vector2(258, 90),
		&"tone": &"standard",
	},
	&"skills": {
		&"title": "技能图谱",
		&"detail": "已点亮 6 / 12 个节点",
		&"pos": Vector2(322, 170),
		&"grid": Vector2i(1, 1),
		&"size": Vector2(262, 88),
		&"tone": &"standard",
	},
	&"map": {
		&"title": "世界地图",
		&"detail": "星港码头 · 3 个标记",
		&"pos": Vector2(644, 150),
		&"grid": Vector2i(2, 1),
		&"size": Vector2(244, 98),
		&"tone": &"standard",
	},
	&"camp": {
		&"title": "营火休整",
		&"detail": "已休整 0 次 · 状态良好",
		&"pos": Vector2(82, 302),
		&"grid": Vector2i(0, 2),
		&"size": Vector2(264, 92),
		&"tone": &"warm",
	},
	&"journal": {
		&"title": "任务手记",
		&"detail": "2 条进行中 · 1 条可交付",
		&"pos": Vector2(392, 300),
		&"grid": Vector2i(1, 2),
		&"size": Vector2(284, 94),
		&"tone": &"standard",
	},
}

## 普通按钮确认后的简短说明。
const CARD_MESSAGES: Dictionary[StringName, String] = {
	&"profile": "这里可以打开角色档案、替换头像或进入属性页。",
	&"play": "这里可以保存选择、压入冒险页面或切换到游戏场景。",
	&"inventory": "这里可以打开背包、查看装备详情或执行道具操作。",
	&"settings": "这里适合修改音量、画质或辅助功能选项。",
	&"skills": "这里可以打开技能树、消耗技能点或预览新招式。",
	&"map": "这里可以打开区域地图、选择目的地或标记收藏点。",
	&"camp": "这里可以整备队伍、恢复状态或推进游戏内时间。",
	&"journal": "这里可以查看任务进度、阅读线索或领取奖励。",
}


## 菜单控制器。[br]
## 在建立界面后挂到本场景。
var _controller: MenuController = null

## 键盘与鼠标输入路由器。
var _router: MenuInputRouter = null

## 插件展示器，负责创建和复用普通控件的适配视图。
var _presenter: MenuPresenter = null

## 承载全部适配视图的像素与稀疏网格布局容器。
var _layout: MenuPlacementLayout = null

## 棋盘空白处的装饰说明。[br]
## 随布局密度移到不会遮挡卡片或被面板裁切的位置。
var _empty_slot_note: Label = null

## 当前活动会话。
var _session: MenuSession = null

## 适配器创建的原始按钮，用于读取和更新普通控件自身的状态。
var _raw_buttons: Dictionary[StringName, Button] = {}

## 每张卡片第一行的 Label，展示选中标题。
var _title_labels: Dictionary[StringName, Label] = {}

## 每张卡片的说明 Label，展示普通控件自己的状态。
var _detail_labels: Dictionary[StringName, Label] = {}

## 演示内保存的音乐开关状态，不触碰任何真实音频。
var _music_enabled: bool = true

## 演示内累计的营火休整次数。
var _camp_count: int = 0

## 页眉返回按钮。
var _back_to_hub: Button = null

## 页眉主标题。
var _page_title_label: Label = null

## 切换自由坐标与稀疏整数网格的工具按钮。
var _layout_toggle: Button = null

## 切换鼠标许可的工具按钮。
var _mouse_toggle: Button = null

## 左侧棋盘上方的布局说明。
var _board_hint: Label = null

## 右侧实时反馈标题。
var _feedback_headline: Label = null

## 右侧实时反馈补充说明。
var _feedback_detail: Label = null

## 当前焦点条目的名称。
var _focus_title: Label = null

## 当前焦点的实际视图矩形与会话值。
var _focus_geometry: Label = null

## 当前坐标模式的规则说明。
var _rule_label: Label = null

## 当前鼠标许可状态。
var _mouse_status_label: Label = null

## 当前是否使用适配基准视口的双列坐标。
var _compact_placement: bool = false

## 初始尺寸确定前允许主动写入一次坐标密度。
var _placement_density_ready: bool = false


## 建立界面和菜单会话，绑定方向导航、确认处理与工具开关。
func _ready() -> void:
	_build_interface()
	_build_menu()
	_apply_placement_density()
	if not _controller.setup():
		return
	for entry_id: StringName in CARD_ORDER:
		_controller.context.register_action(entry_id, _on_action)
	_session = _controller.stack.get_active_session()
	if _session != null:
		_session.changed.connect(_on_session_changed)
	_controller.stack.action_rejected.connect(_on_action_rejected)
	_router.mouse_input_toggled.connect(_on_mouse_input_toggled)
	_on_mouse_input_toggled(_router.mouse_input_enabled)
	_refresh_layout_copy()
	_refresh_focus_inspector()
	_refresh_after_layout_change()
	resized.connect(_on_demo_resized)


## 用代码搭建演示外壳。[br]
## 只负责作者界面，所有卡片由展示器按会话创建。
func _build_interface() -> void:
	var backdrop: TextureRect = TextureRect.new()
	backdrop.name = &"Backdrop"
	var gradient: Gradient = Gradient.new()
	gradient.set_color(0, Color("0c1830"))
	gradient.set_color(1, Color("08111f"))
	var texture: GradientTexture2D = GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 64
	texture.height = 64
	texture.fill_from = Vector2(0.0, 0.0)
	texture.fill_to = Vector2(1.0, 1.0)
	backdrop.texture = texture
	backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	backdrop.stretch_mode = TextureRect.STRETCH_SCALE
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var margin: MarginContainer = MarginContainer.new()
	margin.name = &"PageMargin"
	margin.add_theme_constant_override("margin_left", 32)
	margin.add_theme_constant_override("margin_right", 32)
	margin.add_theme_constant_override("margin_top", 22)
	margin.add_theme_constant_override("margin_bottom", 16)
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var column: VBoxContainer = VBoxContainer.new()
	column.name = &"PageColumn"
	column.add_theme_constant_override("separation", 9)
	margin.add_child(column)

	var header: HBoxContainer = HBoxContainer.new()
	header.name = &"HeaderRow"
	column.add_child(header)
	var titles: VBoxContainer = VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.add_theme_constant_override("separation", 1)
	header.add_child(titles)
	titles.add_child(_make_label(
		"09 / 09 · 普通控件、自由摆放与实际几何导航", 15, COLOR_ACCENT, &"Kicker"
	))
	_page_title_label = _make_label(
		"自由站位棋盘 · 普通控件的坐标冒险", 34, COLOR_TEXT, &"PageTitle"
	)
	titles.add_child(_page_title_label)
	_back_to_hub = _make_tool_button("返回总入口 · Esc", &"BackToHub")
	_back_to_hub.custom_minimum_size = Vector2(196, 46)
	_back_to_hub.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_back_to_hub.pressed.connect(_return_to_hub)
	header.add_child(_back_to_hub)

	column.add_child(_make_label(
		"八张卡片都是普通 Button，没有自定义菜单脚本；位置和大小由容器决定，方向键读取它们的真实矩形。",
		18, COLOR_MUTED, &"IntroLabel"
	))

	var toolbar: HBoxContainer = HBoxContainer.new()
	toolbar.name = &"ToolRow"
	toolbar.add_theme_constant_override("separation", 10)
	column.add_child(toolbar)
	_layout_toggle = _make_tool_button("", &"LayoutToggle")
	_layout_toggle.tooltip_text = "在错位自由坐标与稀疏整数网格之间切换（L）"
	_layout_toggle.pressed.connect(_toggle_layout)
	set_tab_active(_layout_toggle, true)
	toolbar.add_child(_layout_toggle)
	_mouse_toggle = _make_tool_button("", &"MouseToggle")
	_mouse_toggle.tooltip_text = "切换菜单与原生控件的鼠标许可（M）"
	_mouse_toggle.pressed.connect(_toggle_mouse)
	toolbar.add_child(_mouse_toggle)
	var spacer: Control = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toolbar.add_child(spacer)
	toolbar.add_child(_make_label(
		"方向键移动焦点    Enter 确认    L 换布局    M 开关鼠标", 16, COLOR_MUTED, &"KeyHint"
	))

	var body: HBoxContainer = HBoxContainer.new()
	body.name = &"MainBody"
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 18)
	column.add_child(body)

	var board_column: VBoxContainer = VBoxContainer.new()
	board_column.name = &"BoardColumn"
	board_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board_column.add_theme_constant_override("separation", 8)
	body.add_child(board_column)
	var board_header: HBoxContainer = HBoxContainer.new()
	board_column.add_child(board_header)
	board_header.add_child(_make_label("整备营地 · 可交互站位", 19, COLOR_TEXT, &"BoardTitle"))
	var board_spacer: Control = Control.new()
	board_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	board_header.add_child(board_spacer)
	_board_hint = _make_label("", 15, COLOR_ACCENT, &"BoardHint")
	board_header.add_child(_board_hint)
	var board_panel: PanelContainer = PanelContainer.new()
	board_panel.name = &"BoardPanel"
	board_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	board_panel.add_theme_stylebox_override("panel", _panel_style(
		Color("0d172a"), Color("223a59"), 1, 18, 14
	))
	board_column.add_child(board_panel)
	_layout = MenuPlacementLayout.new()
	_layout.name = &"PlacementBoard"
	_layout.content_padding = Vector2.ZERO
	_layout.cell_size = Vector2(310, 84)
	_layout.cell_gap = Vector2(16, 28)
	board_panel.add_child(_layout)
	_add_empty_slot_note()

	var inspector_panel: PanelContainer = PanelContainer.new()
	inspector_panel.name = &"InspectorPanel"
	inspector_panel.custom_minimum_size = Vector2(410, 0)
	inspector_panel.add_theme_stylebox_override("panel", _panel_style(
		Color("101c30"), COLOR_BORDER, 1, 18, 26, 24
	))
	body.add_child(inspector_panel)
	var inspector: VBoxContainer = VBoxContainer.new()
	inspector.name = &"InspectorColumn"
	inspector.add_theme_constant_override("separation", 8)
	inspector_panel.add_child(inspector)
	inspector.add_child(_make_label("LIVE INSPECTOR · 实时反馈", 15, COLOR_ACCENT, &"InspectorKicker"))
	_feedback_headline = _make_label("等待你的第一次选择", 30, COLOR_WARN, &"FeedbackHeadline")
	inspector.add_child(_feedback_headline)
	_feedback_detail = _make_label("", 18, COLOR_MUTED, &"FeedbackDetail")
	_feedback_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_feedback_detail.custom_minimum_size = Vector2(0, 88)
	inspector.add_child(_feedback_detail)
	inspector.add_child(_make_rule())
	inspector.add_child(_make_label("当前焦点 / FOCUSED ENTRY", 14, COLOR_ACCENT, &"FocusCaption"))
	_focus_title = _make_label("", 28, COLOR_TEXT, &"FocusTitle")
	inspector.add_child(_focus_title)
	_focus_geometry = _make_label("", 16, COLOR_MUTED, &"FocusGeometry")
	_focus_geometry.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	inspector.add_child(_focus_geometry)
	inspector.add_child(_make_rule())
	inspector.add_child(_make_label("坐标规则 / POLICY", 14, COLOR_ACCENT, &"PolicyCaption"))
	_rule_label = _make_label("", 17, COLOR_MUTED, &"RuleLabel")
	_rule_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	inspector.add_child(_rule_label)
	var fill: Control = Control.new()
	fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inspector.add_child(fill)
	_mouse_status_label = _make_label("", 16, COLOR_ACCENT, &"MouseStatus")
	_mouse_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	inspector.add_child(_mouse_status_label)

	column.add_child(_make_label(
		"↑ ↓ ← → 选择相邻控件 · Enter 确认真实 Button · Esc 返回总入口    |    所有状态仅保存在本测试页",
		15, COLOR_MUTED, &"FooterHint"
	))
	back_button = _back_to_hub
	page_title_label = _page_title_label


## 在右下空格放一条不参与菜单、不接收鼠标的装饰说明。
func _add_empty_slot_note() -> void:
	var note: Label = Label.new()
	note.name = &"EmptySlotNote"
	note.text = "＋\n留白格\n等待下一张卡片"
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	note.add_theme_font_size_override("font_size", 15)
	note.add_theme_color_override("font_color", Color("4c6488"))
	_layout.add_child(note)
	_empty_slot_note = note


## 创建一个统一主题下的文本 Label，[param p_name] 兼作无歧义的测试定位名。
func _make_label(
	p_text: String, p_font_size: int, p_color: Color, p_name: StringName
) -> Label:
	var label: Label = Label.new()
	label.name = p_name
	label.text = p_text
	label.add_theme_font_size_override("font_size", p_font_size)
	label.add_theme_color_override("font_color", p_color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


## 创建浅色分隔线。
func _make_rule() -> HSeparator:
	var rule: HSeparator = HSeparator.new()
	var line: StyleBoxLine = StyleBoxLine.new()
	line.color = Color("263a57")
	line.thickness = 1
	rule.add_theme_stylebox_override("separator", line)
	return rule


## 创建不属于菜单条目的普通工具按钮。[br]
## 它始终可用鼠标点击，不抢占键盘焦点。
func _make_tool_button(p_text: String, p_name: StringName) -> Button:
	var button: Button = Button.new()
	button.name = p_name
	button.text = p_text
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(0, 44)
	return button


## 创建圆角面板样式，[param p_margin_h] 与 [param p_margin_v] 为内容内边距。
func _panel_style(
	p_bg: Color, p_border: Color, p_width: int, p_radius: int,
	p_margin_h: int, p_margin_v: int = -1,
) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = p_bg
	box.border_color = p_border
	box.set_border_width_all(p_width)
	box.set_corner_radius_all(p_radius)
	box.content_margin_left = float(p_margin_h)
	box.content_margin_right = float(p_margin_h)
	box.content_margin_top = float(p_margin_h if p_margin_v < 0 else p_margin_v)
	box.content_margin_bottom = float(p_margin_h if p_margin_v < 0 else p_margin_v)
	box.anti_aliasing = true
	return box


## 建立菜单资源与节点：资源声明先于控制器装配，适配视图随后由展示器自动创建。
func _build_menu() -> void:
	_router = MenuInputRouter.new()
	_router.name = &"MenuInputRouter"
	_router.mouse_input_enabled = true
	_router.confirm_key = KEY_ENTER
	_router.cancel_key = KEY_NONE
	_router.move_up_key = KEY_UP
	_router.move_down_key = KEY_DOWN
	_router.move_left_key = KEY_LEFT
	_router.move_right_key = KEY_RIGHT
	_presenter = MenuPresenter.new()
	_presenter.name = &"MenuPresenter"
	_presenter.view_container = _layout
	_presenter.skin = _make_skin()
	_presenter.entry_view_factory = _create_control_view
	_controller = MenuController.new()
	_controller.name = &"MenuController"
	_controller.auto_setup = false
	_controller.presenter = _presenter
	_controller.router = _router
	_controller.add_child(_presenter)
	_controller.add_child(_router)
	var page: MenuPage = MenuPage.new()
	page.name = &"FreePlacementPage"
	page.page_id = PAGE_ID
	page.initial_focus_id = INITIAL_FOCUS
	var policy: CoordinateNavigationPolicy = CoordinateNavigationPolicy.new()
	policy.cone_slope = 1.45
	policy.cross_penalty = 2.0
	page.navigation_policy = policy
	for entry_id: StringName in CARD_ORDER:
		var spec: Dictionary[StringName, Variant] = _card(entry_id)
		var entry: MenuEntry = MenuEntry.new()
		entry.name = entry_id
		entry.entry_id = entry_id
		entry.label = String(spec[&"title"])
		entry.kind = spec[&"tone"] as StringName
		entry.value = _initial_value(entry_id)
		entry.value_text = String(entry.value)
		entry.position = Vector2(9999, -9999)
		page.add_child(entry)
	_controller.add_child(page)
	_controller.initial_page_id = PAGE_ID
	add_child(_controller)
	for entry_id: StringName in CARD_ORDER:
		var spec: Dictionary[StringName, Variant] = _card(entry_id)
		var item: MenuPlacementItem = MenuPlacementItem.new()
		item.entry_id = entry_id
		item.position = spec[&"pos"] as Vector2
		item.grid_position = spec[&"grid"] as Vector2i
		item.size = spec[&"size"] as Vector2
		item.override_focus_marker = true
		var height: float = (spec[&"size"] as Vector2).y
		item.focus_marker_rect = Rect2(16.0, (height - 24.0) * 0.5, 24.0, 24.0)
		_layout.items.append(item)


## 条目初始显示值。[br]
## 设置和营火会在确认后通过正常会话 API 写回新值。
func _initial_value(p_entry_id: StringName) -> String:
	if p_entry_id == &"settings":
		return "音乐：开"
	if p_entry_id == &"camp":
		return "已休整 0 次"
	return "就绪"


## 创建三套适配外观：普通、主操作、暖色营火。[br]
## 焦点统一使用醒目的琥珀边与菱形。
func _make_skin() -> MenuSkin:
	var skin: MenuSkin = MenuSkin.new()
	skin.control_min_size = Vector2(200, 84)
	skin.control_max_size = Vector2(340, 112)
	skin.kind_styles[&"standard"] = _make_entry_style(
		Color("15243b"), Color("335079"), Color("24385e"), Color("ffd06b")
	)
	skin.kind_styles[&"primary"] = _make_entry_style(
		Color("213969"), Color("5577d9"), Color("304b91"), Color("ffe29a")
	)
	skin.kind_styles[&"warm"] = _make_entry_style(
		Color("2f2733"), Color("75565f"), Color("443346"), Color("ffd06b")
	)
	skin.default_style = skin.kind_styles[&"standard"]
	return skin


## 生成一种卡片状态的普通、焦点和禁用面板。
func _make_entry_style(
	p_normal_bg: Color, p_normal_border: Color,
	p_focus_bg: Color, p_focus_border: Color,
) -> MenuEntryStyle:
	var style: MenuEntryStyle = MenuEntryStyle.new()
	style.show_panel = true
	style.normal_panel = _panel_style(p_normal_bg, p_normal_border, 1, 16, 0)
	style.focused_panel = _panel_style(p_focus_bg, p_focus_border, 2, 16, 0)
	style.disabled_panel = _panel_style(Color("0f1726"), Color("223149"), 1, 16, 0)
	style.padding_left = 18
	style.padding_right = 18
	style.padding_top = 10
	style.padding_bottom = 10
	style.focus_marker = "◆"
	style.focus_marker_rect = Rect2(16, 26, 24, 24)
	style.marker_color = p_focus_border
	style.marker_font_size = 21
	style.disabled_modulate = Color(1, 1, 1, 0.55)
	return style


## 读取一张卡片的声明，并把元数据字典转换为以 StringName 为键的类型化副本。
func _card(p_entry_id: StringName) -> Dictionary[StringName, Variant]:
	var spec: Dictionary[StringName, Variant] = {}
	spec.assign(CARDS[p_entry_id] as Dictionary)
	return spec


## 展示器工厂：返回只包含一个原生 Button 的普通控件适配视图，不创建任何自定义菜单派生脚本。
func _create_control_view(p_entry: MenuEntryState) -> Control:
	var view: MenuEntryViewControl = MenuEntryViewControl.new()
	view.name = "View_%s" % str(p_entry.id)
	view.entry_id = p_entry.id
	view.default_minimum_size = Vector2(200, 80)
	view.content_padding = Vector2(18, 10)
	view.add_child(_create_raw_button(p_entry.id))
	return view


## 建立真正的原生 Button：两行文字是它自己的子 Label，确认由适配器转发到菜单。
func _create_raw_button(p_entry_id: StringName) -> Button:
	var button: Button = Button.new()
	button.name = &"RawButton"
	button.text = ""
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(120, 54)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.size_flags_vertical = Control.SIZE_EXPAND_FILL
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.mouse_filter = Control.MOUSE_FILTER_STOP
	var empty: StyleBoxEmpty = StyleBoxEmpty.new()
	for slot: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled", &"focus"]:
		button.add_theme_stylebox_override(slot, empty)
	var rows: VBoxContainer = VBoxContainer.new()
	rows.name = &"Rows"
	rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rows.alignment = BoxContainer.ALIGNMENT_CENTER
	rows.add_theme_constant_override("separation", 0)
	button.add_child(rows)
	rows.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var title: Label = Label.new()
	title.name = &"Title"
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.text = String(_card(p_entry_id)[&"title"])
	title.add_theme_font_size_override("font_size", 22)
	var title_color: Color = COLOR_TEXT
	if p_entry_id == &"play":
		title_color = Color("fff4d6")
	title.add_theme_color_override("font_color", title_color)
	title.clip_text = true
	rows.add_child(title)
	var detail: Label = Label.new()
	detail.name = &"Detail"
	detail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	detail.text = String(_card(p_entry_id)[&"detail"])
	detail.add_theme_font_size_override("font_size", 16)
	detail.add_theme_color_override("font_color", Color("b9c9e5"))
	detail.clip_text = true
	rows.add_child(detail)
	_raw_buttons[p_entry_id] = button
	_title_labels[p_entry_id] = title
	_detail_labels[p_entry_id] = detail
	return button


## 切换错位像素布局与稀疏整数网格。[br]
## 刷新布局副本和几何检查值，不改焦点或会话值。
func _toggle_layout() -> void:
	var free_mode: bool = _layout.placement_mode == MenuPlacementLayout.PlacementMode.FREE_PIXELS
	_layout.placement_mode = (
		MenuPlacementLayout.PlacementMode.SPARSE_GRID
		if free_mode
		else MenuPlacementLayout.PlacementMode.FREE_PIXELS
	)
	_layout.refresh_placement()
	_refresh_layout_copy()
	_refresh_after_layout_change()


## 布局排序与展示器矩形采集完成后，更新右栏显示的实际矩形。
func _refresh_after_layout_change() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if is_inside_tree() and _session != null:
		_refresh_focus_inspector()


## 按当前画布宽度写入适合的独立像素坐标与整数格。[br]
## 只在密度变化时重排。
func _apply_placement_density() -> void:
	if _layout == null:
		return
	var compact: bool = size.x < WIDE_LAYOUT_MIN_WIDTH
	if _placement_density_ready and compact == _compact_placement:
		return
	_compact_placement = compact
	_placement_density_ready = true
	for item: MenuPlacementItem in _layout.items:
		var entry_id: StringName = item.entry_id
		item.position = (
			COMPACT_POSITIONS[entry_id] if compact
			else (_card(entry_id)[&"pos"] as Vector2)
		)
		item.grid_position = (
			COMPACT_GRID_POSITIONS[entry_id] if compact
			else (_card(entry_id)[&"grid"] as Vector2i)
		)
	_layout.refresh_placement()
	if _empty_slot_note != null:
		_empty_slot_note.position = Vector2(295, 540) if compact else Vector2(716, 292)
		_empty_slot_note.size = Vector2(170, 80) if compact else Vector2(170, 92)


## 窗口宽度跨越设计阈值时切换坐标密度。[br]
## 模式、焦点、会话值和原生控件状态不变。
func _on_demo_resized() -> void:
	if not is_node_ready():
		return
	var previous_compact: bool = _compact_placement
	_apply_placement_density()
	if previous_compact != _compact_placement:
		_refresh_layout_copy()
		_refresh_after_layout_change()


## 同步当前布局模式的按钮、棋盘提示和规则说明。
func _refresh_layout_copy() -> void:
	var free_mode: bool = _layout.placement_mode == MenuPlacementLayout.PlacementMode.FREE_PIXELS
	_layout_toggle.text = "布局：错位自由坐标 · L" if free_mode else "布局：稀疏整数网格 · L"
	_board_hint.text = (
		"每张卡片独立设置像素坐标与宽高"
		if free_mode
		else "按 310 × 84 格、间距 16 × 28 与整数格号对齐"
	)
	_rule_label.text = (
		"CoordinateNavigationPolicy 读取每个控件此刻的实际矩形：在本行或本列方向锥内，"
		+ "优先选最近的对齐项；斜向候选会增加惩罚。逻辑 position 不参与判断。"
		if free_mode
		else "相同方向策略沿用实际矩形。切到网格只改摆放：控制仍留在原位，只由 MenuPlacementLayout "
		+ "重新计算坐标；焦点与会话值不重置。"
	)


## 切换鼠标许可并同步工具按钮。[br]
## 菜单卡片由适配器自行恢复或拦截指针。
func _toggle_mouse() -> void:
	if _router != null:
		_router.mouse_input_enabled = not _router.mouse_input_enabled


## 响应路由器的许可变化。
func _on_mouse_input_toggled(p_enabled: bool) -> void:
	_mouse_toggle.text = "鼠标输入：开启 · M" if p_enabled else "鼠标输入：关闭 · M"
	set_tab_active(_mouse_toggle, p_enabled)
	if _mouse_status_label != null:
		_mouse_status_label.text = (
			"鼠标许可：开启 · 悬停切换焦点，左键触发原生 Button，再由适配器发一次菜单确认。"
			if p_enabled
			else "鼠标许可：关闭 · 卡片上的悬停与点击都被拦截；方向键、Enter 和上方工具按钮仍可用。"
		)
		var status_color: Color = COLOR_ACCENT if p_enabled else COLOR_WARN
		_mouse_status_label.add_theme_color_override("font_color", status_color)


## M 与 L 不占用菜单确认和移动键，只在事件未被其他控件消费时处理。
func _unhandled_key_input(p_event: InputEvent) -> void:
	var key: InputEventKey = p_event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.keycode == KEY_M or key.physical_keycode == KEY_M:
		get_viewport().set_input_as_handled()
		_toggle_mouse()
	elif key.keycode == KEY_L or key.physical_keycode == KEY_L:
		get_viewport().set_input_as_handled()
		_toggle_layout()


## 会话焦点或值改变后刷新实际矩形。[br]
## 布局捕获完成前允许显示上一帧坐标。
func _on_session_changed() -> void:
	_refresh_focus_inspector()


## 同步当前条目名、位置矩形、会话值和右栏标题。
func _refresh_focus_inspector() -> void:
	if _session == null or _session.state == null:
		return
	var entry: MenuEntryState = _session.state.find_entry(_session.state.focus_id)
	if entry == null:
		_focus_title.text = "没有焦点"
		_focus_geometry.text = "当前会话没有可显示的焦点条目。"
		return
	_focus_title.text = String(_card(entry.id)[&"title"])
	var rect: Rect2 = entry.view_rect
	_focus_geometry.text = "实际矩形  x:%d  y:%d  w:%d  h:%d\n会话值：%s" % [
		roundi(rect.position.x), roundi(rect.position.y),
		roundi(rect.size.x), roundi(rect.size.y), str(entry.value),
	]


## 普通 Button 的确认处理器。[br]
## 演示切换本地状态并用正常 API 写回会话值。
func _on_action(_p_context: MenuContext, p_entry: MenuEntryState) -> MenuResult:
	var entry_id: StringName = p_entry.id
	var title: String = String(_card(entry_id)[&"title"])
	var detail_note: String = String(CARD_MESSAGES[entry_id])
	if entry_id == &"settings":
		_music_enabled = not _music_enabled
		var music_text: String = "开" if _music_enabled else "关"
		_detail_labels[entry_id].text = "音乐：%s · 动态效果：标准" % music_text
		_session.set_entry_value(entry_id, "音乐：%s" % music_text)
		detail_note = "音乐已切换为「%s」；原生 Button 的 Label 与会话值都已更新，焦点没有移动。这里只演示状态，不播放或恢复声音。" % music_text
	elif entry_id == &"camp":
		_camp_count += 1
		_detail_labels[entry_id].text = "已休整 %d 次 · 状态良好" % _camp_count
		_session.set_entry_value(entry_id, "已休整 %d 次" % _camp_count)
		detail_note = "休整次数累计为 %d；卡片自身文字和 MenuSession.value 一起变化，重新聚焦或切换布局都不会清掉。" % _camp_count
	_feedback_headline.text = "已确认 · %s" % title
	_feedback_detail.text = detail_note
	_feedback_headline.add_theme_color_override("font_color", COLOR_ACCENT)
	_refresh_focus_inspector()
	return MenuResult.none()


## 显示会话或动作校验拒绝，而不是把失败伪装成确认成功。
func _on_action_rejected(p_entry_id: StringName, p_reason: MenuResult.RejectionReason) -> void:
	_feedback_headline.text = "动作被拒绝 · %s" % str(p_entry_id)
	_feedback_detail.text = "MenuStack 没有改动会话，拒绝原因代码为 %s。" % str(p_reason)
	_feedback_headline.add_theme_color_override("font_color", COLOR_DANGER)
