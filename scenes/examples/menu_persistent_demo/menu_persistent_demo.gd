class_name MenuPersistentDemo
extends Control


##
## 多级可见式、常驻预览与场景声明的强化预览演示。
##
## 角色选择、常驻装备栏和强化预览都是预写在场景树中的节点。[br]
## 角色选择与装备栏固定常驻，强化预览由场景工厂每次实例化独立的声明节点树。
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

## 强化预览的场景声明，每次压栈由场景工厂实例化独立副本。
const UPGRADE_SCENE: PackedScene = preload(
	"res://scenes/examples/menu_persistent_demo/upgrade_preview.tscn"
)

## 角色展示顺序。
const HERO_ORDER: Array[StringName] = [&"hero_ember", &"hero_aria", &"hero_sage"]

## 各角色展示名称与职业。
const HERO_PROFILES: Dictionary[StringName, Variant] = {
	&"hero_ember": {"name": "焰刃", "role": "赤焰剑士", "tag": "爆发"},
	&"hero_aria": {"name": "霜羽", "role": "霜华游侠", "tag": "灵巧"},
	&"hero_sage": {"name": "岚心", "role": "星辉术士", "tag": "法术"},
}

## 各角色切换后装备栏显示的三件装备。[br]
## 装备条目本身始终是同一组节点。
const HERO_EQUIPMENT: Dictionary[StringName, Variant] = {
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


## 当前预览的角色标识。
var _selected_hero_id: StringName = &"hero_ember"

## 最近一次选择并准备强化的槽位标识。
var _pending_slot_id: StringName = &"weapon"

## 最近一次选择并准备强化的槽位标题。
var _pending_upgrade_title: String = ""

## 本次演示中确认强化的累计次数。
var _upgrade_count: int = 0


## 演示界面的菜单控制器。
@onready var _controller: MenuController = $MenuController

## 演示界面的键盘与鼠标输入路由器。
@onready var _router: MenuInputRouter = $MenuInputRouter

## 管理角色、装备与强化预览的透明宿主。
@onready var _scene_host: MenuSceneHost = $MenuSceneHost

## 始终留在栈底的角色选择基础层。
@onready var _base_layer: Control = $BaseLayer

## 场景声明的角色选择页。
@onready var _party_page: MenuPage = $MenuController/MenuPages/PartyPage

## 绑定角色选择行容器的展示器。
@onready var _base_presenter: MenuPresenter = $BaseLayer/PartyPresenter

## 托管常驻装备栏的固定控件根。
@onready var _equipment_root: Control = $EquipmentPersistentRoot

## 常驻装备栏的菜单声明页。
@onready var _equipment_page: MenuPage = $EquipmentPersistentRoot/EquipmentPage

## 由装备展示器写入条目视图的固定容器。
@onready var _equipment_rows: VBoxContainer = get_node(
	"EquipmentPersistentRoot/EquipmentPanel/EquipmentMargin/EquipmentColumn/EquipmentRowsHost"
) as VBoxContainer

## 随当前预览角色更新的装备栏标题。
@onready var _equipment_title: Label = get_node(
	"EquipmentPersistentRoot/EquipmentPanel/EquipmentMargin/EquipmentColumn/EquipmentTitle"
) as Label

## 随当前预览角色更新的装备栏副标题。
@onready var _equipment_subtitle: Label = get_node(
	"EquipmentPersistentRoot/EquipmentPanel/EquipmentMargin/EquipmentColumn/EquipmentSubtitle"
) as Label

## 展示栈深度、活动页与焦点摘要的标签。
@onready var _status_label: Label = $BaseLayer/PartyMargin/PartyColumn/StatusLabel

## 展示最近一次返回记录的标签。
@onready var _result_label: Label = $BaseLayer/PartyMargin/PartyColumn/ResultLabel

## 切换菜单和装备栏鼠标许可的按钮。
@onready var _mouse_toggle: Button = $BaseLayer/PartyMargin/PartyColumn/MouseToggleButton

## 说明鼠标当前是否可用的状态标签。
@onready var _mouse_status_label: Label = $BaseLayer/PartyMargin/PartyColumn/MouseStatusLabel


## 绑定场景声明的菜单、取得运行时服务并登记装备栏、强化预览和动作。
func _ready() -> void:
	_scene_host.base_layer = _base_layer
	_controller.scene_host = _scene_host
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


## 读取角色声明，并返回以 StringName 为键的类型化资料副本。
func _hero_profile(p_hero_id: StringName) -> Dictionary[StringName, Variant]:
	var profile: Dictionary[StringName, Variant] = {}
	profile.assign(HERO_PROFILES[p_hero_id] as Dictionary)
	return profile


## 返回装备菜单时组装结果，离开装备时一并带上当前角色。
func _make_equipment_return(p_cancelled: bool, p_message: String = "") -> MenuResult:
	var profile: Dictionary[StringName, Variant] = _hero_profile(_selected_hero_id)
	var message: String = p_message
	if message.is_empty():
		message = "离开装备栏，回到%s的角色选择" % str(profile["name"])
	var data: Dictionary[String, Variant] = {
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
		var data: Dictionary[String, Variant] = {}
		data.assign(p_return_value as Dictionary)
		detail = str(data.get("message", detail))
	_result_label.text = "最近返回：%s｜%s" % [route, detail]


## 将角色选择页当前高亮角色对应的装备写入临时状态，并刷新标题和会话值。
func _refresh_equipment_preview(p_hero_id: StringName) -> void:
	if not HERO_PROFILES.has(p_hero_id) or _scene_host == null:
		return
	_selected_hero_id = p_hero_id
	var profile: Dictionary[StringName, Variant] = _hero_profile(p_hero_id)
	_equipment_title.text = "%s的装备" % str(profile["name"])
	_equipment_subtitle.text = "当前角色：%s · %s｜常驻节点树只改写会话数据，不创建新控件" % [
		str(profile["name"]), str(profile["role"]),
	]
	var equipment_session: MenuSession = _scene_host.get_layer_session(PAGE_EQUIPMENT)
	if equipment_session == null:
		return
	var rows: Array[Variant] = HERO_EQUIPMENT[p_hero_id] as Array[Variant]
	for index: int in range(rows.size()):
		var row: Dictionary[StringName, Variant] = {}
		row.assign(rows[index] as Dictionary)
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


## 从已声明的场景实例化独立的强化预览节点树，再写入当前待强化槽位的显示值。[br]
## 未加入场景树前即可返回，每次调用都是新实例，退出后不留在空闲池。
func _build_upgrade_panel() -> Control:
	var root: Control = UPGRADE_SCENE.instantiate() as Control
	var title_label: Label = root.get_node(
		"UpgradeCenter/UpgradePanel/UpgradeMargin/UpgradeColumn/UpgradeTitleLabel"
	) as Label
	title_label.text = "强化预览 · %s" % _pending_upgrade_title
	var hero_name: String = str(_hero_profile(_selected_hero_id)["name"])
	var summary: Label = root.get_node(
		"UpgradeCenter/UpgradePanel/UpgradeMargin/UpgradeColumn/UpgradeSummaryLabel"
	) as Label
	summary.text = (
		"角色：%s｜槽位：%s · 每次进入新建，返回即释放。"
		% [hero_name, _pending_upgrade_title]
	)
	return root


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
