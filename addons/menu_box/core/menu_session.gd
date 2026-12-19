@tool
@icon("res://addons/menu_box/icons/menu_session.svg")
class_name MenuSession
extends RefCounted


##
## 单个菜单页面的会话控制器。
##
## 持有页面状态 [member state] 与导航策略 [member policy]，负责校验意图、修复焦点，
## 并同步发出状态通知。通常由 [MenuStack] 持有，并通过 [method handle_intent] 派发意图。[br]
## 意图处理只返回 [MenuResult]，不等待动画、不读取输入设备、不操作视图，
## 也不执行页面切换或业务动作。栈或其他调用方再根据结果决定后续操作。[br]
## 通过本类方法改变状态后，先发 [signal focus_changed]（仅焦点标识变化时），
## 再发 [signal changed]。意图拒绝只发 [signal action_rejected]。[br]
## 所有通知均同步发出，状态类通知在写入后发出。处理意图期间再次调用 [method handle_intent]
## 会得到 BUSY 拒绝。信号回调中不能依赖重入完成下一次意图。[br]
## 构造和查询不发通知。确认与激活不执行动作，取消意图只返回请求。
##


## 页面状态实际写入后发出，不携带变化字段或旧值。[br]
## 焦点标识变化时位于 [signal focus_changed] 之后。确认、取消、无候选、无变化
## 和拒绝不会仅因此发出本信号。正常由 [MenuStack] 转发为栈的 [signal MenuStack.changed]。
signal changed

## 焦点从一个条目标识变为另一个条目标识后发出，新旧标识都可能为空。[br]
## [param previous_id] 是变化前的焦点标识，从无焦点获得焦点时为空标识。[br]
## [param current_id] 是已写入的新焦点标识，清除焦点或无可聚焦条目时为空标识。[br]
## 状态更新后、[signal changed] 之前同步发出。只带标识，不携带条目对象。
signal focus_changed(previous_id: StringName, current_id: StringName)

## [method handle_intent] 拒绝意图后发出，不包含没有候选或没有变化的正常结果。[br]
## [param entry_id] 是拒绝关联的条目标识。无焦点或部分移动拒绝时可能为空。[br]
## [param reason] 是 [enum MenuResult.RejectionReason]，如同步重入的 BUSY、
## 无效方向的 INVALID_DIRECTION，或条目不可用原因。[br]
## 在返回拒绝结果前同步发出。不修改状态，也不发出焦点或变化通知。
signal action_rejected(entry_id: StringName, reason: MenuResult.RejectionReason)


## 当前页面的纯数据状态，由构造参数注入，未传入时新建空 [MenuState]。[br]
## 保存并直接共享原对象，不复制。条目数据与 [member MenuState.focus_id] 都存于此。[br]
## 会话方法会同步写入该对象并修复其焦点。从外部替换引用不会自动修复焦点或发通知。
var state: MenuState

## 当前会话使用的导航策略，由构造参数注入，未传入时使用默认纵向
## [LinearNavigationPolicy]。与 [member state] 一样直接持有原对象而不复制。[br]
## 移动和焦点修复都会读取此策略，运行时修改属性或替换引用会在下一次使用时生效，
## 替换策略本身不发通知。[member NavigationPolicy.can_focus_disabled] 只影响聚焦
## 与焦点修复，确认和激活仍始终拒绝禁用条目。
var policy: NavigationPolicy

## [method handle_intent] 的同步重入保护，初始为 false。[br]
## 处理意图期间为 true，包含同步发出状态通知的期间。嵌套意图据此返回 BUSY。[br]
## 只保护意图入口，不阻止本类的状态设置方法，也不检查空意图。
var _is_processing: bool = false


## 使用指定状态与策略初始化页面会话。
##
## [param p_state] 是会话接管的状态。传 null 时新建空的 [MenuState]，否则直接使用
## 原对象，不复制条目或页面标识。[br]
## [param p_policy] 是导航与焦点修复策略。传 null 时新建使用默认纵向配置的
## [LinearNavigationPolicy]，否则直接使用原对象。[br]
## 构造时以策略的 [member NavigationPolicy.can_focus_disabled] 调用一次
## [method MenuState.ensure_valid_focus]。已有有效焦点则保留，否则按策略补选。[br]
## 这是初始化而非运行时变更，不发出 [signal focus_changed] 或 [signal changed]。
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


## 同步处理一条菜单意图，返回结果但不切页，也不执行业务动作。
##
## [param p_intent] 是要处理的 [MenuIntent]。传 null 直接返回 NONE，不占用或检查
## 重入标志，即使正处于处理中也只返回 NONE，而不会得到 BUSY。[br]
## 处理期间再次调用本方法会立即以当前焦点标识和 BUSY 拒绝，向
## [signal action_rejected] 发出通知后返回拒绝结果，不嵌套处理或改变状态。[br]
## 正常处理时：MOVE 与 FOCUS 改变焦点会返回 FOCUS_MOVED，并同步先发
## [signal focus_changed] 再发 [signal changed]。CONFIRM 校验当前焦点后返回 SUBMITTED。
## ACTIVATE 成功时如有必要先移动焦点，再返回 SUBMITTED。CANCEL 只返回
## CANCEL_REQUESTED，不改变状态或发出通知。[br]
## 校验失败返回 REJECTED 并发出 [signal action_rejected]。没有候选或没有变化返回 NONE，
## 不发出任何通知。返回前重入标志复位。本方法不调用 [MenuStack] 或动作回调。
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


## 设置指定条目的启用标记，并按策略修复焦点。
##
## [param p_entry_id] 是目标条目标识。条目不存在时返回 false，不写状态也不发通知。[br]
## [param p_enabled] 是新的 [member MenuEntryState.is_enabled] 值。与原值相同时返回
## true，不修复焦点也不发通知。[br]
## 值改变时先写入标记，再按策略调用 [method MenuState.ensure_valid_focus]。禁用当前
## 焦点后是否离开该焦点取决于策略。启用条目还可能让原本没有焦点的页面获得焦点。
## 只要标记改变，解析焦点后都会先按需发 [signal focus_changed]，再发
## [signal changed]，最后返回 true。[br]
## 确认与激活仍独立拒绝禁用条目。本方法不触发这两类意图，写失败也不发拒绝信号。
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


## 设置指定条目的可见标记，并按策略修复焦点。
##
## [param p_entry_id] 是目标条目标识。条目不存在时返回 false，不写状态也不发通知。[br]
## [param p_visible] 是新的 [member MenuEntryState.is_visible] 值。与原值相同时返回
## true，不修复焦点也不发通知。[br]
## 值改变时写入标记，再按策略调用 [method MenuState.ensure_valid_focus]。隐藏当前
## 焦点会清除或改选焦点，重新显示条目也可能让原本没有焦点的页面获得焦点。
## 只要标记改变，解析焦点后都会先按需发 [signal focus_changed]，再发
## [signal changed]，最后返回 true。[br]
## 本方法不改变启用或可聚焦标记，写失败也不发出 [signal action_rejected]。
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


## 设置指定条目是否允许获得焦点，并按策略修复焦点。
##
## [param p_entry_id] 是目标条目标识。条目不存在时返回 false，不写状态也不发通知。[br]
## [param p_focusable] 是新的 [member MenuEntryState.can_focus] 值。与原值相同时返回
## true，不修复焦点也不发通知。[br]
## 值改变时写入标记，再按策略调用 [method MenuState.ensure_valid_focus]。当前焦点
## 失去可聚焦资格时会清除或改选焦点，重新设为可聚焦也可能让无焦点页面获得焦点。
## 只要标记改变，解析焦点后都会先按需发 [signal focus_changed]，再发
## [signal changed]，最后返回 true。[br]
## 本方法不改变启用或可见标记，写失败也不发出 [signal action_rejected]。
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


## 设置指定条目的值，不移动焦点，也不调用策略。
##
## [param p_entry_id] 是目标条目标识。条目不存在时返回 false，不写状态也不发通知。[br]
## [param p_value] 是写入 [member MenuEntryState.value] 的新值，可为任意 Variant，
## 对象引用原样保存。与原值用 [code]==[/code] 比较为相等时返回 true，不写状态，
## 也不发通知。[br]
## 值不同时写入，随后只发 [signal changed] 并返回 true。不改焦点，也不发
## [signal action_rejected]。本方法不处理条目类型，也不触发确认或动作。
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


## 设置指定条目的逻辑位置，不移动焦点，也不立即重新选择候选。
##
## [param p_entry_id] 是目标条目标识。条目不存在时返回 false，不写状态也不发通知。[br]
## [param p_position] 是写入 [member MenuEntryState.position] 的新位置。与原值满足
## [method Vector2.is_equal_approx] 时返回 true，不写状态也不发通知。[br]
## 位置不同时写入，随后只发 [signal changed] 并返回 true。不改焦点，也不发
## [signal action_rejected]。导航策略在下一次解析移动候选时读取新位置。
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


## 用给定集合整体替换条目，校验失败时不做修改。
##
## [param p_entries] 是完整的新条目数组，可为空以清空页面。对象引用原样保存。
## [method MenuState.replace_entries] 会拒绝 null 条目、空标识或重复标识，失败时
## 返回 false，不修改条目或焦点，也不发通知。[br]
## 校验通过后按标识保留仍然可用的焦点，否则在原焦点位置附近按策略补选。
## 每次成功替换都会先按需发 [signal focus_changed]，再发 [signal changed]，返回 true。
func replace_entries(p_entries: Array[MenuEntryState]) -> bool:
	var previous_focus_id: StringName = state.focus_id
	if not state.replace_entries(p_entries, policy.can_focus_disabled):
		return false
	_emit_state_changed(previous_focus_id)
	return true


## 新增条目或按标识替换已有条目，并同步修复焦点。
##
## [param p_entry] 是要保存的 [MenuEntryState]，对象引用原样存储。为 null 或标识为空
## 时返回 false，不修改状态也不发通知。已有同标识条目时原位替换，否则追加到末尾。[br]
## 写入后按策略调用 [method MenuState.ensure_valid_focus]：新条目可能补上缺失或失效
## 的焦点，原位替换也可能使当前焦点失效并被清除或改选。每次成功写入都会先按需发
## [signal focus_changed]，再发 [signal changed]，返回 true。
func upsert_entry(p_entry: MenuEntryState) -> bool:
	var previous_focus_id: StringName = state.focus_id
	if not state.upsert_entry(p_entry, policy.can_focus_disabled):
		return false
	_emit_state_changed(previous_focus_id)
	return true


## 按标识移除条目，并同步修复可能失效的焦点。
##
## [param p_entry_id] 是要移除的条目标识。不存在时返回 false，不修改状态也不发通知。[br]
## 成功后按策略调用 [method MenuState.ensure_valid_focus]：移除当前焦点时从原位向后
## 补选，不再有后继则向前查找。随后先按需发 [signal focus_changed]，再发
## [signal changed]，返回 true。本方法不触发拒绝通知或业务动作。
func remove_entry(p_entry_id: StringName) -> bool:
	var previous_focus_id: StringName = state.focus_id
	if not state.remove_entry(p_entry_id, policy.can_focus_disabled):
		return false
	_emit_state_changed(previous_focus_id)
	return true


## 直接设置或清除焦点，成功后按需通知，不自动补选替代焦点。
##
## [param p_entry_id] 是目标条目标识。传空标识直接清除焦点，无论原焦点是否有效。
## 非空目标必须存在、可见、可聚焦，且已启用或允许策略聚焦禁用条目。否则返回 false，
## 不改变状态、不发任何通知，也不发出 [signal action_rejected]。[br]
## 成功时写入焦点并返回 true。焦点标识确实变化才先发 [signal focus_changed]，
## 再发 [signal changed]。设置当前焦点或重复清除空焦点均不发通知。[br]
## 清除后焦点保持为空，直到调用 [method refresh_focus] 或其他方法触发补选。
func set_focus(p_entry_id: StringName) -> bool:
	var previous_focus_id: StringName = state.focus_id
	if not state.set_focus(p_entry_id, policy.can_focus_disabled):
		return false
	if previous_focus_id != state.focus_id:
		_emit_state_changed(previous_focus_id)
	return true


## 按当前策略检查焦点，仅在无效时将其修复为可用条目或空标识。
##
## 状态本身已有效时不做任何事，也不发通知。无效时按策略的禁用焦点规则调用
## [method MenuState.ensure_valid_focus]：优先从当前焦点位置向后查找，再向前查找。
## 焦点不存在时从列表开头查找，没有合格条目则清空焦点。[br]
## 焦点标识发生改变时先发 [signal focus_changed]，再发 [signal changed]，
## 与其它会话写入方法的通知时序一致。本方法不返回结果，也不触发动作。
func refresh_focus() -> void:
	var previous_focus_id: StringName = state.focus_id
	state.ensure_valid_focus(-1, policy.can_focus_disabled)
	if previous_focus_id != state.focus_id:
		_emit_state_changed(previous_focus_id)


## 按标识返回状态中实际保存的条目对象引用，不复制，也不发通知。
##
## [param p_entry_id] 是要查找的条目标识。找不到时返回 null。
func get_entry(p_entry_id: StringName) -> MenuEntryState:
	return state.find_entry(p_entry_id)


## 返回当前焦点标识所指向的条目对象引用，不复制，也不发通知。[br]
## 没有焦点或 [member MenuState.focus_id] 找不到条目时返回 null。本方法不额外校验
## 条目是否仍可见、启用或可聚焦，也不修改状态。
func get_focused_entry() -> MenuEntryState:
	return state.get_focused_entry()


## 处理方向移动意图：校验方向、查询策略候选并更新焦点。
##
## [param p_direction] 是期望移动方向，必须满足 |x| + |y| == 1，否则以当前焦点标识和
## INVALID_DIRECTION 拒绝。四方向合法后再交给当前策略解析。当前没有焦点条目时以
## NO_FOCUS 拒绝。策略返回 null 或返回当前焦点自身时返回 NONE，不发拒绝或变化通知。[br]
## 有不同候选时尝试写入焦点。失败按候选不可用原因拒绝。成功先同步发出
## [signal focus_changed] 与 [signal changed]，再返回记录新旧标识的 FOCUS_MOVED。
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


## 处理直接聚焦意图：校验目标后聚焦并通知，已聚焦时安静返回 NONE。
##
## [param p_entry_id] 是要聚焦的条目标识。调用 [_get_unavailable_reason] 检查目标
## 是否存在、可见、可聚焦以及启用。是否允许禁用条目入选由当前策略决定。校验失败
## 按原因拒绝并发出 [signal action_rejected]。通过校验且已聚焦目标时返回 NONE。[br]
## 否则写入焦点。写入失败时以 ENTRY_NOT_FOCUSABLE 拒绝，写入成功则先发
## [signal focus_changed] 与 [signal changed]，再返回 FOCUS_MOVED。不执行条目动作。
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


## 处理确认当前焦点的意图，只校验并返回提交结果，不修改状态或执行动作。
##
## 没有焦点条目时以空标识和 NO_FOCUS 拒绝。焦点条目必须可见、启用且可聚焦。
## 此处始终不允许禁用条目通过，与策略的禁用聚焦设置无关。校验失败发出
## [signal action_rejected]。通过后返回携带该条目标识的 SUBMITTED。[br]
## 本方法不改变焦点、不发出 [signal changed]，也不调用业务动作。如何处理提交由上层决定。
func _handle_confirm() -> MenuResult:
	var entry: MenuEntryState = state.get_focused_entry()
	if entry == null:
		return _reject(&"", MenuResult.RejectionReason.NO_FOCUS)
	var reason: MenuResult.RejectionReason = _get_unavailable_reason(entry, false)
	if reason != MenuResult.RejectionReason.NONE:
		return _reject(entry.id, reason)
	return MenuResult.submitted(entry.id)


## 处理激活指定条目的意图：必要时先聚焦目标，再返回提交结果，不执行动作。
##
## [param p_entry_id] 是要激活的条目标识。目标必须存在、可见、启用且可聚焦。
## 与确认一样始终不接受禁用条目，即使策略允许禁用焦点。校验失败按原因拒绝并发出
## [signal action_rejected]，且不移动焦点。[br]
## 校验通过后，若目标不是当前焦点，则先用当前策略写入焦点。此时写入失败会以
## ENTRY_NOT_FOCUSABLE 拒绝。焦点变化时先发 [signal focus_changed] 与
## [signal changed]，然后返回携带目标标识的 SUBMITTED。目标已聚焦时安静返回。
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


## 按固定优先级返回条目为何不能聚焦或确认，可用时返回 NONE。
##
## [param p_entry] 是待检查的条目。为 null 时返回 ENTRY_NOT_FOUND。[br]
## [param p_allow_disabled_focus] 为 true 时允许禁用的可见且可聚焦条目通过。
## 它不放宽可见性或 [member MenuEntryState.can_focus]，确认与激活始终传 false。[br]
## 检查顺序为存在、可见、启用（仅在不允许禁用焦点时）、可聚焦。失败返回对应的
## [enum MenuResult.RejectionReason]，全部通过返回 NONE。只读，不修改状态或发通知。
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


## 在状态已写入后统一同步发出变更通知。
##
## [param p_previous_focus_id] 是调用方在写入前保存的旧焦点标识。只有它与当前
## [member MenuState.focus_id] 不同时才发出 [signal focus_changed]，随后总会发出
## [signal changed]。本方法不修改状态、不防重入，也不检查旧标识是否仍指向条目。
func _emit_state_changed(p_previous_focus_id: StringName) -> void:
	if p_previous_focus_id != state.focus_id:
		focus_changed.emit(p_previous_focus_id, state.focus_id)
	changed.emit()


## 创建拒绝结果、同步发出拒绝通知，然后返回该结果。
##
## [param p_entry_id] 写入拒绝结果并传给 [signal action_rejected]，可为空标识。[br]
## [param p_reason] 写入拒绝结果并传给 [signal action_rejected]，由调用方给出具体原因。[br]
## 先同步发信号，再返回新建的 REJECTED [MenuResult]。不修改状态，也不发变化通知。
func _reject(
	p_entry_id: StringName,
	p_reason: MenuResult.RejectionReason,
) -> MenuResult:
	var result: MenuResult = MenuResult.rejected(p_entry_id, p_reason)
	action_rejected.emit(p_entry_id, p_reason)
	return result
