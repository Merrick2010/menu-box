extends MenuShowcaseBase


##
## 皮肤与自定义样式演示。
##
## 同一组菜单在零值继承、Blue 预设、Deltarune 预设与自定义分层样式之间实时切换，[br]
## 右侧显示当前资源、样式查找顺序与每个条目命中的层级。
##


## 本演示的页面标识。
const PAGE_ID: StringName = &"skin_demo"

## Blue 预设资源路径。
const BLUE_SKIN_PATH: String = "res://addons/menu_box/resources/menu_skins/blue.tres"

## Deltarune 预设资源路径（使用插件自带字体）。
const DELTARUNE_SKIN_PATH: String = "res://addons/menu_box/resources/menu_skins/deltarune.tres"

## 零值继承模式标识。
const SKIN_ZERO: StringName = &"zero"

## Blue 预设模式标识。
const SKIN_BLUE: StringName = &"blue"

## Deltarune 预设模式标识。
const SKIN_DELTARUNE: StringName = &"deltarune"

## 自定义分层模式标识。
const SKIN_CUSTOM: StringName = &"custom"

## 皮肤标签顺序。
const SKIN_ORDER: Array[StringName] = [SKIN_ZERO, SKIN_BLUE, SKIN_DELTARUNE, SKIN_CUSTOM]

## 四个标签的文案。
const TAB_TITLES: Dictionary[StringName, String] = {
	SKIN_ZERO: "1  零值继承",
	SKIN_BLUE: "2  Blue 预设",
	SKIN_DELTARUNE: "3  Deltarune 预设",
	SKIN_CUSTOM: "4  自定义分层",
}


## 菜单控制器。
var _controller: MenuController = null

## 输入路由器。
var _router: MenuInputRouter = null

## 菜单展示器。
var _presenter: MenuPresenter = null

## 当前活动会话。
var _session: MenuSession = null

## 承载四个条目的容器。
var _rows: VBoxContainer = null

## 当前皮肤模式标识。
var _active_key: StringName = SKIN_ZERO

## 四个皮肤标签按钮。
var _tabs: Dictionary[StringName, Button] = {}

## 当前皮肤名称标签。
var _skin_name_label: Label = null

## 当前皮肤资源说明标签。
var _skin_source_label: Label = null

## 当前样式命中情况标签。
var _lookup_label: Label = null

## 最近一次确认或拒绝的反馈标签。
var _feedback_label: Label = null

## 缓存的预设资源：模式标识 → MenuSkin。
var _loaded_skins: Dictionary[StringName, MenuSkin] = {}


## 构建皮肤标签、菜单面板与说明面板。
func _build_page() -> void:
	var content: VBoxContainer = _add_shell(
		"04 / 06 · 皮肤与自定义视图 · SKINS",
		"皮肤与自定义样式",
		"点击标签或按数字键 1–4：同一菜单立刻换成零值继承、Blue 预设、Deltarune 预设或自定义分层皮肤。",
	)
	var tab_row: HBoxContainer = make_hbox(8)
	tab_row.name = "SkinTabs"
	content.add_child(tab_row)
	for key: StringName in SKIN_ORDER:
		var tab: Button = make_button(TAB_TITLES[key], false)
		tab.name = "SkinTab_%s" % str(key)
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.custom_minimum_size = Vector2(0.0, 38.0)
		tab.add_theme_font_size_override("font_size", 16)
		tab.pressed.connect(_on_tab_pressed.bind(key))
		tab_row.add_child(tab)
		_tabs[key] = tab
	var row: HBoxContainer = make_hbox(18)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(row)
	var preview: PanelContainer = make_panel(COLOR_SURFACE, COLOR_BORDER, 18, 16)
	preview.name = "SkinPreviewPanel"
	preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview.size_flags_stretch_ratio = 1.12
	row.add_child(preview)
	var preview_box: VBoxContainer = make_vbox(8)
	preview.add_child(preview_box)
	preview_box.add_child(make_label("皮肤预览 · 同一组条目，四套外观", 16, COLOR_MUTED))
	var preview_scroll: ScrollContainer = make_scroll()
	preview_scroll.name = "SkinPreviewScroll"
	preview_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	preview_box.add_child(preview_scroll)
	_rows = VBoxContainer.new()
	_rows.name = "SkinMenuRows"
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows.add_theme_constant_override("separation", 8)
	preview_scroll.add_child(_rows)
	_presenter = MenuPresenter.new()
	_presenter.name = "MenuPresenter"
	_presenter.view_container = _rows
	add_child(_presenter)
	var page: MenuPage = MenuPage.new()
	page.name = "SkinPage"
	page.page_id = PAGE_ID
	page.initial_focus_id = &"morning"
	page.navigation_policy = LinearNavigationPolicy.new()
	for spec: Dictionary in _entry_specs():
		var entry: MenuEntry = MenuEntry.new()
		entry.name = "SkinEntry_%s" % str(spec["id"])
		entry.entry_id = spec["id"] as StringName
		entry.kind = spec["kind"] as StringName
		entry.label = str(spec["label"])
		entry.value_text = str(spec["value"])
		entry.value = spec["value"]
		page.add_child(entry)
	_controller = MenuController.new()
	_controller.add_child(page)
	_router = MenuInputRouter.new()
	_router.name = "MenuInputRouter"
	_router.confirm_action = &"confirm"
	_router.cancel_action = &"ui_cancel"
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
	_session = _controller.stack.get_active_session()
	_controller.stack.action_rejected.connect(_on_action_rejected)
	_build_info_panel(row)
	_apply_skin(SKIN_ZERO)


## 四个条目的固定配置：两个普通种类 + 两个 choice 种类，便于观察分层覆盖。
func _entry_specs() -> Array[Dictionary]:
	return [
		{"id": &"morning", "kind": &"button", "label": "晨间整理", "value": "准备出发"},
		{"id": &"outfit", "kind": &"choice", "label": "行装选择", "value": "轻装上阵"},
		{"id": &"difficulty", "kind": &"choice", "label": "探索难度", "value": "标准"},
		{"id": &"journal", "kind": &"button", "label": "查看旅行日志", "value": "3 条记录"},
	]


## 构建右侧说明、层级图例与反馈面板。
func _build_info_panel(p_row: HBoxContainer) -> void:
	var panel: PanelContainer = make_panel(COLOR_SURFACE, COLOR_BORDER, 18, 16)
	panel.name = "SkinInfoPanel"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_stretch_ratio = 0.88
	p_row.add_child(panel)
	var box: VBoxContainer = make_vbox(8)
	panel.add_child(box)
	box.add_child(make_label("当前皮肤 · 查找顺序 · 实时反馈", 16, COLOR_MUTED))
	_skin_name_label = make_label("", 23, COLOR_ACCENT, true)
	_skin_name_label.name = "CurrentSkinLabel"
	box.add_child(_skin_name_label)
	_skin_source_label = make_label("", 16, COLOR_TEXT, true)
	_skin_source_label.name = "SkinSourceLabel"
	_skin_source_label.add_theme_constant_override("line_spacing", 3)
	box.add_child(_skin_source_label)
	_lookup_label = make_label("", 16, COLOR_WARN, true)
	_lookup_label.name = "SkinLookupLabel"
	_lookup_label.add_theme_constant_override("line_spacing", 3)
	box.add_child(_lookup_label)
	_feedback_label = make_label("最近确认：等待按 Enter", 16, COLOR_ACCENT, true)
	_feedback_label.name = "SkinFeedbackLabel"
	box.add_child(_feedback_label)
	var hint: Label = make_label(
		"零值继承：MenuEntryStyle 的字段保持 false / 0 / 空时视为“不额外覆盖”，"
		+ "条目视图沿用自身内置中性外观；只填写想改的字段，例如 show_panel、"
		+ "name_font_size、focused_panel。\n"
		+ "匹配顺序：id_styles → kind_styles → default_style；都没有匹配时才使用视图内置外观。",
		15,
		COLOR_MUTED,
		true,
	)
	hint.name = "SkinHint"
	box.add_child(hint)


## 返回模式的显示名。
func _skin_title(p_key: StringName) -> String:
	match p_key:
		SKIN_ZERO:
			return "零值继承 · MenuSkin + 菜单项样式"
		SKIN_BLUE:
			return "Blue · 内置预设"
		SKIN_DELTARUNE:
			return "Deltarune · 内置预设"
		_:
			return "自定义分层 · default / kind / id"


## 把皮肤模式解析为真实资源，资源缺失时返回 null 并报告。
func _resolve_skin(p_key: StringName) -> MenuSkin:
	match p_key:
		SKIN_ZERO:
			var neutral: MenuSkin = MenuSkin.new()
			neutral.default_style = MenuEntryStyle.new()
			return neutral
		SKIN_BLUE:
			if not _loaded_skins.has(SKIN_BLUE):
				var blue: MenuSkin = load(BLUE_SKIN_PATH) as MenuSkin
				if blue != null:
					_loaded_skins[SKIN_BLUE] = blue
			return _loaded_skins.get(SKIN_BLUE) as MenuSkin
		SKIN_DELTARUNE:
			if not _loaded_skins.has(SKIN_DELTARUNE):
				var delta: MenuSkin = load(DELTARUNE_SKIN_PATH) as MenuSkin
				if delta != null:
					_loaded_skins[SKIN_DELTARUNE] = delta
			return _loaded_skins.get(SKIN_DELTARUNE) as MenuSkin
		_:
			if not _loaded_skins.has(SKIN_CUSTOM):
				_loaded_skins[SKIN_CUSTOM] = _make_custom_skin()
			return _loaded_skins.get(SKIN_CUSTOM) as MenuSkin


## 组装自定义分层皮肤：零值 default，kind 覆盖 choice，id 覆盖 difficulty。
func _make_custom_skin() -> MenuSkin:
	var skin: MenuSkin = MenuSkin.new()
	skin.default_style = MenuEntryStyle.new()
	var kind_style: MenuEntryStyle = _make_tier_style(
		Color("0f3538"), Color("115e59"), Color("2dd4bf"), "2dd4bf", 1
	)
	skin.kind_styles[&"choice"] = kind_style
	var id_style: MenuEntryStyle = _make_tier_style(
		Color("3b2a0b"), Color("5a3c0b"), Color("fbbf24"), "fde68a", 2
	)
	skin.id_styles[&"difficulty"] = id_style
	return skin


## 为自定义分层生成带边框与焦点标记的样式。
func _make_tier_style(
	p_bg: Color,
	p_focus_bg: Color,
	p_border: Color,
	p_text: Color,
	p_border_width: int,
) -> MenuEntryStyle:
	var style: MenuEntryStyle = MenuEntryStyle.new()
	style.minimum_size = Vector2(0.0, 58.0)
	style.padding_left = 16
	style.padding_right = 16
	style.padding_top = 8
	style.padding_bottom = 8
	style.show_panel = true
	style.show_value = true
	style.focus_marker = "◆ "
	style.marker_min_width = 24.0
	style.name_font_size = 21
	style.value_font_size = 18
	style.marker_font_size = 21
	style.name_color = Color(p_text)
	style.name_focused_color = Color.WHITE
	style.value_color = Color(p_text)
	style.value_focused_color = Color(p_text)
	style.marker_color = Color(p_text)
	style.normal_panel = _make_box(p_bg, 10, p_border, p_border_width, 0, 0)
	style.focused_panel = _make_box(p_focus_bg, 10, Color(p_text), p_border_width + 1, 0, 0)
	return style


## 标签点击或数字键切换皮肤：先释放标签焦点，再换皮肤并让展示器刷新。
func _on_tab_pressed(p_key: StringName) -> void:
	for key: StringName in SKIN_ORDER:
		var tab: Button = _tabs[key] as Button
		tab.release_focus()
	_apply_skin(p_key)


## 应用指定皮肤，并从实际资源读取各层级的命中条目。
func _apply_skin(p_key: StringName) -> void:
	if _presenter == null or _session == null:
		return
	var skin: MenuSkin = _resolve_skin(p_key)
	_active_key = p_key
	for key: StringName in SKIN_ORDER:
		set_tab_active(_tabs[key], key == p_key)
	_presenter.skin = skin
	_presenter.refresh()
	_skin_name_label.text = _skin_title(p_key)
	_update_info(p_key, skin)
	_feedback_label.text = "已切换皮肤：%s · 焦点与条目值保留" % _skin_title(p_key).get_slice(" · ", 0)


## 数字键 1–4 切换皮肤。
func _unhandled_key_input(p_event: InputEvent) -> void:
	var key: InputEventKey = p_event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	var offset: int = key.keycode - KEY_1
	if offset < 0 or offset >= SKIN_ORDER.size():
		return
	get_viewport().set_input_as_handled()
	_on_tab_pressed(SKIN_ORDER[offset])


## 更新当前资源说明和每个条目的 id / kind / default 命中层级。
func _update_info(p_key: StringName, p_skin: MenuSkin) -> void:
	var source: String = ""
	match p_key:
		SKIN_ZERO:
			source = (
				"资源：运行时新建 MenuSkin + 零值 MenuEntryStyle.new()。\n"
				+ "零值字段不额外限制尺寸、间距、字体或面板；四条都不命中 id/kind，统一继承视图内置中性外观。"
			)
		SKIN_BLUE:
			source = (
				"资源：%s\n"
				+ "直接赋给 MenuPresenter.skin 的内置预设；使用插件自带样式，不改写资源文件。"
			) % BLUE_SKIN_PATH
		SKIN_DELTARUNE:
			source = (
				"资源：%s\n"
				+ "直接赋给 MenuPresenter.skin 的内置预设；像素风字体与面板由预设和插件自带字体提供。"
			) % DELTARUNE_SKIN_PATH
		_:
			source = (
				"资源：运行时新建自定义 MenuSkin；default_style 保持零值，kind_styles[choice] 用青色，"
				+ "id_styles[difficulty] 用金色。"
			)
	_skin_source_label.text = source
	var lines: PackedStringArray = PackedStringArray()
	if p_skin == null:
		lines.append("皮肤资源未加载：请检查预设路径与导入状态。")
	else:
		lines.append("条目命中层级（id > kind > default）：")
		for spec: Dictionary in _entry_specs():
			var id: StringName = spec["id"] as StringName
			var kind: StringName = spec["kind"] as StringName
			var tier: String = "default_style"
			if p_skin.id_styles.has(id):
				tier = "id_styles[%s]" % str(id)
			elif p_skin.kind_styles.has(kind):
				tier = "kind_styles[%s]" % str(kind)
			elif p_skin.default_style == null:
				tier = "未匹配 · 视图内置外观"
			lines.append("· %s → %s" % [str(spec["label"]), tier])
	if p_key == SKIN_ZERO:
		lines.append("四条都未设置 id / kind 覆盖；default 为全零值，不会额外绘制面板或限制尺寸。")
	_lookup_label.text = "\n".join(lines)


## 没有登记业务动作的皮肤示例条目被确认时给出提示，不写入任何业务状态。
func _on_action_rejected(p_entry_id: StringName, p_reason: MenuResult.RejectionReason) -> void:
	if _feedback_label == null:
		return
	if p_reason == MenuResult.RejectionReason.ACTION_NOT_FOUND:
		var entry: MenuEntryState = _session.get_entry(p_entry_id) if _session != null else null
		var title_text: String = str(p_entry_id)
		if entry != null:
			title_text = str(entry.metadata.get(&"label", str(p_entry_id)))
		_feedback_label.text = "最近确认：「%s」仅用于皮肤展示，未登记业务动作" % title_text
