@tool
@icon("res://addons/menu_box/icons/menu_stack.svg")
class_name MenuStack
extends RefCounted


##
## 菜单会话栈与页面切换的唯一仲裁者。
##
## 只把意图交给栈顶会话，并按结果执行压栈、弹栈或替换。[br]
## 普通条目提交后同步调用上下文注册的业务动作，再把动作返回的指令应用到栈。[br]
## 栈不读取设备输入、不持有视图。[br]
## 会话与动作处理期间拒绝重入和外部栈修改。
##


## 任意活动会话变化或栈顶会话状态变化时发出。
signal changed()

## 栈顶会话被压入、弹出或替换时发出，前后没有会话时对应参数为 null。
signal active_session_changed(previous_session: MenuSession, current_session: MenuSession)

## 转发栈顶会话的焦点变化。
signal focus_changed(previous_id: StringName, current_id: StringName)

## 转发会话拒绝，或报告栈级动作与页面错误。
signal action_rejected(entry_id: StringName, reason: MenuResult.RejectionReason)

## 活动子会话正常返回或被取消后发出，携带返回数据与父会话。[br]
## 直接弹出根会话、替换会话与清空栈不会发出本通知。
signal submenu_returned(
	child_page_id: StringName,
	child_session: MenuSession,
	parent_session: MenuSession,
	return_value: Variant,
	cancelled: bool,
)


## 栈共享的菜单上下文，默认使用新的空上下文。
var context: MenuContext

## 从栈底到栈顶排列的会话。
var _sessions: Array[MenuSession] = []

## 是否正在同步处理一次派发。
var _is_processing: bool = false


## 使用指定上下文初始化空栈，传入 null 时创建默认上下文。
func _init(p_context: MenuContext = null) -> void:
	if p_context == null:
		context = MenuContext.new()
	else:
		context = p_context


## 返回当前栈顶的会话，空栈返回 null。
func get_active_session() -> MenuSession:
	if _sessions.is_empty():
		return null
	return _sessions[_sessions.size() - 1]


## 返回当前栈中的会话数量。
func get_depth() -> int:
	return _sessions.size()


## 判断栈中是否没有任何会话。
func is_empty() -> bool:
	return _sessions.is_empty()


## 返回从栈底到栈顶排列的会话副本，修改返回数组不会影响栈。
func get_sessions() -> Array[MenuSession]:
	var copy: Array[MenuSession] = []
	copy.assign(_sessions)
	return copy


## 直接压入一个已创建的会话并使其成为活动会话。[br]
## 处理派发期间、会话为 null 或该会话已在栈中时返回 false 且不发出通知。
func push_session(p_session: MenuSession) -> bool:
	if _is_processing or p_session == null or _sessions.has(p_session):
		return false
	var previous: MenuSession = get_active_session()
	if previous != null:
		_disconnect_session(previous)
	_sessions.append(p_session)
	_connect_session(p_session)
	_emit_active_session_changed(previous, p_session)
	return true


## 弹出栈顶会话并恢复下层会话，返回是否成功弹出。[br]
## 空栈或处理派发期间返回 false。[br]
## 成功弹出时发出活动会话变化通知，直接弹出根会通知活动会话变为 null。
func pop() -> bool:
	if _is_processing or _sessions.is_empty():
		return false
	_pop_active_session(MenuResult.pop())
	return true


## 用已创建的会话替换栈顶会话并保留下层会话。[br]
## 处理派发期间、空栈、会话为 null、重复会话或与当前栈顶相同时返回 false。
func replace_session(p_session: MenuSession) -> bool:
	if _is_processing or _sessions.is_empty() or p_session == null:
		return false
	if _sessions.has(p_session):
		return false
	var previous: MenuSession = get_active_session()
	_disconnect_session(previous)
	_sessions[_sessions.size() - 1] = p_session
	_connect_session(p_session)
	_emit_active_session_changed(previous, p_session)
	return true


## 清空整个会话栈并发出一次活动会话变化通知。[br]
## 空栈或处理派发期间返回 false。
func clear() -> bool:
	if _is_processing or _sessions.is_empty():
		return false
	var previous: MenuSession = get_active_session()
	_disconnect_session(previous)
	_sessions.clear()
	_emit_active_session_changed(previous, null)
	return true


## 通过上下文注册的工厂创建会话并压栈，返回是否成功。[br]
## 处理派发期间、上下文为空、页面未注册或工厂创建失败时返回 false。
func push_page(p_page_id: StringName, p_payload: Variant = null) -> bool:
	if _is_processing or context == null:
		return false
	var session: MenuSession = context.create_session(p_page_id, p_payload)
	if session == null:
		return false
	return push_session(session)


## 通过上下文注册的工厂创建会话并替换栈顶，返回是否成功。[br]
## 处理派发期间、空栈、上下文为空、页面未注册或工厂创建失败时返回 false。
func replace_page(p_page_id: StringName, p_payload: Variant = null) -> bool:
	if _is_processing or _sessions.is_empty() or context == null:
		return false
	var session: MenuSession = context.create_session(p_page_id, p_payload)
	if session == null:
		return false
	return replace_session(session)


## 把意图派发给栈顶会话并执行由此触发的同步动作与切页，返回最终结果。[br]
## 空栈或传入 null 意图返回 NONE。[br]
## 同步处理期间再次派发返回 BUSY 并发出拒绝通知。
func dispatch(p_intent: MenuIntent) -> MenuResult:
	if p_intent == null:
		return MenuResult.none()
	if _is_processing:
		return _reject_stack(_get_active_focus_id(), MenuResult.RejectionReason.BUSY)
	_is_processing = true
	var result: MenuResult = _dispatch_to_active(p_intent)
	_is_processing = false
	return result


## 向栈顶会话派发一次意图，并继续处理普通条目的提交。
func _dispatch_to_active(p_intent: MenuIntent) -> MenuResult:
	var session: MenuSession = get_active_session()
	if session == null:
		return MenuResult.none()
	var result: MenuResult = session.handle_intent(p_intent)
	if result.kind == MenuResult.Kind.SUBMITTED:
		return _dispatch_submitted(session, result)
	return _apply_result(result)


## 查找提交条目的动作并同步调用，再把动作返回值作为结果处理。
func _dispatch_submitted(p_session: MenuSession, p_result: MenuResult) -> MenuResult:
	if p_session.state == null:
		return _reject_stack(p_result.entry_id, MenuResult.RejectionReason.ENTRY_NOT_FOUND)
	var entry: MenuEntryState = p_session.state.find_entry(p_result.entry_id)
	if entry == null:
		return _reject_stack(p_result.entry_id, MenuResult.RejectionReason.ENTRY_NOT_FOUND)
	var handler: Callable = Callable()
	if context != null:
		handler = context.resolve_action(p_session.state.page_id, p_result.entry_id)
	if not handler.is_valid():
		return _reject_stack(p_result.entry_id, MenuResult.RejectionReason.ACTION_NOT_FOUND)
	var action_result: Variant = handler.call(context, entry)
	if not action_result is MenuResult:
		return _reject_stack(
			p_result.entry_id,
			MenuResult.RejectionReason.INVALID_ACTION_RESULT,
		)
	var typed_result: MenuResult = action_result
	if typed_result.kind == MenuResult.Kind.REJECTED:
		action_rejected.emit(typed_result.entry_id, typed_result.reason)
	return _apply_result(typed_result)


## 应用会话或动作返回的结果，只对切页、返回类结果执行栈操作。
func _apply_result(p_result: MenuResult) -> MenuResult:
	match p_result.kind:
		MenuResult.Kind.PUSH:
			return _push_result_page(p_result)
		MenuResult.Kind.REPLACE:
			return _replace_result_page(p_result)
		MenuResult.Kind.POP:
			if _sessions.size() > 1:
				_pop_active_session(p_result)
			return p_result
		MenuResult.Kind.CANCEL_REQUESTED:
			if _sessions.size() > 1:
				_pop_active_session(p_result)
			return p_result
	return p_result


## 按 PUSH 结果创建目标页面并压栈，失败时返回页面未找到拒绝。
func _push_result_page(p_result: MenuResult) -> MenuResult:
	if context == null:
		return _reject_stack(p_result.page_id, MenuResult.RejectionReason.PAGE_NOT_FOUND)
	var session: MenuSession = context.create_session(p_result.page_id, p_result.payload)
	if session == null or _sessions.has(session):
		return _reject_stack(p_result.page_id, MenuResult.RejectionReason.PAGE_NOT_FOUND)
	var previous: MenuSession = get_active_session()
	if previous != null:
		_disconnect_session(previous)
	_sessions.append(session)
	_connect_session(session)
	_emit_active_session_changed(previous, session)
	return p_result


## 按 REPLACE 结果创建目标页面并替换栈顶，失败时返回页面未找到拒绝。
func _replace_result_page(p_result: MenuResult) -> MenuResult:
	if context == null:
		return _reject_stack(p_result.page_id, MenuResult.RejectionReason.PAGE_NOT_FOUND)
	var session: MenuSession = context.create_session(p_result.page_id, p_result.payload)
	if session == null or _sessions.has(session):
		return _reject_stack(p_result.page_id, MenuResult.RejectionReason.PAGE_NOT_FOUND)
	var previous: MenuSession = get_active_session()
	_disconnect_session(previous)
	_sessions[_sessions.size() - 1] = session
	_connect_session(session)
	_emit_active_session_changed(previous, session)
	return p_result


## 在不检查重入的情况下弹出当前栈顶并通知活动会话变化及子菜单返回。
func _pop_active_session(p_result: MenuResult = null) -> void:
	var previous: MenuSession = get_active_session()
	_disconnect_session(previous)
	_sessions.remove_at(_sessions.size() - 1)
	var current: MenuSession = get_active_session()
	if current != null:
		_connect_session(current)
	_emit_active_session_changed(previous, current)
	if p_result == null or previous == null or current == null:
		return
	var child_page_id: StringName = &""
	if previous.state != null:
		child_page_id = previous.state.page_id
	submenu_returned.emit(
		child_page_id,
		previous,
		current,
		p_result.return_value,
		p_result.kind == MenuResult.Kind.CANCEL_REQUESTED,
	)


## 发出活动会话变化通知并随后发出通用变化通知。
func _emit_active_session_changed(
	p_previous_session: MenuSession,
	p_current_session: MenuSession,
) -> void:
	active_session_changed.emit(p_previous_session, p_current_session)
	changed.emit()


## 创建栈级拒绝结果并发出拒绝通知。
func _reject_stack(
	p_entry_id: StringName,
	p_reason: MenuResult.RejectionReason,
) -> MenuResult:
	var result: MenuResult = MenuResult.rejected(p_entry_id, p_reason)
	action_rejected.emit(p_entry_id, p_reason)
	return result


## 返回当前活动会话的焦点标识，没有活动会话或状态时返回空标识。
func _get_active_focus_id() -> StringName:
	var session: MenuSession = get_active_session()
	if session == null or session.state == null:
		return &""
	return session.state.focus_id


## 连接会话的展示相关通知，使其通过栈统一转发。
func _connect_session(p_session: MenuSession) -> void:
	p_session.changed.connect(_on_session_changed)
	p_session.focus_changed.connect(_on_session_focus_changed)
	p_session.action_rejected.connect(_on_session_action_rejected)


## 断开会话通知，挂起的下层会话不会继续影响栈的监听者。
func _disconnect_session(p_session: MenuSession) -> void:
	if p_session.changed.is_connected(_on_session_changed):
		p_session.changed.disconnect(_on_session_changed)
	if p_session.focus_changed.is_connected(_on_session_focus_changed):
		p_session.focus_changed.disconnect(_on_session_focus_changed)
	if p_session.action_rejected.is_connected(_on_session_action_rejected):
		p_session.action_rejected.disconnect(_on_session_action_rejected)


## 转发栈顶会话的变化通知。
func _on_session_changed() -> void:
	changed.emit()


## 转发栈顶会话的焦点变化通知。
func _on_session_focus_changed(p_previous_id: StringName, p_current_id: StringName) -> void:
	focus_changed.emit(p_previous_id, p_current_id)


## 转发栈顶会话的拒绝通知。
func _on_session_action_rejected(
	p_entry_id: StringName,
	p_reason: MenuResult.RejectionReason,
) -> void:
	action_rejected.emit(p_entry_id, p_reason)
