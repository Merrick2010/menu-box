@tool
@icon("res://addons/menu_box/icons/menu_input_router.svg")
class_name MenuInputRouter
extends Node


##
## 菜单输入路由器。
##
## 把 InputMap 动作、直接按键与指针入口转换为 [MenuIntent]，再同步派发给 [member stack]。[br]
## 每个逻辑动作有动作名和直接按键两个槽位，可单独或同时设置。[br]
## 只负责路由，不维护菜单状态。派发被业务拒绝仍算路由成功。[br]
## [member enabled] 是全部入口的总开关，[member mouse_input_enabled] 只控制鼠标入口。[br]
## 鼠标操作默认关闭，键盘和手柄不受影响。
##


## 已接受的非 null 意图即将提交时发出，先于 [method MenuStack.dispatch]。[br]
## [param intent] 本次要路由的 [MenuIntent]。总开关关闭或意图为 null 时不发出，[br]
## [member stack] 为 null 时仍会发出，便于只监听输入而不连接菜单栈。
signal intent_generated(intent: MenuIntent)

## 一次意图已经同步派发后发出，携带最终结果与派发前的焦点。[br]
## [param intent] 是本次路由的意图。[br]
## [param result] 是栈返回的最终结果，没有栈时为 NONE。[br]
## [param previous_session] 是派发前的顶层会话，空栈时为 null。[br]
## [param previous_entry] 是派发前的焦点条目，可为 null。
signal intent_processed(
	intent: MenuIntent,
	result: MenuResult,
	previous_session: MenuSession,
	previous_entry: MenuEntryState,
)

## 鼠标操作开关发生变化时发出。[br]
## [param p_enabled] 是新的 [member mouse_input_enabled] 值。仅通知状态变化，不生成意图。
signal mouse_input_toggled(p_enabled: bool)

## 路由总开关发生变化时发出。[br]
## [param p_enabled] 是新的 [member enabled] 值。仅通知状态变化，不生成意图。
signal enabled_toggled(p_enabled: bool)


@export_group("Input Router")
## 路由总开关，默认启用。[br]
## 为 [code]false[/code] 时 [method route_event]、[method route_intent]、[method focus_entry] 与
## [method activate_entry] 都直接返回 [code]false[/code]，不发出意图信号，也不向菜单栈派发。[br]
## 关闭后展示器同步禁止原生控件的鼠标交互并恢复指针悬停反馈。[br]
## 它不会清空已有焦点或修改栈。再次设为 [code]true[/code] 后下一次入口调用即恢复。
@export var enabled: bool = true:
	set(p_value):
		if enabled == p_value:
			return
		enabled = p_value
		enabled_toggled.emit(enabled)

## 是否允许鼠标操作菜单，默认关闭。[br]
## 为 [code]false[/code] 时 [method focus_entry] 与 [method activate_entry]
## 返回 [code]false[/code] 且不生成意图，展示器忽略悬停与点击，原生子控件也不响应鼠标。[br]
## 为 [code]true[/code] 时恢复悬停、点击和原生控件鼠标交互，鼠标入口仍必须满足 [member enabled]。[br]
## 切换时发出 [signal mouse_input_toggled]。键盘、手柄与直接调用 [method route_intent]
## 不受本开关影响，关闭也不会清除已有焦点。
@export var mouse_input_enabled: bool = false:
	set(p_value):
		if mouse_input_enabled == p_value:
			return
		mouse_input_enabled = p_value
		mouse_input_toggled.emit(mouse_input_enabled)

@export_group("Confirm")

## 确认的 InputMap 动作名。[br]
## 非空且工程存在该动作时参与匹配。本插件不创建或注册输入映射。
@export var confirm_action: StringName = &""

## 直接触发确认的按键。[br]
## 只匹配 [InputEventKey] 的逻辑 [code]keycode[/code]，不检查修饰键。
@export var confirm_key: Key = KEY_NONE

@export_group("Cancel")

## 取消的 InputMap 动作名。[br]
## 非空且工程存在该动作时参与匹配。本插件不创建或注册输入映射。
@export var cancel_action: StringName = &""

## 直接触发取消的按键。[br]
## 只匹配 [InputEventKey] 的逻辑 [code]keycode[/code]，不检查修饰键。
@export var cancel_key: Key = KEY_NONE

@export_group("Move Up")

## 上移的 InputMap 动作名。[br]
## 非空且工程存在该动作时参与匹配。本插件不创建或注册输入映射。
@export var move_up_action: StringName = &""

## 直接触发上移的按键。[br]
## 只匹配 [InputEventKey] 的逻辑 [code]keycode[/code]，不检查修饰键。
@export var move_up_key: Key = KEY_NONE

@export_group("Move Down")

## 下移的 InputMap 动作名。[br]
## 非空且工程存在该动作时参与匹配。本插件不创建或注册输入映射。
@export var move_down_action: StringName = &""

## 直接触发下移的按键。[br]
## 只匹配 [InputEventKey] 的逻辑 [code]keycode[/code]，不检查修饰键。
@export var move_down_key: Key = KEY_NONE

@export_group("Move Left")

## 左移的 InputMap 动作名。[br]
## 非空且工程存在该动作时参与匹配。本插件不创建或注册输入映射。
@export var move_left_action: StringName = &""

## 直接触发左移的按键。[br]
## 只匹配 [InputEventKey] 的逻辑 [code]keycode[/code]，不检查修饰键。
@export var move_left_key: Key = KEY_NONE

@export_group("Move Right")

## 右移的 InputMap 动作名。[br]
## 非空且工程存在该动作时参与匹配。本插件不创建或注册输入映射。
@export var move_right_action: StringName = &""

## 直接触发右移的按键。[br]
## 只匹配 [InputEventKey] 的逻辑 [code]keycode[/code]，不检查修饰键。
@export var move_right_key: Key = KEY_NONE


## 可选的共享菜单栈。[br]
## 非 null 时，[method route_intent] 在发出信号后同步调用 [method MenuStack.dispatch]，
## 不读取派发结果。[br]
## 为 null 时只发信号并仍返回 [code]true[/code]。[method MenuController.setup] 成功初始化时
## 会将其设为控制器的栈，替换引用立即影响后续派发。
var stack: MenuStack = null

## 在内层菜单接管输入时，暂存外层意图拦截回调的有序列表。[br]
## 每个回调接收 MenuIntent 并返回 bool，true 表示已消费，不再派发给外层栈。
var _intent_interceptors: Array[Callable] = []


## 处理到达本节点的未处理输入事件，将可识别动作转成菜单意图。[br]
## 编辑器提示下直接忽略。运行时交给 [method route_event]，未生成意图时返回且不标记事件。[br]
## 生成意图后，若节点在场景树中且视口有效，调用
## [method Viewport.set_input_as_handled] 消费事件。[br]
## [param p_event] 引擎转发的输入事件。null、禁用、释放、回显或未匹配时不会生成意图或消费事件。
func _unhandled_input(p_event: InputEvent) -> void:
	if Engine.is_editor_hint():
		return
	if not route_event(p_event):
		return
	if is_inside_tree():
		var viewport: Viewport = get_viewport()
		if viewport != null:
			viewport.set_input_as_handled()


## 把单个输入事件转换为菜单意图，并返回本次事件是否生成了意图。[br]
## [param p_event] 要检查的输入事件。总开关关闭或为 null 时直接返回 [code]false[/code]。[br]
## 只响应按下事件，不响应释放、回显或未绑定的输入。同一事件只处理首个命中的逻辑动作，[br]
## 顺序为确认、取消、上移、下移、左移、右移。每个动作先检查非空动作名，再检查非 [code]KEY_NONE[/code] 的按键，[br]
## 两项都命中也只路由一次。动作名不存在时视为未命中，不修改工程输入映射。[br]
## 每个匹配动作生成对应 [MenuIntent] 后交给 [method route_intent]。不检查鼠标开关或标记事件。[br]
## 返回 [code]true[/code] 只表示已路由，目标是否存在及业务是否接受仍由菜单栈决定。
func route_event(p_event: InputEvent) -> bool:
	if not enabled or p_event == null:
		return false
	if _is_binding_match(p_event, confirm_action, confirm_key):
		return route_intent(MenuIntent.confirm())
	if _is_binding_match(p_event, cancel_action, cancel_key):
		return route_intent(MenuIntent.cancel())
	if _is_binding_match(p_event, move_up_action, move_up_key):
		return route_intent(MenuIntent.move(Vector2i.UP))
	if _is_binding_match(p_event, move_down_action, move_down_key):
		return route_intent(MenuIntent.move(Vector2i.DOWN))
	if _is_binding_match(p_event, move_left_action, move_left_key):
		return route_intent(MenuIntent.move(Vector2i.LEFT))
	if _is_binding_match(p_event, move_right_action, move_right_key):
		return route_intent(MenuIntent.move(Vector2i.RIGHT))
	return false


## 接受并发出菜单意图，按需同步派发给共享栈。[br]
## [param p_intent] 要路由的意图，可为任意种类。总开关关闭或为 null 时返回 [code]false[/code]，
## 且不发信号、不派发。[br]
## 先发出 [signal intent_generated]，再在 [member stack] 非 null 时同步调用
## [method MenuStack.dispatch]，再把最终结果交给 [signal intent_processed]。[br]
## 返回 [code]true[/code] 表示路由器已接受本次入口。栈为空、返回 NONE 或被业务拒绝时仍为 true。
func route_intent(p_intent: MenuIntent) -> bool:
	if not enabled or p_intent == null:
		return false
	var previous_session: MenuSession = null
	var previous_entry: MenuEntryState = null
	if stack != null:
		previous_session = stack.get_active_session()
		if previous_session != null:
			previous_entry = previous_session.get_focused_entry()
	intent_generated.emit(p_intent)
	var result: MenuResult = MenuResult.none()
	if _is_intent_intercepted(p_intent):
		result = MenuResult.none()
	elif stack != null:
		result = stack.dispatch(p_intent)
	intent_processed.emit(p_intent, result, previous_session, previous_entry)
	return true


## 注册优先于菜单栈的意图拦截器。[br]
## 用于内嵌菜单在暂停外层时接管方向、确认与取消操作。回调返回 true 时消费本次意图。[br]
## [param p_interceptor] 接收 MenuIntent 并返回 bool 的有效回调。[br]
## 无效回调或已经注册的回调不重复加入，也不改变顺序。
func add_intent_interceptor(p_interceptor: Callable) -> void:
	if not p_interceptor.is_valid() or _intent_interceptors.has(p_interceptor):
		return
	_intent_interceptors.append(p_interceptor)


## 移除由 [method add_intent_interceptor] 注册的回调。[br]
## [param p_interceptor] 要移除的回调。[br]
## 回调存在时移除，否则不修改列表。
func remove_intent_interceptor(p_interceptor: Callable) -> void:
	var index: int = _intent_interceptors.find(p_interceptor)
	if index < 0:
		return
	_intent_interceptors.remove_at(index)


## 按后注册先执行的顺序询问拦截器，返回是否已有回调消费本次意图。[br]
## [param p_intent] 已通过总开关且已经发出生成通知的意图。[br]
## 回调须返回 bool。不是 bool 的返回值视为未消费。
func _is_intent_intercepted(p_intent: MenuIntent) -> bool:
	for index: int in range(_intent_interceptors.size() - 1, -1, -1):
		var interceptor: Callable = _intent_interceptors[index]
		if not interceptor.is_valid():
			continue
		var consumed: Variant = interceptor.call(p_intent)
		if consumed is bool and bool(consumed):
			return true
	return false


## 把指针悬停目标转换为聚焦指定条目的意图。[br]
## [param p_entry_id] 要聚焦的条目标识，原样写入 [method MenuIntent.focus]。[br]
## 路由器不检查其是否存在、可见或可聚焦，空标识也会生成并交由菜单栈判定。[br]
## 仅当 [member mouse_input_enabled] 与 [member enabled] 都为 [code]true[/code] 时，[br]
## 才通过 [method route_intent] 发出意图并返回 [code]true[/code]。任一关闭则返回 false 且无副作用。
func focus_entry(p_entry_id: StringName) -> bool:
	if not mouse_input_enabled:
		return false
	return route_intent(MenuIntent.focus(p_entry_id))


## 把指针左键目标转换为激活指定条目的意图。[br]
## [param p_entry_id] 要激活的条目标识，原样写入 [method MenuIntent.activate]。[br]
## 路由器不检查其存在性或可确认性，是否先聚焦并提交由会话决定。[br]
## 仅当 [member mouse_input_enabled] 与 [member enabled] 都为 [code]true[/code] 时，[br]
## 才通过 [method route_intent] 发出意图并返回 [code]true[/code]。任一关闭则返回 false 且无副作用。
func activate_entry(p_entry_id: StringName) -> bool:
	if not mouse_input_enabled:
		return false
	return route_intent(MenuIntent.activate(p_entry_id))


## 检查事件是否命中一个逻辑动作的绑定槽位。[br]
## 空动作名与 [code]KEY_NONE[/code] 表示槽位未配置，不查询输入映射或比较键码。[br]
## 直接按键只接受已按下且非回显的 [InputEventKey]，比较逻辑 [code]keycode[/code]。
func _is_binding_match(p_event: InputEvent, p_action: StringName, p_key: Key) -> bool:
	if p_action != &"" and InputMap.has_action(p_action):
		if p_event.is_action_pressed(p_action):
			return true
	if p_key == KEY_NONE:
		return false
	var key_event: InputEventKey = p_event as InputEventKey
	if key_event == null or not key_event.pressed or key_event.echo:
		return false
	return key_event.keycode == p_key
