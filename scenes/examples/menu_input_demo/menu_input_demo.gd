extends MenuShowcaseBase


##
## 输入与鼠标开关演示。
##
## 展示 MenuInputRouter 默认拦截鼠标时的键盘操作，以及显式打开 mouse_input_enabled 后[br]
## 悬停与点击恢复的效果，右侧按钮和 M 键都可切换开关并即时更新状态说明。
##


## 本演示的页面标识。
const PAGE_ID: StringName = &"input_demo"

## 开始新旅程条目标识。
const ENTRY_START: StringName = &"start"

## 继续旅程条目标识。
const ENTRY_CONTINUE: StringName = &"continue"

## 停用的试炼条目标识。
const ENTRY_CHALLENGE: StringName = &"challenge"

## 重置记录条目标识。
const ENTRY_RESET: StringName = &"reset"


## 菜单控制器。
var _controller: MenuController = null

## 输入路由器，鼠标开关保存在它的 mouse_input_enabled 属性上。
var _router: MenuInputRouter = null

## 名称样式展示器。
var _presenter: MenuPresenter = null

## 当前活动会话。
var _session: MenuSession = null

## 鼠标与键盘输入状态标签。
var _status_label: Label = null

## 当前菜单焦点标签。
var _focus_label: Label = null

## 最近确认结果标签。
var _feedback_label: Label = null

## 非菜单区的鼠标开关按钮。
var _mouse_toggle: Button = null

## 本次运行已确认的次数。
var _confirm_count: int = 0


## 构建左右分栏、菜单会话、路由器与状态面板。
func _build_page() -> void:
	var content: VBoxContainer = _add_shell(
		"01 / 06 · 覆盖输入 · INPUT & POINTER",
		"输入与鼠标开关",
		"默认拦截鼠标；显式开启后，悬停与点击才参与菜单，键盘始终可用。",
	)
	var row: HBoxContainer = make_hbox(16)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(row)
	var left: PanelContainer = make_panel(COLOR_SURFACE, COLOR_BORDER, 16, 16)
	left.name = "InputMenuPanel"
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.2
	row.add_child(left)
	var left_box: VBoxContainer = make_vbox(10)
	left.add_child(left_box)
	left_box.add_child(make_label("演示菜单 · 4 个条目", 16, COLOR_MUTED))
	left_box.add_child(make_label("↑ ↓ 移动焦点 · Enter / 空格确认", 17, COLOR_ACCENT))
	var rows: VBoxContainer = make_vbox(8)
	rows.name = "MenuRowsHost"
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_box.add_child(rows)
	_presenter = MenuPresenter.new()
	_presenter.name = "MenuPresenter"
	_presenter.view_container = rows
	add_child(_presenter)
	var page: MenuPage = MenuPage.new()
	page.name = "InputPage"
	page.page_id = PAGE_ID
	page.initial_focus_id = ENTRY_START
	page.navigation_policy = LinearNavigationPolicy.new()
	_add_entry(page, ENTRY_START, "开始新旅程", "记录一次确认", 0, true)
	_add_entry(page, ENTRY_CONTINUE, "继续上次旅程", "第三章 · 存档 2", 1, true)
	_add_entry(page, ENTRY_CHALLENGE, "试炼模式（已停用）", "确认会被拒绝", 2, false)
	_add_entry(page, ENTRY_RESET, "重置本次记录", "清空确认次数", 3, true)
	_controller = MenuController.new()
	_controller.add_child(page)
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
	_controller.name = "MenuController"
	_controller.presenter = _presenter
	_controller.router = _router
	_controller.auto_setup = false
	_controller.initial_page_id = PAGE_ID
	add_child(_controller)
	_controller.setup()
	_register_bindings()
	_build_status_panel(row)
	_on_mouse_input_toggled(_router.mouse_input_enabled)
	_refresh_focus_label()


## 向页面添加一个普通按钮条目。
func _add_entry(
	p_page: MenuPage,
	p_id: StringName,
	p_label: String,
	p_value: String,
	p_index: int,
	p_enabled: bool,
) -> void:
	var entry: MenuEntry = MenuEntry.new()
	entry.name = "Entry%d" % p_index
	entry.entry_id = p_id
	entry.label = p_label
	entry.value_text = p_value
	entry.is_enabled = p_enabled
	p_page.add_child(entry)


## 连接栈、展示器与路由器的反馈信号，并登记业务动作。
func _register_bindings() -> void:
	_session = _controller.stack.get_active_session()
	for entry_id: StringName in [ENTRY_START, ENTRY_CONTINUE, ENTRY_RESET]:
		_controller.context.register_page_action(PAGE_ID, entry_id, _on_page_action)
	_controller.stack.focus_changed.connect(_on_focus_changed)
	_presenter.feedback_requested.connect(_on_feedback_requested)
	_router.mouse_input_toggled.connect(_on_mouse_input_toggled)


## 构建右侧状态说明、鼠标开关和操作提示。
func _build_status_panel(p_row: HBoxContainer) -> void:
	var right: PanelContainer = make_panel(COLOR_SURFACE, COLOR_BORDER, 18, 16)
	right.name = "InputStatusPanel"
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_stretch_ratio = 0.95
	p_row.add_child(right)
	var box: VBoxContainer = make_vbox(9)
	right.add_child(box)
	box.add_child(make_label("实时状态", 16, COLOR_MUTED))
	_status_label = make_label("", 22, COLOR_ACCENT, true)
	_status_label.name = "StatusLabel"
	box.add_child(_status_label)
	var divider: ColorRect = ColorRect.new()
	divider.color = COLOR_BORDER
	divider.custom_minimum_size = Vector2(0.0, 1.0)
	box.add_child(divider)
	_focus_label = make_label("当前焦点：—", 18, COLOR_TEXT, true)
	_focus_label.name = "FocusLabel"
	box.add_child(_focus_label)
	_feedback_label = make_label("最近确认：尚无", 18, COLOR_WARN, true)
	_feedback_label.name = "FeedbackLabel"
	box.add_child(_feedback_label)
	_mouse_toggle = make_button("开启鼠标输入  M", true)
	_mouse_toggle.name = "MouseToggleButton"
	_mouse_toggle.custom_minimum_size = Vector2(0.0, 46.0)
	_mouse_toggle.pressed.connect(_on_mouse_toggle_pressed)
	box.add_child(_mouse_toggle)
	var hint: Label = make_label(
		"关闭时：悬停不改变焦点，左键不触发确认，键盘不受影响。\n"
		+ "开启后：悬停移动高亮，左键点击行即可确认。\n"
		+ "按钮可直接点击；键盘焦点移到它时按 Enter 也可切换。",
		15,
		COLOR_MUTED,
		true,
	)
	hint.name = "InputHint"
	box.add_child(hint)


## 按钮、M 键以及外部代码都通过切换同一个属性来改变鼠标开关。
func _on_mouse_toggle_pressed() -> void:
	if _router == null:
		return
	_router.mouse_input_enabled = not _router.mouse_input_enabled


## 响应路由器开关变化，更新按钮文字、状态标签与颜色。
func _on_mouse_input_toggled(p_enabled: bool) -> void:
	if _mouse_toggle != null:
		_mouse_toggle.text = "关闭鼠标输入  M" if p_enabled else "开启鼠标输入  M"
	if _status_label != null:
		if p_enabled:
			_status_label.text = "鼠标输入：已允许 · 悬停与点击已恢复\n键盘输入：始终可用"
			_status_label.add_theme_color_override("font_color", COLOR_ACCENT)
		else:
			_status_label.text = "鼠标输入：已拦截（默认）\n键盘输入：始终可用"
			_status_label.add_theme_color_override("font_color", COLOR_WARN)


## M 键随时切换鼠标开关，不占用菜单的方向键和确认键。
func _unhandled_key_input(p_event: InputEvent) -> void:
	var key: InputEventKey = p_event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.keycode == KEY_M:
		get_viewport().set_input_as_handled()
		_on_mouse_toggle_pressed()


## 返回条目的显示标题，条目不存在时退回到标识文本。
func _entry_title(p_entry_id: StringName) -> String:
	if _session == null:
		return str(p_entry_id)
	var entry: MenuEntryState = _session.get_entry(p_entry_id)
	if entry == null:
		return str(p_entry_id)
	return str(entry.metadata.get(&"label", str(p_entry_id)))


## 根据当前会话焦点刷新焦点标签，避免依赖缓存的状态。
func _refresh_focus_label() -> void:
	if _session == null or _session.state == null or _focus_label == null:
		return
	var focus_id: StringName = _session.state.focus_id
	if focus_id.is_empty():
		_focus_label.text = "当前焦点：无"
		return
	_focus_label.text = "当前焦点：%s" % _entry_title(focus_id)


## 菜单焦点变化后同步右侧焦点标签。
func _on_focus_changed(_p_previous_id: StringName, _p_current_id: StringName) -> void:
	_refresh_focus_label()


## 处理菜单确认动作，返回已提交结果并更新最近确认反馈。
func _on_page_action(
	_p_context: MenuContext,
	p_entry: MenuEntryState,
) -> MenuResult:
	match p_entry.id:
		ENTRY_START:
			_confirm_count += 1
			_feedback_label.text = "最近确认：开始新旅程 · 第 %d 次" % _confirm_count
			return MenuResult.submitted(p_entry.id)
		ENTRY_CONTINUE:
			_confirm_count += 1
			_feedback_label.text = "最近确认：载入「第三章 · 存档 2」"
			return MenuResult.submitted(p_entry.id)
		ENTRY_RESET:
			_confirm_count = 0
			_feedback_label.text = "最近确认：确认次数已清零"
			return MenuResult.submitted(p_entry.id)
	return MenuResult.rejected(p_entry.id, MenuResult.RejectionReason.ACTION_NOT_FOUND)


## 显示停用条目的拒绝反馈，展示器的通用被拒提示也在这里统一转成中文。
func _on_feedback_requested(p_entry_id: StringName, p_reason: MenuResult.RejectionReason) -> void:
	if p_reason == MenuResult.RejectionReason.ENTRY_DISABLED:
		_feedback_label.text = "最近确认：试炼模式被拒绝 · 条目已停用"
	elif p_reason == MenuResult.RejectionReason.ACTION_NOT_FOUND:
		_feedback_label.text = "最近确认：%s 尚未登记业务动作" % _entry_title(p_entry_id)
	else:
		_feedback_label.text = "最近确认：%s 的操作被拒绝" % _entry_title(p_entry_id)
