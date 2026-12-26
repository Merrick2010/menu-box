extends Control


##
## 场景式子菜单的交互演示与综合测试入口。
##
## 根页保留原有声明式菜单。设置、档案和高级选项通过 [MenuSceneHost] 加载独立场景，
## 并继续共用同一个 [MenuStack] 与 [MenuContext]。
##


## 根页标识。
const PAGE_ROOT: StringName = &"root"

## 设置子菜单标识。
const PAGE_SETTINGS: StringName = &"settings"

## 档案子菜单标识。
const PAGE_PROFILE: StringName = &"profile"

## 高级选项子菜单标识。
const PAGE_ADVANCED: StringName = &"advanced"

## 设置子菜单场景。
const SETTINGS_SCENE: PackedScene = preload(
	"res://scenes/examples/menu_scene_stack_test/menu_stack_settings.tscn"
)

## 档案子菜单场景。
const PROFILE_SCENE: PackedScene = preload(
	"res://scenes/examples/menu_scene_stack_test/menu_stack_profile.tscn"
)

## 高级选项子菜单场景。
const ADVANCED_SCENE: PackedScene = preload(
	"res://scenes/examples/menu_scene_stack_test/menu_stack_advanced.tscn"
)

## 普通文字颜色。
const TEXT_COLOR: Color = Color(0.94, 0.96, 1.0, 1.0)

## 强调文字颜色。
const ACCENT_COLOR: Color = Color(1.0, 0.78, 0.32, 1.0)

## 成功反馈颜色。
const SUCCESS_COLOR: Color = Color(0.56, 0.9, 0.78, 1.0)

## 警告反馈颜色。
const WARNING_COLOR: Color = Color(1.0, 0.58, 0.52, 1.0)


## 控制器引用。
var _controller: MenuController

## 场景宿主引用。
var _host: MenuSceneHost

## 最近一次子菜单返回值。
var _last_return_value: Variant = null

## 最近一次弹出子菜单的页面标识。
var _last_return_from: StringName = &""

## 最近一次子菜单返回是否来自取消请求。
var _last_return_cancelled: bool = false

## 已收到的子菜单返回次数。
var _return_count: int = 0


## 根页的基础层，包含全部根界面控件。
@onready var _base_layer: Control = $BaseLayer

## 标题栏中的菜单栈状态标签。
@onready var _stack_label: Label = %StackLabel

## 当前顶层焦点的标签。
@onready var _focus_label: Label = %FocusLabel

## 操作反馈标签。
@onready var _feedback_label: Label = %FeedbackLabel

## 右侧的菜单栈详情文本。
@onready var _stack_details: RichTextLabel = %StackDetails

## 右侧的最近返回结果文本。
@onready var _return_value_label: Label = %ReturnValueLabel


func _ready() -> void:
	_controller = $MenuController as MenuController
	_host = $MenuSceneHost as MenuSceneHost
	_host.base_layer = _base_layer
	if not _register_submenus():
		_feedback_label.text = "子菜单场景注册失败，请查看调试器。"
		_feedback_label.add_theme_color_override(&"font_color", WARNING_COLOR)
		return
	if not _controller.setup():
		_feedback_label.text = "菜单控制器初始化失败，请查看调试器。"
		_feedback_label.add_theme_color_override(&"font_color", WARNING_COLOR)
		return
	_register_actions()
	_connect_runtime_signals()
	_refresh_status()
	_set_feedback("根页已就绪。Z / Enter 打开子菜单；X / Esc 请求取消。")


## 向宿主登记三个由独立场景实现的子页面。[br]
## 任一场景注册失败时返回 false。
func _register_submenus() -> bool:
	if not _host.register_submenu(PAGE_SETTINGS, SETTINGS_SCENE):
		push_error("无法注册设置子菜单场景。")
		return false
	if not _host.register_submenu(PAGE_PROFILE, PROFILE_SCENE):
		push_error("无法注册档案子菜单场景。")
		return false
	if not _host.register_submenu(PAGE_ADVANCED, ADVANCED_SCENE):
		push_error("无法注册高级选项子菜单场景。")
		return false
	return true


## 注册根页和各子菜单条目的动作处理器。
func _register_actions() -> void:
	var context: MenuContext = _controller.context
	context.register_page_action(PAGE_ROOT, &"open_settings", _on_root_action)
	context.register_page_action(PAGE_ROOT, &"open_profile", _on_root_action)
	context.register_page_action(PAGE_ROOT, &"open_settings_again", _on_root_action)
	context.register_page_action(PAGE_ROOT, &"clear_return_log", _on_root_action)
	context.register_page_action(PAGE_SETTINGS, &"volume", _on_settings_action)
	context.register_page_action(PAGE_SETTINGS, &"music", _on_settings_action)
	context.register_page_action(PAGE_SETTINGS, &"reduce_motion", _on_settings_action)
	context.register_page_action(PAGE_SETTINGS, &"confirm_settings", _on_settings_action)
	context.register_page_action(PAGE_SETTINGS, &"cancel_settings", _on_settings_action)
	context.register_page_action(PAGE_SETTINGS, &"open_settings_nested", _on_settings_action)
	context.register_page_action(PAGE_PROFILE, &"public_profile", _on_profile_action)
	context.register_page_action(PAGE_PROFILE, &"profile_visibility", _on_profile_action)
	context.register_page_action(PAGE_PROFILE, &"save_profile", _on_profile_action)
	context.register_page_action(PAGE_PROFILE, &"cancel_profile", _on_profile_action)
	context.register_page_action(PAGE_PROFILE, &"open_advanced", _on_profile_action)
	context.register_page_action(PAGE_PROFILE, &"open_profile_nested", _on_profile_action)
	context.register_page_action(PAGE_ADVANCED, &"diagnostic_mode", _on_advanced_action)
	context.register_page_action(PAGE_ADVANCED, &"confirm_advanced", _on_advanced_action)
	context.register_page_action(PAGE_ADVANCED, &"cancel_advanced", _on_advanced_action)


## 连接共享栈、场景宿主与根界面的诊断信号。
func _connect_runtime_signals() -> void:
	var stack: MenuStack = _controller.stack
	stack.active_session_changed.connect(_on_active_session_changed)
	stack.focus_changed.connect(_on_focus_changed)
	stack.action_rejected.connect(_on_action_rejected)
	stack.submenu_returned.connect(_on_submenu_returned)
	_host.layer_activated.connect(_on_layer_activated)
	_host.layer_deactivated.connect(_on_layer_deactivated)
	_host.layer_released.connect(_on_layer_released)


## 处理根页条目的确认动作。[br]
## p_context 是共享上下文，p_entry 是当前提交的条目状态。
func _on_root_action(
	p_context: MenuContext,
	p_entry: MenuEntryState,
) -> MenuResult:
	var origin_text: String = str(p_entry.metadata.get(&"label", String(p_entry.id)))
	match p_entry.id:
		&"open_settings":
			_set_feedback("根页请求压入 settings。根页视图与焦点保留在下层。")
			return MenuResult.push(PAGE_SETTINGS, {"from": "根页", "focus": "volume"})
		&"open_profile":
			_set_feedback("根页请求压入 profile。该页面不缓存会话。")
			return MenuResult.push(PAGE_PROFILE, {"from": "根页", "focus": "public_profile"})
		&"open_settings_again":
			_set_feedback("再次压入 settings。若有空闲层则复用原实例和原状态。")
			return MenuResult.push(PAGE_SETTINGS, {"from": "再次打开", "focus": "confirm_settings"})
		&"clear_return_log":
			_last_return_value = null
			_last_return_from = &""
			_last_return_cancelled = false
			_return_count = 0
			_refresh_return_panel()
			_set_feedback("已清空最近返回记录。")
			return MenuResult.none()
		_:
			return MenuResult.rejected(p_entry.id, MenuResult.RejectionReason.ACTION_NOT_FOUND)


## 处理设置子菜单的滑条、开关和返回动作。[br]
## 滑条每次加 10 并在 100 后回到 0。[br]
## 开关翻转后同步刷新 value_text。
func _on_settings_action(
	p_context: MenuContext,
	p_entry: MenuEntryState,
) -> MenuResult:
	var session: MenuSession = _controller.stack.get_active_session()
	match p_entry.id:
		&"volume":
			var next_volume: int = int(p_entry.value) + 10
			if next_volume > 100:
				next_volume = 0
			p_entry.metadata[&"value_text"] = "%d%%" % next_volume
			session.set_entry_value(p_entry.id, next_volume)
			_set_feedback("settings.volume = %d%%。同一子会话、同一视图已就地刷新。" % next_volume)
			return MenuResult.none()
		&"music", &"reduce_motion":
			var next_enabled: bool = not bool(p_entry.value)
			var next_text: String = "ON" if next_enabled else "OFF"
			p_entry.metadata[&"value_text"] = next_text
			session.set_entry_value(p_entry.id, next_enabled)
			_set_feedback("settings.%s = %s。" % [String(p_entry.id), next_text])
			return MenuResult.none()
		&"confirm_settings":
			var volume: int = int(session.get_entry(&"volume").value)
			var music: bool = bool(session.get_entry(&"music").value)
			var reduce_motion: bool = bool(session.get_entry(&"reduce_motion").value)
			return MenuResult.pop({
				"saved": true,
				"source": "settings",
				"volume": volume,
				"music": music,
				"reduce_motion": reduce_motion,
			})
		&"cancel_settings":
			return MenuResult.cancel_requested({"saved": false, "source": "settings"})
		&"open_settings_nested":
			return MenuResult.push(PAGE_SETTINGS, {"from": "settings 内部递归", "fresh_layer": true})
		_:
			return MenuResult.rejected(p_entry.id, MenuResult.RejectionReason.ACTION_NOT_FOUND)


## 处理档案子菜单的开关、滑条、嵌套打开和返回动作。[br]
## p_context 与 p_entry 的实际状态由共享栈派发。
func _on_profile_action(
	p_context: MenuContext,
	p_entry: MenuEntryState,
) -> MenuResult:
	var session: MenuSession = _controller.stack.get_active_session()
	match p_entry.id:
		&"public_profile":
			var next_enabled: bool = not bool(p_entry.value)
			var next_text: String = "ON" if next_enabled else "OFF"
			p_entry.metadata[&"value_text"] = next_text
			session.set_entry_value(p_entry.id, next_enabled)
			_set_feedback("profile.%s = %s。" % [String(p_entry.id), next_text])
			return MenuResult.none()
		&"profile_visibility":
			var next_visibility: int = int(p_entry.value) + 10
			if next_visibility > 100:
				next_visibility = 0
			p_entry.metadata[&"value_text"] = "%d%%" % next_visibility
			session.set_entry_value(p_entry.id, next_visibility)
			_set_feedback("profile.profile_visibility = %d%%。" % next_visibility)
			return MenuResult.none()
		&"save_profile":
			var profile_value: Dictionary[String, Variant] = {
				"saved": true,
				"source": "profile",
				"public_profile": bool(session.get_entry(&"public_profile").value),
				"profile_visibility": int(session.get_entry(&"profile_visibility").value),
			}
			return MenuResult.pop(profile_value)
		&"cancel_profile":
			return MenuResult.cancel_requested({"saved": false, "source": "profile"})
		&"open_advanced":
			_set_feedback("profile 请求压入 advanced。现在应有三层会话。")
			return MenuResult.push(PAGE_ADVANCED, {"from": "profile", "focus": "diagnostic_mode"})
		&"open_profile_nested":
			_set_feedback("profile 递归压入自身。因为正在使用，所以会实例化第二个场景。")
			return MenuResult.push(PAGE_PROFILE, {"from": "profile 内部递归", "fresh_layer": true})
		_:
			return MenuResult.rejected(p_entry.id, MenuResult.RejectionReason.ACTION_NOT_FOUND)


## 处理高级选项子菜单的开关与返回动作。
func _on_advanced_action(
	p_context: MenuContext,
	p_entry: MenuEntryState,
) -> MenuResult:
	var session: MenuSession = _controller.stack.get_active_session()
	match p_entry.id:
		&"diagnostic_mode":
			var next_enabled: bool = not bool(p_entry.value)
			var next_text: String = "ON" if next_enabled else "OFF"
			p_entry.metadata[&"value_text"] = next_text
			session.set_entry_value(p_entry.id, next_enabled)
			_set_feedback("advanced.diagnostic_mode = %s。" % next_text)
			return MenuResult.none()
		&"confirm_advanced":
			return MenuResult.pop({
				"saved": true,
				"source": "advanced",
				"diagnostic_mode": bool(session.get_entry(&"diagnostic_mode").value),
			})
		&"cancel_advanced":
			return MenuResult.cancel_requested({"saved": false, "source": "advanced"})
		_:
			return MenuResult.rejected(p_entry.id, MenuResult.RejectionReason.ACTION_NOT_FOUND)


## 共享栈活动会话改变时刷新界面诊断。
func _on_active_session_changed(
	_p_previous_session: MenuSession,
	_p_current_session: MenuSession,
) -> void:
	_refresh_status()


## 顶层会话焦点改变时刷新界面诊断。
func _on_focus_changed(_p_previous_id: StringName, _p_current_id: StringName) -> void:
	_refresh_status()


## 动作被拒绝时把原因写到反馈栏，并刷新诊断。
func _on_action_rejected(p_entry_id: StringName, p_reason: MenuResult.RejectionReason) -> void:
	_set_feedback(
		"动作被拒绝：%s · %s。" % [String(p_entry_id), _format_rejection_reason(p_reason)],
		true,
	)
	_refresh_status()


## 记录共享栈弹出一个子菜单后携带的完整返回信息。
func _on_submenu_returned(
	p_child_page_id: StringName,
	_p_child_session: MenuSession,
	_p_parent_session: MenuSession,
	p_return_value: Variant,
	p_cancelled: bool,
) -> void:
	_return_count += 1
	_last_return_from = p_child_page_id
	_last_return_cancelled = p_cancelled
	_last_return_value = p_return_value
	_refresh_return_panel()
	_refresh_status()
	var return_kind: String = "取消返回" if p_cancelled else "确认返回"
	_set_feedback("%s：%s 已退出，父层重新成为活动层。" % [return_kind, String(p_child_page_id)])


## 新场景层成为顶层时刷新诊断。
func _on_layer_activated(
	p_page_id: StringName,
	p_scene_root: Control,
	_p_session: MenuSession,
) -> void:
	if p_scene_root != null and p_scene_root.has_method(&"place_at_stack_depth"):
		p_scene_root.call(&"place_at_stack_depth", _controller.stack.get_depth())
	_refresh_status()
	_set_feedback("进入场景层 %s。下层保持可见或进入缓存，顶层独占输入。" % String(p_page_id))


## 场景层被新顶层覆盖时刷新诊断。
func _on_layer_deactivated(
	p_page_id: StringName,
	_p_scene_root: Control,
	_p_session: MenuSession,
) -> void:
	_refresh_status()
	_set_feedback("场景层 %s 已退出顶层；按页面 reuse_session 规则冻结或释放。" % String(p_page_id))


## 不复用的场景层被释放后刷新诊断。
func _on_layer_released(p_page_id: StringName, _p_scene_root: Control) -> void:
	_refresh_status()
	_set_feedback("场景层 %s 已释放，下次打开会创建全新实例和会话。" % String(p_page_id))


## 刷新标题、焦点、共享栈明细与空闲层计数。
func _refresh_status() -> void:
	if _controller == null or not _controller.is_setup():
		return
	var stack: MenuStack = _controller.stack
	var active: MenuSession = stack.get_active_session()
	var active_page: String = "none"
	if active != null and active.state != null:
		active_page = String(active.state.page_id)
	_stack_label.text = "STACK %d · %s" % [stack.get_depth(), active_page]
	if active != null and active.state != null:
		var focused: MenuEntryState = active.state.get_focused_entry()
		if focused == null:
			_focus_label.text = "FOCUS —"
		else:
			var focus_text: String = str(focused.metadata.get(&"label", String(focused.id)))
			_focus_label.text = "FOCUS  %s" % focus_text
		_stack_details.text = _build_stack_details(stack, active)
	else:
		_focus_label.text = "FOCUS —"
		_stack_details.text = "暂无活动会话。"


## 生成右侧共享栈的 BBCode 明细。
func _build_stack_details(p_stack: MenuStack, p_active: MenuSession) -> String:
	var lines: PackedStringArray = []
	var sessions: Array[MenuSession] = p_stack.get_sessions()
	for index: int in range(sessions.size() - 1, -1, -1):
		var session: MenuSession = sessions[index]
		var is_top: bool = session == p_active
		var layer_root: Control = _host.get_layer_root(session)
		var view_kind: String = "BASE" if layer_root == null else "SCENE"
		var marker: String = "▸" if is_top else " "
		var color: String = "#ffc752" if is_top else "#a7b4d0"
		var role: String = "顶层 · 处理输入" if is_top else "下层 · 保留状态"
		lines.append(
			"[color=%s]%s %d. %s[/color]  %s\n    %s" % [
				color,
				marker,
				index + 1,
				String(session.state.page_id),
				view_kind,
				role,
			]
		)
	var idle_count: int = 0
	idle_count += _host.get_layer_count(PAGE_SETTINGS)
	idle_count += _host.get_layer_count(PAGE_PROFILE)
	idle_count += _host.get_layer_count(PAGE_ADVANCED)
	lines.append("[color=#8595b5]空闲缓存层 / IDLE INSTANCES  total=%d[/color]" % idle_count)
	return "\n".join(lines)


## 按最近返回记录刷新右侧返回结果栏。
func _refresh_return_panel() -> void:
	if _last_return_from.is_empty():
		_return_value_label.text = "尚未从子菜单返回。\n打开一个子菜单，改变状态，再按确认或取消。"
		return
	var kind_text: String = "取消返回" if _last_return_cancelled else "确认返回"
	var source_text: String = String(_last_return_from)
	var value_text: String = _format_return_value(_last_return_value)
	_return_value_label.text = "%s · #%d\n来源：%s → 父层\n%s" % [
		kind_text,
		_return_count,
		source_text,
		value_text,
	]


## 格式化任意返回数据，字典与数组采用稳定 JSON 文本。
func _format_return_value(p_value: Variant) -> String:
	if p_value is Dictionary or p_value is Array:
		return JSON.stringify(p_value)
	if p_value == null:
		return "null"
	return str(p_value)


## 把拒绝原因转换成适合界面显示的短语。
func _format_rejection_reason(p_reason: MenuResult.RejectionReason) -> String:
	match p_reason:
		MenuResult.RejectionReason.ENTRY_NOT_FOUND:
			return "条目不存在"
		MenuResult.RejectionReason.ENTRY_DISABLED:
			return "条目已禁用"
		MenuResult.RejectionReason.ENTRY_HIDDEN:
			return "条目已隐藏"
		MenuResult.RejectionReason.ENTRY_NOT_FOCUSABLE:
			return "条目不可聚焦"
		MenuResult.RejectionReason.NO_FOCUS:
			return "当前没有焦点"
		MenuResult.RejectionReason.ACTION_NOT_FOUND:
			return "动作未注册"
		MenuResult.RejectionReason.PAGE_NOT_FOUND:
			return "页面未注册"
		MenuResult.RejectionReason.INVALID_ACTION_RESULT:
			return "动作返回值无效"
		MenuResult.RejectionReason.BUSY:
			return "会话正在处理"
		_:
			return "未知原因"


## 设置反馈栏文本与颜色，供场景脚本和自动化测试读取。
func _set_feedback(p_message: String, p_is_warning: bool = false) -> void:
	_feedback_label.text = p_message
	_feedback_label.add_theme_color_override(
		&"font_color",
		WARNING_COLOR if p_is_warning else SUCCESS_COLOR,
	)


## 返回共享控制器，供集成测试读取实际运行时状态。
func get_controller_for_test() -> MenuController:
	return _controller


## 返回场景宿主，供集成测试核对层级、冻结与缓存。
func get_scene_host_for_test() -> MenuSceneHost:
	return _host


## 返回最近一次子菜单携带的原始返回值。
func get_last_return_value() -> Variant:
	return _last_return_value


## 返回最近一次弹出的子菜单页面标识。
func get_last_return_from() -> StringName:
	return _last_return_from


## 返回最近一次子菜单返回是否由取消请求触发。
func is_last_return_cancelled() -> bool:
	return _last_return_cancelled


## 返回累计收到的子菜单返回次数。
func get_return_count() -> int:
	return _return_count
