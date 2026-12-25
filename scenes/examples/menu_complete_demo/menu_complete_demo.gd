extends MenuShowcaseBase


##
## 综合业务演示：山间驿站的行囊整理。
##
## 页面完全由菜单会话工厂创建：行囊主页编辑真实数值，核对页读取行囊快照，确认后替换为
## 出发凭证页，再逐级返回主页。所有编辑、提交与返回都通过菜单动作与返回结果流转，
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


## 菜单控制器。
var _controller: MenuController = null

## 输入路由器。
var _router: MenuInputRouter = null

## 菜单展示器。
var _presenter: MenuPresenter = null

## 行囊主页的会话，进入子页期间作为父层保留。
var _pack_session: MenuSession = null

## 容纳条目视图的纵向容器。
var _rows: VBoxContainer = null

## 当前层级摘要标签。
var _layer_label: Label = null

## 右侧行囊实时值标签。
var _bag_values_label: Label = null

## 最近一次编辑或操作反馈标签。
var _feedback_label: Label = null

## 最近一次子页返回结果标签。
var _return_label: Label = null

## 切换菜单条目鼠标许可的按钮。
var _mouse_toggle: Button = null

## 说明鼠标许可与键盘可用性的状态标签。
var _mouse_status_label: Label = null


## 构建行囊编辑面板、状态面板，并注册三个页面工厂。
func _build_page() -> void:
	var content: VBoxContainer = _add_shell(
		"06 / 06 · 综合业务 · COMPLETE FLOW",
		"山间驿站 · 行囊整理",
		"整理真实行囊数值，再走完 行囊 → 核对确认 → 出发凭证 → 返回行囊 的多层流程；默认键盘操作，按 M 或右侧按钮开启鼠标后可点击。",
	)
	var row: HBoxContainer = make_hbox(16)
	row.name = "CompleteContentRow"
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(row)
	var left: PanelContainer = make_panel(COLOR_SURFACE, COLOR_BORDER, 16, 16)
	left.name = "CompleteMenuPanel"
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.25
	row.add_child(left)
	var left_box: VBoxContainer = make_vbox(8)
	left.add_child(left_box)
	var header_row: HBoxContainer = make_hbox(8)
	left_box.add_child(header_row)
	var list_title: Label = make_label("行囊编辑", 18, COLOR_MUTED)
	list_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_row.add_child(list_title)
	_layer_label = make_label("第 1 层 / 共 1 层 · 行囊主页", 17, COLOR_ACCENT)
	_layer_label.name = "LayerLabel"
	header_row.add_child(_layer_label)
	left_box.add_child(make_label("↑ ↓ 选择 · Enter / Z 确认或翻页 · Esc / X 返回", 16, COLOR_ACCENT))
	var scroll: ScrollContainer = make_scroll()
	scroll.name = "CompleteScroll"
	left_box.add_child(scroll)
	_rows = VBoxContainer.new()
	_rows.name = "CompleteRowsHost"
	_rows.add_theme_constant_override("separation", 5)
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_rows)
	_presenter = MenuPresenter.new()
	_presenter.name = "MenuPresenter"
	_presenter.view_container = _rows
	_presenter.skin = _make_rows_skin()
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
	_controller = MenuController.new()
	_controller.name = "MenuController"
	_controller.presenter = _presenter
	_controller.router = _router
	_controller.auto_setup = false
	_controller.initial_page_id = &""
	add_child(_controller)
	_build_status_panel(row)
	_controller.setup()
	_register_pages_and_actions()
	_controller.stack.push_page(PAGE_PACK)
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


## 构建右侧的真实行囊快照、最近反馈、返回结果与操作提示面板。
func _build_status_panel(p_row: HBoxContainer) -> void:
	var right: PanelContainer = make_panel(COLOR_SURFACE, COLOR_BORDER, 18, 16)
	right.name = "CompleteStatusPanel"
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_stretch_ratio = 0.9
	p_row.add_child(right)
	var box: VBoxContainer = make_vbox(7)
	right.add_child(box)
	box.add_child(make_label("本次行囊 · 真实快照", 15, COLOR_MUTED))
	_bag_values_label = make_label("", 18, COLOR_TEXT, true)
	_bag_values_label.name = "BagValuesLabel"
	box.add_child(_bag_values_label)
	box.add_child(make_label("最近编辑 / 操作反馈", 15, COLOR_MUTED))
	_feedback_label = make_label(
		"尚未编辑：用 ↑↓ 选择条目并按 Enter。按 M 或右侧按钮开启鼠标后也可直接点击。",
		17,
		COLOR_ACCENT,
		true,
	)
	_feedback_label.name = "CompleteFeedbackLabel"
	box.add_child(_feedback_label)
	box.add_child(make_label("最近一次返回结果", 15, COLOR_MUTED))
	_return_label = make_label("尚无返回 · 可在确认页返回修改、取消，或提交后回到行囊。", 17, COLOR_WARN, true)
	_return_label.name = "ReturnResultLabel"
	box.add_child(_return_label)
	_mouse_toggle = make_button("开启鼠标输入  M", true)
	_mouse_toggle.name = "MouseToggleButton"
	_mouse_toggle.tooltip_text = "切换后可用鼠标悬停/点击菜单条目；键盘操作不受影响。"
	_mouse_toggle.custom_minimum_size = Vector2(0.0, 42.0)
	_mouse_toggle.pressed.connect(_on_mouse_toggle_pressed)
	box.add_child(_mouse_toggle)
	_mouse_status_label = make_label("", 15, COLOR_MUTED, true)
	_mouse_status_label.name = "MouseStatusLabel"
	box.add_child(_mouse_status_label)
	box.add_child(make_label(
		"键盘：↑↓ 选择 · Enter / Z 确认或翻页 · Esc / X 取消/返回。默认鼠标被拦截。"
		+ "按 M 或右侧按钮开启后才可悬停与点击。数值条目按 Enter 循环切换，"
		+ "toggle 条目按 Enter 翻转。确认出发会把确认页替换为凭证页，再返回第一层。",
		15,
		COLOR_MUTED,
		true,
	))


## 注册三个页面工厂与全部可聚焦条目的业务动作。
func _register_pages_and_actions() -> void:
	_controller.context.register_page(PAGE_PACK, _create_pack_session)
	_controller.context.register_page(PAGE_CONFIRM, _create_confirm_session)
	_controller.context.register_page(PAGE_RESULT, _create_result_session)
	for entry_id: StringName in PACK_ACTION_IDS:
		_controller.context.register_page_action(PAGE_PACK, entry_id, _on_pack_action)
	for entry_id: StringName in CONFIRM_ACTION_IDS:
		_controller.context.register_page_action(PAGE_CONFIRM, entry_id, _on_confirm_action)
	for entry_id: StringName in RESULT_ACTION_IDS:
		_controller.context.register_page_action(PAGE_RESULT, entry_id, _on_result_action)


## 创建一个带标签与显示文本的条目状态。
func _make_entry_state(
	p_id: StringName,
	p_kind: StringName,
	p_label: String,
	p_value_text: String,
	p_value: Variant = null,
	p_can_focus: bool = true,
) -> MenuEntryState:
	var entry: MenuEntryState = MenuEntryState.new(p_id, p_kind, p_value)
	entry.metadata[&"label"] = p_label
	entry.metadata[&"value_text"] = p_value_text
	entry.can_focus = p_can_focus
	return entry


## 页面工厂：创建行囊主页的初始会话。
func _create_pack_session(_p_context: MenuContext, _p_payload: Variant) -> MenuSession:
	var entries: Array[MenuEntryState] = []
	entries.append(_make_entry_state(&"name", &"text", "行囊名", NAME_VALUES[0], NAME_VALUES[0]))
	entries.append(_make_entry_state(&"torch", &"toggle", "携带火把", "✓ 携带", true))
	entries.append(_make_entry_state(&"rope", &"toggle", "携带绳索", "— 不带", false))
	entries.append(_make_entry_state(&"food", &"number", "干粮份数", "2 份", 2))
	entries.append(_make_entry_state(&"flask", &"choice", "水壶容量", "2 L", 1))
	entries.append(_make_entry_state(&"review", &"button", "核对行囊并出发…", "进入确认页"))
	entries.append(_make_entry_state(&"reset", &"button", "恢复默认行囊", "重置本轮"))
	return MenuSession.new(MenuState.new(PAGE_PACK, entries))


## 页面工厂：用提交时的摘要与快照创建出发确认页。
func _create_confirm_session(_p_context: MenuContext, p_payload: Variant) -> MenuSession:
	var summary: String = "尚未生成行囊摘要"
	var snapshot: Dictionary = {}
	if p_payload is Dictionary:
		var payload: Dictionary = p_payload
		summary = str(payload.get("summary", summary))
		if payload.get("snapshot") is Dictionary:
			snapshot = payload.get("snapshot") as Dictionary
	var entries: Array[MenuEntryState] = []
	entries.append(_make_entry_state(&"confirm_summary", &"text", "待出发行囊", summary, null, false))
	entries.append(_make_entry_state(&"confirm_go", &"button", "确认出发", "提交并查看出发凭证"))
	entries.append(_make_entry_state(&"back_edit", &"button", "返回修改", "保留当前行囊"))
	entries.append(_make_entry_state(&"cancel_trip", &"button", "取消本次整理", "放弃提交"))
	for entry: MenuEntryState in entries:
		entry.metadata[&"snapshot"] = snapshot
		entry.metadata[&"summary"] = summary
	return MenuSession.new(MenuState.new(PAGE_CONFIRM, entries))


## 页面工厂：创建带提交摘要与快照的出发凭证页。
func _create_result_session(_p_context: MenuContext, p_payload: Variant) -> MenuSession:
	var summary: String = "已提交的行囊"
	var snapshot: Dictionary = {}
	if p_payload is Dictionary:
		var payload: Dictionary = p_payload
		summary = str(payload.get("summary", summary))
		if payload.get("snapshot") is Dictionary:
			snapshot = payload.get("snapshot") as Dictionary
	var entries: Array[MenuEntryState] = []
	entries.append(_make_entry_state(&"ticket_summary", &"text", "出发凭证", summary, null, false))
	entries.append(_make_entry_state(&"ticket_continue", &"button", "带着行囊继续旅程", "返回行囊页"))
	for entry: MenuEntryState in entries:
		entry.metadata[&"snapshot"] = snapshot
		entry.metadata[&"summary"] = summary
	return MenuSession.new(MenuState.new(PAGE_RESULT, entries))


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
			var live_snapshot: Dictionary = _snapshot(session)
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
	var snapshot: Dictionary = _entry_snapshot(p_entry)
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
		var snapshot: Dictionary = _entry_snapshot(p_entry)
		var summary: String = str(p_entry.metadata.get(&"summary", "已提交的行囊"))
		_set_feedback("已带着出发凭证返回行囊主页：刚才提交的数值仍然保留。")
		return MenuResult.pop({
			"submitted": true, "source": "result", "snapshot": snapshot, "summary": summary,
		})
	return MenuResult.none()


## 从条目元数据读取行囊快照，缺失时退回当前行囊快照。
func _entry_snapshot(p_entry: MenuEntryState) -> Dictionary:
	if p_entry.metadata.get(&"snapshot") is Dictionary:
		var stored: Dictionary = p_entry.metadata[&"snapshot"]
		if not stored.is_empty():
			return stored
	if _pack_session != null:
		return _snapshot(_pack_session)
	return {}


## 从行囊主页会话提取真实值快照。
func _snapshot(p_session: MenuSession) -> Dictionary:
	var flask_index: int = clampi(int(p_session.get_entry(&"flask").value), 0, FLASK_VALUES.size() - 1)
	return {
		"name": str(p_session.get_entry(&"name").value),
		"torch": bool(p_session.get_entry(&"torch").value),
		"rope": bool(p_session.get_entry(&"rope").value),
		"food": int(p_session.get_entry(&"food").value),
		"flask": "%d L" % FLASK_VALUES[flask_index],
	}


## 用快照生成适合默认条目视图单行显示的紧凑摘要。
func _summary(p_snapshot: Dictionary) -> String:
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
	var snapshot: Dictionary = _snapshot(_pack_session)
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
	var data: Dictionary = {}
	if p_return_value is Dictionary:
		data = p_return_value as Dictionary
	var snapshot: Dictionary = _entry_snapshot_from_value(data)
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
func _entry_snapshot_from_value(p_data: Dictionary) -> Dictionary:
	if p_data.get("snapshot") is Dictionary:
		var stored: Dictionary = p_data["snapshot"]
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


## 创建行囊条目列表使用的深色皮肤，支持行囊主页、确认页与凭证页的全部条目。
func _make_rows_skin() -> MenuSkin:
	var style: MenuEntryStyle = MenuEntryStyle.new()
	style.minimum_size = Vector2(0.0, 42.0)
	style.padding_left = 12
	style.padding_right = 12
	style.padding_top = 2
	style.padding_bottom = 2
	style.content_separation = 6
	style.show_panel = true
	style.show_value = true
	style.name_font_size = 19
	style.value_font_size = 16
	style.marker_font_size = 19
	style.marker_min_width = 20.0
	style.name_color = COLOR_TEXT
	style.name_focused_color = Color.WHITE
	style.value_color = COLOR_MUTED
	style.value_focused_color = COLOR_ACCENT
	style.marker_color = COLOR_ACCENT
	style.value_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	style.normal_panel = _make_box(COLOR_SURFACE_ALT, 9, COLOR_BORDER, 1, 0, 0)
	style.focused_panel = _make_box(COLOR_ACCENT_DEEP, 9, COLOR_ACCENT, 2, 0, 0)
	style.disabled_panel = _make_box(COLOR_SURFACE, 9, COLOR_BORDER, 1, 0, 0)
	var skin: MenuSkin = MenuSkin.new()
	skin.default_style = style
	return skin
