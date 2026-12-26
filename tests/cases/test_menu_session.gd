extends MenuTestCase


##
## 菜单会话测试，覆盖意图处理、状态变更与策略协作。
##


## 构造会话时使用默认空状态和自动布局策略，并按策略修复焦点。
func test_constructor_defaults_and_focus_policy() -> void:
	var empty_session: MenuSession = MenuSession.new()
	expect_eq(empty_session.state.entries.size(), 0, "空会话不带条目")
	expect_eq(empty_session.state.focus_id, &"", "空会话没有焦点")
	expect_true(empty_session.policy is LayoutNavigationPolicy, "默认使用自动布局导航策略")
	var disabled_entry: MenuEntryState = _make_entry(&"disabled")
	disabled_entry.is_enabled = false
	var entries: Array[MenuEntryState] = [disabled_entry, _make_entry(&"enabled")]
	var state: MenuState = MenuState.new(&"page", entries)
	expect_eq(state.focus_id, &"enabled", "默认状态先选中可用条目")
	var policy: LinearNavigationPolicy = LinearNavigationPolicy.new()
	policy.can_focus_disabled = true
	var session: MenuSession = MenuSession.new(state, policy)
	expect_eq(session.state.focus_id, &"enabled", "已有效的焦点不会因构造被重置")
	state.focus_id = &""
	session = MenuSession.new(state, policy)
	expect_eq(session.state.focus_id, &"disabled", "允许禁用焦点时构造会选中首个禁用条目")
	expect_same(session.get_focused_entry(), disabled_entry, "焦点对象与状态一致")


## 方向移动更新焦点并依次发出焦点通知与变化通知。
func test_move_updates_focus_and_emits_notifications() -> void:
	var entries: Array[MenuEntryState] = [_make_entry(&"a"), _make_entry(&"b"), _make_entry(&"c")]
	var session: MenuSession = MenuSession.new(_make_state(entries))
	var log: Dictionary[String, Variant] = _record(session)
	var result: MenuResult = session.handle_intent(MenuIntent.move(Vector2i.DOWN))
	expect_eq(result.kind, MenuResult.Kind.FOCUS_MOVED, "移动结果为 FOCUS_MOVED")
	expect_eq(result.from_id, &"a", "结果记录原焦点 a")
	expect_eq(result.entry_id, &"b", "结果记录新焦点 b")
	expect_eq(session.state.focus_id, &"b", "状态焦点更新为 b")
	expect_eq(log["focus"], ["a>b"] as Array[String], "发出 a 到 b 的焦点通知")
	expect_eq(log["changed"][0], 1, "发出一次变化通知")
	expect_eq(log["order"], ["focus", "changed"] as Array[String], "先焦点通知后变化通知")
	result = session.handle_intent(MenuIntent.move(Vector2i.DOWN))
	expect_eq(result.entry_id, &"c", "再次向下移动到 c")
	expect_eq(session.state.focus_id, &"c", "状态焦点更新为 c")
	var changed_before: int = log["changed"][0]
	result = session.handle_intent(MenuIntent.move(Vector2i.RIGHT))
	expect_eq(result.kind, MenuResult.Kind.NONE, "纵向策略不响应向右且返回 NONE")
	expect_eq(log["changed"][0], changed_before, "没有候选时不发出变化通知")
	expect_eq(log["rejected"].size(), 0, "没有候选不是拒绝")
	result = session.handle_intent(MenuIntent.move(Vector2i.UP))
	expect_eq(result.kind, MenuResult.Kind.FOCUS_MOVED, "向上移动成功")
	expect_eq(result.entry_id, &"b", "向上后焦点回到 b")


## 正常移动会跳过禁用条目并在首尾回绕，且不改动条目数据。
func test_move_wraps_and_skips_disabled_entries() -> void:
	var disabled: MenuEntryState = _make_entry(&"b")
	disabled.is_enabled = false
	var entries: Array[MenuEntryState] = [_make_entry(&"a"), disabled, _make_entry(&"c")]
	var session: MenuSession = MenuSession.new(_make_state(entries))
	session.policy.wrap_navigation = true
	var log: Dictionary[String, Variant] = _record(session)
	var result: MenuResult = session.handle_intent(MenuIntent.move(Vector2i.DOWN))
	expect_eq(result.entry_id, &"c", "向下跳过禁用的 b 到 c")
	result = session.handle_intent(MenuIntent.move(Vector2i.DOWN))
	expect_eq(result.entry_id, &"a", "从 c 向下回绕到 a")
	result = session.handle_intent(MenuIntent.move(Vector2i.UP))
	expect_eq(result.entry_id, &"c", "从 a 向上回绕到 c")
	expect_false(disabled.is_enabled, "移动不会偷偷启用禁用条目")
	expect_eq(log["rejected"].size(), 0, "跳过禁用条目不算拒绝")


## 禁止禁用条目聚焦时，没有可用候选则返回 NONE。
func test_move_with_only_current_focusable_returns_none() -> void:
	var disabled: MenuEntryState = _make_entry(&"b")
	disabled.is_enabled = false
	var entries: Array[MenuEntryState] = [_make_entry(&"a"), disabled]
	var session: MenuSession = MenuSession.new(_make_state(entries))
	var log: Dictionary[String, Variant] = _record(session)
	var result: MenuResult = session.handle_intent(MenuIntent.move(Vector2i.DOWN))
	expect_eq(result.kind, MenuResult.Kind.NONE, "回绕只能回到自身时返回 NONE")
	expect_eq(session.state.focus_id, &"a", "焦点保持在 a")
	expect_eq(log["changed"][0], 0, "没有变化不发出通知")
	expect_eq(log["rejected"].size(), 0, "没有变化不发出拒绝通知")


## 允许禁用焦点时可以先聚焦禁用条目，但确认会被拒绝。
func test_disabled_focus_policy_rejects_confirm() -> void:
	var disabled: MenuEntryState = _make_entry(&"b")
	disabled.is_enabled = false
	var entries: Array[MenuEntryState] = [
		_make_entry(&"a"),
		disabled,
		_make_entry(&"c"),
	]
	var policy: LinearNavigationPolicy = LinearNavigationPolicy.new()
	policy.can_focus_disabled = true
	var session: MenuSession = MenuSession.new(_make_state(entries), policy)
	var log: Dictionary[String, Variant] = _record(session)
	var result: MenuResult = session.handle_intent(MenuIntent.move(Vector2i.DOWN))
	expect_eq(result.kind, MenuResult.Kind.FOCUS_MOVED, "允许禁用焦点时移动到禁用条目")
	expect_eq(session.state.focus_id, &"b", "禁用条目获得焦点")
	result = session.handle_intent(MenuIntent.confirm())
	expect_eq(result.kind, MenuResult.Kind.REJECTED, "确认禁用条目被拒绝")
	expect_eq(result.entry_id, &"b", "拒绝结果记录条目 b")
	expect_eq(result.reason, MenuResult.RejectionReason.ENTRY_DISABLED, "拒绝原因是禁用")
	expect_eq(
		log["rejected"],
		["b:%d" % MenuResult.RejectionReason.ENTRY_DISABLED] as Array[String],
		"发出禁用拒绝通知",
	)
	expect_eq(log["changed"][0], 1, "拒绝不会产生新的状态变化")
	var focused: MenuResult = session.handle_intent(MenuIntent.focus(&"c"))
	expect_eq(focused.kind, MenuResult.Kind.FOCUS_MOVED, "仍可主动聚焦可用条目 c")
	expect_eq(session.state.focus_id, &"c", "焦点移到 c")
	expect_eq(session.handle_intent(MenuIntent.confirm()).kind, MenuResult.Kind.SUBMITTED, "随后确认成功")


## 无效方向与无焦点状态分别被明确拒绝。
func test_move_invalid_direction_and_no_focus() -> void:
	var empty_session: MenuSession = MenuSession.new()
	var log: Dictionary[String, Variant] = _record(empty_session)
	var result: MenuResult = empty_session.handle_intent(MenuIntent.move(Vector2i.DOWN))
	expect_eq(result.kind, MenuResult.Kind.REJECTED, "空页面移动被拒绝")
	expect_eq(result.reason, MenuResult.RejectionReason.NO_FOCUS, "空页面因为没有焦点被拒绝")
	expect_eq(result.entry_id, &"", "无焦点拒绝没有条目标识")
	result = empty_session.handle_intent(MenuIntent.move(Vector2i(1, 1)))
	expect_eq(result.reason, MenuResult.RejectionReason.INVALID_DIRECTION, "对角方向被拒绝")
	expect_eq(result.entry_id, &"", "空页面无效方向仍记录当前空焦点")
	result = empty_session.handle_intent(MenuIntent.move(Vector2i.ZERO))
	expect_eq(result.reason, MenuResult.RejectionReason.INVALID_DIRECTION, "零方向被拒绝")
	expect_eq(log["rejected"].size(), 3, "三次拒绝均发出拒绝通知")
	expect_eq(log["changed"][0], 0, "拒绝不会发出状态变化通知")
	var session: MenuSession = MenuSession.new(_make_state([_make_entry(&"a")]))
	log = _record(session)
	result = session.handle_intent(MenuIntent.move(Vector2i(2, 0)))
	expect_eq(result.reason, MenuResult.RejectionReason.INVALID_DIRECTION, "长度为二的方向被拒绝")
	expect_eq(result.entry_id, &"a", "有焦点时无效方向记录当前焦点")
	expect_eq(
		log["rejected"],
		["a:%d" % MenuResult.RejectionReason.INVALID_DIRECTION] as Array[String],
		"拒绝通知记录条目与原因",
	)


## 直接聚焦有效目标会更新焦点并返回 FOCUS_MOVED。
func test_focus_intent_updates_focus() -> void:
	var entries: Array[MenuEntryState] = [_make_entry(&"a"), _make_entry(&"b"), _make_entry(&"c")]
	var session: MenuSession = MenuSession.new(_make_state(entries))
	var log: Dictionary[String, Variant] = _record(session)
	var result: MenuResult = session.handle_intent(MenuIntent.focus(&"b"))
	expect_eq(result.kind, MenuResult.Kind.FOCUS_MOVED, "直接聚焦返回 FOCUS_MOVED")
	expect_eq(result.from_id, &"a", "记录原焦点 a")
	expect_eq(result.entry_id, &"b", "记录新焦点 b")
	expect_eq(session.state.focus_id, &"b", "状态焦点变为 b")
	expect_eq(log["focus"], ["a>b"] as Array[String], "发出焦点移动通知")
	expect_eq(log["changed"][0], 1, "发出一次变化通知")
	result = session.handle_intent(MenuIntent.focus(&"b"))
	expect_eq(result.kind, MenuResult.Kind.NONE, "聚焦当前条目返回 NONE")
	expect_eq(log["changed"][0], 1, "无变化时不重复通知")


## 直接聚焦对缺失、隐藏、禁聚焦与禁用目标给出准确原因。
func test_focus_intent_rejections() -> void:
	var hidden: MenuEntryState = _make_entry(&"hidden")
	hidden.is_visible = false
	var unfocusable: MenuEntryState = _make_entry(&"unfocusable")
	unfocusable.can_focus = false
	var disabled: MenuEntryState = _make_entry(&"disabled")
	disabled.is_enabled = false
	var entries: Array[MenuEntryState] = [
		_make_entry(&"a"),
		hidden,
		unfocusable,
		disabled,
		_make_entry(&"e"),
	]
	var session: MenuSession = MenuSession.new(_make_state(entries))
	var log: Dictionary[String, Variant] = _record(session)
	var missing: MenuResult = session.handle_intent(MenuIntent.focus(&"missing"))
	expect_eq(missing.kind, MenuResult.Kind.REJECTED, "缺失目标被拒绝")
	expect_eq(missing.reason, MenuResult.RejectionReason.ENTRY_NOT_FOUND, "拒绝原因为条目不存在")
	var hidden_result: MenuResult = session.handle_intent(MenuIntent.focus(&"hidden"))
	expect_eq(hidden_result.reason, MenuResult.RejectionReason.ENTRY_HIDDEN, "隐藏目标被拒绝")
	var focusable_result: MenuResult = session.handle_intent(MenuIntent.focus(&"unfocusable"))
	expect_eq(
		focusable_result.reason,
		MenuResult.RejectionReason.ENTRY_NOT_FOCUSABLE,
		"不可聚焦目标被拒绝",
	)
	var disabled_result: MenuResult = session.handle_intent(MenuIntent.focus(&"disabled"))
	expect_eq(disabled_result.reason, MenuResult.RejectionReason.ENTRY_DISABLED, "禁用目标被拒绝")
	expect_eq(session.state.focus_id, &"a", "所有被拒绝的聚焦都不改变原焦点")
	expect_eq(log["changed"][0], 0, "拒绝不发出变化通知")
	expect_eq(log["focus"].size(), 0, "拒绝不发出焦点通知")
	expect_eq(log["rejected"].size(), 4, "四次拒绝均发出拒绝通知")
	var allow_policy: LinearNavigationPolicy = LinearNavigationPolicy.new()
	allow_policy.can_focus_disabled = true
	var allowed_session: MenuSession = MenuSession.new(_make_state(entries), allow_policy)
	var allowed: MenuResult = allowed_session.handle_intent(MenuIntent.focus(&"disabled"))
	expect_eq(allowed.kind, MenuResult.Kind.FOCUS_MOVED, "允许禁用焦点时可以聚焦禁用目标")
	expect_eq(allowed_session.state.focus_id, &"disabled", "禁用目标获得焦点")
	expect_eq(
		allowed_session.handle_intent(MenuIntent.confirm()).reason,
		MenuResult.RejectionReason.ENTRY_DISABLED,
		"通过 FOCUS 聚焦禁用目标后确认仍被拒绝",
	)


## 确认当前焦点返回 SUBMITTED 且不产生状态通知。
func test_confirm_returns_submitted_without_state_change() -> void:
	var entries: Array[MenuEntryState] = [_make_entry(&"a"), _make_entry(&"b")]
	var session: MenuSession = MenuSession.new(_make_state(entries))
	var log: Dictionary[String, Variant] = _record(session)
	var result: MenuResult = session.handle_intent(MenuIntent.confirm())
	expect_eq(result.kind, MenuResult.Kind.SUBMITTED, "确认可用条目返回 SUBMITTED")
	expect_eq(result.entry_id, &"a", "提交结果记录当前焦点 a")
	expect_eq(result.from_id, &"", "提交结果不记录来源")
	expect_null(result.payload, "提交结果不自行设置负载")
	expect_eq(session.state.focus_id, &"a", "确认不改变焦点")
	expect_eq(log["changed"][0], 0, "确认本身不发出变化通知")
	expect_eq(log["rejected"].size(), 0, "确认可用条目不发出拒绝通知")


## 没有焦点时确认被拒绝，并发出对应通知。
func test_confirm_without_focus_is_rejected() -> void:
	var session: MenuSession = MenuSession.new()
	var log: Dictionary[String, Variant] = _record(session)
	var result: MenuResult = session.handle_intent(MenuIntent.confirm())
	expect_eq(result.kind, MenuResult.Kind.REJECTED, "无焦点确认被拒绝")
	expect_eq(result.reason, MenuResult.RejectionReason.NO_FOCUS, "拒绝原因为无焦点")
	expect_eq(result.entry_id, &"", "无焦点确认没有条目标识")
	expect_eq(
		log["rejected"],
		[":%d" % MenuResult.RejectionReason.NO_FOCUS] as Array[String],
		"拒绝通知条目为空",
	)
	expect_eq(log["changed"][0], 0, "无焦点确认不发出变化通知")


## 激活其他条目先聚焦并返回 SUBMITTED，再次激活已聚焦条目保持安静。
func test_activate_focuses_target_then_submits() -> void:
	var entries: Array[MenuEntryState] = [_make_entry(&"a"), _make_entry(&"b")]
	var session: MenuSession = MenuSession.new(_make_state(entries))
	var log: Dictionary[String, Variant] = _record(session)
	var result: MenuResult = session.handle_intent(MenuIntent.activate(&"b"))
	expect_eq(result.kind, MenuResult.Kind.SUBMITTED, "激活返回 SUBMITTED")
	expect_eq(result.entry_id, &"b", "提交被激活的条目 b")
	expect_eq(session.state.focus_id, &"b", "激活前先把焦点移到 b")
	expect_eq(log["order"], ["focus", "changed"] as Array[String], "激活先发出焦点变化再发出变化通知")
	result = session.handle_intent(MenuIntent.activate(&"b"))
	expect_eq(result.kind, MenuResult.Kind.SUBMITTED, "再次激活已聚焦条目仍返回 SUBMITTED")
	expect_eq(log["changed"][0], 1, "已聚焦条目再次激活不发出额外通知")
	expect_eq(log["rejected"].size(), 0, "成功激活不发出拒绝通知")


## 激活缺失、隐藏、禁聚焦或禁用条目被拒绝且不移动焦点。
func test_activate_rejections_do_not_move_focus() -> void:
	var hidden: MenuEntryState = _make_entry(&"hidden")
	hidden.is_visible = false
	var unfocusable: MenuEntryState = _make_entry(&"unfocusable")
	unfocusable.can_focus = false
	var disabled: MenuEntryState = _make_entry(&"disabled")
	disabled.is_enabled = false
	var entries: Array[MenuEntryState] = [
		_make_entry(&"a"),
		hidden,
		unfocusable,
		disabled,
	]
	var session: MenuSession = MenuSession.new(_make_state(entries))
	var log: Dictionary[String, Variant] = _record(session)
	var result: MenuResult = session.handle_intent(MenuIntent.activate(&"missing"))
	expect_eq(result.reason, MenuResult.RejectionReason.ENTRY_NOT_FOUND, "激活缺失条目被拒绝")
	result = session.handle_intent(MenuIntent.activate(&"hidden"))
	expect_eq(result.reason, MenuResult.RejectionReason.ENTRY_HIDDEN, "激活隐藏条目被拒绝")
	result = session.handle_intent(MenuIntent.activate(&"unfocusable"))
	expect_eq(result.reason, MenuResult.RejectionReason.ENTRY_NOT_FOCUSABLE, "激活不可聚焦条目被拒绝")
	result = session.handle_intent(MenuIntent.activate(&"disabled"))
	expect_eq(result.reason, MenuResult.RejectionReason.ENTRY_DISABLED, "激活禁用条目被拒绝")
	expect_eq(session.state.focus_id, &"a", "拒绝激活不会把焦点移到目标")
	expect_eq(log["changed"][0], 0, "拒绝激活不发出变化通知")
	expect_eq(log["focus"].size(), 0, "拒绝激活不发出焦点通知")
	expect_eq(log["rejected"].size(), 4, "四次拒绝都发出拒绝通知")


## 取消意图原样返回请求，空意图返回 NONE，两者都不修改状态。
func test_cancel_and_null_intent_are_passthrough() -> void:
	var entries: Array[MenuEntryState] = [_make_entry(&"a"), _make_entry(&"b")]
	var session: MenuSession = MenuSession.new(_make_state(entries))
	var log: Dictionary[String, Variant] = _record(session)
	var cancel: MenuResult = session.handle_intent(MenuIntent.cancel())
	expect_eq(cancel.kind, MenuResult.Kind.CANCEL_REQUESTED, "取消意图返回 CANCEL_REQUESTED")
	expect_eq(cancel.entry_id, &"", "取消结果不携带条目标识")
	var none: MenuResult = session.handle_intent(null)
	expect_eq(none.kind, MenuResult.Kind.NONE, "空意图返回 NONE")
	expect_eq(session.state.focus_id, &"a", "取消与空意图都不改变焦点")
	expect_eq(log["changed"][0], 0, "取消与空意图都不发出通知")


## 会话处理意图期间的重入调用被拒绝，结束后可以继续正常处理。
func test_reentrant_handle_intent_is_rejected_as_busy() -> void:
	var entries: Array[MenuEntryState] = [_make_entry(&"a"), _make_entry(&"b")]
	var session: MenuSession = MenuSession.new(_make_state(entries))
	var log: Dictionary[String, Variant] = _record(session)
	var nested_results: Array[MenuResult] = []
	var reentrant_handler: Callable = (
		func(_previous_id: StringName, _current_id: StringName) -> void:
			nested_results.append(session.handle_intent(MenuIntent.confirm()))
	)
	session.focus_changed.connect(reentrant_handler)
	var outer: MenuResult = session.handle_intent(MenuIntent.move(Vector2i.DOWN))
	expect_eq(outer.kind, MenuResult.Kind.FOCUS_MOVED, "外层移动正常完成")
	expect_eq(nested_results.size(), 1, "焦点通知中恰好发生一次重入")
	expect_eq(nested_results[0].kind, MenuResult.Kind.REJECTED, "重入调用被拒绝")
	expect_eq(nested_results[0].reason, MenuResult.RejectionReason.BUSY, "重入拒绝原因为 BUSY")
	expect_eq(log["rejected"].size(), 1, "重入拒绝发出一次拒绝通知")
	expect_eq(session.state.focus_id, &"b", "重入没有提交或破坏外层结果")
	expect_eq(
		session.handle_intent(MenuIntent.confirm()).kind,
		MenuResult.Kind.SUBMITTED,
		"外层处理结束后可以再次处理意图",
	)
	session.focus_changed.disconnect(reentrant_handler)


## 禁用当前焦点条目会在策略不允许时修复到后继，并通知焦点变化。
func test_disable_focused_entry_repairs_focus() -> void:
	var entries: Array[MenuEntryState] = [_make_entry(&"a"), _make_entry(&"b"), _make_entry(&"c")]
	var session: MenuSession = MenuSession.new(_make_state(entries))
	expect_true(session.set_focus(&"b"), "可以程序化聚焦 b")
	expect_eq(session.state.focus_id, &"b", "焦点已设为 b")
	var log: Dictionary[String, Variant] = _record(session)
	expect_true(session.set_entry_enabled(&"b", false), "禁用已有条目成功")
	expect_false(session.get_entry(&"b").is_enabled, "b 的启用标志已更新")
	expect_eq(session.state.focus_id, &"c", "禁用后焦点修复到后继 c")
	expect_eq(log["focus"], ["b>c"] as Array[String], "发出 b 到 c 的焦点通知")
	expect_eq(log["changed"][0], 1, "修复焦点只发出一次变化通知")
	expect_eq(log["order"], ["focus", "changed"] as Array[String], "通知顺序正确")
	expect_false(session.set_entry_enabled(&"missing", false), "禁用不存在条目返回 false")
	expect_true(session.set_entry_enabled(&"c", true), "设置相同启用状态返回 true")
	expect_eq(log["changed"][0], 1, "无效或相同状态的写操作不发出通知")
	var result: MenuResult = session.handle_intent(MenuIntent.confirm())
	expect_eq(result.kind, MenuResult.Kind.SUBMITTED, "修复后的 c 可以正常确认")
	expect_eq(result.entry_id, &"c", "提交的是替代焦点 c")


## 允许禁用焦点时禁用当前条目会保留焦点，但仍发出变化通知。
func test_disable_focused_entry_keeps_focus_when_disabled_focus_allowed() -> void:
	var entries: Array[MenuEntryState] = [_make_entry(&"a"), _make_entry(&"b"), _make_entry(&"c")]
	var policy: LinearNavigationPolicy = LinearNavigationPolicy.new()
	policy.can_focus_disabled = true
	var session: MenuSession = MenuSession.new(_make_state(entries), policy)
	expect_true(session.set_focus(&"b"), "聚焦 b")
	var log: Dictionary[String, Variant] = _record(session)
	expect_true(session.set_entry_enabled(&"b", false), "禁用 b")
	expect_eq(session.state.focus_id, &"b", "允许禁用焦点时 b 保持焦点")
	expect_eq(log["changed"][0], 1, "条目状态变化仍发出变化通知")
	expect_eq(log["focus"].size(), 0, "焦点未变化不发出焦点通知")
	var result: MenuResult = session.handle_intent(MenuIntent.confirm())
	expect_eq(result.kind, MenuResult.Kind.REJECTED, "保留焦点的禁用条目不能确认")
	expect_eq(result.reason, MenuResult.RejectionReason.ENTRY_DISABLED, "确认拒绝原因为禁用")


## 隐藏或改为不可聚焦会按顺序寻找后继或前驱，无效写入不改变状态。
func test_visibility_and_focusable_changes_repair_focus() -> void:
	var entries: Array[MenuEntryState] = [_make_entry(&"a"), _make_entry(&"b"), _make_entry(&"c")]
	var session: MenuSession = MenuSession.new(_make_state(entries))
	expect_true(session.set_focus(&"b"), "先聚焦 b")
	var log: Dictionary[String, Variant] = _record(session)
	expect_true(session.set_entry_visible(&"b", false), "隐藏 b 成功")
	expect_false(session.get_entry(&"b").is_visible, "b 已隐藏")
	expect_eq(session.state.focus_id, &"c", "隐藏焦点条目后移到后继 c")
	expect_eq(log["focus"], ["b>c"] as Array[String], "发出 b 到 c 的焦点通知")
	expect_true(session.set_entry_focusable(&"c", false), "取消 c 的可聚焦标记成功")
	expect_false(session.get_entry(&"c").can_focus, "c 已不可聚焦")
	expect_eq(session.state.focus_id, &"a", "向后没有可用条目时跳过隐藏 b 到前驱 a")
	expect_eq(log["focus"], ["b>c", "c>a"] as Array[String], "再次发出 c 到 a 的焦点通知")
	expect_eq(log["changed"][0], 2, "两次状态变化各发出一次变化通知")
	expect_false(session.set_entry_visible(&"missing", false), "隐藏不存在条目返回 false")
	expect_false(session.set_entry_focusable(&"missing", false), "取消不存在条目的可聚焦返回 false")
	expect_true(session.set_entry_visible(&"b", true), "恢复 b 的可见性")
	expect_true(session.set_entry_focusable(&"c", true), "恢复 c 的可聚焦标记")
	expect_eq(session.state.focus_id, &"a", "恢复其他条目不会主动抢走焦点")
	expect_eq(log["changed"][0], 4, "每次有效写入各发出一次变化通知")
	expect_eq(log["focus"].size(), 2, "恢复条目不产生额外焦点通知")


## 值或位置变化只发出通用变化通知，不改变焦点。
func test_value_and_position_updates_notify_changed_only() -> void:
	var entries: Array[MenuEntryState] = [_make_entry(&"a"), _make_entry(&"b")]
	var session: MenuSession = MenuSession.new(_make_state(entries))
	var log: Dictionary[String, Variant] = _record(session)
	expect_true(session.set_entry_value(&"b", 7), "设置 b 的值成功")
	expect_eq(session.get_entry(&"b").value, 7, "b 的值已更新")
	expect_eq(log["changed"][0], 1, "值变化发出变化通知")
	expect_eq(log["focus"].size(), 0, "值变化不发出焦点通知")
	expect_eq(session.state.focus_id, &"a", "值变化不移动焦点")
	expect_true(session.set_entry_value(&"b", 7), "设置相同值返回 true")
	expect_eq(log["changed"][0], 1, "相同值不重复通知")
	expect_false(session.set_entry_value(&"missing", 1), "设置不存在条目的值返回 false")
	expect_true(session.set_entry_position(&"b", Vector2(10, 20)), "设置 b 的位置成功")
	expect_eq(session.get_entry(&"b").position, Vector2(10, 20), "b 的位置已更新")
	expect_eq(log["changed"][0], 2, "位置变化发出变化通知")
	expect_true(session.set_entry_position(&"b", Vector2(10, 20)), "设置相同位置返回 true")
	expect_eq(log["changed"][0], 2, "相同位置不重复通知")
	expect_false(session.set_entry_position(&"missing", Vector2.ZERO), "设置不存在条目的位置返回 false")
	expect_eq(log["focus"].size(), 0, "位置变化不发出焦点通知")
	expect_eq(log["rejected"].size(), 0, "写操作失败不走意图拒绝信号")


## 整体替换可按标识保留焦点、修复无效焦点，并拒绝非法输入。
func test_replace_entries_preserves_and_repairs_focus() -> void:
	var entries: Array[MenuEntryState] = [_make_entry(&"a"), _make_entry(&"b"), _make_entry(&"c")]
	var session: MenuSession = MenuSession.new(_make_state(entries))
	expect_true(session.set_focus(&"b"), "先聚焦 b")
	var log: Dictionary[String, Variant] = _record(session)
	var b_replacement: MenuEntryState = _make_entry(&"b")
	b_replacement.value = 42
	var d: MenuEntryState = _make_entry(&"d")
	var replacement: Array[MenuEntryState] = [b_replacement, d]
	expect_true(session.replace_entries(replacement), "替换为 [b, d] 成功")
	expect_eq(session.state.get_entry_ids(), [&"b", &"d"] as Array[StringName], "条目标识已替换")
	expect_same(session.get_focused_entry(), b_replacement, "按相同标识 b 保留焦点并指向新对象")
	expect_eq(session.get_focused_entry().value, 42, "新焦点对象携带新数据")
	expect_eq(log["changed"][0], 1, "替换发出一次变化通知")
	expect_eq(log["focus"].size(), 0, "标识仍有效不发出焦点通知")
	var hidden: MenuEntryState = _make_entry(&"hidden")
	hidden.is_visible = false
	var e: MenuEntryState = _make_entry(&"e")
	var f: MenuEntryState = _make_entry(&"f")
	var next_entries: Array[MenuEntryState] = [hidden, e, f]
	expect_true(session.replace_entries(next_entries), "替换为不含 b 的条目成功")
	expect_eq(session.state.focus_id, &"e", "原索引处先找到可用后继 e")
	expect_eq(log["focus"], ["b>e"] as Array[String], "修复焦点时发出焦点通知")
	expect_eq(log["changed"][0], 2, "修复焦点仍只发出一次额外变化通知")
	expect_eq(log["order"], ["changed", "focus", "changed"] as Array[String], "各次通知顺序正确")
	var duplicate_a: MenuEntryState = _make_entry(&"dup")
	var duplicate_b: MenuEntryState = _make_entry(&"dup")
	var invalid: Array[MenuEntryState] = [duplicate_a, duplicate_b]
	expect_false(session.replace_entries(invalid), "含重复标识的替换返回 false")
	expect_eq(session.state.get_entry_ids(), [&"hidden", &"e", &"f"] as Array[StringName], "非法替换不改变条目")
	expect_eq(session.state.focus_id, &"e", "非法替换不改变焦点")
	expect_eq(log["changed"][0], 2, "非法替换不发出通知")
	expect_true(session.replace_entries([]), "允许用空列表清空页面")
	expect_eq(session.state.entries.size(), 0, "页面条目已清空")
	expect_eq(session.state.focus_id, &"", "清空后没有焦点")
	expect_eq(log["focus"], ["b>e", "e>"] as Array[String], "清空时发出焦点清空通知")
	expect_eq(log["changed"][0], 3, "清空页面也发出变化通知")


## 新增条目会在无焦点时自动聚焦，替换当前条目导致失效时会修复焦点。
func test_upsert_entry_adds_replaces_and_repairs_focus() -> void:
	var session: MenuSession = MenuSession.new()
	var log: Dictionary[String, Variant] = _record(session)
	expect_true(session.upsert_entry(_make_entry(&"a")), "空页面新增 a 成功")
	expect_eq(session.state.focus_id, &"a", "空页面获得首个焦点 a")
	expect_eq(log["focus"], [">a"] as Array[String], "发出从空到 a 的焦点通知")
	expect_eq(log["order"], ["focus", "changed"] as Array[String], "新增首个条目先焦点后变化")
	expect_true(session.upsert_entry(_make_entry(&"b")), "追加 b 成功")
	expect_eq(session.state.get_entry_ids(), [&"a", &"b"] as Array[StringName], "新条目追加在末尾")
	expect_eq(session.state.focus_id, &"a", "追加条目不改变焦点")
	expect_eq(log["changed"][0], 2, "追加条目发出变化通知")
	expect_eq(log["focus"].size(), 1, "追加非焦点条目不发出焦点通知")
	var disabled_a: MenuEntryState = _make_entry(&"a")
	disabled_a.is_enabled = false
	expect_true(session.upsert_entry(disabled_a), "按相同标识替换 a 成功")
	expect_same(session.get_entry(&"a"), disabled_a, "a 的原位置被新对象替换")
	expect_eq(session.state.get_entry_ids(), [&"a", &"b"] as Array[StringName], "替换不改变顺序")
	expect_eq(session.state.focus_id, &"b", "新 a 被禁用后焦点修复到后继 b")
	expect_eq(log["focus"], [">a", "a>b"] as Array[String], "替换导致焦点变化时先发出焦点通知")
	expect_eq(log["changed"][0], 3, "替换发出一次变化通知")
	expect_false(session.upsert_entry(null), "null 条目新增失败")
	expect_false(session.upsert_entry(MenuEntryState.new()), "空标识条目新增失败")
	expect_eq(log["changed"][0], 3, "无效新增不发出通知")
	expect_eq(log["focus"].size(), 2, "无效新增不发出焦点通知")


## 移除条目后优先选择原位置后继，找不到时选择前驱。[br]
## 缺失标识返回 false。
func test_remove_entry_repairs_focus_and_reports_missing() -> void:
	var entries: Array[MenuEntryState] = [_make_entry(&"a"), _make_entry(&"b"), _make_entry(&"c")]
	var session: MenuSession = MenuSession.new(_make_state(entries))
	expect_true(session.set_focus(&"b"), "先聚焦 b")
	var log: Dictionary[String, Variant] = _record(session)
	expect_true(session.remove_entry(&"b"), "移除当前焦点 b 成功")
	expect_eq(session.state.get_entry_ids(), [&"a", &"c"] as Array[StringName], "b 已从状态移除")
	expect_eq(session.state.focus_id, &"c", "原位置后继 c 成为焦点")
	expect_eq(log["focus"], ["b>c"] as Array[String], "发出 b 到 c 的焦点通知")
	expect_eq(log["changed"][0], 1, "移除发出一次变化通知")
	expect_false(session.remove_entry(&"missing"), "移除不存在条目返回 false")
	expect_eq(log["changed"][0], 1, "移除失败不发出通知")
	expect_true(session.remove_entry(&"c"), "再移除当前焦点 c 成功")
	expect_eq(session.state.get_entry_ids(), [&"a"] as Array[StringName], "只剩 a")
	expect_eq(session.state.focus_id, &"a", "没有后继时选择前驱 a")
	expect_eq(log["focus"], ["b>c", "c>a"] as Array[String], "发出 c 到 a 的焦点通知")
	expect_eq(log["changed"][0], 2, "第二次移除发出变化通知")
	expect_true(session.set_focus(&"a"), "设置已聚焦条目返回 true")
	expect_eq(log["changed"][0], 2, "设置相同焦点不重复通知")


## 程序化设置焦点会校验目标，可清除焦点并由刷新操作重新选择。
func test_set_focus_clear_and_refresh_focus() -> void:
	var hidden: MenuEntryState = _make_entry(&"hidden")
	hidden.is_visible = false
	var disabled: MenuEntryState = _make_entry(&"disabled")
	disabled.is_enabled = false
	var entries: Array[MenuEntryState] = [
		_make_entry(&"a"),
		_make_entry(&"b"),
		hidden,
		disabled,
	]
	var session: MenuSession = MenuSession.new(_make_state(entries))
	var log: Dictionary[String, Variant] = _record(session)
	expect_true(session.set_focus(&"b"), "聚焦 b 成功")
	expect_eq(session.state.focus_id, &"b", "焦点已设为 b")
	expect_true(session.set_focus(&"b"), "再次设置相同焦点返回 true")
	expect_false(session.set_focus(&"missing"), "聚焦缺失条目返回 false")
	expect_false(session.set_focus(&"hidden"), "聚焦隐藏条目返回 false")
	expect_false(session.set_focus(&"disabled"), "默认不能聚焦禁用条目")
	expect_eq(session.state.focus_id, &"b", "失败的设置不改变焦点")
	expect_eq(log["focus"], ["a>b"] as Array[String], "只有成功且变化时发出焦点通知")
	expect_eq(log["changed"][0], 1, "只有成功变化时发出变化通知")
	expect_true(session.set_focus(&""), "空标识可以清除焦点")
	expect_eq(session.state.focus_id, &"", "焦点已清除")
	expect_eq(log["focus"], ["a>b", "b>"] as Array[String], "清除焦点发出焦点通知")
	expect_eq(log["changed"][0], 2, "清除焦点发出变化通知")
	expect_eq(
		session.handle_intent(MenuIntent.confirm()).reason,
		MenuResult.RejectionReason.NO_FOCUS,
		"清除焦点后确认被拒绝",
	)
	session.refresh_focus()
	expect_eq(session.state.focus_id, &"a", "刷新焦点按策略重新选择首个可用条目 a")
	expect_eq(log["focus"], ["a>b", "b>", ">a"] as Array[String], "刷新修复发出焦点通知")
	expect_eq(log["changed"][0], 3, "刷新修复发出变化通知")
	session.refresh_focus()
	expect_eq(log["changed"][0], 3, "焦点已有效时刷新保持安静")


## 创建带默认布局的条目，可通过返回对象继续调整字段。
func _make_entry(p_id: StringName) -> MenuEntryState:
	return MenuEntryState.new(p_id)


## 使用指定条目创建测试状态。
func _make_state(p_entries: Array[MenuEntryState]) -> MenuState:
	return MenuState.new(&"test", p_entries)


## 连接会话信号并返回用于断言的通知记录。
func _record(p_session: MenuSession) -> Dictionary[String, Variant]:
	var changed_count: Array[int] = [0]
	var focus_log: Array[String] = []
	var rejected_log: Array[String] = []
	var order: Array[String] = []
	p_session.focus_changed.connect(
		func(previous_id: StringName, current_id: StringName) -> void:
			focus_log.append("%s>%s" % [previous_id, current_id])
			order.append("focus")
	)
	p_session.changed.connect(
		func() -> void:
			changed_count[0] += 1
			order.append("changed")
	)
	p_session.action_rejected.connect(
		func(entry_id: StringName, reason: MenuResult.RejectionReason) -> void:
			rejected_log.append("%s:%d" % [entry_id, reason])
			order.append("rejected")
	)
	return {
		"changed": changed_count,
		"focus": focus_log,
		"rejected": rejected_log,
		"order": order,
	}
