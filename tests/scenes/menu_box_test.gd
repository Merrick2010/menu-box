extends Control


##
## MenuBox 集成测试场景的演示控制器。
##
## 场景只使用插件提供的通用节点，登记演示动作并展示当前页、焦点、最近意图与拒绝原因。[br]
## 键盘操作：方向键移动，Z 或 Enter 确认，X 或 Escape 返回。[br]
## 鼠标可悬停聚焦并点击激活。[br]
## 该脚本属于测试夹具，不包含原项目的业务页面或专用视图。
##


## 根菜单页面标识。
const PAGE_ROOT: StringName = &"root"

## 设置页面的标识。
const PAGE_SETTINGS: StringName = &"settings"

## 帮助页面的标识。
const PAGE_HELP: StringName = &"help"

## 综合测试页面的标识。
const PAGE_PLAYGROUND: StringName = &"playground"


## 场景诊断使用的控制器引用。
var _controller: MenuController = null

## 是否已经完成演示动作与信号登记。
var _is_scene_initialized: bool = false

## 最近一次业务动作或反馈的人类可读消息。
var _last_feedback: String = "Ready. Press Z to open settings."

## 最近一次输入意图的可读名称。
var _last_intent: String = "none"

## 最近一次拒绝反馈的可读文本。
var _last_rejection: String = "none"

## 已观察到的意图数量。
var _intent_count: int = 0


## 页眉右侧的栈状态标签。
@onready var _stack_label: Label = %StackLabel

## 条目列表上方的焦点标签。
@onready var _focus_label: Label = %FocusLabel

## 展示动作反馈与最近拒绝原因的状态标签。
@onready var _feedback_label: Label = %FeedbackLabel


func _ready() -> void:
	_controller = get_node("MenuController") as MenuController
	if _controller == null or _controller.context == null:
		push_error("MenuBox 测试场景缺少 MenuController。")
		return
	_register_actions(_controller.context)
	_controller.context.set_service(&"test_scene", self)
	_controller.stack.changed.connect(_on_stack_changed)
	_controller.stack.focus_changed.connect(_on_stack_focus_changed)
	_controller.stack.action_rejected.connect(_on_stack_action_rejected)
	_controller.router.intent_generated.connect(_on_intent_generated)
	_controller.presenter.feedback_requested.connect(_on_presenter_feedback_requested)
	_is_scene_initialized = true
	_refresh_diagnostics()


## 返回最近一次动作或拒绝反馈的文本。
func get_feedback_text() -> String:
	return _last_feedback


## 返回最近一次输入意图的可读名称。
func get_last_intent_text() -> String:
	return _last_intent


## 返回最近一次拒绝原因的可读文本。
func get_rejection_text() -> String:
	return _last_rejection


## 返回场景是否已完成动作登记与信号绑定。
func is_scene_initialized() -> bool:
	return _is_scene_initialized


## 在菜单上下文中登记全部演示动作。
func _register_actions(p_context: MenuContext) -> void:
	p_context.register_page_action(PAGE_ROOT, &"open_settings", Callable(self, &"_on_open_settings"))
	p_context.register_page_action(PAGE_ROOT, &"open_help", Callable(self, &"_on_open_help"))
	p_context.register_page_action(PAGE_ROOT, &"report_denied", Callable(self, &"_on_report_denied"))
	p_context.register_page_action(PAGE_SETTINGS, &"volume", Callable(self, &"_on_settings_volume"))
	p_context.register_page_action(PAGE_SETTINGS, &"music", Callable(self, &"_on_settings_toggle"))
	p_context.register_page_action(PAGE_SETTINGS, &"sfx", Callable(self, &"_on_settings_toggle"))
	p_context.register_page_action(PAGE_SETTINGS, &"back", Callable(self, &"_on_page_back"))
	p_context.register_page_action(
		PAGE_HELP,
		&"open_playground",
		Callable(self, &"_on_open_playground"),
	)
	p_context.register_page_action(PAGE_HELP, &"tips", Callable(self, &"_on_help_tips"))
	p_context.register_page_action(
		PAGE_PLAYGROUND,
		&"cell_a",
		Callable(self, &"_on_playground_counter"),
	)
	p_context.register_page_action(
		PAGE_PLAYGROUND,
		&"cell_b",
		Callable(self, &"_on_playground_counter"),
	)
	p_context.register_page_action(
		PAGE_PLAYGROUND,
		&"cell_c",
		Callable(self, &"_on_playground_toggle"),
	)
	p_context.register_page_action(
		PAGE_PLAYGROUND,
		&"cell_d",
		Callable(self, &"_on_playground_choice"),
	)
	p_context.register_page_action(PAGE_PLAYGROUND, &"back", Callable(self, &"_on_page_back"))
	p_context.register_action(&"back", Callable(self, &"_on_global_back"))


## 设置消息并刷新场景诊断。
func _set_feedback(p_message: String) -> void:
	_last_feedback = p_message
	_refresh_diagnostics()


## 从当前活动会话读取状态并更新诊断标签。
func _refresh_diagnostics() -> void:
	if _stack_label == null or _focus_label == null or _feedback_label == null:
		return
	if _controller == null or _controller.stack == null:
		_stack_label.text = "STACK 0"
		_focus_label.text = "FOCUS —"
		_feedback_label.text = _last_feedback
		return
	var stack: MenuStack = _controller.stack
	var session: MenuSession = stack.get_active_session()
	var page_id: StringName = &""
	var focus_id: StringName = &""
	if session != null and session.state != null:
		page_id = session.state.page_id
		focus_id = session.state.focus_id
	_stack_label.text = "STACK %d / %s" % [stack.get_depth(), String(page_id)]
	_focus_label.text = "FOCUS  %s" % (String(focus_id) if not focus_id.is_empty() else "—")
	var rejection_line: String = "LAST REJECT  %s" % _last_rejection
	_feedback_label.text = "%s\n%s  ·  %d intent(s)" % [_last_feedback, rejection_line, _intent_count]


## 确认根菜单的设置入口，请求压入设置页。
func _on_open_settings(
	_p_context: MenuContext,
	_p_entry: MenuEntryState,
) -> MenuResult:
	_set_feedback("Action: open_settings · PUSH settings")
	return MenuResult.push(PAGE_SETTINGS)


## 确认根菜单的帮助入口，请求压入帮助页。
func _on_open_help(
	_p_context: MenuContext,
	_p_entry: MenuEntryState,
) -> MenuResult:
	_set_feedback("Action: open_help · PUSH help")
	return MenuResult.push(PAGE_HELP)


## 返回主动构造的业务拒绝，验证展示器的反馈链路。
func _on_report_denied(
	_p_context: MenuContext,
	p_entry: MenuEntryState,
) -> MenuResult:
	_last_feedback = "Action: report_denied · returning REJECTED"
	_refresh_diagnostics()
	return MenuResult.rejected(p_entry.id, MenuResult.RejectionReason.ENTRY_DISABLED)


## 调整测试音量值并刷新条目文本，验证视图复用和状态同步。
func _on_settings_volume(
	_p_context: MenuContext,
	p_entry: MenuEntryState,
) -> MenuResult:
	var session: MenuSession = _controller.stack.get_active_session()
	var next_value: int = int(p_entry.value) + 10
	if next_value > 100:
		next_value = 0
	p_entry.metadata[&"value_text"] = "%d%%" % next_value
	session.set_entry_value(p_entry.id, next_value)
	_set_feedback("Action: volume · %d%% (same session and view)" % next_value)
	return MenuResult.none()


## 切换测试开关值并刷新条目文本。
func _on_settings_toggle(
	_p_context: MenuContext,
	p_entry: MenuEntryState,
) -> MenuResult:
	var session: MenuSession = _controller.stack.get_active_session()
	var is_next_value: bool = not bool(p_entry.value)
	var next_text: String = "ON" if is_next_value else "OFF"
	p_entry.metadata[&"value_text"] = next_text
	session.set_entry_value(p_entry.id, is_next_value)
	_set_feedback("Action: %s · %s" % [String(p_entry.id), next_text])
	return MenuResult.none()


## 帮助页入口：用综合测试页面替换当前帮助页，保留底层根页。
func _on_open_playground(
	_p_context: MenuContext,
	_p_entry: MenuEntryState,
) -> MenuResult:
	_set_feedback("Action: open_playground · REPLACE help")
	return MenuResult.replace(PAGE_PLAYGROUND)


## 切换帮助页提示条目的值，验证横向线性导航和单页内状态更新。
func _on_help_tips(
	_p_context: MenuContext,
	p_entry: MenuEntryState,
) -> MenuResult:
	var session: MenuSession = _controller.stack.get_active_session()
	var is_next_value: bool = not bool(p_entry.value)
	var next_text: String = "Checked" if is_next_value else "Press Z to toggle"
	p_entry.metadata[&"value_text"] = next_text
	session.set_entry_value(p_entry.id, is_next_value)
	_set_feedback("Action: tips · %s" % next_text)
	return MenuResult.none()


## 递增网格按钮的计数值。
func _on_playground_counter(
	_p_context: MenuContext,
	p_entry: MenuEntryState,
) -> MenuResult:
	var session: MenuSession = _controller.stack.get_active_session()
	var next_value: int = int(p_entry.value) + 1
	p_entry.metadata[&"value_text"] = "Count %d" % next_value
	session.set_entry_value(p_entry.id, next_value)
	_set_feedback("Action: %s · Count %d" % [String(p_entry.id), next_value])
	return MenuResult.none()


## 切换网格中的测试开关。
func _on_playground_toggle(
	_p_context: MenuContext,
	p_entry: MenuEntryState,
) -> MenuResult:
	var session: MenuSession = _controller.stack.get_active_session()
	var is_next_value: bool = not bool(p_entry.value)
	var next_text: String = "ON" if is_next_value else "OFF"
	p_entry.metadata[&"value_text"] = next_text
	session.set_entry_value(p_entry.id, is_next_value)
	_set_feedback("Action: cell_c · %s" % next_text)
	return MenuResult.none()


## 在三种测试选项之间循环。
func _on_playground_choice(
	_p_context: MenuContext,
	p_entry: MenuEntryState,
) -> MenuResult:
	var session: MenuSession = _controller.stack.get_active_session()
	var next_value: int = (int(p_entry.value) + 1) % 3
	var next_text: String = "Choice A"
	if next_value == 1:
		next_text = "Choice B"
	elif next_value == 2:
		next_text = "Choice C"
	p_entry.metadata[&"value_text"] = next_text
	session.set_entry_value(p_entry.id, next_value)
	_set_feedback("Action: cell_d · %s" % next_text)
	return MenuResult.none()


## 页面内动作重绑定的返回处理器。
func _on_page_back(
	_p_context: MenuContext,
	_p_entry: MenuEntryState,
) -> MenuResult:
	_set_feedback("Action: page-scoped back · POP")
	return MenuResult.pop()


## 未登记页面动作的页面回退到全局返回动作。
func _on_global_back(
	_p_context: MenuContext,
	_p_entry: MenuEntryState,
) -> MenuResult:
	_set_feedback("Action: global back fallback · POP")
	return MenuResult.pop()


## 把拒绝枚举转换为界面可读名称。
func _format_reason_text(p_reason: MenuResult.RejectionReason) -> String:
	match p_reason:
		MenuResult.RejectionReason.NO_FOCUS:
			return "NO_FOCUS"
		MenuResult.RejectionReason.ENTRY_NOT_FOUND:
			return "ENTRY_NOT_FOUND"
		MenuResult.RejectionReason.ENTRY_HIDDEN:
			return "ENTRY_HIDDEN"
		MenuResult.RejectionReason.ENTRY_NOT_FOCUSABLE:
			return "ENTRY_NOT_FOCUSABLE"
		MenuResult.RejectionReason.ENTRY_DISABLED:
			return "ENTRY_DISABLED"
		MenuResult.RejectionReason.INVALID_DIRECTION:
			return "INVALID_DIRECTION"
		MenuResult.RejectionReason.PAGE_NOT_FOUND:
			return "PAGE_NOT_FOUND"
		MenuResult.RejectionReason.BUSY:
			return "BUSY"
		MenuResult.RejectionReason.ACTION_NOT_FOUND:
			return "ACTION_NOT_FOUND"
		MenuResult.RejectionReason.INVALID_ACTION_RESULT:
			return "INVALID_ACTION_RESULT"
	return "NONE"


## 把意图种类转换为界面可读名称。
func _format_intent_text(p_intent: MenuIntent) -> String:
	match p_intent.kind:
		MenuIntent.Kind.FOCUS:
			return "FOCUS(%s)" % String(p_intent.entry_id)
		MenuIntent.Kind.MOVE:
			return "MOVE(%s,%s)" % [str(p_intent.direction.x), str(p_intent.direction.y)]
		MenuIntent.Kind.CONFIRM:
			return "CONFIRM"
		MenuIntent.Kind.CANCEL:
			return "CANCEL"
		MenuIntent.Kind.ACTIVATE:
			return "ACTIVATE(%s)" % String(p_intent.entry_id)
	return "NONE"


## 任一会话状态变化后刷新诊断。
func _on_stack_changed() -> void:
	_refresh_diagnostics()


## 焦点变化后刷新诊断。
func _on_stack_focus_changed(
	_p_previous_id: StringName,
	_p_current_id: StringName,
) -> void:
	_refresh_diagnostics()


## 记录被会话、栈或动作拒绝的原因。
func _on_stack_action_rejected(
	p_entry_id: StringName,
	p_reason: MenuResult.RejectionReason,
) -> void:
	var reason_text: String = _format_reason_text(p_reason)
	_last_rejection = "%s · %s" % [String(p_entry_id), reason_text]
	_last_feedback = "Rejected %s — %s" % [String(p_entry_id), reason_text]
	_refresh_diagnostics()


## 记录展示器反馈，包含鼠标激活禁用条目触发的提示。
func _on_presenter_feedback_requested(
	p_entry_id: StringName,
	p_reason: MenuResult.RejectionReason,
) -> void:
	var reason_text: String = _format_reason_text(p_reason)
	_last_rejection = "%s · %s" % [String(p_entry_id), reason_text]
	_last_feedback = "Presenter feedback: %s — %s" % [String(p_entry_id), reason_text]
	_refresh_diagnostics()


## 记录路由器生成的意图并刷新诊断。
func _on_intent_generated(p_intent: MenuIntent) -> void:
	_intent_count += 1
	_last_intent = _format_intent_text(p_intent)
	_refresh_diagnostics()
