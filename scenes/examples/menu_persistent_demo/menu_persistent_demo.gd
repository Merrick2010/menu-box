class_name MenuPersistentDemo
extends Control


##
## 多级可见式、常驻预览与运行工厂的交互演示。
##
## 角色选择是基础菜单，装备栏是预放在场景树中的常驻节点，强化预览由 Callable 临时创建。
## 菱形图标标记当前焦点，角色与装备的联动全部由共享菜单栈的焦点和返回事件驱动。
##


## 角色选择页标识。
const PAGE_PARTY: StringName = &"party"

## 常驻装备栏页标识。
const PAGE_EQUIPMENT: StringName = &"equipment"

## 临时强化预览页标识。
const PAGE_UPGRADE: StringName = &"upgrade_preview"

## 菱形焦点标记，仅作为 Texture2D 交给条目样式。
const DIAMOND_TEXTURE: Texture2D = preload(
	"res://scenes/examples/menu_persistent_demo/diamond_focus.svg"
)

## 角色展示顺序。
const HERO_ORDER: Array[StringName] = [&"hero_ember", &"hero_aria", &"hero_sage"]

## 各角色展示名称与职业。
const HERO_PROFILES: Dictionary[StringName, Dictionary] = {
	&"hero_ember": {"name": "焰刃", "role": "赤焰剑士", "tag": "爆发"},
	&"hero_aria": {"name": "霜羽", "role": "霜华游侠", "tag": "灵巧"},
	&"hero_sage": {"name": "岚心", "role": "星辉术士", "tag": "法术"},
}

## 各角色切换后装备栏显示的三件装备。[br]
## 装备条目本身始终是同一组节点。
const HERO_EQUIPMENT: Dictionary[StringName, Array] = {
	&"hero_ember": [
		{"id": &"weapon", "label": "赤焰长剑", "value": "攻击 +18"},
		{"id": &"armor", "label": "赤钢肩铠", "value": "防御 +12"},
		{"id": &"accessory", "label": "战士徽章", "value": "暴击 +6%"},
	],
	&"hero_aria": [
		{"id": &"weapon", "label": "霜羽长弓", "value": "攻击 +15"},
		{"id": &"armor", "label": "夜露披风", "value": "闪避 +12%"},
		{"id": &"accessory", "label": "青鸟羽饰", "value": "攻速 +8%"},
	],
	&"hero_sage": [
		{"id": &"weapon", "label": "星辉法杖", "value": "法术 +22"},
		{"id": &"armor", "label": "月纹法袍", "value": "护盾 +16"},
		{"id": &"accessory", "label": "星环吊坠", "value": "回能 +10%"},
	],
}

## 背景色。
const BACKGROUND_COLOR: Color = Color("0a1322")

## 普通文字颜色。
const TEXT_COLOR: Color = Color("edf3ff")

## 次级文字颜色。
const MUTED_COLOR: Color = Color("91a5c7")

## 金色强调色。
const GOLD_COLOR: Color = Color("ffd36b")

## 常驻装备栏使用的青色强调色。
const CYAN_COLOR: Color = Color("70e1e8")

## 工厂临时层使用的紫色强调色。
const VIOLET_COLOR: Color = Color("c2a5ff")


## 演示界面的菜单装配入口。
var _controller: MenuController = null

## 演示界面的键盘与鼠标输入路由器。
var _router: MenuInputRouter = null

## 管理角色、装备与强化层的透明宿主。
var _scene_host: MenuSceneHost = null

## 角色与固定装备预览共用的根内容层。
var _base_layer: Control = null

## 角色选择页。
var _party_page: MenuPage = null

## 绘制角色菜单的展示器。
var _base_presenter: MenuPresenter = null

## 预放在场景树中的常驻装备根节点。
var _equipment_root: Control = null

## 固定装备栏所属的菜单页。
var _equipment_page: MenuPage = null

## 承载装备条目视图的纵向容器。
var _equipment_rows: VBoxContainer = null

## 装备栏的角色标题。
var _equipment_title: Label = null

## 装备栏的说明文字。
var _equipment_subtitle: Label = null

## 展示当前预览或焦点状态的状态标签。
var _status_label: Label = null

## 展示最近一次子菜单返回结果的标签。
var _result_label: Label = null

## 切换菜单与常驻装备栏鼠标许可的按钮。
var _mouse_toggle: Button = null

## 说明当前鼠标许可与键盘可用性的标签。
var _mouse_status_label: Label = null

## 当前预览装备栏的角色标识。
var _selected_hero_id: StringName = &"hero_ember"

## 等待在强化面板中处理的装备槽位。
var _pending_slot_id: StringName = &"weapon"

## 最近一次为强化而选择的装备标题。
var _pending_upgrade_title: String = ""

## 本局已确认的强化次数。
var _upgrade_count: int = 0


## 根节点就绪后创建界面、装配菜单并登记固定节点与工厂来源。
func _ready() -> void:
	_build_background()
	_build_base_layer()
	_build_equipment_panel()
	_build_scene_host()
	_controller.presenter = _base_presenter
	_controller.router = _router
	_controller.scene_host = _scene_host
	_controller.auto_setup = false
	_controller.initial_page_id = PAGE_PARTY
	add_child(_controller)
	_controller.setup()
	_router.mouse_input_toggled.connect(_on_mouse_input_toggled)
	_router.intent_processed.connect(_on_intent_processed)
	_register_actions()
	_connect_stack_signals()
	var node_registered: bool = _scene_host.register_submenu_node(
		PAGE_EQUIPMENT,
		_equipment_root,
		MenuSceneRegistration.ParentMode.FROZEN,
		MenuSceneRegistration.DisplayMode.PERSISTENT,
	)
	var factory_registered: bool = _scene_host.register_submenu_factory(
		PAGE_UPGRADE,
		Callable(self, &"_build_upgrade_panel"),
		MenuSceneRegistration.ParentMode.FROZEN,
		MenuSceneRegistration.DisplayMode.POPUP,
	)
	if not node_registered or not factory_registered:
		push_error("多级菜单演示无法登记装备栏或强化预览。")
	_refresh_equipment_preview(_selected_hero_id)
	_refresh_status()
	_on_mouse_input_toggled(_router.mouse_input_enabled)


## 创建深色背景，铺满整个演示场景。
func _build_background() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var background: ColorRect = ColorRect.new()
	background.name = "Background"
	background.color = BACKGROUND_COLOR
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## 创建左侧角色选择区，同时准备控制器、路由器和基础展示器。
func _build_base_layer() -> void:
	_base_layer = Control.new()
	_base_layer.name = "BaseLayer"
	_base_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_base_layer)
	_base_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_controller = MenuController.new()
	_controller.name = "MenuController"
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
	var margin: MarginContainer = MarginContainer.new()
	margin.name = "PartyMargin"
	margin.add_theme_constant_override("margin_left", 64)
	margin.add_theme_constant_override("margin_top", 38)
	margin.add_theme_constant_override("margin_right", 32)
	margin.add_theme_constant_override("margin_bottom", 32)
	_base_layer.add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.anchor_right = 0.52
	var column: VBoxContainer = VBoxContainer.new()
	column.name = "PartyColumn"
	column.add_theme_constant_override("separation", 10)
	margin.add_child(column)
	_add_label(column, "INTERACTIVE DEMO · MULTI-LEVEL VISIBLE MENU", 15, GOLD_COLOR)
	_add_label(column, "多级可见式菜单测试台", 40, TEXT_COLOR)
	_add_label(
		column,
		"角色选择始终留在背景里；确认角色后，焦点交给常驻装备栏。",
		18,
		MUTED_COLOR,
	)
	_add_divider(column)
	_add_label(column, "① 角色选择 · 菱形图标标记焦点 · 选择即预览", 20, GOLD_COLOR)
	var rows_host: VBoxContainer = VBoxContainer.new()
	rows_host.name = "PartyRowsHost"
	rows_host.custom_minimum_size = Vector2(500.0, 0.0)
	column.add_child(rows_host)
	_base_presenter = MenuPresenter.new()
	_base_presenter.name = "PartyPresenter"
	_base_presenter.view_container = rows_host
	_base_presenter.skin = _create_entry_skin(Vector2(500.0, 66.0), GOLD_COLOR)
	_base_layer.add_child(_base_presenter)
	_party_page = MenuPage.new()
	_party_page.name = "PartyPage"
	_party_page.page_id = PAGE_PARTY
	_party_page.initial_focus_id = HERO_ORDER[0]
	_party_page.navigation_policy = LinearNavigationPolicy.new()
	(_party_page.navigation_policy as LinearNavigationPolicy).wrap_navigation = true
	_party_page.reuse_session = true
	for index: int in range(HERO_ORDER.size()):
		var hero_id: StringName = HERO_ORDER[index]
		var profile: Dictionary = HERO_PROFILES[hero_id] as Dictionary
		var entry: MenuEntry = MenuEntry.new()
		entry.name = "HeroEntry%d" % index
		entry.entry_id = hero_id
		entry.label = "%s · %s" % [str(profile["name"]), str(profile["role"])]
		entry.value_text = "定位 · %s" % str(profile["tag"])
		entry.position = Vector2(float(index), 0.0)
		_party_page.add_child(entry)
	_controller.add_child(_party_page)
	column.add_child(_spacer(8.0))
	_status_label = _add_label(column, "", 17, Color("9ce9d6"))
	_status_label.name = "StatusLabel"
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_label.custom_minimum_size = Vector2(480.0, 0.0)
	_result_label = _add_label(column, "最近返回：尚无。", 16, GOLD_COLOR)
	_result_label.name = "ResultLabel"
	_result_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_result_label.custom_minimum_size = Vector2(480.0, 0.0)
	_mouse_toggle = Button.new()
	_mouse_toggle.name = "MouseToggleButton"
	_mouse_toggle.custom_minimum_size = Vector2(0.0, 42.0)
	_mouse_toggle.tooltip_text = "切换菜单与常驻装备栏的鼠标许可；方向键、Z / Enter 与按钮自身的键盘操作不受影响。"
	_mouse_toggle.pressed.connect(_on_mouse_toggle_pressed)
	column.add_child(_mouse_toggle)
	_mouse_status_label = _add_label(column, "", 15, MUTED_COLOR)
	_mouse_status_label.name = "MouseStatusLabel"
	_mouse_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_mouse_status_label.custom_minimum_size = Vector2(480.0, 0.0)
	_add_label(
		column,
		"↑↓ 切换条目 · Z / Enter 确认 · Esc / X 取消或返回 · M 或上方按钮切换鼠标；开启后才可悬停与左键确认",
		15,
		MUTED_COLOR,
	)


## 创建右侧装备栏固定节点树，现有节点在切换角色和离开栈后都不会重建。
func _build_equipment_panel() -> void:
	_equipment_root = Control.new()
	_equipment_root.name = "EquipmentPersistentRoot"
	_equipment_root.anchor_left = 0.54
	_equipment_root.anchor_top = 0.155
	_equipment_root.anchor_right = 0.975
	_equipment_root.anchor_bottom = 0.91
	add_child(_equipment_root)
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "EquipmentPanel"
	panel.add_theme_stylebox_override(
		"panel",
		_create_box(Color("101d31"), Color("2c4964"), 18, 1),
	)
	_equipment_root.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var margin: MarginContainer = MarginContainer.new()
	margin.name = "EquipmentMargin"
	margin.add_theme_constant_override("margin_left", 26)
	margin.add_theme_constant_override("margin_top", 24)
	margin.add_theme_constant_override("margin_right", 26)
	margin.add_theme_constant_override("margin_bottom", 24)
	panel.add_child(margin)
	var column: VBoxContainer = VBoxContainer.new()
	column.name = "EquipmentColumn"
	column.add_theme_constant_override("separation", 9)
	margin.add_child(column)
	_add_label(column, "PERSISTENT NODE · 装备栏", 15, CYAN_COLOR)
	_equipment_title = _add_label(column, "焰刃的装备", 30, TEXT_COLOR)
	_equipment_title.name = "EquipmentTitle"
	_equipment_subtitle = _add_label(column, "", 16, MUTED_COLOR)
	_equipment_subtitle.name = "EquipmentSubtitle"
	_equipment_subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_add_divider(column, Color("2c4964"))
	_equipment_rows = VBoxContainer.new()
	_equipment_rows.name = "EquipmentRowsHost"
	_equipment_rows.add_theme_constant_override("separation", 8)
	column.add_child(_equipment_rows)
	var hint: Label = _add_label(
		column,
		"焦点在装备栏时角色选择保持可见但已暂停。\n确认槽位打开工厂临时层；返回后仍停留本页。",
		15,
		MUTED_COLOR,
	)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.custom_minimum_size = Vector2(430.0, 0.0)
	_equipment_page = MenuPage.new()
	_equipment_page.name = "EquipmentPage"
	_equipment_page.page_id = PAGE_EQUIPMENT
	_equipment_page.initial_focus_id = &"weapon"
	_equipment_page.navigation_policy = LinearNavigationPolicy.new()
	(_equipment_page.navigation_policy as LinearNavigationPolicy).wrap_navigation = true
	_equipment_page.reuse_session = true
	for row: Dictionary in HERO_EQUIPMENT[HERO_ORDER[0]]:
		var entry: MenuEntry = MenuEntry.new()
		var entry_id: StringName = row["id"] as StringName
		entry.name = "EquipmentEntry_%s" % entry_id
		entry.entry_id = entry_id
		entry.label = str(row["label"])
		entry.value_text = str(row["value"])
		_equipment_page.add_child(entry)
	var leave_entry: MenuEntry = MenuEntry.new()
	leave_entry.name = "LeaveEquipmentEntry"
	leave_entry.entry_id = &"leave_equipment"
	leave_entry.label = "离开装备栏"
	leave_entry.value_text = "POP · 返回角色"
	_equipment_page.add_child(leave_entry)
	_equipment_root.add_child(_equipment_page)
	var presenter: MenuPresenter = MenuPresenter.new()
	presenter.name = "EquipmentPresenter"
	presenter.view_container = _equipment_rows
	presenter.skin = _create_entry_skin(Vector2(430.0, 62.0), CYAN_COLOR)
	_equipment_root.add_child(presenter)


## 创建透明宿主。[br]
## 宿主自身铺满根节点，所有场景层和暗化层由其内部管理。
func _build_scene_host() -> void:
	_scene_host = MenuSceneHost.new()
	_scene_host.name = "MenuSceneHost"
	add_child(_scene_host)
	_scene_host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_scene_host.base_layer = _base_layer
	_scene_host.parent_dim_opacity = 0.22


## 把两侧条目的业务动作登记到共享菜单上下文。
func _register_actions() -> void:
	for hero_id: StringName in HERO_ORDER:
		_controller.context.register_page_action(
			PAGE_PARTY, hero_id, Callable(self, &"_on_party_action"),
		)
	for slot_id: StringName in [&"weapon", &"armor", &"accessory", &"leave_equipment"]:
		_controller.context.register_page_action(
			PAGE_EQUIPMENT, slot_id, Callable(self, &"_on_equipment_action"),
		)
	for action_id: StringName in [&"upgrade_confirm", &"upgrade_cancel"]:
		_controller.context.register_page_action(
			PAGE_UPGRADE, action_id, Callable(self, &"_on_upgrade_action"),
		)


## 观察共享栈的切换、焦点与返回，以便同步状态文字和返回记录。
func _connect_stack_signals() -> void:
	_controller.stack.active_session_changed.connect(_on_active_session_changed)
	_controller.stack.focus_changed.connect(_on_stack_focus_changed)
	_controller.stack.submenu_returned.connect(_on_submenu_returned)


## 鼠标开关按钮直接切换路由器的许可。键盘与菜单状态不受影响。
func _on_mouse_toggle_pressed() -> void:
	if _router == null:
		return
	_router.mouse_input_enabled = not _router.mouse_input_enabled


## 同步鼠标许可按钮、状态文字与两侧条目。默认拦截时仍可用键盘完成全部流程。
func _on_mouse_input_toggled(p_enabled: bool) -> void:
	if _mouse_toggle == null or _mouse_status_label == null:
		return
	if p_enabled:
		_mouse_toggle.text = "关闭鼠标输入  M"
		_mouse_status_label.text = "鼠标输入：已允许 · 悬停与左键确认已恢复，可预览角色并选择装备。"
		_mouse_status_label.add_theme_color_override("font_color", CYAN_COLOR)
	else:
		_mouse_toggle.text = "开启鼠标输入  M"
		_mouse_status_label.text = "鼠标输入：已拦截（默认）· 可用 ↑↓、Z / Enter 操作；按 M 或点上方按钮解除。"
		_mouse_status_label.add_theme_color_override("font_color", GOLD_COLOR)


## M 键在未被聚焦的原生按钮等控件消费时切换开关，避免干扰文本或按钮键盘输入。
func _unhandled_key_input(p_event: InputEvent) -> void:
	var key: InputEventKey = p_event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.keycode != KEY_M and key.physical_keycode != KEY_M:
		return
	get_viewport().set_input_as_handled()
	_on_mouse_toggle_pressed()


## 根层收到取消意图时回到演示总入口。子页的取消仍由菜单栈弹回上一层。
func _on_intent_processed(
	_p_intent: MenuIntent,
	p_result: MenuResult,
	_p_previous_session: MenuSession,
	_p_previous_entry: MenuEntryState,
) -> void:
	if p_result == null or p_result.kind != MenuResult.Kind.CANCEL_REQUESTED:
		return
	if _controller == null or _controller.stack == null or _controller.stack.get_depth() > 1:
		return
	get_tree().change_scene_to_file("res://scenes/examples/menu_demo_hub/menu_demo_hub.tscn")


## 角色菜单确认只负责推入装备栏。[br]
## 角色会话与视图继续留在共享栈中。
func _on_party_action(
	_p_context: MenuContext,
	p_entry: MenuEntryState,
) -> MenuResult:
	if not HERO_PROFILES.has(p_entry.id):
		return MenuResult.rejected(p_entry.id, MenuResult.RejectionReason.ACTION_NOT_FOUND)
	return MenuResult.push(PAGE_EQUIPMENT)


## 装备槽位压入临时工厂层，离开项直接带着结果弹出到角色菜单。
func _on_equipment_action(
	_p_context: MenuContext,
	p_entry: MenuEntryState,
) -> MenuResult:
	if p_entry.id == &"leave_equipment":
		return _make_equipment_return(false)
	if p_entry.id not in [&"weapon", &"armor", &"accessory"]:
		return MenuResult.rejected(p_entry.id, MenuResult.RejectionReason.ACTION_NOT_FOUND)
	_pending_slot_id = p_entry.id
	_pending_upgrade_title = str(p_entry.metadata.get(&"label", str(p_entry.id)))
	return MenuResult.push(PAGE_UPGRADE)


## 强化预览的确认与取消都只弹回装备栏，并附带可展示的返回数据。
func _on_upgrade_action(
	_p_context: MenuContext,
	p_entry: MenuEntryState,
) -> MenuResult:
	if p_entry.id == &"upgrade_confirm":
		_upgrade_count += 1
		return MenuResult.pop({
			"upgraded": true,
			"hero": _selected_hero_id,
			"slot": _pending_slot_id,
			"count": _upgrade_count,
			"message": "已强化 %s，演示累计 %d 次" % [_pending_upgrade_title, _upgrade_count],
		})
	if p_entry.id == &"upgrade_cancel":
		return MenuResult.cancel_requested({
			"upgraded": false,
			"hero": _selected_hero_id,
			"slot": _pending_slot_id,
			"message": "取消强化 %s，未修改装备" % _pending_upgrade_title,
		})
	return MenuResult.rejected(p_entry.id, MenuResult.RejectionReason.ACTION_NOT_FOUND)


## 返回装备菜单时组装结果，离开装备时一并带上当前角色。
func _make_equipment_return(p_cancelled: bool, p_message: String = "") -> MenuResult:
	var profile: Dictionary = HERO_PROFILES[_selected_hero_id] as Dictionary
	var message: String = p_message
	if message.is_empty():
		message = "离开装备栏，回到%s的角色选择" % str(profile["name"])
	var data: Dictionary = {
		"hero": _selected_hero_id,
		"message": message,
		"cancelled": p_cancelled,
	}
	if p_cancelled:
		return MenuResult.cancel_requested(data)
	return MenuResult.pop(data)


## 新的顶层页面决定两侧的实际处理状态，刷新可见的栈摘要。
func _on_active_session_changed(
	_p_previous: MenuSession,
	_p_current: MenuSession,
) -> void:
	_refresh_status()


## 只有角色页持有顶层焦点时才预览。[br]
## 其他页面的焦点变化仅刷新状态。
func _on_stack_focus_changed(
	_p_previous_id: StringName,
	p_current_id: StringName,
) -> void:
	var active: MenuSession = _controller.stack.get_active_session()
	if active != null and active.state.page_id == PAGE_PARTY:
		if HERO_PROFILES.has(p_current_id):
			_refresh_equipment_preview(p_current_id)
	_refresh_status()


## 把共享栈返回的原始数据写成一行清晰记录，取消时保留取消标记。
func _on_submenu_returned(
	p_child_page_id: StringName,
	_p_child_session: MenuSession,
	_p_parent_session: MenuSession,
	p_return_value: Variant,
	p_cancelled: bool,
) -> void:
	var route: String = "强化预览 → 装备栏"
	if p_child_page_id == PAGE_EQUIPMENT:
		route = "装备栏 → 角色选择"
	var detail: String = "已取消" if p_cancelled else "已返回"
	if p_return_value is Dictionary:
		var data: Dictionary = p_return_value as Dictionary
		detail = str(data.get("message", detail))
	_result_label.text = "最近返回：%s｜%s" % [route, detail]


## 将角色选择页当前高亮角色对应的装备写入临时状态，并刷新标题和会话值。
func _refresh_equipment_preview(p_hero_id: StringName) -> void:
	if not HERO_PROFILES.has(p_hero_id) or _scene_host == null:
		return
	_selected_hero_id = p_hero_id
	var profile: Dictionary = HERO_PROFILES[p_hero_id] as Dictionary
	_equipment_title.text = "%s的装备" % str(profile["name"])
	_equipment_subtitle.text = "当前角色：%s · %s｜常驻节点树只改写会话数据，不创建新控件" % [
		str(profile["name"]), str(profile["role"]),
	]
	var equipment_session: MenuSession = _scene_host.get_layer_session(PAGE_EQUIPMENT)
	if equipment_session == null:
		return
	var rows: Array = HERO_EQUIPMENT[p_hero_id] as Array
	for index: int in range(rows.size()):
		var row: Dictionary = rows[index] as Dictionary
		var entry_id: StringName = row["id"] as StringName
		var entry: MenuEntryState = equipment_session.state.find_entry(entry_id)
		if entry == null:
			continue
		entry.metadata[&"label"] = str(row["label"])
		entry.metadata[&"value_text"] = str(row["value"])
		entry.metadata[&"hero_id"] = p_hero_id
		equipment_session.set_entry_value(
			entry_id, {"hero_id": p_hero_id, "text": str(row["value"])},
		)


## 更新状态摘要：栈深度、活动页面、焦点名称以及装备栏此刻是活动还是预览。
func _refresh_status() -> void:
	if _controller == null or _controller.stack == null or _status_label == null:
		return
	var active: MenuSession = _controller.stack.get_active_session()
	if active == null:
		_status_label.text = "共享栈为空。"
		return
	var page_id: StringName = active.state.page_id
	var equipment_session: MenuSession = _scene_host.get_layer_session(PAGE_EQUIPMENT)
	var equipment_state: String = "常驻预览 · 可见但不接收输入"
	if page_id == PAGE_EQUIPMENT:
		equipment_state = "获得焦点 · 角色选择已暂停"
	elif page_id == PAGE_UPGRADE:
		equipment_state = "暂停但可见 · 强化层临时覆盖"
	elif equipment_session == null:
		equipment_state = "尚未建立预览"
	_status_label.text = "共享栈 %d 层｜顶层：%s｜焦点：%s｜装备栏：%s" % [
		_controller.stack.get_depth(),
		_get_page_caption(page_id),
		_get_focus_caption(active),
		equipment_state,
	]


## 把页标识翻译成演示界面使用的中文名称。
func _get_page_caption(p_page_id: StringName) -> String:
	match p_page_id:
		PAGE_PARTY:
			return "角色选择"
		PAGE_EQUIPMENT:
			return "装备栏"
		PAGE_UPGRADE:
			return "强化预览"
		_:
			return str(p_page_id)


## 返回当前会话的焦点标题，供状态摘要和辅助说明复用。
func _get_focus_caption(p_session: MenuSession) -> String:
	var entry: MenuEntryState = p_session.get_focused_entry()
	if entry == null:
		return "无"
	return str(entry.metadata.get(&"label", str(entry.id)))


## 无 PACKED SCENE 的运行时工厂：每次调用都构造独立节点树，未加入场景树即返回。
func _build_upgrade_panel() -> Control:
	var root: Control = Control.new()
	root.name = "UpgradeFactoryRoot"
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	root.anchor_right = 1.0
	root.anchor_bottom = 1.0
	var center: CenterContainer = CenterContainer.new()
	center.name = "UpgradeCenter"
	root.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "UpgradePanel"
	panel.custom_minimum_size = Vector2(580.0, 0.0)
	panel.add_theme_stylebox_override(
		"panel",
		_create_box(Color("191b34"), Color("7461b8"), 18, 2),
	)
	center.add_child(panel)
	var margin: MarginContainer = MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 30)
	margin.add_theme_constant_override("margin_top", 24)
	margin.add_theme_constant_override("margin_right", 30)
	margin.add_theme_constant_override("margin_bottom", 24)
	panel.add_child(margin)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	margin.add_child(column)
	_add_label(column, "FACTORY LAYER · 运行时创建的临时节点树", 14, VIOLET_COLOR)
	_add_label(column, "强化预览 · %s" % _pending_upgrade_title, 29, TEXT_COLOR)
	var hero_name: String = str((HERO_PROFILES[_selected_hero_id] as Dictionary)["name"])
	var description: String = (
		"角色：%s｜当前槽位：%s\n这一层没有 PackedScene，由 Callable 工厂在压栈时创建。"
		% [hero_name, _pending_upgrade_title]
	)
	var summary: Label = _add_label(column, description, 17, MUTED_COLOR)
	summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_add_divider(column, Color("423867"))
	var rows: VBoxContainer = VBoxContainer.new()
	rows.name = "UpgradeRowsHost"
	column.add_child(rows)
	var page: MenuPage = MenuPage.new()
	page.name = "UpgradePage"
	page.page_id = PAGE_UPGRADE
	page.initial_focus_id = &"upgrade_confirm"
	page.navigation_policy = LinearNavigationPolicy.new()
	(page.navigation_policy as LinearNavigationPolicy).wrap_navigation = true
	page.reuse_session = false
	var confirm_entry: MenuEntry = MenuEntry.new()
	confirm_entry.entry_id = &"upgrade_confirm"
	confirm_entry.label = "确认强化"
	confirm_entry.value_text = "POP · 返回强化结果"
	page.add_child(confirm_entry)
	var cancel_entry: MenuEntry = MenuEntry.new()
	cancel_entry.entry_id = &"upgrade_cancel"
	cancel_entry.label = "暂不强化"
	cancel_entry.value_text = "CANCEL · 取消并留在装备栏"
	page.add_child(cancel_entry)
	root.add_child(page)
	var presenter: MenuPresenter = MenuPresenter.new()
	presenter.name = "UpgradePresenter"
	presenter.view_container = rows
	presenter.skin = _create_entry_skin(Vector2(500.0, 60.0), VIOLET_COLOR)
	root.add_child(presenter)
	var hint: Label = _add_label(
		column,
		"确认与取消都只弹出本层；上方装备栏保留焦点与常驻状态，角色选择仍在栈底暂停。",
		15,
		MUTED_COLOR,
	)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return root


## 创建适用于深色演示的条目皮肤，并装入可替换的菱形焦点图标。
func _create_entry_skin(p_minimum_size: Vector2, p_accent: Color) -> MenuSkin:
	var style: MenuEntryStyle = MenuEntryStyle.new()
	style.minimum_size = p_minimum_size
	style.padding_left = 17
	style.padding_right = 17
	style.padding_top = 8
	style.padding_bottom = 8
	style.content_separation = 11
	style.show_panel = true
	style.show_value = true
	style.focus_marker = ">"
	style.focus_icon = DIAMOND_TEXTURE
	style.focus_icon_size = Vector2(28.0, 28.0)
	style.marker_min_width = 32.0
	style.name_font_size = 25
	style.value_font_size = 18
	style.marker_font_size = 24
	style.name_color = Color("e5edff")
	style.name_focused_color = Color("fff6d6")
	style.name_disabled_color = Color("97a8c4")
	style.value_color = Color("a9c4ee")
	style.value_focused_color = p_accent.lightened(0.22)
	style.value_disabled_color = Color("8299be")
	style.normal_panel = _create_box(Color("14213a"), Color("304866"), 11, 1)
	var focused_fill: Color = Color("253b60")
	style.focused_panel = _create_box(focused_fill, p_accent, 11, 2)
	style.disabled_panel = _create_box(Color("111b2c"), Color("22354c"), 11, 1)
	var skin: MenuSkin = MenuSkin.new()
	skin.default_style = style
	return skin


## 创建带圆角、边框和底色的普通样式盒。
func _create_box(
	p_background: Color,
	p_border: Color,
	p_radius: int,
	p_border_width: int,
) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = p_background
	box.border_color = p_border
	box.set_border_width_all(p_border_width)
	box.set_corner_radius_all(p_radius)
	return box


## 向纵向布局追加一个带字号和颜色的标签，并返回该标签。
func _add_label(
	p_parent: Control,
	p_text: String,
	p_font_size: int,
	p_color: Color,
) -> Label:
	var label: Label = Label.new()
	label.text = p_text
	label.add_theme_font_size_override("font_size", p_font_size)
	label.add_theme_color_override("font_color", p_color)
	p_parent.add_child(label)
	return label


## 追加一条细分隔线，默认使用低对比度的蓝色。
func _add_divider(p_parent: Control, p_color: Color = Color("2b3e5b")) -> void:
	var line: ColorRect = ColorRect.new()
	line.custom_minimum_size = Vector2(0.0, 1.0)
	line.color = p_color
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p_parent.add_child(line)


## 创建固定高度的透明间隔控件。
func _spacer(p_height: float) -> Control:
	var spacer: Control = Control.new()
	spacer.custom_minimum_size = Vector2(0.0, p_height)
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return spacer


## 供交互演示或测试取得装配好的控制器。
func get_controller_for_test() -> MenuController:
	return _controller


## 供交互演示或测试取得场景宿主。
func get_scene_host_for_test() -> MenuSceneHost:
	return _scene_host


## 返回演示共享的输入路由器，可用于发送键盘或鼠标事件。
func get_router_for_test() -> MenuInputRouter:
	return _router


## 返回角色选择会话在展示时绑定的可选皮肤。
func get_party_skin_for_test() -> MenuSkin:
	return _base_presenter.skin


## 返回常驻装备栏的根控件，测试可确认它始终是同一个对象。
func get_equipment_root_for_test() -> Control:
	return _equipment_root


## 返回当前状态摘要标签的文本，涵盖顶层页面、焦点和装备栏状态。
func get_status_text_for_test() -> String:
	return _status_label.text


## 返回最近一次子菜单返回事件的展示文本。
func get_result_text_for_test() -> String:
	return _result_label.text


## 返回最近一次为强化而选择的装备标题。
func get_pending_upgrade_title_for_test() -> String:
	return _pending_upgrade_title
