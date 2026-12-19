@tool
@icon("res://addons/menu_box/icons/menu_session.svg")
class_name MenuSession
extends RefCounted


##
## 单个菜单页面的会话控制器。
##
## 持有页面状态与导航策略，是修改该页面状态的唯一入口。[br]
## 意图同步处理并返回 [MenuResult]，不等待动画、不读取输入设备，也不直接操作视图。[br]
## 状态发生变化时先发出 [signal focus_changed]，再发出 [signal changed]。[br]
## 所有通知都在本次状态修改完成后同步发出，信号回调中不能再次处理意图。
##


## 条目数据、条目集合或焦点发生变化时发出。
signal changed

## 焦点从一个条目标识移动到另一个条目标识时发出。
signal focus_changed(previous_id: StringName, current_id: StringName)

## 意图被会话拒绝时发出，不包含没有候选或没有变化的正常结果。
signal action_rejected(entry_id: StringName, reason: MenuResult.RejectionReason)


## 当前页面状态。
var state: MenuState

## 当前页面使用的方向导航策略。
var policy: NavigationPolicy

## 是否正在同步处理意图，用于拒绝重入调用。
var _is_processing: bool = false


## 创建页面会话。[br]
## [param p_state] 为 null 时创建空页面，[param p_policy] 为 null 时使用纵向线性策略。[br]
## 创建时会按策略修复一次焦点，不发出通知。
func _init(p_state: MenuState = null, p_policy: NavigationPolicy = null) -> void:
	if p_state == null:
		state = MenuState.new()
	else:
		state = p_state
	if p_policy == null:
		policy = LinearNavigationPolicy.new()
	else:
		policy = p_policy
	state.ensure_valid_focus(-1, policy.can_focus_disabled)


## 处理一条菜单意图并返回结果。[br]
## 空意图返回 [constant MenuResult.Kind.NONE]。[br]
## 处理期间的重入请求会被拒绝并发出 [signal action_rejected]。
func handle_intent(p_intent: MenuIntent) -> MenuResult:
	if p_intent == null:
		return MenuResult.none()
	if _is_processing:
		return _reject(state.focus_id, MenuResult.RejectionReason.BUSY)
	_is_processing = true
	var result: MenuResult = MenuResult.none()
	match p_intent.kind:
		MenuIntent.Kind.MOVE:
			result = _handle_move(p_intent.direction)
		MenuIntent.Kind.FOCUS:
			result = _handle_focus(p_intent.entry_id)
		MenuIntent.Kind.CONFIRM:
			result = _handle_confirm()
		MenuIntent.Kind.ACTIVATE:
			result = _handle_activate(p_intent.entry_id)
		MenuIntent.Kind.CANCEL:
			result = MenuResult.cancel_requested()
	_is_processing = false
	return result


## 切换指定条目的启用状态，条目不存在时返回 false。[br]
## 禁用导致当前焦点无效时会按策略寻找替代焦点，无论焦点是否变化都会发出 [signal changed]。
func set_entry_enabled(p_entry_id: StringName, p_enabled: bool) -> bool:
	var entry: MenuEntryState = state.find_entry(p_entry_id)
	if entry == null:
		return false
	if entry.is_enabled == p_enabled:
		return true
	var previous_focus_id: StringName = state.focus_id
	entry.is_enabled = p_enabled
	state.ensure_valid_focus(-1, policy.can_focus_disabled)
	_emit_state_changed(previous_focus_id)
	return true


## 切换指定条目的可见状态，条目不存在时返回 false。[br]
## 隐藏当前焦点条目时一定寻找替代焦点，无论焦点是否变化都会发出 [signal changed]。
func set_entry_visible(p_entry_id: StringName, p_visible: bool) -> bool:
	var entry: MenuEntryState = state.find_entry(p_entry_id)
	if entry == null:
		return false
	if entry.is_visible == p_visible:
		return true
	var previous_focus_id: StringName = state.focus_id
	entry.is_visible = p_visible
	state.ensure_valid_focus(-1, policy.can_focus_disabled)
	_emit_state_changed(previous_focus_id)
	return true


## 切换指定条目是否允许获得焦点，条目不存在时返回 false。[br]
## 当前焦点条目变为不可聚焦时会寻找替代焦点，无论焦点是否变化都会发出 [signal changed]。
func set_entry_focusable(p_entry_id: StringName, p_focusable: bool) -> bool:
	var entry: MenuEntryState = state.find_entry(p_entry_id)
	if entry == null:
		return false
	if entry.can_focus == p_focusable:
		return true
	var previous_focus_id: StringName = state.focus_id
	entry.can_focus = p_focusable
	state.ensure_valid_focus(-1, policy.can_focus_disabled)
	_emit_state_changed(previous_focus_id)
	return true


## 设置指定条目的值，条目不存在时返回 false。[br]
## 值发生变化时发出 [signal changed]，不会改变焦点。
func set_entry_value(p_entry_id: StringName, p_value: Variant) -> bool:
	var entry: MenuEntryState = state.find_entry(p_entry_id)
	if entry == null:
		return false
	if entry.value == p_value:
		return true
	var previous_focus_id: StringName = state.focus_id
	entry.value = p_value
	_emit_state_changed(previous_focus_id)
	return true


## 设置指定条目的布局位置，条目不存在时返回 false。[br]
## 位置发生变化时发出 [signal changed]，不会改变焦点。[br]
## 导航策略在下一次移动时读取新位置。
func set_entry_position(p_entry_id: StringName, p_position: Vector2) -> bool:
	var entry: MenuEntryState = state.find_entry(p_entry_id)
	if entry == null:
		return false
	if entry.position.is_equal_approx(p_position):
		return true
	var previous_focus_id: StringName = state.focus_id
	entry.position = p_position
	_emit_state_changed(previous_focus_id)
	return true


## 整体替换条目集合，校验失败时不做修改并返回 false。[br]
## 成功后按标识保留或修复焦点并发出 [signal changed]，焦点变化时先发出 [signal focus_changed]。
func replace_entries(p_entries: Array[MenuEntryState]) -> bool:
	var previous_focus_id: StringName = state.focus_id
	if not state.replace_entries(p_entries, policy.can_focus_disabled):
		return false
	_emit_state_changed(previous_focus_id)
	return true


## 新增条目或按标识替换已有条目，条目无效时返回 false。[br]
## 成功后修复焦点并发出 [signal changed]，焦点变化时先发出 [signal focus_changed]。
func upsert_entry(p_entry: MenuEntryState) -> bool:
	var previous_focus_id: StringName = state.focus_id
	if not state.upsert_entry(p_entry, policy.can_focus_disabled):
		return false
	_emit_state_changed(previous_focus_id)
	return true


## 按标识移除条目，条目不存在时返回 false。[br]
## 成功后修复焦点并发出 [signal changed]，焦点变化时先发出 [signal focus_changed]。
func remove_entry(p_entry_id: StringName) -> bool:
	var previous_focus_id: StringName = state.focus_id
	if not state.remove_entry(p_entry_id, policy.can_focus_disabled):
		return false
	_emit_state_changed(previous_focus_id)
	return true


## 直接设置焦点到指定条目，目标无效时返回 false。[br]
## 传入空标识会清除焦点。[br]
## 焦点变化时发出 [signal focus_changed] 与 [signal changed]。
func set_focus(p_entry_id: StringName) -> bool:
	var previous_focus_id: StringName = state.focus_id
	if not state.set_focus(p_entry_id, policy.can_focus_disabled):
		return false
	if previous_focus_id != state.focus_id:
		_emit_state_changed(previous_focus_id)
	return true


## 按当前策略检查并修复焦点。[br]
## 状态本身已有效时不做任何事。[br]
## 发生修复时与其它状态变更一样发出通知。
func refresh_focus() -> void:
	var previous_focus_id: StringName = state.focus_id
	state.ensure_valid_focus(-1, policy.can_focus_disabled)
	if previous_focus_id != state.focus_id:
		_emit_state_changed(previous_focus_id)


## 按标识返回条目对象，不存在时返回 null。
func get_entry(p_entry_id: StringName) -> MenuEntryState:
	return state.find_entry(p_entry_id)


## 返回当前焦点条目对象，没有焦点时返回 null。
func get_focused_entry() -> MenuEntryState:
	return state.get_focused_entry()


## 处理方向移动意图。
func _handle_move(p_direction: Vector2i) -> MenuResult:
	if not policy.is_valid_direction(p_direction):
		return _reject(state.focus_id, MenuResult.RejectionReason.INVALID_DIRECTION)
	var current: MenuEntryState = state.get_focused_entry()
	if current == null:
		return _reject(&"", MenuResult.RejectionReason.NO_FOCUS)
	var candidate: MenuEntryState = policy.find_candidate(state, current, p_direction)
	if candidate == null or candidate.id == state.focus_id:
		return MenuResult.none()
	var previous_focus_id: StringName = state.focus_id
	if not state.set_focus(candidate.id, policy.can_focus_disabled):
		var reason: MenuResult.RejectionReason = _get_unavailable_reason(
			candidate,
			policy.can_focus_disabled,
		)
		return _reject(candidate.id, reason)
	focus_changed.emit(previous_focus_id, state.focus_id)
	changed.emit()
	return MenuResult.focus_moved(previous_focus_id, state.focus_id)


## 处理直接聚焦意图。
func _handle_focus(p_entry_id: StringName) -> MenuResult:
	var entry: MenuEntryState = state.find_entry(p_entry_id)
	var reason: MenuResult.RejectionReason = _get_unavailable_reason(
		entry,
		policy.can_focus_disabled,
	)
	if reason != MenuResult.RejectionReason.NONE:
		return _reject(p_entry_id, reason)
	if state.focus_id == p_entry_id:
		return MenuResult.none()
	var previous_focus_id: StringName = state.focus_id
	if not state.set_focus(p_entry_id, policy.can_focus_disabled):
		return _reject(p_entry_id, MenuResult.RejectionReason.ENTRY_NOT_FOCUSABLE)
	focus_changed.emit(previous_focus_id, state.focus_id)
	changed.emit()
	return MenuResult.focus_moved(previous_focus_id, state.focus_id)


## 处理确认当前焦点的意图。
func _handle_confirm() -> MenuResult:
	var entry: MenuEntryState = state.get_focused_entry()
	if entry == null:
		return _reject(&"", MenuResult.RejectionReason.NO_FOCUS)
	var reason: MenuResult.RejectionReason = _get_unavailable_reason(entry, false)
	if reason != MenuResult.RejectionReason.NONE:
		return _reject(entry.id, reason)
	return MenuResult.submitted(entry.id)


## 处理激活指定条目的意图。
func _handle_activate(p_entry_id: StringName) -> MenuResult:
	var entry: MenuEntryState = state.find_entry(p_entry_id)
	var reason: MenuResult.RejectionReason = _get_unavailable_reason(entry, false)
	if reason != MenuResult.RejectionReason.NONE:
		return _reject(p_entry_id, reason)
	var previous_focus_id: StringName = state.focus_id
	if previous_focus_id != p_entry_id:
		if not state.set_focus(p_entry_id, policy.can_focus_disabled):
			return _reject(p_entry_id, MenuResult.RejectionReason.ENTRY_NOT_FOCUSABLE)
		focus_changed.emit(previous_focus_id, state.focus_id)
		changed.emit()
	return MenuResult.submitted(p_entry_id)


## 返回条目因何不能满足聚焦或确认要求，可用时返回 NONE。
func _get_unavailable_reason(
	p_entry: MenuEntryState,
	p_allow_disabled_focus: bool,
) -> MenuResult.RejectionReason:
	if p_entry == null:
		return MenuResult.RejectionReason.ENTRY_NOT_FOUND
	if not p_entry.is_visible:
		return MenuResult.RejectionReason.ENTRY_HIDDEN
	if not p_entry.is_enabled and not p_allow_disabled_focus:
		return MenuResult.RejectionReason.ENTRY_DISABLED
	if not p_entry.can_focus:
		return MenuResult.RejectionReason.ENTRY_NOT_FOCUSABLE
	return MenuResult.RejectionReason.NONE


## 在状态修改后按需发出焦点通知，并发出通用变化通知。
func _emit_state_changed(p_previous_focus_id: StringName) -> void:
	if p_previous_focus_id != state.focus_id:
		focus_changed.emit(p_previous_focus_id, state.focus_id)
	changed.emit()


## 创建拒绝结果并发出拒绝通知。
func _reject(
	p_entry_id: StringName,
	p_reason: MenuResult.RejectionReason,
) -> MenuResult:
	var result: MenuResult = MenuResult.rejected(p_entry_id, p_reason)
	action_rejected.emit(p_entry_id, p_reason)
	return result
