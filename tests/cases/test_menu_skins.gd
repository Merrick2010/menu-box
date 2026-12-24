extends MenuTestCase


##
## 菜单皮肤、条目视图基类和条目专用视图场景的测试。
##


## 继承条目视图基类的测试脚本。
const SKIN_PROBE_VIEW: GDScript = preload("res://tests/support/skin_probe_view.gd")


## 记录测试工厂收到的条目 id。
var _factory_ids: Array[StringName] = []


## 返回带名称和值文本的条目状态。
func _make_entry(
	p_id: StringName,
	p_label: String,
	p_value_text: String,
	p_value: Variant = null,
	p_kind: StringName = &"button",
) -> MenuEntryState:
	var entry: MenuEntryState = MenuEntryState.new(p_id, p_kind, p_value)
	entry.metadata[&"label"] = p_label
	entry.metadata[&"value_text"] = p_value_text
	return entry


## 把节点及其状态打包成视图场景，再释放源节点。
func _pack_scene(p_root: Node, p_message: String) -> PackedScene:
	var packed: PackedScene = PackedScene.new()
	expect_eq(packed.pack(p_root), OK, p_message)
	p_root.free()
	return packed


## 测试工厂只给 b 返回带标记的普通 Control。
func _create_factory_view(p_entry: MenuEntryState) -> Control:
	_factory_ids.append(p_entry.id)
	if p_entry.id == &"b":
		var view: Control = Control.new()
		view.name = "FactoryView"
		return view
	return null


## 解绑并释放展示器和容器。[br]
## 受管动态视图由展示器负责清理。
func _dispose(p_presenter: MenuPresenter, p_container: Control) -> void:
	p_presenter.unbind()
	p_presenter.free()
	p_container.free()


## 菜单皮肤按条目标识、条目类型、默认样式依次匹配。
func test_skin_resolves_id_then_kind_then_default() -> void:
	var default_style: MenuEntryStyle = MenuEntryStyle.new()
	var kind_style: MenuEntryStyle = MenuEntryStyle.new()
	var id_style: MenuEntryStyle = MenuEntryStyle.new()
	var skin: MenuSkin = MenuSkin.new()
	var plain_entry: MenuEntryState = _make_entry(&"plain", "普通", "")
	expect_null(skin.get_style_for(plain_entry), "空白皮肤不选中任何样式")
	skin.default_style = default_style
	skin.kind_styles[&"slider"] = kind_style
	skin.id_styles[&"special"] = id_style
	var by_id: MenuEntryState = _make_entry(&"special", "特殊", "", null, &"slider")
	var by_kind: MenuEntryState = _make_entry(&"volume", "音量", "50%", null, &"slider")
	expect_same(skin.get_style_for(by_id), id_style, "条目标识样式优先于类型样式")
	expect_same(skin.get_style_for(by_kind), kind_style, "没有标识样式时使用类型样式")
	expect_same(skin.get_style_for(plain_entry), default_style, "没有类型样式时使用默认样式")
	expect_same(skin.get_style_for(null), default_style, "空条目返回默认样式")
	skin.default_style = null
	expect_null(skin.get_style_for(plain_entry), "清除默认样式后无匹配项返回 null")


## 条目节点把专用视图场景复制到状态，未声明时保持 null。
func test_entry_to_state_copies_view_scene() -> void:
	var probe_scene: PackedScene = _pack_scene(SKIN_PROBE_VIEW.new(), "测试视图场景可以打包")
	var entry: MenuEntry = MenuEntry.new()
	entry.entry_id = &"play"
	entry.view_scene = probe_scene
	var state: MenuEntryState = entry.to_state()
	expect_same(state.view_scene, probe_scene, "to_state 复制条目专用视图场景")
	entry.view_scene = null
	expect_same(entry.to_state().view_scene, null, "未声明 view_scene 时状态仍为 null")
	entry.free()


## 内置 deltarune 预设使用像素字体配色，只显示随焦点变色的标题，并且可以撤销。
func test_deltarune_preset_and_fallback_to_default_view() -> void:
	var preset: MenuSkin = load(
		"res://addons/menu_box/resources/menu_skins/presets/deltarune.tres",
	) as MenuSkin
	expect_not_null(preset, "deltarune 皮肤资源可以加载")
	if preset == null:
		return
	var style: MenuEntryStyle = preset.default_style
	expect_not_null(style, "deltarune 皮肤带有默认样式")
	if style == null:
		return
	expect_false(style.show_panel, "deltarune 皮肤不绘制面板")
	expect_false(style.show_value, "deltarune 皮肤不显示右侧值")
	expect_eq(style.focus_marker, "", "deltarune 皮肤不使用文本之外的焦点标记")
	expect_eq(style.minimum_size, Vector2(100.0, 56.0), "deltarune 预设显式保留最小尺寸")
	expect_eq(style.padding_left, 18, "deltarune 预设显式保留左内边距")
	expect_eq(style.padding_right, 18, "deltarune 预设显式保留右内边距")
	expect_eq(style.padding_top, 10, "deltarune 预设显式保留上内边距")
	expect_eq(style.padding_bottom, 10, "deltarune 预设显式保留下内边距")
	expect_eq(style.content_separation, 12, "deltarune 预设显式保留内容间距")
	expect_eq(style.focus_icon_size, Vector2(24.0, 24.0), "deltarune 预设显式保留图标尺寸")
	expect_eq(style.marker_min_width, 24.0, "deltarune 预设显式保留标记最小宽度")
	expect_eq(style.name_alignment, HORIZONTAL_ALIGNMENT_CENTER, "deltarune 预设标题居中")
	expect_eq(style.value_alignment, HORIZONTAL_ALIGNMENT_CENTER, "deltarune 预设值文本居中")
	expect_eq(style.name_font_size, 32, "deltarune 皮肤使用较大的像素标题字号")
	expect_eq(style.value_font_size, 24, "deltarune 预设显式保留值文本字号")
	expect_eq(style.marker_font_size, 26, "deltarune 预设显式保留标记字号")
	expect_not_null(style.name_font, "deltarune 皮肤指定像素字体")
	expect_same(style.value_font, style.name_font, "deltarune 预设的值文本使用像素字体")
	expect_same(style.marker_font, style.name_font, "deltarune 预设的标记使用像素字体")
	expect_eq(style.name_color, Color(1.0, 1.0, 1.0), "普通标题为白色")
	expect_eq(style.name_focused_color, Color(1.0, 1.0, 0.0), "聚焦标题为黄色")
	var entries: Array[MenuEntryState] = [
		_make_entry(&"play", "开始游戏", "开始游戏"),
		_make_entry(&"volume", "主音量", "60%", 0.6),
	]
	var session: MenuSession = MenuSession.new(MenuState.new(&"plain", entries))
	expect_true(session.set_focus(&"play"), "聚焦首个纯文本条目")
	var stack: MenuStack = MenuStack.new()
	expect_true(stack.push_session(session), "压入纯文本测试菜单")
	var container: Control = Control.new()
	var presenter: MenuPresenter = MenuPresenter.new()
	presenter.skin = preset
	presenter.bind(stack, null, container)
	var play_view: MenuEntryViewDefault = presenter.get_view(&"play") as MenuEntryViewDefault
	var volume_view: MenuEntryViewDefault = presenter.get_view(&"volume") as MenuEntryViewDefault
	expect_not_null(play_view, "纯文本菜单创建默认条目视图")
	expect_not_null(volume_view, "纯文本菜单为所有条目创建视图")
	if play_view == null or volume_view == null:
		_dispose(presenter, container)
		return
	expect_same(play_view.get_skin_style(), style, "展示器把默认样式交给条目视图")
	expect_true(play_view.get_theme_stylebox("panel") is StyleBoxEmpty, "纯文本面板绘制为空样式")
	expect_false(play_view._value_label.visible, "即使有值文本也不显示值")
	expect_false(play_view._arrow_label.visible, "空 focus_marker 会隐藏焦点标记")
	expect_false(volume_view._value_label.visible, "非焦点条目同样隐藏值")
	expect_eq(play_view._name_label.text, "开始游戏", "标题文本来自条目状态")
	expect_eq(
		play_view._name_label.get_theme_color("font_color"),
		style.name_focused_color,
		"聚焦标题使用高亮颜色",
	)
	expect_eq(
		volume_view._name_label.get_theme_color("font_color"),
		style.name_color,
		"普通标题使用常规颜色",
	)
	expect_eq(play_view.custom_minimum_size, style.minimum_size, "应用皮肤的最小尺寸")
	expect_eq(
		play_view._name_label.get_theme_font_size("font_size"),
		style.name_font_size,
		"应用皮肤的标题字号",
	)
	expect_eq(
		play_view._margin.get_theme_constant("margin_left"),
		style.padding_left,
		"应用皮肤的左侧内边距",
	)
	presenter.skin = null
	presenter.refresh()
	var restored: MenuEntryViewDefault = presenter.get_view(&"play") as MenuEntryViewDefault
	expect_not_null(restored, "移除皮肤并刷新后仍有默认视图")
	if restored != null:
		expect_null(restored.get_skin_style(), "没有皮肤时视图收到 null 样式")
		expect_true(restored.get_theme_stylebox("panel") is StyleBoxFlat, "恢复带面板的默认外观")
		expect_true(restored._value_label.visible, "恢复显示值文本")
		expect_true(restored._arrow_label.visible, "恢复显示焦点标记")
		expect_eq(restored._arrow_label.text, ">", "恢复默认焦点标记文本")
		expect_eq(restored.custom_minimum_size, Vector2(420.0, 56.0), "恢复默认最小尺寸")
		expect_false(
			restored._name_label.has_theme_font_override("font"),
			"无皮肤时移除自定义字体覆盖",
		)
	_dispose(presenter, container)


## 显式空样式会应用可生效的零值，字号则移除覆盖并继承主题，不回退为视图内置外观。
func test_explicit_zero_style_disables_builtin_visual_defaults() -> void:
	var style: MenuEntryStyle = MenuEntryStyle.new()
	var skin: MenuSkin = MenuSkin.new()
	skin.default_style = style
	var entries: Array[MenuEntryState] = [_make_entry(&"play", "开始", "进入")]
	var session: MenuSession = MenuSession.new(MenuState.new(&"zero_style", entries))
	expect_true(session.set_focus(&"play"), "零值样式测试聚焦可用条目")
	var stack: MenuStack = MenuStack.new()
	expect_true(stack.push_session(session), "压入零值样式测试菜单")
	var container: Control = Control.new()
	var presenter: MenuPresenter = MenuPresenter.new()
	presenter.skin = skin
	presenter.bind(stack, null, container)
	var view: MenuEntryViewDefault = presenter.get_view(&"play") as MenuEntryViewDefault
	expect_not_null(view, "零值显式样式仍创建默认条目视图")
	if view == null:
		_dispose(presenter, container)
		return
	expect_same(view.get_skin_style(), style, "视图保留显式零值样式而非视为未配置")
	expect_true(view.get_theme_stylebox("panel") is StyleBoxEmpty, "零值样式关闭面板绘制")
	expect_false(view._value_label.visible, "零值样式隐藏值文本")
	expect_false(view._arrow_label.visible, "零值样式隐藏空焦点标记")
	expect_false(view._focus_icon.visible, "零值样式不启用焦点图标")
	expect_eq(view.custom_minimum_size, Vector2.ZERO, "零值样式应用零最小尺寸")
	expect_eq(view._margin.get_theme_constant("margin_left"), 0, "零值样式应用零左边距")
	expect_eq(view._margin.get_theme_constant("margin_right"), 0, "零值样式应用零右边距")
	expect_eq(view._margin.get_theme_constant("margin_top"), 0, "零值样式应用零上边距")
	expect_eq(view._margin.get_theme_constant("margin_bottom"), 0, "零值样式应用零下边距")
	expect_eq(view._row.get_theme_constant("separation"), 0, "零值样式应用零内容间距")
	expect_false(view._name_label.has_theme_font_size_override("font_size"), "零值样式移除标题字号覆盖")
	expect_false(view._value_label.has_theme_font_size_override("font_size"), "零值样式移除值字号覆盖")
	expect_false(view._arrow_label.has_theme_font_size_override("font_size"), "零值样式移除标记字号覆盖")
	expect_eq(view._name_label.get_theme_font_size("font_size"), 16, "零标题字号继承主题后备字号")
	expect_eq(view._value_label.horizontal_alignment, HORIZONTAL_ALIGNMENT_LEFT, "零值样式值文本取零枚举")
	expect_eq(view._name_label.get_theme_color("font_color"), Color.BLACK, "零值样式标题为黑色")
	expect_eq(view._value_label.get_theme_color("font_color"), Color.BLACK, "零值样式值为黑色")
	expect_eq(view._arrow_label.get_theme_color("font_color"), Color.BLACK, "零值样式标记为黑色")
	_dispose(presenter, container)


## 自定义样式覆盖全部内置外观字段，移除皮肤后恢复原默认值。
func test_default_view_applies_style_overrides_and_resets() -> void:
	var normal_panel: StyleBoxFlat = StyleBoxFlat.new()
	var focused_panel: StyleBoxFlat = StyleBoxFlat.new()
	var disabled_panel: StyleBoxFlat = StyleBoxFlat.new()
	var name_font: Font = ThemeDB.fallback_font
	var value_font: Font = ThemeDB.fallback_font
	var marker_font: Font = ThemeDB.fallback_font
	var style: MenuEntryStyle = MenuEntryStyle.new()
	style.minimum_size = Vector2(360.0, 48.0)
	style.padding_left = 21
	style.padding_right = 22
	style.padding_top = 5
	style.padding_bottom = 6
	style.content_separation = 17
	style.show_panel = true
	style.show_value = true
	style.focus_marker = ">>"
	style.marker_min_width = 31.0
	style.name_alignment = HORIZONTAL_ALIGNMENT_CENTER
	style.value_alignment = HORIZONTAL_ALIGNMENT_LEFT
	style.name_font = name_font
	style.value_font = value_font
	style.marker_font = marker_font
	style.name_font_size = 33
	style.value_font_size = 19
	style.marker_font_size = 17
	style.name_color = Color(0.1, 0.2, 0.3)
	style.name_focused_color = Color(0.9, 0.1, 0.2)
	style.name_disabled_color = Color(0.3, 0.3, 0.3)
	style.value_color = Color(0.2, 0.4, 0.6)
	style.value_focused_color = Color(0.8, 0.5, 0.1)
	style.value_disabled_color = Color(0.4, 0.4, 0.4)
	style.marker_color = Color(0.7, 0.2, 0.8)
	style.marker_disabled_color = Color(0.25, 0.25, 0.25)
	style.normal_panel = normal_panel
	style.focused_panel = focused_panel
	style.disabled_panel = disabled_panel
	var skin: MenuSkin = MenuSkin.new()
	skin.default_style = style
	var entries: Array[MenuEntryState] = [
		_make_entry(&"play", "开始", "进入"),
		_make_entry(&"volume", "音量", "60%"),
		_make_entry(&"locked", "锁定", "未解锁"),
	]
	entries[2].is_enabled = false
	var session: MenuSession = MenuSession.new(MenuState.new(&"styled", entries))
	expect_true(session.set_focus(&"play"), "聚焦可用条目")
	var stack: MenuStack = MenuStack.new()
	expect_true(stack.push_session(session), "压入样式测试菜单")
	var container: Control = Control.new()
	var presenter: MenuPresenter = MenuPresenter.new()
	presenter.skin = skin
	presenter.bind(stack, null, container)
	var play_view: MenuEntryViewDefault = presenter.get_view(&"play") as MenuEntryViewDefault
	var volume_view: MenuEntryViewDefault = presenter.get_view(&"volume") as MenuEntryViewDefault
	var locked_view: MenuEntryViewDefault = presenter.get_view(&"locked") as MenuEntryViewDefault
	if play_view == null or volume_view == null or locked_view == null:
		expect_not_null(play_view, "创建焦点样式视图")
		expect_not_null(volume_view, "创建普通样式视图")
		expect_not_null(locked_view, "创建禁用样式视图")
		_dispose(presenter, container)
		return
	expect_same(play_view.get_theme_stylebox("panel"), focused_panel, "焦点条目使用 focused_panel")
	expect_same(volume_view.get_theme_stylebox("panel"), normal_panel, "普通条目使用 normal_panel")
	expect_same(locked_view.get_theme_stylebox("panel"), disabled_panel, "禁用条目使用 disabled_panel")
	expect_eq(play_view._arrow_label.text, ">>", "焦点标记内容来自皮肤")
	expect_eq(volume_view._arrow_label.text, " ", "非焦点条目不显示标记内容")
	expect_eq(play_view._arrow_label.custom_minimum_size, Vector2(31.0, 0.0), "应用标记宽度")
	expect_eq(play_view._margin.get_theme_constant("margin_left"), 21, "应用左边距")
	expect_eq(play_view._margin.get_theme_constant("margin_right"), 22, "应用右边距")
	expect_eq(play_view._margin.get_theme_constant("margin_top"), 5, "应用上边距")
	expect_eq(play_view._margin.get_theme_constant("margin_bottom"), 6, "应用下边距")
	expect_eq(play_view._row.get_theme_constant("separation"), 17, "应用内容间距")
	expect_eq(play_view.custom_minimum_size, Vector2(360.0, 48.0), "应用自定义最小尺寸")
	expect_eq(play_view._name_label.horizontal_alignment, HORIZONTAL_ALIGNMENT_CENTER, "应用标题对齐")
	expect_eq(play_view._value_label.horizontal_alignment, HORIZONTAL_ALIGNMENT_LEFT, "应用值对齐")
	expect_same(play_view._name_label.get_theme_font("font"), name_font, "应用标题字体")
	expect_same(play_view._value_label.get_theme_font("font"), value_font, "应用值字体")
	expect_same(play_view._arrow_label.get_theme_font("font"), marker_font, "应用标记字体")
	expect_eq(play_view._name_label.get_theme_font_size("font_size"), 33, "应用标题字号")
	expect_eq(play_view._value_label.get_theme_font_size("font_size"), 19, "应用值字号")
	expect_eq(play_view._arrow_label.get_theme_font_size("font_size"), 17, "应用标记字号")
	expect_eq(
		play_view._name_label.get_theme_color("font_color"),
		style.name_focused_color,
		"焦点标题使用 name_focused_color",
	)
	expect_eq(
		play_view._value_label.get_theme_color("font_color"),
		style.value_focused_color,
		"焦点值使用 value_focused_color",
	)
	expect_eq(
		play_view._arrow_label.get_theme_color("font_color"),
		style.marker_color,
		"焦点标记使用 marker_color",
	)
	expect_eq(
		volume_view._name_label.get_theme_color("font_color"),
		style.name_color,
		"普通标题使用 name_color",
	)
	expect_eq(
		volume_view._value_label.get_theme_color("font_color"),
		style.value_color,
		"普通值使用 value_color",
	)
	expect_eq(
		locked_view._name_label.get_theme_color("font_color"),
		style.name_disabled_color,
		"禁用标题使用 name_disabled_color",
	)
	expect_eq(
		locked_view._value_label.get_theme_color("font_color"),
		style.value_disabled_color,
		"禁用值使用 value_disabled_color",
	)
	expect_eq(
		locked_view._arrow_label.get_theme_color("font_color"),
		style.marker_disabled_color,
		"禁用标记使用 marker_disabled_color",
	)
	presenter.skin = null
	presenter.refresh()
	var restored: MenuEntryViewDefault = presenter.get_view(&"play") as MenuEntryViewDefault
	expect_not_null(restored, "移除皮肤后重建默认视图")
	if restored != null:
		expect_null(restored.get_skin_style(), "清除皮肤后视图收到 null")
		expect_false(
			restored.get_theme_stylebox("panel") == focused_panel,
			"不再使用自定义焦点面板",
		)
		expect_true(restored.get_theme_stylebox("panel") is StyleBoxFlat, "恢复内置焦点面板")
		expect_eq(restored._name_label.get_theme_font_size("font_size"), 28, "恢复默认标题字号")
		expect_eq(restored._value_label.get_theme_font_size("font_size"), 24, "恢复默认值字号")
		expect_eq(restored._arrow_label.get_theme_font_size("font_size"), 26, "恢复默认标记字号")
		expect_eq(restored._margin.get_theme_constant("margin_left"), 18, "恢复默认左边距")
		expect_eq(restored._row.get_theme_constant("separation"), 12, "恢复默认内容间距")
		expect_eq(restored._name_label.horizontal_alignment, HORIZONTAL_ALIGNMENT_LEFT, "恢复标题对齐")
		expect_eq(restored._value_label.horizontal_alignment, HORIZONTAL_ALIGNMENT_RIGHT, "恢复值对齐")
		expect_eq(restored._arrow_label.text, ">", "恢复默认标记文本")
		expect_eq(restored._arrow_label.custom_minimum_size, Vector2(24.0, 0.0), "恢复默认标记宽度")
		expect_same(
			restored._name_label.get_theme_font("font"),
			restored.get_theme_font("font"),
			"移除字体覆盖",
		)
		expect_false(restored._name_label.has_theme_font_override("font"), "标题不再保留字体覆盖")
	_dispose(presenter, container)


## 展示器按 id、kind、default 选择不同样式，不改写条目的业务数据。
func test_presenter_selects_skin_style_per_entry() -> void:
	var default_style: MenuEntryStyle = MenuEntryStyle.new()
	var kind_style: MenuEntryStyle = MenuEntryStyle.new()
	var id_style: MenuEntryStyle = MenuEntryStyle.new()
	kind_style.name_color = Color(0.2, 0.7, 0.3)
	id_style.name_color = Color(0.7, 0.3, 0.2)
	var skin: MenuSkin = MenuSkin.new()
	skin.default_style = default_style
	skin.kind_styles[&"slider"] = kind_style
	skin.id_styles[&"special"] = id_style
	var entries: Array[MenuEntryState] = [
		_make_entry(&"special", "特殊", "3", 3, &"slider"),
		_make_entry(&"volume", "音量", "50%", 0.5, &"slider"),
		_make_entry(&"play", "开始", "进入"),
	]
	var session: MenuSession = MenuSession.new(MenuState.new(&"skins", entries))
	expect_true(session.set_focus(&"special"), "聚焦特殊条目")
	var stack: MenuStack = MenuStack.new()
	expect_true(stack.push_session(session), "压入皮肤匹配测试菜单")
	var container: Control = Control.new()
	var presenter: MenuPresenter = MenuPresenter.new()
	presenter.skin = skin
	presenter.bind(stack, null, container)
	var special_view: MenuEntryViewDefault = presenter.get_view(&"special") as MenuEntryViewDefault
	var volume_view: MenuEntryViewDefault = presenter.get_view(&"volume") as MenuEntryViewDefault
	var play_view: MenuEntryViewDefault = presenter.get_view(&"play") as MenuEntryViewDefault
	expect_not_null(special_view, "创建标识覆盖条目视图")
	expect_not_null(volume_view, "创建类型覆盖条目视图")
	expect_not_null(play_view, "创建默认样式条目视图")
	if special_view != null and volume_view != null and play_view != null:
		expect_same(special_view.get_skin_style(), id_style, "special 使用标识样式")
		expect_same(volume_view.get_skin_style(), kind_style, "volume 使用 slider 类型样式")
		expect_same(play_view.get_skin_style(), default_style, "play 使用默认样式")
		expect_eq(special_view.get_label_text(), "特殊", "皮肤不改写标题文本")
		expect_eq(special_view.get_value_text(), "3", "皮肤不改写值文本")
		expect_eq(session.state.entries[0].value, 3, "皮肤不改写业务值")
	_dispose(presenter, container)


## 条目专用视图优先于工厂和全局视图场景，无效场景会回退到下一级。
func test_entry_view_scene_priority_fallback_reuse_and_kind_change() -> void:
	var probe_root: Control = SKIN_PROBE_VIEW.new()
	probe_root.name = "EntryProbeView"
	var probe_scene: PackedScene = _pack_scene(probe_root, "专用视图场景可以打包")
	var global_root: MenuEntryViewDefault = MenuEntryViewDefault.new()
	global_root.name = "GlobalView"
	var global_scene: PackedScene = _pack_scene(global_root, "全局视图场景可以打包")
	var invalid_scene: PackedScene = _pack_scene(Node.new(), "非 Control 视图场景可以打包")
	var a: MenuEntryState = _make_entry(&"a", "专用", "第一项", 1)
	a.view_scene = probe_scene
	var b: MenuEntryState = _make_entry(&"b", "工厂", "第二项", 2)
	var c: MenuEntryState = _make_entry(&"c", "回退", "第三项", 3)
	c.view_scene = invalid_scene
	var entries: Array[MenuEntryState] = [a, b, c]
	var session: MenuSession = MenuSession.new(MenuState.new(&"row_styles", entries))
	expect_true(session.set_focus(&"b"), "聚焦工厂条目")
	var stack: MenuStack = MenuStack.new()
	expect_true(stack.push_session(session), "压入专用视图测试菜单")
	var container: Control = Control.new()
	var presenter: MenuPresenter = MenuPresenter.new()
	presenter.entry_view_factory = _create_factory_view
	presenter.entry_view_scene = global_scene
	presenter.bind(stack, null, container)
	var a_view: Control = presenter.get_view(&"a")
	var b_view: Control = presenter.get_view(&"b")
	var c_view: Control = presenter.get_view(&"c")
	expect_not_null(a_view, "a 创建专用视图")
	expect_not_null(b_view, "b 创建工厂视图")
	expect_not_null(c_view, "c 创建回退视图")
	if a_view != null and b_view != null and c_view != null:
		expect_same(a_view.get_script(), SKIN_PROBE_VIEW, "a 采用条目专用 view_scene")
		expect_eq(a_view.name, &"EntryProbeView", "a 的名称保留自专用场景根节点")
		expect_eq(a_view.get("render_count"), 2, "a 创建时依次接收状态与初始焦点")
		expect_eq(b_view.name, &"FactoryView", "b 在无专用场景时采用工厂")
		expect_eq(c_view.name, &"GlobalView", "无效专用场景回退到全局视图场景")
		expect_eq(_factory_ids, [&"b", &"c"] as Array[StringName], "有专用场景时跳过工厂")
		expect_eq(c_view.get_entry_id(), &"c", "回退视图仍收到条目状态")
		expect_true(c_view.visible, "回退视图正常挂载显示")
	var a_view_id: int = a_view.get_instance_id() if a_view != null else 0
	a.value = 11
	a.metadata[&"value_text"] = "11"
	expect_true(session.upsert_entry(a), "更新 a 的值与显示文本")
	var reused_a: Control = presenter.get_view(&"a")
	expect_same(reused_a, a_view, "值变化时复用条目专用视图实例")
	if reused_a != null:
		expect_true(reused_a.get("render_count") > 2, "复用视图重新绘制")
		expect_eq(reused_a.get_value_text(), "11", "复用视图收到新值")
	expect_eq(a_view_id, reused_a.get_instance_id() if reused_a != null else 0, "a 的实例 id 保持不变")
	presenter.entry_view_scene = null
	presenter.refresh()
	var refreshed_c: Control = presenter.get_view(&"c")
	expect_not_null(refreshed_c, "全局场景清空后 c 仍回退")
	if refreshed_c != null:
		expect_true(refreshed_c is MenuEntryViewDefault, "工厂无结果且无全局场景时回退默认视图")
		expect_eq(refreshed_c.get_entry_id(), &"c", "默认回退视图收到状态")
	var rebuilt_a: Control = presenter.get_view(&"a")
	expect_not_null(rebuilt_a, "刷新后重新创建 a")
	expect_true(rebuilt_a != a_view, "refresh 会重新实例化专用视图")
	a.kind = &"slider"
	expect_true(session.upsert_entry(a), "改变 a 的 kind 并写回会话")
	var kind_changed_a: Control = presenter.get_view(&"a")
	expect_not_null(kind_changed_a, "kind 变化后重建专用视图")
	if kind_changed_a != null:
		expect_true(kind_changed_a != rebuilt_a, "kind 改变前实例被替换")
		expect_same(kind_changed_a.get_script(), SKIN_PROBE_VIEW, "重建仍采用专用场景")
		expect_eq(kind_changed_a.get("render_count"), 2, "重建实例重新接收状态与焦点")
		expect_eq(kind_changed_a.get_view_kind(), &"", "基类默认为通配视图类型")
	expect_eq(_factory_ids.has(&"a"), false, "a 使用专用场景时工厂从未被调用")
	expect_eq(
		presenter.get_view(&"a").get_theme_stylebox("panel") is StyleBox,
		true,
		"专用视图继承基类的 Control 外观接口",
	)
	_dispose(presenter, container)


## 条目视图基类把状态、焦点、皮肤和预览汇成只读快照并驱动子类重绘。
func test_entry_view_base_state_focus_skin_and_preview() -> void:
	var view: MenuEntryView = SKIN_PROBE_VIEW.new() as MenuEntryView
	expect_not_null(view, "测试视图可以实例化")
	if view == null:
		return
	expect_true(view.get_theme_stylebox("panel") is StyleBoxEmpty, "基类默认不绘制面板")
	expect_eq(view.mouse_filter, Control.MOUSE_FILTER_STOP, "基类接收鼠标事件")
	expect_eq(view.focus_mode, Control.FOCUS_NONE, "基类不申请键盘焦点")
	expect_eq(view.get("render_count"), 0, "未接收状态前不会绘制")
	expect_null(view.get_view_state(), "未接收状态前快照为空")
	var state: MenuEntryState = _make_entry(&"play", "开始", "进入", 7)
	state.metadata[&"tag"] = "original"
	state.is_enabled = false
	view.apply_state(state)
	var snapshot: MenuEntryViewState = view.get_view_state()
	expect_not_null(snapshot, "apply_state 创建显示快照")
	expect_eq(view.get("render_count"), 1, "真实状态触发首轮绘制")
	expect_eq(snapshot.entry_id, &"play", "快照保留条目标识")
	expect_eq(snapshot.label, "开始", "快照解析标题")
	expect_eq(snapshot.value_text, "进入", "快照解析值文本")
	expect_eq(snapshot.value, 7, "快照保留原始值")
	expect_false(snapshot.focused, "初始焦点外观为 false")
	expect_false(snapshot.enabled, "快照反映条目可用性")
	expect_false(snapshot.using_preview, "真实状态不是预览数据")
	expect_eq(view.get_label_text(), "开始", "视图可查询最近标题")
	expect_eq(view.get_value_text(), "进入", "视图可查询最近值")
	expect_eq(view.get_entry_id(), &"play", "视图记录最近条目标识")
	expect_eq(view.get_view_kind(), &"", "基类视图默认作为通配类型")
	snapshot.metadata[&"label"] = "被改写"
	snapshot.metadata[&"tag"] = "modified"
	expect_eq(state.metadata[&"label"], "开始", "快照元数据改写不反映到条目状态")
	expect_eq(state.metadata[&"tag"], "original", "快照元数据是浅拷贝")
	var applied_style: MenuEntryStyle = MenuEntryStyle.new()
	view.set_focused(true)
	expect_true(view.is_focused(), "set_focused 更新本地焦点外观")
	expect_true(view.get_view_state().focused, "焦点变化创建的新快照为 focused")
	expect_eq(view.get("render_count"), 2, "焦点变化触发重绘")
	view.apply_state(state)
	expect_true(view.get_view_state().focused, "再次同步状态保留当前焦点外观")
	expect_eq(view.get("render_count"), 3, "同步状态再次触发重绘")
	view.set_enabled(true)
	expect_true(view.is_enabled(), "set_enabled 更新本地可用外观")
	expect_true(view.get_view_state().enabled, "本地可用外观进入快照")
	expect_false(state.is_enabled, "set_enabled 不改写条目业务状态")
	view.apply_skin_style(applied_style)
	expect_same(view.get_skin_style(), applied_style, "保存展示器传入的皮肤样式")
	expect_same(view.get("received_style"), applied_style, "子类绘制时可读取皮肤样式")
	expect_eq(view.get("render_count"), 5, "设置皮肤触发重绘")
	var current_count: int = view.get("render_count")
	view.apply_state(null)
	expect_eq(view.get("render_count"), current_count, "apply_state(null) 不重绘")
	view.set_focused(false)
	expect_false(view.get_view_state().focused, "取消焦点同步到快照")
	view.apply_skin_style(null)
	expect_null(view.get_skin_style(), "可用 null 清除本地皮肤引用")
	view.preview_label = "独立预览"
	view.preview_value_text = "示例值"
	view.preview_focused = false
	view.preview_enabled = false
	view.show_editor_preview()
	var preview_snapshot: MenuEntryViewState = view.get_view_state()
	expect_true(preview_snapshot.using_preview, "show_editor_preview 创建预览快照")
	expect_eq(preview_snapshot.label, "独立预览", "预览使用 preview_label")
	expect_eq(preview_snapshot.value_text, "示例值", "预览使用 preview_value_text")
	expect_false(preview_snapshot.focused, "预览使用 preview_focused")
	expect_false(preview_snapshot.enabled, "预览使用 preview_enabled")
	expect_eq(view.get_label_text(), "独立预览", "预览也更新统一快照查询")
	expect_true(view.visible, "预览不改变节点可见性")
	var preview_count: int = view.get("render_count")
	var next_state: MenuEntryState = _make_entry(&"shop", "商店", "打开")
	view.apply_state(next_state)
	expect_eq(view.get("render_count"), preview_count + 1, "真实状态替换预览并触发绘制")
	expect_false(view.get_view_state().using_preview, "真实状态结束预览标记")
	expect_eq(view.get_entry_id(), &"shop", "真实状态更新条目标识")
	expect_eq(view.get_label_text(), "商店", "真实状态更新标题")
	view.free()


## 展示器预览通道同样把条目专用场景与 deltarune 皮肤传给受管视图。
func test_editor_preview_uses_entry_view_scene_and_skin() -> void:
	var preset: MenuSkin = load(
		"res://addons/menu_box/resources/menu_skins/presets/deltarune.tres",
	) as MenuSkin
	if preset == null:
		expect_not_null(preset, "编辑器预览测试需要 deltarune 皮肤")
		return
	var probe_scene: PackedScene = _pack_scene(SKIN_PROBE_VIEW.new(), "测试专用场景可以打包")
	var state: MenuEntryState = _make_entry(&"play", "开始", "进入")
	state.view_scene = probe_scene
	var entries: Array[MenuEntryState] = [state]
	var preview_session: MenuSession = MenuSession.new(MenuState.new(&"preview", entries))
	expect_true(preview_session.set_focus(&"play"), "预览条目可以聚焦")
	var container: Control = Control.new()
	var presenter: MenuPresenter = MenuPresenter.new()
	presenter.view_container = container
	presenter.skin = preset
	presenter.preview_session(preview_session)
	var preview_view: Control = presenter.get_view(&"play")
	expect_not_null(preview_view, "预览通道创建视图")
	if preview_view != null:
		expect_same(preview_view.get_script(), SKIN_PROBE_VIEW, "预览优先采用条目专用场景")
		expect_same(
			preview_view.get_skin_style(),
			preset.default_style,
			"预览通道应用展示器皮肤",
		)
		expect_eq(preview_view.get("render_count"), 2, "预览视图依次接收状态与焦点")
	expect_eq(_factory_ids.is_empty(), true, "创建预览视图没有经过工厂")
	presenter.clear_editor_preview()
	expect_null(presenter.get_view(&"play"), "结束预览后不再保留受管视图")
	presenter.free()
	container.free()


## 控制器编辑器预览签名会随皮肤和条目专用视图场景变化。
func test_editor_preview_signatures_include_skin_and_entry_view_scene() -> void:
	var presenter: MenuPresenter = MenuPresenter.new()
	var container: Control = Control.new()
	presenter.view_container = container
	var controller: MenuController = MenuController.new()
	var baseline: String = controller._build_editor_preview_presenter_signature(presenter)
	expect_true(baseline.contains("skin=none"), "无皮肤时签名记录 skin=none")
	var skin: MenuSkin = MenuSkin.new()
	presenter.skin = skin
	var with_skin: String = controller._build_editor_preview_presenter_signature(presenter)
	expect_true(with_skin != baseline, "设置皮肤会改变展示器预览签名")
	expect_true(
		with_skin.contains("skin=%d:" % skin.get_instance_id()),
		"签名包含皮肤实例 id",
	)
	presenter.skin = null
	expect_eq(
		controller._build_editor_preview_presenter_signature(presenter),
		baseline,
		"移除皮肤后签名恢复",
	)
	var page: MenuPage = MenuPage.new()
	page.page_id = &"signature"
	var entry: MenuEntry = MenuEntry.new()
	entry.entry_id = &"play"
	var probe_scene: PackedScene = _pack_scene(SKIN_PROBE_VIEW.new(), "签名测试视图场景可以打包")
	entry.view_scene = probe_scene
	page.add_child(entry)
	var without_view_scene: PackedStringArray = PackedStringArray()
	entry.view_scene = null
	controller._append_entries_signature(page, without_view_scene)
	entry.view_scene = probe_scene
	var with_view_scene: PackedStringArray = PackedStringArray()
	controller._append_entries_signature(page, with_view_scene)
	expect_eq(without_view_scene.size(), 1, "页面签名包含一个条目")
	expect_eq(with_view_scene.size(), 1, "设置视图场景后仍是一个条目")
	if without_view_scene.size() == 1 and with_view_scene.size() == 1:
		expect_true(without_view_scene[0].ends_with("|none"), "空场景写入 none")
		expect_true(
			with_view_scene[0].ends_with("|%d:" % probe_scene.get_instance_id()),
			"专用视图场景写入实例 id 与资源路径",
		)
		expect_true(with_view_scene[0] != without_view_scene[0], "设置视图场景会改变条目签名")
	page.remove_child(entry)
	entry.free()
	page.free()
	controller.free()
	presenter.free()
	container.free()
