extends MenuShowcaseBase


##
## 导航与翻页策略演示。
##
## 同一组 12 个条目在八个标签下切换真实导航策略：按键独占分页、居中滚动、二维分页、[br]
## 二维滚动、线性、网格、实际布局与空间导航，右侧实时显示窗口、焦点与越界按键结果。[br]
## 所有方式都通过 [MenuNavigationPreset] 创建。二维模式直接使用随插件提供的网格预设。[br]
##


## 本演示的页面标识。
const PAGE_ID: StringName = &"navigation_demo"

## 条目总数。
const ITEM_COUNT: int = 12

## 按键独占分页策略标识。
const MODE_PAGED: StringName = &"paged"

## 居中滚动策略标识。
const MODE_SCROLLING: StringName = &"scrolling"

## 线性导航策略标识。
const MODE_LINEAR: StringName = &"linear"

## 网格导航策略标识。
const MODE_GRID: StringName = &"grid"

## 实际布局导航策略标识。
const MODE_LAYOUT: StringName = &"layout"

## 空间导航策略标识。
const MODE_SPATIAL: StringName = &"spatial"

## 二维区块翻页模式标识。
const MODE_PAGED_GRID: StringName = &"paged_grid"

## 二维居中滚动模式标识。
const MODE_SCROLLING_GRID: StringName = &"scrolling_grid"

## 随插件提供的两行三列分页预设，只读取，不修改共享资源。
const PAGED_GRID_PRESET: MenuNavigationPreset = preload(
	"res://addons/menu_box/resources/navigations/navigation_presets/paged_grid.tres"
)

## 随插件提供的两行三列居中滚动预设，只读取，不修改共享资源。
const SCROLLING_GRID_PRESET: MenuNavigationPreset = preload(
	"res://addons/menu_box/resources/navigations/navigation_presets/scrolling_grid.tres"
)

## 标签与数字键对应的策略顺序。
const MODE_ORDER: Array[StringName] = [
	MODE_PAGED,
	MODE_SCROLLING,
	MODE_PAGED_GRID,
	MODE_SCROLLING_GRID,
	MODE_LINEAR,
	MODE_GRID,
	MODE_LAYOUT,
	MODE_SPATIAL,
]

## 八个导航标签的文案。
const TAB_TITLES: Dictionary[StringName, String] = {
	MODE_PAGED: "1  Paged 分页",
	MODE_SCROLLING: "2  Scrolling 滚动",
	MODE_PAGED_GRID: "3  2D 翻页",
	MODE_SCROLLING_GRID: "4  2D 滚动",
	MODE_LINEAR: "5  Linear 线性",
	MODE_GRID: "6  Grid 网格",
	MODE_LAYOUT: "7  Layout 布局",
	MODE_SPATIAL: "8  Spatial 空间",
}


## 菜单控制器。
var _controller: MenuController = null

## 输入路由器。
var _router: MenuInputRouter = null

## 菜单展示器。
var _presenter: MenuPresenter = null

## 当前活动会话。
var _session: MenuSession = null

## 容纳条目视图的网格容器，单列与三列之间切换。
var _rows: GridContainer = null

## 当前策略标识。
var _mode: StringName = MODE_PAGED

## 六个标签按钮，键为策略标识。
var _tabs: Dictionary[StringName, Button] = {}

## 当前策略名称标签。
var _mode_title_label: Label = null

## 当前策略规则标签。
var _rule_label: Label = null

## 窗口、页数或布局摘要标签。
var _window_label: Label = null

## 当前焦点标签。
var _focus_label: Label = null

## 最近一次方向键结果标签。
var _result_label: Label = null

## 本次方向意图生成前的焦点标识，用于判断是否发生移动。
var _focus_before_intent: StringName = &""


## 构建策略标签、菜单会话与状态面板。
func _build_page() -> void:
	var content: VBoxContainer = _add_shell(
		"02 / 06 · 覆盖翻页 · NAVIGATION POLICIES",
		"导航与翻页策略",
		"同一组 12 个条目、八种方式：数字键 1–8 或点击标签切换，方向键移动焦点。",
	)
	var tab_row: HBoxContainer = make_hbox(8)
	tab_row.name = "PolicyTabs"
	content.add_child(tab_row)
	for mode: StringName in MODE_ORDER:
		var tab: Button = make_button(TAB_TITLES[mode], false)
		tab.name = "PolicyTab_%s" % str(mode)
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.custom_minimum_size = Vector2(0.0, 38.0)
		tab.add_theme_font_size_override("font_size", 16)
		tab.tooltip_text = "点击或按数字键切换策略"
		tab.pressed.connect(_on_tab_pressed.bind(mode))
		tab_row.add_child(tab)
		_tabs[mode] = tab
	var row: HBoxContainer = make_hbox(16)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(row)
	var left: PanelContainer = make_panel(COLOR_SURFACE, COLOR_BORDER, 16, 16)
	left.name = "NavigationMenuPanel"
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.28
	row.add_child(left)
	var left_box: VBoxContainer = make_vbox(10)
	left.add_child(left_box)
	left_box.add_child(make_label("策略试验场 · 12 个条目", 16, COLOR_MUTED))
	left_box.add_child(make_label("↑ ↓ ← → 移动 · 标签也可用 Tab 聚焦后按 Enter", 16, COLOR_ACCENT))
	var scroll: ScrollContainer = make_scroll()
	scroll.name = "NavigationScroll"
	left_box.add_child(scroll)
	_rows = GridContainer.new()
	_rows.name = "NavigationRowsHost"
	_rows.columns = 1
	_rows.add_theme_constant_override("h_separation", 8)
	_rows.add_theme_constant_override("v_separation", 8)
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_rows)
	_presenter = MenuPresenter.new()
	_presenter.name = "MenuPresenter"
	_presenter.view_container = _rows
	_presenter.skin = _make_rows_skin()
	add_child(_presenter)
	var page: MenuPage = MenuPage.new()
	page.name = "NavigationPage"
	page.page_id = PAGE_ID
	page.initial_focus_id = _item_id(0)
	page.navigation_policy = _make_policy(MODE_PAGED)
	for index: int in range(ITEM_COUNT):
		var entry: MenuEntry = MenuEntry.new()
		entry.name = "NavigationEntry%02d" % index
		entry.entry_id = _item_id(index)
		entry.label = "选项 %02d" % (index + 1)
		entry.value_text = "第 %02d 项" % (index + 1)
		entry.position = Vector2(float(index % 3), float(floori(float(index) / 3.0)))
		page.add_child(entry)
	_controller = MenuController.new()
	_controller.add_child(page)
	_router = MenuInputRouter.new()
	_router.name = "MenuInputRouter"
	_router.confirm_action = &"confirm"
	_router.cancel_action = &"cancel"
	_router.move_up_action = &"move_up"
	_router.move_down_action = &"move_down"
	_router.move_left_action = &"move_left"
	_router.move_right_action = &"move_right"
	add_child(_router)
	_controller.name = "MenuController"
	_controller.presenter = _presenter
	_controller.router = _router
	_controller.auto_setup = false
	_controller.initial_page_id = PAGE_ID
	add_child(_controller)
	_controller.setup()
	_build_status_panel(row)
	_session = _controller.stack.get_active_session()
	_controller.stack.changed.connect(_on_stack_changed)
	_router.intent_generated.connect(_on_intent_generated)
	_router.intent_processed.connect(_on_intent_processed)
	_apply_mode(MODE_PAGED, false)


## 返回指定下标的条目标识。
func _item_id(p_index: int) -> StringName:
	return StringName("item_%02d" % p_index)


## 创建让条目在三列网格与单列列表中都紧凑的条目样式。
func _make_rows_skin() -> MenuSkin:
	var style: MenuEntryStyle = MenuEntryStyle.new()
	style.minimum_size = Vector2(0.0, 50.0)
	style.padding_left = 12
	style.padding_right = 12
	style.padding_top = 4
	style.padding_bottom = 4
	style.content_separation = 8
	style.show_panel = true
	style.show_value = true
	style.name_font_size = 22
	style.value_font_size = 19
	style.marker_font_size = 22
	style.marker_min_width = 22.0
	style.name_color = COLOR_TEXT
	style.name_focused_color = Color.WHITE
	style.value_color = COLOR_MUTED
	style.value_focused_color = COLOR_ACCENT
	style.marker_color = COLOR_ACCENT
	style.value_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	style.normal_panel = _make_box(COLOR_SURFACE_ALT, 10, COLOR_BORDER, 1, 0, 0)
	style.focused_panel = _make_box(COLOR_ACCENT_DEEP, 10, COLOR_ACCENT, 2, 0, 0)
	style.disabled_panel = _make_box(COLOR_SURFACE, 10, COLOR_BORDER, 1, 0, 0)
	var skin: MenuSkin = MenuSkin.new()
	skin.default_style = style
	return skin


## 构建右侧策略规则、窗口摘要、焦点与按键结果面板。
func _build_status_panel(p_row: HBoxContainer) -> void:
	var right: PanelContainer = make_panel(COLOR_SURFACE, COLOR_BORDER, 18, 16)
	right.name = "NavigationStatusPanel"
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_stretch_ratio = 0.92
	p_row.add_child(right)
	var box: VBoxContainer = make_vbox(8)
	right.add_child(box)
	box.add_child(make_label("当前策略 · 实时反馈", 16, COLOR_MUTED))
	_mode_title_label = make_label("", 23, COLOR_ACCENT, true)
	_mode_title_label.name = "ModeLabel"
	box.add_child(_mode_title_label)
	_rule_label = make_label("", 16, COLOR_TEXT, true)
	_rule_label.name = "RuleLabel"
	_rule_label.add_theme_constant_override("line_spacing", 3)
	box.add_child(_rule_label)
	_window_label = make_label("", 18, COLOR_WARN, true)
	_window_label.name = "WindowLabel"
	box.add_child(_window_label)
	_focus_label = make_label("", 19, COLOR_TEXT, true)
	_focus_label.name = "FocusLabel"
	box.add_child(_focus_label)
	_result_label = make_label("按键结果：等待方向键", 17, COLOR_ACCENT, true)
	_result_label.name = "ResultLabel"
	box.add_child(_result_label)
	var hint: Label = make_label(
		"分页提示：首页首项再向上、末页末项再向下都保持原位。\n"
		+ "滚动提示：到窗口两端后焦点不再居中。",
		15,
		COLOR_MUTED,
		true,
	)
	hint.name = "NavigationHint"
	box.add_child(hint)


## 返回策略的简短中文名称。
func _mode_title(p_mode: StringName) -> String:
	match p_mode:
		MODE_PAGED:
			return "按键独占分页 · PagedNavigationPolicy"
		MODE_SCROLLING:
			return "居中滚动 · ScrollingNavigationPolicy"
		MODE_PAGED_GRID:
			return "二维区块翻页 · 两行三列预设"
		MODE_SCROLLING_GRID:
			return "二维居中滚动 · 两行三列预设"
		MODE_LINEAR:
			return "线性导航 · LinearNavigationPolicy"
		MODE_GRID:
			return "网格导航 · GridNavigationPolicy"
		MODE_LAYOUT:
			return "实际布局导航 · LayoutNavigationPolicy"
		_:
			return "空间导航 · SpatialNavigationPolicy"


## 返回策略规则的中文说明。
func _mode_rule(p_mode: StringName) -> String:
	match p_mode:
		MODE_PAGED:
			return "每页 4 项，共 3 页。↑↓ 先在页内移动；页尾继续向下翻到下一页首项，页首继续向上翻到上一页末项。"
		MODE_SCROLLING:
			return "窗口固定 5 项并随焦点滚动；通常焦点在窗口第 3 位，靠近开头或结尾时窗口贴边，焦点不再居中。"
		MODE_PAGED_GRID:
			return "四列三行排布，每次显示两行三列的区块。越过右边界转到右侧区块，越过下边界转到下方区块，保持区块内相对位置；总区域外不转移。"
		MODE_SCROLLING_GRID:
			return "四列三行排布，摄像机每次显示两行三列。焦点越过左、上中位时窗口逐列、逐行跟随；靠近总区域边缘则贴边。"
		MODE_LINEAR:
			return "单列纵向、不回绕；这里只显示前 6 项，体验按索引顺序移动。"
		MODE_GRID:
			return "三列网格、行内回绕；按方向键在三列 × 四行的条目间移动。"
		MODE_LAYOUT:
			return "三列网格，读取展示器捕获的真实控件矩形；与网格相同外观，但依实际布局选候选。"
		_:
			return "按方向锥与横向惩罚在三列网格里选择候选；体验带角度偏好的最近邻居导航。"


## 创建指定策略的新实例。统一的预设资源负责填入常用参数，无须手选策略类。
func _make_policy(p_mode: StringName) -> NavigationPolicy:
	if p_mode == MODE_PAGED_GRID:
		return PAGED_GRID_PRESET.create_policy()
	if p_mode == MODE_SCROLLING_GRID:
		return SCROLLING_GRID_PRESET.create_policy()
	var preset: MenuNavigationPreset = MenuNavigationPreset.new()
	match p_mode:
		MODE_PAGED:
			preset.mode = MenuNavigationPreset.Mode.PAGED
			preset.page_size = 4
		MODE_SCROLLING:
			preset.mode = MenuNavigationPreset.Mode.SCROLLING
			preset.page_size = 5
		MODE_LINEAR:
			preset.mode = MenuNavigationPreset.Mode.LINEAR
			preset.list_direction = LinearNavigationPolicy.LayoutAxis.VERTICAL
			preset.wrap_navigation = false
		MODE_GRID:
			preset.mode = MenuNavigationPreset.Mode.GRID
			preset.wrap_navigation = true
		MODE_LAYOUT:
			preset.mode = MenuNavigationPreset.Mode.AUTO
			preset.wrap_navigation = true
		_:
			preset.mode = MenuNavigationPreset.Mode.SPATIAL
	return preset.create_policy()


## 标签点击或数字键切换策略：重置焦点、条目可见性与列数，再让展示器重新同步。
func _on_tab_pressed(p_mode: StringName) -> void:
	for mode: StringName in MODE_ORDER:
		var tab: Button = _tabs[mode] as Button
		tab.release_focus()
	_apply_mode(p_mode, true)


## 应用策略并刷新界面，[param p_reset_focus] 为 true 时把焦点放在第 1 项。
func _apply_mode(p_mode: StringName, p_reset_focus: bool) -> void:
	if _session == null or _presenter == null or _rows == null:
		return
	_mode = p_mode
	for mode: StringName in MODE_ORDER:
		set_tab_active(_tabs[mode], mode == p_mode)
	_session.policy = _make_policy(p_mode)
	var use_grid: bool = p_mode in [MODE_GRID, MODE_LAYOUT, MODE_SPATIAL]
	var use_four_columns: bool = p_mode in [MODE_PAGED_GRID, MODE_SCROLLING_GRID]
	_rows.columns = 4 if use_four_columns else (3 if use_grid else 1)
	var visible_limit: int = 6 if p_mode == MODE_LINEAR else ITEM_COUNT
	for index: int in range(ITEM_COUNT):
		_session.set_entry_visible(_item_id(index), index < visible_limit)
	if p_reset_focus:
		_session.set_focus(_item_id(0))
	_presenter.refresh()
	_mode_title_label.text = _mode_title(p_mode)
	_rule_label.text = _mode_rule(p_mode)
	_result_label.text = "已切换：%s · 焦点重置为选项 01" % _mode_title(p_mode).get_slice(" · ", 0)
	_update_status()


## 数字键 1–8 与八个标签一一对应，菜单导航键仍由路由器处理。
func _unhandled_key_input(p_event: InputEvent) -> void:
	var key: InputEventKey = p_event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.keycode < KEY_1 or key.keycode > KEY_8:
		return
	get_viewport().set_input_as_handled()
	_on_tab_pressed(MODE_ORDER[key.keycode - KEY_1])


## 栈通知变化时重新计算窗口与焦点摘要。
func _on_stack_changed() -> void:
	_update_status()


## 方向意图生成前记录焦点，供处理完成后判断越界是否保持原位。
func _on_intent_generated(p_intent: MenuIntent) -> void:
	if _session != null and _session.state != null and p_intent != null:
		_focus_before_intent = _session.state.focus_id


## 方向意图处理后显示移动到何处或哪个方向无候选，随后刷新窗口摘要。
func _on_intent_processed(
	p_intent: MenuIntent,
	_p_result: MenuResult,
	_p_session: MenuSession,
	_p_entry: MenuEntryState,
) -> void:
	if _session == null or _session.state == null or p_intent == null:
		return
	if p_intent.kind == MenuIntent.Kind.MOVE:
		var after_id: StringName = _session.state.focus_id
		if after_id == _focus_before_intent:
			_result_label.text = "按键结果：向%s无候选 · 焦点保持原位" % _direction_text(p_intent.direction)
		else:
			var moved: MenuEntryState = _session.get_entry(after_id)
			var moved_title: String = str(after_id)
			if moved != null:
				moved_title = str(moved.metadata.get(&"label", str(after_id)))
			_result_label.text = "按键结果：向%s移动到 %s" % [_direction_text(p_intent.direction), moved_title]
	_update_status()


## 把方向向量转成中文方位词。
func _direction_text(p_direction: Vector2i) -> String:
	if p_direction.y < 0:
		return "上"
	if p_direction.y > 0:
		return "下"
	if p_direction.x < 0:
		return "左"
	if p_direction.x > 0:
		return "右"
	return "原"


## 把条目下标范围压缩为“选项 01–04”这样的摘要。
func _ids_summary(p_ids: Array[StringName]) -> String:
	if p_ids.is_empty():
		return "无"
	var first: String = str(p_ids[0]).trim_prefix("item_")
	var last: String = str(p_ids[p_ids.size() - 1]).trim_prefix("item_")
	if p_ids.size() == 1:
		return "选项 %s" % first
	return "选项 %s–%s（%d 项）" % [first, last, p_ids.size()]


## 读取当前策略、窗口与焦点并刷新摘要标签。
func _update_status() -> void:
	if _session == null or _session.state == null or _window_label == null:
		return
	var state: MenuState = _session.state
	var policy: NavigationPolicy = _session.policy
	if policy is PagedNavigationPolicy:
		var paged: PagedNavigationPolicy = policy as PagedNavigationPolicy
		var page_index: int = paged.get_page_index(state)
		var page_count: int = paged.get_page_count(state)
		var ids: Array[StringName] = paged.get_presented_entry_ids(state)
		if paged.has_grid_viewport():
			var origin: Vector2i = paged.get_window_origin(state)
			_window_label.text = "第 %d / %d 块 · 原点 (%d, %d) · 当前显示 %d 项" % [
				page_index + 1, page_count, origin.x + 1, origin.y + 1, ids.size()
			]
		else:
			_window_label.text = "第 %d / %d 页 · 本页：%s" % [
				page_index + 1, page_count, _ids_summary(ids)
			]
		_window_label.add_theme_color_override("font_color", COLOR_WARN)
	elif policy is ScrollingNavigationPolicy:
		var scrolling: ScrollingNavigationPolicy = policy as ScrollingNavigationPolicy
		var window_ids: Array[StringName] = scrolling.get_presented_entry_ids(state)
		if scrolling.has_grid_viewport():
			var origin: Vector2i = scrolling.get_window_origin(state)
			_window_label.text = "摄像机原点 (%d, %d) · 显示 %d 项 · 靠近边缘时焦点解除固定" % [
				origin.x + 1, origin.y + 1, window_ids.size()
			]
			_window_label.add_theme_color_override("font_color", COLOR_WARN)
			_update_focus_status(state)
			return
		var start_index: int = scrolling.get_window_start(state)
		var slot: int = window_ids.find(state.focus_id) + 1
		_window_label.text = "窗口从第 %d 项开始，显示 %d 项 · 焦点位于窗口第 %d / %d 位" % [
			start_index + 1,
			window_ids.size(),
			slot,
			window_ids.size(),
		]
		_window_label.add_theme_color_override("font_color", COLOR_WARN)
	elif policy is LinearNavigationPolicy:
		_window_label.text = "单列 6 项 · 纵向不回绕"
		_window_label.add_theme_color_override("font_color", COLOR_WARN)
	else:
		_window_label.text = "三列 × 四行 · 12 项全部显示 · 行内左右回绕"
		_window_label.add_theme_color_override("font_color", COLOR_WARN)
	_update_focus_status(state)


## 将真实焦点条目的标签和展示值写入状态面板。[br]
## [param p_state] 是当前菜单状态，读取其焦点条目，不修改任何值或焦点。
func _update_focus_status(p_state: MenuState) -> void:
	var focus_id: StringName = p_state.focus_id
	if focus_id.is_empty():
		_focus_label.text = "焦点：无"
	else:
		var entry: MenuEntryState = p_state.get_focused_entry()
		if entry == null:
			_focus_label.text = "焦点：%s" % str(focus_id)
		else:
			_focus_label.text = "焦点：%s · %s" % [
				str(entry.metadata.get(&"label", str(focus_id))),
				str(entry.metadata.get(&"value_text", str(entry.value))),
			]
