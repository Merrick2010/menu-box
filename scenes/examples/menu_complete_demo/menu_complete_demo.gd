extends MenuShowcaseBase


##
## 综合业务演示：山间驿站的行囊整理。
##
## 固定界面、三页菜单声明、皮肤与控制器都写在场景树中。脚本只绑定节点，处理编辑、
## 提交与返回的业务逻辑，并在页面新建时把行囊快照写入声明式条目的展示文本。
## 键盘和鼠标都可完成整套流程。
##


## 行囊主页标识。
const PAGE_PACK: StringName = &"pack"

## 出发确认页标识。
const PAGE_CONFIRM: StringName = &"confirm"

## 出发凭证页标识。
const PAGE_RESULT: StringName = &"result"

## 可循环切换的行囊名。
const NAME_VALUES: Array[String] = ["阿岚的行囊", "青松的行囊", "星火的行囊"]

## 可用水壶容量，条目值为下标。
const FLASK_VALUES: Array[int] = [1, 2, 3]

## 行囊主页可聚焦条目。
const PACK_ACTION_IDS: Array[StringName] = [
	&"name", &"torch", &"rope", &"food", &"flask", &"review", &"reset",
]

## 出发确认页可聚焦条目。
const CONFIRM_ACTION_IDS: Array[StringName] = [&"confirm_go", &"back_edit", &"cancel_trip"]

## 出发凭证页可聚焦条目。
const RESULT_ACTION_IDS: Array[StringName] = [&"ticket_continue"]


## 行囊主页的会话，进入子页期间作为父层保留。
var _pack_session: MenuSession = null


## 菜单控制器。
@onready var _controller: MenuController = $MenuController as MenuController

## 输入路由器。
@onready var _router: MenuInputRouter = $MenuInputRouter as MenuInputRouter

## 菜单展示器。
@onready var _presenter: MenuPresenter = $MenuPresenter as MenuPresenter

## 容纳插件条目视图的纵向容器。
@onready var _rows: VBoxContainer = %CompleteRowsHost

## 当前层级摘要标签。
@onready var _layer_label: Label = %LayerLabel

## 右侧行囊实时值标签。
@onready var _bag_values_label: Label = %BagValuesLabel

## 最近一次编辑或操作反馈标签。
@onready var _feedback_label: Label = %CompleteFeedbackLabel

## 最近一次子页返回结果标签。
@onready var _return_label: Label = %ReturnResultLabel

## 切换菜单条目鼠标许可的按钮。
@onready var _mouse_toggle: Button = %MouseToggleButton

## 说明鼠标许可与键盘可用性的状态标签。
@onready var _mouse_status_label: Label = %MouseStatusLabel


## 绑定场景声明，装配控制器，然后打开行囊主页并同步初始显示。
func _ready() -> void:
	back_button = %BackToHubButton
	page_title_label = %PageTitle
	back_button.pressed.connect(_return_to_hub)
	_mouse_toggle.pressed.connect(_on_mouse_toggle_pressed)
	if not _controller.setup():
		_set_feedback("菜单控制器初始化失败，请查看调试器。")
		return
	_register_pages_and_actions()
	if not _controller.stack.push_page(PAGE_PACK):
		_set_feedback("行囊主页打开失败，请查看调试器。")
		return
	_pack_session = _controller.stack.get_active_session()
	if _pack_session != null:
		_pack_session.changed.connect(_refresh_complete_ui)
	_controller.stack.changed.connect(_refresh_complete_ui)
	_controller.stack.submenu_returned.connect(_on_submenu_returned)
	_controller.stack.action_rejected.connect(_on_action_rejected)
	_router.intent_processed.connect(_on_intent_processed)
	_router.mouse_input_toggled.connect(_on_mouse_input_toggled)
	_refresh_complete_ui()
	_on_mouse_input_toggled(_router.mouse_input_enabled)


## 连接声明式页面的新建信号，并登记全部可聚焦条目的业务动作。
func _register_pages_and_actions() -> void:
	var confirm_page: MenuPage = _controller.pages.get(PAGE_CONFIRM) as MenuPage
	var session_callback: Callable = _on_page_session_created
	if confirm_page != null and not confirm_page.session_created.is_connected(session_callback):
		confirm_page.session_created.connect(_on_page_session_created)
	var result_page: MenuPage = _controller.pages.get(PAGE_RESULT) as MenuPage
	if result_page != null and not result_page.session_created.is_connected(session_callback):
		result_page.session_created.connect(_on_page_session_created)
	for entry_id: StringName in PACK_ACTION_IDS:
		_controller.context.register_page_action(PAGE_PACK, entry_id, _on_pack_action)
	for entry_id: StringName in CONFIRM_ACTION_IDS:
		_controller.context.register_page_action(PAGE_CONFIRM, entry_id, _on_confirm_action)
	for entry_id: StringName in RESULT_ACTION_IDS:
		_controller.context.register_page_action(PAGE_RESULT, entry_id, _on_result_action)


## 页面从场景树新建后，把本次载荷的摘要与快照写入该会话的条目显示数据。
func _on_page_session_created(p_session: MenuSession, p_payload: Variant) -> void:
	if p_session == null or p_session.state == null:
		return
	var page_id: StringName = p_session.state.page_id
	if page_id != PAGE_CONFIRM and page_id != PAGE_RESULT:
		return
	var default_summary: String = "尚未生成行囊摘要" if page_id == PAGE_CONFIRM else "已提交的行囊"
	var summary: String = default_summary
	var snapshot: Dictionary[String, Variant] = {}
	if p_payload is Dictionary:
		var payload: Dictionary[String, Variant] = {}
		payload.assign(p_payload as Dictionary)
		summary = str(payload.get("summary", default_summary))
		if payload.get("snapshot") is Dictionary:
			snapshot.assign(payload.get("snapshot") as Dictionary)
	for entry: MenuEntryState in p_session.state.entries:
		entry.metadata[&"snapshot"] = snapshot
		entry.metadata[&"summary"] = summary
	var summary_id: StringName = &"confirm_summary" if page_id == PAGE_CONFIRM else &"ticket_summary"
	var summary_entry: MenuEntryState = p_session.get_entry(summary_id)
	if summary_entry != null:
		summary_entry.metadata[&"value_text"] = summary


## 处理行囊主页的编辑、进入确认页与重置动作。
func _on_pack_action(_p_context: MenuContext, p_entry: MenuEntryState) -> MenuResult:
	var session: MenuSession = _controller.stack.get_active_session()
	if session == null or session.state.page_id != PAGE_PACK:
		return MenuResult.none()
	match p_entry.id:
		&"name":
			var current: String = str(session.get_entry(&"name").value)
			var next_index: int = (NAME_VALUES.find(current) + 1) % NAME_VALUES.size()
			var next_name: String = NAME_VALUES[next_index]
			_set_entry_value(session, &"name", next_name, next_name)
			_set_feedback("已更新「行囊名」：%s（保存在行囊会话中）" % next_name)
		&"torch":
			var next_torch: bool = not bool(session.get_entry(&"torch").value)
			_set_entry_value(session, &"torch", next_torch, "✓ 携带" if next_torch else "— 不带")
			_set_feedback("已%s火把：%s" % ["带上" if next_torch else "取下", "✓ 携带" if next_torch else "— 不带"])
		&"rope":
			var next_rope: bool = not bool(session.get_entry(&"rope").value)
			_set_entry_value(session, &"rope", next_rope, "✓ 携带" if next_rope else "— 不带")
			_set_feedback("已%s绳索：%s" % ["带上" if next_rope else "取下", "✓ 携带" if next_rope else "— 不带"])
		&"food":
			var next_food: int = int(session.get_entry(&"food").value) % 5 + 1
			_set_entry_value(session, &"food", next_food, "%d 份" % next_food)
			_set_feedback("已调整「干粮份数」：%d 份（1–5 份循环）" % next_food)
		&"flask":
			var next_flask: int = (int(session.get_entry(&"flask").value) + 1) % FLASK_VALUES.size()
			_set_entry_value(session, &"flask", next_flask, "%d L" % FLASK_VALUES[next_flask])
			_set_feedback("已切换「水壶容量」：%d L" % FLASK_VALUES[next_flask])
		&"review":
			var live_snapshot: Dictionary[String, Variant] = _snapshot(session)
			var live_summary: String = _summary(live_snapshot)
			_set_feedback("正在核对行囊，进入第 2 层确认页…")
			return MenuResult.push(PAGE_CONFIRM, {"summary": live_summary, "snapshot": live_snapshot})
		&"reset":
			_reset_pack(session)
			_set_feedback("已重置为默认行囊：火把 ✓、无绳索、干粮 ×2、水壶 2 L")
	return MenuResult.none()


## 处理确认页的提交、返回修改与取消整趟整理。
func _on_confirm_action(_p_context: MenuContext, p_entry: MenuEntryState) -> MenuResult:
	var session: MenuSession = _controller.stack.get_active_session()
	if session == null or session.state.page_id != PAGE_CONFIRM:
		return MenuResult.none()
	var snapshot: Dictionary[String, Variant] = _entry_snapshot(p_entry)
	var summary: String = str(p_entry.metadata.get(&"summary", "尚未生成行囊摘要"))
	match p_entry.id:
		&"confirm_go":
			_set_feedback("已确认出发：出发凭证已生成，正在替换确认页…")
			return MenuResult.replace(PAGE_RESULT, {"summary": summary, "snapshot": snapshot})
		&"back_edit":
			_set_feedback("已从确认页返回修改：行囊未提交，所有编辑保留。")
			return MenuResult.pop({
				"submitted": false, "source": "confirm", "snapshot": snapshot, "summary": summary,
			})
		&"cancel_trip":
			_set_feedback("已取消本次整理：行囊未提交，所有编辑保留。")
			return MenuResult.cancel_requested({
				"submitted": false, "source": "confirm", "snapshot": snapshot, "summary": summary,
			})
	return MenuResult.none()


## 处理凭证页返回行囊主页的动作。
func _on_result_action(_p_context: MenuContext, p_entry: MenuEntryState) -> MenuResult:
	var session: MenuSession = _controller.stack.get_active_session()
	if session == null or session.state.page_id != PAGE_RESULT:
		return MenuResult.none()
	if p_entry.id == &"ticket_continue":
		var snapshot: Dictionary[String, Variant] = _entry_snapshot(p_entry)
		var summary: String = str(p_entry.metadata.get(&"summary", "已提交的行囊"))
		_set_feedback("已带着出发凭证返回行囊主页：刚才提交的数值仍然保留。")
		return MenuResult.pop({
			"submitted": true, "source": "result", "snapshot": snapshot, "summary": summary,
		})
	return MenuResult.none()


## 从条目元数据读取行囊快照，缺失时退回当前行囊快照。
func _entry_snapshot(p_entry: MenuEntryState) -> Dictionary[String, Variant]:
	if p_entry.metadata.get(&"snapshot") is Dictionary:
		var stored: Dictionary[String, Variant] = {}
		stored.assign(p_entry.metadata[&"snapshot"] as Dictionary)
		if not stored.is_empty():
			return stored
	if _pack_session != null:
		return _snapshot(_pack_session)
	return {}


## 从行囊主页会话提取真实值快照。
func _snapshot(p_session: MenuSession) -> Dictionary[String, Variant]:
	var flask_index: int = clampi(int(p_session.get_entry(&"flask").value), 0, FLASK_VALUES.size() - 1)
	var snapshot: Dictionary[String, Variant] = {
		"name": str(p_session.get_entry(&"name").value),
		"torch": bool(p_session.get_entry(&"torch").value),
		"rope": bool(p_session.get_entry(&"rope").value),
		"food": int(p_session.get_entry(&"food").value),
		"flask": "%d L" % FLASK_VALUES[flask_index],
	}
	return snapshot


## 用快照生成适合默认条目视图单行显示的紧凑摘要。
func _summary(p_snapshot: Dictionary[String, Variant]) -> String:
	if p_snapshot.is_empty():
		return "行囊为空"
	return "%s｜火把%s 绳索%s 干粮×%d 水壶%s" % [
		str(p_snapshot.get("name", "行囊")),
		"✓" if bool(p_snapshot.get("torch", false)) else "✗",
		"✓" if bool(p_snapshot.get("rope", false)) else "✗",
		int(p_snapshot.get("food", 0)),
		str(p_snapshot.get("flask", "—")),
	]


## 修改条目显示文本并写回会话值，触发会话变化以刷新视图与右侧快照。
func _set_entry_value(
	p_session: MenuSession,
	p_entry_id: StringName,
	p_value: Variant,
	p_value_text: String,
) -> void:
	var entry: MenuEntryState = p_session.get_entry(p_entry_id)
	if entry == null:
		return
	entry.metadata[&"value_text"] = p_value_text
	p_session.set_entry_value(p_entry_id, p_value)


## 将行囊主页恢复为初始数值与显示文本。
func _reset_pack(p_session: MenuSession) -> void:
	_set_entry_value(p_session, &"name", NAME_VALUES[0], NAME_VALUES[0])
	_set_entry_value(p_session, &"torch", true, "✓ 携带")
	_set_entry_value(p_session, &"rope", false, "— 不带")
	_set_entry_value(p_session, &"food", 2, "2 份")
	_set_entry_value(p_session, &"flask", 1, "2 L")


## 写入最近一次编辑或操作反馈。
func _set_feedback(p_text: String) -> void:
	if _feedback_label != null:
		_feedback_label.text = p_text


## 返回指定页面的中文名称。
func _page_title(p_page_id: StringName) -> String:
	match p_page_id:
		PAGE_PACK:
			return "行囊主页"
		PAGE_CONFIRM:
			return "出发确认"
		PAGE_RESULT:
			return "出发凭证"
	return "未知页面"


## 根据活动栈深度与行囊主页会话刷新层级摘要和右侧真实值。
func _refresh_complete_ui() -> void:
	if _controller == null or _controller.stack == null or _layer_label == null or _rows == null:
		return
	var depth: int = _controller.stack.get_depth()
	var active: MenuSession = _controller.stack.get_active_session()
	var page_id: StringName = &""
	if active != null and active.state != null:
		page_id = active.state.page_id
	_layer_label.text = "第 %d 层 / 共 %d 层 · %s" % [depth, depth, _page_title(page_id)]
	if _pack_session == null or _bag_values_label == null:
		return
	var snapshot: Dictionary[String, Variant] = _snapshot(_pack_session)
	_bag_values_label.text = "行囊名：%s\n携带：火把 %s · 绳索 %s\n数量：干粮 ×%d · 水壶 %s" % [
		str(snapshot.get("name", "行囊")),
		"✓" if bool(snapshot.get("torch", false)) else "✗",
		"✓" if bool(snapshot.get("rope", false)) else "✗",
		int(snapshot.get("food", 0)),
		str(snapshot.get("flask", "—")),
	]


## 子页带结果出栈时，把返回值与取消标志翻译为中文反馈。
func _on_submenu_returned(
	p_child_page_id: StringName,
	_p_child_session: MenuSession,
	_p_parent_session: MenuSession,
	p_return_value: Variant,
	p_cancelled: bool,
) -> void:
	var data: Dictionary[String, Variant] = {}
	if p_return_value is Dictionary:
		data.assign(p_return_value as Dictionary)
	var snapshot: Dictionary[String, Variant] = _entry_snapshot_from_value(data)
	var verdict: String = ""
	if p_cancelled:
		verdict = "取消返回 · 未提交" if data.has("submitted") else "取消返回 · 回到行囊"
	elif bool(data.get("submitted", false)):
		verdict = "确认提交 · 返回行囊"
	else:
		verdict = "返回修改 · 未提交"
	if _return_label != null:
		_return_label.text = "%s\n来源：%s · 火把%s 绳索%s 干粮×%d 水壶%s" % [
			verdict,
			_page_title(p_child_page_id),
			"✓" if bool(snapshot.get("torch", false)) else "✗",
			"✓" if bool(snapshot.get("rope", false)) else "✗",
			int(snapshot.get("food", 0)),
			str(snapshot.get("flask", "—")),
		]
	_set_feedback("已回到行囊主页：返回结果见右侧，行囊数值与编辑状态保留。")


## 从返回结果的载荷字典取快照，载荷缺失时退回当前行囊快照。
func _entry_snapshot_from_value(p_data: Dictionary[String, Variant]) -> Dictionary[String, Variant]:
	if p_data.get("snapshot") is Dictionary:
		var stored: Dictionary[String, Variant] = {}
		stored.assign(p_data["snapshot"] as Dictionary)
		if not stored.is_empty():
			return stored
	if _pack_session != null:
		return _snapshot(_pack_session)
	return {}


## 动作被拒绝时写入中文原因，避免静默无反馈。
func _on_action_rejected(p_entry_id: StringName, p_reason: MenuResult.RejectionReason) -> void:
	_set_feedback("未能处理「%s」：%s" % [str(p_entry_id), _reason_text(p_reason)])


## 把拒绝原因枚举翻译为简短中文说明。
func _reason_text(p_reason: MenuResult.RejectionReason) -> String:
	match p_reason:
		MenuResult.RejectionReason.NO_FOCUS:
			return "当前没有可确认的焦点条目"
		MenuResult.RejectionReason.ACTION_NOT_FOUND:
			return "该条目尚未登记业务动作"
		MenuResult.RejectionReason.ENTRY_DISABLED:
			return "条目已禁用"
		MenuResult.RejectionReason.BUSY:
			return "上一次操作仍在处理中"
		MenuResult.RejectionReason.PAGE_NOT_FOUND:
			return "目标页面未注册"
		MenuResult.RejectionReason.INVALID_ACTION_RESULT:
			return "动作没有返回有效的菜单结果"
	return "拒绝原因：%s" % str(p_reason)


## 鼠标开关按钮切换路由器许可。键盘导航无需等待按钮获得焦点。
func _on_mouse_toggle_pressed() -> void:
	if _router == null:
		return
	_router.mouse_input_enabled = not _router.mouse_input_enabled


## 同步按钮、状态文字和初始反馈。开启后点击条目即可编辑或翻页。
func _on_mouse_input_toggled(p_enabled: bool) -> void:
	if _mouse_toggle != null:
		_mouse_toggle.text = "关闭鼠标输入  M" if p_enabled else "开启鼠标输入  M"
	if _mouse_status_label != null:
		if p_enabled:
			_mouse_status_label.text = "鼠标输入：已允许 · 可悬停与点击条目，键盘仍可用"
			_mouse_status_label.add_theme_color_override("font_color", COLOR_ACCENT)
		else:
			_mouse_status_label.text = "鼠标输入：已拦截（默认）· 悬停、点击不生效；键盘仍可用"
			_mouse_status_label.add_theme_color_override("font_color", COLOR_WARN)
	if not p_enabled and _feedback_label != null and not _feedback_label.text.contains("开启鼠标"):
		_feedback_label.text = "尚未编辑：用 ↑↓ 选择条目并按 Enter。按 M 或右侧按钮开启鼠标后也可直接点击。"
	elif p_enabled and _feedback_label != null and _feedback_label.text.begins_with("尚未编辑"):
		_feedback_label.text = "尚未编辑：可点击左侧条目，或用 ↑↓ 选择后按 Enter。"


## M 键在未被界面控件消费时切换鼠标许可。根层 X 与 Esc 一样回到总入口。
func _unhandled_key_input(p_event: InputEvent) -> void:
	var key: InputEventKey = p_event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.keycode == KEY_M or key.physical_keycode == KEY_M:
		get_viewport().set_input_as_handled()
		_on_mouse_toggle_pressed()
		return
	if _controller == null or _controller.stack == null or _controller.stack.get_depth() > 1:
		return
	if key.keycode == KEY_X or key.physical_keycode == KEY_X:
		get_viewport().set_input_as_handled()
		call_deferred("_return_to_hub")


## 根层取消意图会交给外壳处理，子页取消由栈弹回上一层，这里只同步刷新层级显示。
func _on_intent_processed(
	_p_intent: MenuIntent,
	p_result: MenuResult,
	_p_previous_session: MenuSession,
	_p_previous_entry: MenuEntryState,
) -> void:
	if _layer_label == null or _controller == null or _controller.stack == null:
		return
	if p_result.kind == MenuResult.Kind.CANCEL_REQUESTED or p_result.kind == MenuResult.Kind.PUSH \
			or p_result.kind == MenuResult.Kind.POP or p_result.kind == MenuResult.Kind.REPLACE:
		_refresh_complete_ui()


## 子页仍在上层时让 Esc 进入路由器完成取消/返回，根层 Esc 才交回外壳返回总入口。
func _is_escape_handled() -> bool:
	if _controller == null or _controller.stack == null:
		return true
	return _controller.stack.get_depth() <= 1
