extends MenuShowcaseBase


##
## 输入与鼠标开关演示。
##
## 展示 MenuInputRouter 默认拦截鼠标时的键盘操作，以及显式打开 mouse_input_enabled 后[br]
## 悬停与点击恢复的效果，右侧按钮和 M 键都可切换开关并即时更新状态说明。[br]
## 页面、条目、路由器、展示器与控制器都声明在场景树中，本脚本只绑定并同步显示。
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


## 当前活动会话。
var _session: MenuSession = null

## 本次运行已确认的次数。
var _confirm_count: int = 0


## 菜单控制器。
@onready var _controller: MenuController = $MenuController

## 输入路由器，鼠标开关保存在它的 mouse_input_enabled 属性上。
@onready var _router: MenuInputRouter = $MenuInputRouter

## 名称样式展示器。
@onready var _presenter: MenuPresenter = $MenuPresenter

## 鼠标与键盘输入状态标签。
@onready var _status_label: Label = %StatusLabel

## 当前菜单焦点标签。
@onready var _focus_label: Label = %FocusLabel

## 最近确认结果标签。
@onready var _feedback_label: Label = %FeedbackLabel

## 非菜单区的鼠标开关按钮。
@onready var _mouse_toggle: Button = %MouseToggleButton


func _ready() -> void:
	page_title_label = %PageTitle
	back_button = %BackToHubButton
	back_button.pressed.connect(_return_to_hub)
	_mouse_toggle.pressed.connect(_on_mouse_toggle_pressed)
	_controller.setup()
	_register_bindings()
	_on_mouse_input_toggled(_router.mouse_input_enabled)
	_refresh_focus_label()


## 连接栈、展示器与路由器的反馈信号，并登记业务动作。
func _register_bindings() -> void:
	_session = _controller.stack.get_active_session()
	for entry_id: StringName in [ENTRY_START, ENTRY_CONTINUE, ENTRY_RESET]:
		_controller.context.register_page_action(PAGE_ID, entry_id, _on_page_action)
	_controller.stack.focus_changed.connect(_on_focus_changed)
	_presenter.feedback_requested.connect(_on_feedback_requested)
	_router.mouse_input_toggled.connect(_on_mouse_input_toggled)


## 按钮、M 键以及外部代码都通过切换同一个属性来改变鼠标开关。
func _on_mouse_toggle_pressed() -> void:
	if _router == null:
		return
	_router.mouse_input_enabled = not _router.mouse_input_enabled


## 响应路由器开关变化，更新按钮文字、状态标签与颜色。
func _on_mouse_input_toggled(p_enabled: bool) -> void:
	_mouse_toggle.text = "关闭鼠标输入  M" if p_enabled else "开启鼠标输入  M"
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
	if _session == null or _session.state == null:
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
