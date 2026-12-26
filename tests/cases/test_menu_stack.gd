extends MenuTestCase


##
## 菜单会话栈测试，覆盖压栈、替换、弹出与重入保护。
##


## 记录最近一次工厂收到的上下文。
var _factory_context: MenuContext = null

## 记录最近一次工厂收到的载荷。
var _factory_payload: Variant = null

## 记录动作回调收到的上下文。
var _captured_context: MenuContext = null

## 记录动作回调收到的条目。
var _captured_entry: MenuEntryState = null

## 记录动作回调按顺序收到的条目标识。
var _action_calls: Array[StringName] = []

## 记录重入派发在栈内得到的嵌套结果。
var _nested_result: MenuResult = null

## 记录动作处理期间各栈修改操作的返回值。
var _mutation_results: Array[bool] = []

## 供动作回调访问的当前测试栈。
var _stack: MenuStack = null


## 默认构造使用新的空上下文，空栈派发返回 NONE 且不发出通知。
func test_constructor_and_empty_stack_dispatch() -> void:
	var stack: MenuStack = MenuStack.new()
	expect_not_null(stack.context, "默认构造创建上下文")
	var explicit_context: MenuContext = MenuContext.new()
	var explicit_stack: MenuStack = MenuStack.new(explicit_context)
	expect_true(is_same(explicit_stack.context, explicit_context), "保留显式传入的上下文")
	var log: Dictionary[String, Variant] = _record(explicit_stack)
	expect_eq(explicit_stack.get_depth(), 0, "新栈深度为零")
	expect_true(explicit_stack.is_empty(), "新栈为空")
	expect_null(explicit_stack.get_active_session(), "空栈没有活动会话")
	expect_eq(explicit_stack.get_sessions().size(), 0, "空栈返回空列表")
	expect_eq(explicit_stack.dispatch(null).kind, MenuResult.Kind.NONE, "null 意图返回 NONE")
	expect_eq(
		explicit_stack.dispatch(MenuIntent.confirm()).kind,
		MenuResult.Kind.NONE,
		"空栈派发意图返回 NONE",
	)
	expect_false(explicit_stack.push_session(null), "不能压入 null 会话")
	expect_false(explicit_stack.replace_session(null), "不能替换为 null 会话")
	expect_false(explicit_stack.pop(), "空栈不能弹出")
	expect_false(explicit_stack.clear(), "空栈不能清空")
	expect_eq(log["changed"][0], 0, "失败操作不发出变化通知")
	expect_eq(log["active"].size(), 0, "失败操作不改变活动会话")
	expect_eq(log["rejected"].size(), 0, "空栈派发不算拒绝")


## 压栈与弹栈遵循后进先出，返回下层时保留原会话和焦点。
func test_push_pop_preserves_sessions_and_notifies() -> void:
	var stack: MenuStack = MenuStack.new()
	var main_session: MenuSession = _make_session(&"main", [&"a", &"b"])
	var child_session: MenuSession = _make_session(&"child", [&"c"])
	var log: Dictionary[String, Variant] = _record(stack)
	main_session.set_focus(&"b")
	expect_true(stack.push_session(main_session), "压入主页面成功")
	expect_eq(stack.get_depth(), 1, "压栈后深度为一")
	expect_same(stack.get_active_session(), main_session, "栈顶为主页面")
	expect_eq(log["active"], ["<none>>main"] as Array[String], "通知活动会话由无到主页面")
	expect_eq(log["order"], ["active", "changed"] as Array[String], "先活动会话通知后变化通知")
	expect_eq(log["changed"][0], 1, "压栈发出一次变化通知")
	expect_true(stack.push_session(child_session), "压入子页面成功")
	expect_eq(stack.get_depth(), 2, "再次压栈后深度为二")
	expect_same(stack.get_active_session(), child_session, "栈顶为子页面")
	var sessions: Array[MenuSession] = stack.get_sessions()
	expect_eq(sessions.size(), 2, "读取到两个会话")
	expect_same(sessions[0], main_session, "列表首项为栈底会话")
	expect_same(sessions[1], child_session, "列表末项为栈顶会话")
	sessions.clear()
	expect_eq(stack.get_depth(), 2, "修改返回列表不影响栈内会话")
	expect_eq(
		log["active"][1],
		"main>child",
		"通知活动会话由主页面变为子页面",
	)
	expect_true(stack.pop(), "弹出子页面成功")
	expect_eq(stack.get_depth(), 1, "弹出后深度为一")
	expect_same(stack.get_active_session(), main_session, "恢复原来的主页面对象")
	expect_eq(main_session.state.focus_id, &"b", "主页面焦点保持为压栈前的 b")
	expect_eq(log["active"][2], "child>main", "通知活动会话由子页面恢复为主页面")
	expect_true(stack.pop(), "弹出根页面成功")
	expect_true(stack.is_empty(), "弹出后栈为空")
	expect_null(stack.get_active_session(), "弹出最后会话后没有活动会话")
	expect_eq(log["active"][3], "main><none>", "通知活动会话由主页面变为无")
	expect_eq(log["changed"][0], 4, "两次压栈与两次弹栈各发出一次变化通知")
	expect_false(stack.pop(), "空栈再次弹出失败")
	expect_eq(log["changed"][0], 4, "失败弹出不发通知")


## 重复会话、null 和替换栈顶为下层已有会话都会被拒绝且不改变栈。
func test_duplicate_and_invalid_session_mutations_are_rejected() -> void:
	var stack: MenuStack = MenuStack.new()
	var main_session: MenuSession = _make_session(&"main", [&"a"])
	var child_session: MenuSession = _make_session(&"child", [&"c"])
	expect_true(stack.push_session(main_session), "先压入主页面")
	expect_true(stack.push_session(child_session), "再压入子页面")
	var log: Dictionary[String, Variant] = _record(stack)
	expect_false(stack.push_session(child_session), "不能重复压入已在栈中的当前会话")
	expect_false(stack.push_session(main_session), "不能重复压入已在栈中的下层会话")
	expect_false(stack.replace_session(main_session), "不能替换为仍在栈中的下层会话")
	expect_false(stack.replace_session(child_session), "不能替换为当前栈顶自身")
	expect_false(stack.replace_session(null), "不能替换为 null")
	expect_eq(stack.get_depth(), 2, "失败操作不改变深度")
	expect_same(stack.get_active_session(), child_session, "失败操作不改变栈顶")
	expect_same(stack.get_sessions()[0], main_session, "失败操作不改变下层会话")
	expect_eq(log["changed"][0], 0, "失败操作不发出变化通知")
	expect_eq(log["active"].size(), 0, "失败操作不发出活动会话通知")


## 替换栈顶保留下层，清空栈移除全部会话，两者都发出准确通知。
func test_replace_session_and_clear_notify_active_changes() -> void:
	var stack: MenuStack = MenuStack.new()
	var main_session: MenuSession = _make_session(&"main", [&"a"])
	var child_session: MenuSession = _make_session(&"child", [&"c"])
	var panel_session: MenuSession = _make_session(&"panel", [&"p"])
	expect_false(stack.replace_session(child_session), "空栈不能替换")
	expect_true(stack.push_session(main_session), "先压入主页面")
	var log: Dictionary[String, Variant] = _record(stack)
	expect_true(stack.replace_session(child_session), "用子页面替换栈顶成功")
	expect_eq(stack.get_depth(), 1, "替换不改变深度")
	expect_same(stack.get_active_session(), child_session, "栈顶变为子页面")
	expect_eq(log["active"], ["main>child"] as Array[String], "通知旧栈顶被替换")
	expect_true(stack.replace_session(main_session), "已移出栈的会话可以重新替换进来")
	expect_same(stack.get_active_session(), main_session, "栈顶重新变为主页面")
	expect_eq(log["active"][1], "child>main", "再次通知替换后的活动会话")
	expect_true(stack.push_session(panel_session), "压入第二个会话")
	expect_true(stack.clear(), "清空非空栈成功")
	expect_true(stack.is_empty(), "清空后栈为空")
	expect_eq(log["active"][3], "panel><none>", "清空通知活动会话变为无")
	expect_eq(log["changed"][0], 4, "每次替换、压入与清空各发出一次变化通知")
	expect_false(stack.clear(), "空栈再次清空失败")
	expect_eq(log["changed"][0], 4, "失败清空不发通知")


## 页面创建接口把载荷传给工厂，未注册页面或空栈替换失败且不发通知。
func test_page_factories_receive_payload_and_failures_are_silent() -> void:
	var context: MenuContext = _prepare_context()
	var stack: MenuStack = MenuStack.new(context)
	var log: Dictionary[String, Variant] = _record(stack)
	expect_false(stack.push_page(&"missing"), "未注册页面不能压栈")
	expect_eq(log["changed"][0], 0, "未注册页面不发出通知")
	expect_eq(stack.get_depth(), 0, "未注册页面不改变栈")
	var payload: Dictionary[String, Variant] = {"volume": 7}
	expect_true(stack.push_page(&"main", payload), "已注册页面压栈成功")
	expect_true(is_same(_factory_context, context), "工厂收到栈使用的上下文")
	expect_true(is_same(_factory_payload, payload), "工厂收到相同载荷对象")
	expect_eq(stack.get_active_session().state.page_id, &"main", "活动会话来自 main 工厂")
	expect_eq(log["active"], ["<none>>main"] as Array[String], "通过工厂压栈发出活动通知")
	var replacement_payload: Array[int] = [1, 2, 3]
	expect_false(stack.replace_page(&"missing"), "栈顶不能替换为未注册页面")
	expect_eq(log["active"].size(), 1, "失败替换不发出活动通知")
	expect_true(stack.replace_page(&"panel", replacement_payload), "已注册页面替换栈顶成功")
	expect_true(is_same(_factory_payload, replacement_payload), "替换页面传入正确载荷")
	expect_eq(stack.get_depth(), 1, "替换页面不改变栈深度")
	expect_eq(
		stack.get_active_session().state.page_id,
		&"panel",
		"活动会话来自 panel 工厂",
	)
	var empty_stack: MenuStack = MenuStack.new(context)
	var payload_before: Variant = _factory_payload
	expect_false(empty_stack.replace_page(&"main"), "空栈不能通过页面工厂替换")
	expect_true(is_same(_factory_payload, payload_before), "空栈替换不会调用页面工厂")
	expect_true(stack.push_page(&"child"), "可在面板上再压入子页面")
	expect_eq(stack.get_depth(), 2, "追加子页面后深度为二")
	expect_eq(stack.get_active_session().state.page_id, &"child", "子页面成为活动会话")


## 派发只作用于活动会话，提交后动作收到上下文与栈顶页面中的真实条目。
func test_dispatch_targets_active_and_action_receives_entry() -> void:
	var context: MenuContext = _prepare_context()
	expect_true(context.register_page_action(&"main", &"a", _handle_action_capture), "注册主页面动作")
	expect_true(context.register_page_action(&"child", &"c", _handle_action_capture), "注册子页面动作")
	var stack: MenuStack = MenuStack.new(context)
	expect_true(stack.push_page(&"main"), "压入主页面")
	var main_session: MenuSession = stack.get_active_session()
	expect_true(stack.push_page(&"child"), "压入子页面")
	var child_session: MenuSession = stack.get_active_session()
	var result: MenuResult = stack.dispatch(MenuIntent.move(Vector2i.DOWN))
	expect_eq(result.kind, MenuResult.Kind.NONE, "单条目子页面回绕只回到自身，返回 NONE")
	expect_eq(child_session.state.focus_id, &"c", "子页面焦点保持在 c")
	expect_eq(main_session.state.focus_id, &"a", "下层主页面未收到移动意图")
	expect_eq(_action_calls.size(), 0, "仅移动不调用业务动作")
	result = stack.dispatch(MenuIntent.confirm())
	expect_eq(result.kind, MenuResult.Kind.NONE, "子页面动作返回 NONE")
	expect_eq(_action_calls, [&"c"] as Array[StringName], "执行了子页面 c 的动作")
	expect_true(is_same(_captured_context, context), "动作收到同一个上下文")
	expect_same(_captured_entry, child_session.state.find_entry(&"c"), "动作收到子页面的条目")
	expect_true(stack.pop(), "弹回主页面")
	result = stack.dispatch(MenuIntent.confirm())
	expect_eq(result.kind, MenuResult.Kind.NONE, "主页面动作同样透传 NONE")
	expect_eq(_action_calls, [&"c", &"a"] as Array[StringName], "弹回后执行主页面 a 的动作")
	expect_same(_captured_entry, main_session.state.find_entry(&"a"), "动作收到主页面的条目")


## 提交动作返回 PUSH 时新页面携带载荷入栈，完成后弹栈可恢复旧焦点。
func test_submitted_action_push_preserves_previous_session() -> void:
	var context: MenuContext = _prepare_context()
	expect_true(context.register_page_action(&"main", &"a", _handle_action_push_child), "注册 push 动作")
	var stack: MenuStack = MenuStack.new(context)
	expect_true(stack.push_page(&"main"), "压入主页面")
	var main_session: MenuSession = stack.get_active_session()
	var log: Dictionary[String, Variant] = _record(stack)
	var result: MenuResult = stack.dispatch(MenuIntent.confirm())
	expect_eq(result.kind, MenuResult.Kind.PUSH, "动作返回的 PUSH 作为派发结果透传")
	expect_eq(result.page_id, &"child", "PUSH 结果记录目标页面")
	expect_eq(_action_calls, [&"a"] as Array[StringName], "只调用主页面 a 的动作一次")
	expect_eq(stack.get_depth(), 2, "压入目标页面后深度为二")
	expect_same(stack.get_sessions()[0], main_session, "下层仍是原主页面对象")
	expect_eq(stack.get_active_session().state.page_id, &"child", "活动会话为新建的子页面")
	expect_eq(_factory_payload, {"from": &"a"}, "工厂收到动作给出的载荷")
	expect_true(is_same(_factory_payload, result.payload), "工厂载荷与结果载荷为同一对象")
	expect_eq(log["active"], ["main>child"] as Array[String], "切页发出活动会话变化通知")
	expect_eq(log["changed"][0], 1, "切页发出一次通用变化通知")
	result = stack.dispatch(MenuIntent.cancel())
	expect_eq(result.kind, MenuResult.Kind.CANCEL_REQUESTED, "子页面返回取消请求")
	expect_eq(stack.get_depth(), 1, "取消后只弹出子页面")
	expect_same(stack.get_active_session(), main_session, "恢复原主页面")
	expect_eq(log["active"][1], "child>main", "取消弹栈发出恢复通知")
	expect_eq(main_session.state.focus_id, &"a", "返回后主页面焦点保持原值")
	result = stack.dispatch(MenuIntent.move(Vector2i.DOWN))
	expect_eq(result.kind, MenuResult.Kind.FOCUS_MOVED, "返回后可继续在主页面移动")
	expect_eq(result.entry_id, &"b", "回到主页面后移动到 b")


## 提交动作返回 REPLACE 时只替换栈顶会话，栈底和深度保持不变。
func test_replace_result_replaces_only_active_session() -> void:
	var context: MenuContext = _prepare_context()
	expect_true(context.register_page_action(&"child", &"c", _handle_action_replace_panel), "注册替换动作")
	var stack: MenuStack = MenuStack.new(context)
	expect_true(stack.push_page(&"main"), "压入主页面")
	var main_session: MenuSession = stack.get_active_session()
	expect_true(stack.push_page(&"child"), "压入子页面")
	var old_child: MenuSession = stack.get_active_session()
	var log: Dictionary[String, Variant] = _record(stack)
	var result: MenuResult = stack.dispatch(MenuIntent.confirm())
	expect_eq(result.kind, MenuResult.Kind.REPLACE, "动作返回的 REPLACE 作为派发结果透传")
	expect_eq(result.page_id, &"panel", "REPLACE 结果记录目标页面")
	expect_eq(_action_calls, [&"c"] as Array[StringName], "执行了子页面 c 的动作")
	expect_eq(stack.get_depth(), 2, "替换只改变栈顶，不改变深度")
	var sessions: Array[MenuSession] = stack.get_sessions()
	expect_same(sessions[0], main_session, "栈底主页面保持不变")
	expect_eq(sessions[1].state.page_id, &"panel", "新栈顶为 panel 页面")
	expect_false(is_same(sessions[1], old_child), "旧子页面对象已被替换")
	expect_eq(_factory_payload, {"from": &"c"}, "panel 工厂收到替换结果载荷")
	expect_true(is_same(_factory_payload, result.payload), "替换载荷保持同一对象")
	expect_eq(log["active"], ["child>panel"] as Array[String], "通知活动会话被替换")
	expect_eq(log["changed"][0], 1, "替换发出一次通用变化通知")


## 取消请求在子页面只弹一层，在根页面原样返回给所有者且不清空栈。
func test_cancel_requested_pops_nested_and_root_returns_to_owner() -> void:
	var context: MenuContext = _prepare_context()
	var stack: MenuStack = MenuStack.new(context)
	expect_true(stack.push_page(&"main"), "压入主页面")
	var main_session: MenuSession = stack.get_active_session()
	expect_true(stack.push_page(&"child"), "压入子页面")
	var log: Dictionary[String, Variant] = _record(stack)
	var result: MenuResult = stack.dispatch(MenuIntent.cancel())
	expect_eq(result.kind, MenuResult.Kind.CANCEL_REQUESTED, "子页面取消返回请求结果")
	expect_eq(stack.get_depth(), 1, "子页面取消只弹一层")
	expect_same(stack.get_active_session(), main_session, "恢复主页面")
	expect_eq(log["active"], ["child>main"] as Array[String], "取消弹栈发出恢复通知")
	expect_eq(log["changed"][0], 1, "取消弹栈发出通用变化通知")
	var changed_before: int = log["changed"][0]
	var active_before: int = log["active"].size()
	result = stack.dispatch(MenuIntent.cancel())
	expect_eq(result.kind, MenuResult.Kind.CANCEL_REQUESTED, "根页面取消同样返回请求")
	expect_eq(stack.get_depth(), 1, "根页面不会自行弹出")
	expect_same(stack.get_active_session(), main_session, "根页面会话保持不变")
	expect_eq(log["changed"][0], changed_before, "根页面取消不产生栈变化")
	expect_eq(log["active"].size(), active_before, "根页面取消不产生活动会话通知")
	expect_true(context.register_page_action(&"child", &"c", _handle_action_cancel), "注册返回动作")
	expect_true(stack.push_page(&"child"), "重新压入子页面")
	changed_before = log["changed"][0]
	result = stack.dispatch(MenuIntent.confirm())
	expect_eq(result.kind, MenuResult.Kind.CANCEL_REQUESTED, "动作可返回取消指令")
	expect_eq(stack.get_depth(), 1, "动作的取消指令只弹出子页面")
	expect_same(stack.get_active_session(), main_session, "动作取消后恢复主页面")
	expect_eq(log["changed"][0], changed_before + 1, "动作取消弹栈发出一次变化通知")
	expect_eq(log["active"][log["active"].size() - 1], "child>main", "通知栈顶恢复主页面")


## POP 指令只在嵌套时弹出一层，根页面动作的 POP 原样返回且不改变栈。
func test_pop_results_respect_root_and_nested_boundaries() -> void:
	var context: MenuContext = _prepare_context()
	expect_true(context.register_page_action(&"main", &"a", _handle_action_pop), "注册根页面 pop 动作")
	expect_true(context.register_page_action(&"child", &"c", _handle_action_pop), "注册子页面 pop 动作")
	var stack: MenuStack = MenuStack.new(context)
	expect_true(stack.push_page(&"main"), "压入主页面")
	var main_session: MenuSession = stack.get_active_session()
	expect_true(stack.push_page(&"child"), "压入子页面")
	var log: Dictionary[String, Variant] = _record(stack)
	var result: MenuResult = stack.dispatch(MenuIntent.confirm())
	expect_eq(result.kind, MenuResult.Kind.POP, "子页面动作返回 POP")
	expect_eq(stack.get_depth(), 1, "嵌套时 POP 弹出一层")
	expect_same(stack.get_active_session(), main_session, "POP 后恢复根页面")
	expect_eq(log["active"], ["child>main"] as Array[String], "嵌套 POP 发出恢复通知")
	expect_eq(log["changed"][0], 1, "嵌套 POP 发出一次变化通知")
	var changed_before: int = log["changed"][0]
	result = stack.dispatch(MenuIntent.confirm())
	expect_eq(result.kind, MenuResult.Kind.POP, "根页面动作的 POP 原样返回")
	expect_eq(stack.get_depth(), 1, "根页面的 POP 不清空栈")
	expect_same(stack.get_active_session(), main_session, "根页面会话保持不变")
	expect_eq(log["changed"][0], changed_before, "根页面 POP 不产生栈变化通知")


## 缺失动作和切页失败返回明确拒绝，发出栈级通知但不改变当前页面。
func test_missing_action_and_page_errors_are_rejected_without_mutation() -> void:
	var context: MenuContext = _prepare_context()
	expect_true(context.register_page_action(&"main", &"a", _handle_action_push_missing), "注册失败 push")
	expect_true(
		context.register_page_action(&"main", &"b", _handle_action_replace_missing),
		"注册失败 replace",
	)
	var stack: MenuStack = MenuStack.new(context)
	expect_true(stack.push_page(&"main"), "压入主页面")
	var main_session: MenuSession = stack.get_active_session()
	var log: Dictionary[String, Variant] = _record(stack)
	var result: MenuResult = stack.dispatch(MenuIntent.confirm())
	expect_eq(result.kind, MenuResult.Kind.REJECTED, "PUSH 未注册页面返回 REJECTED")
	expect_eq(result.entry_id, &"missing", "拒绝结果记录未注册的页面标识")
	expect_eq(result.reason, MenuResult.RejectionReason.PAGE_NOT_FOUND, "原因页面未找到")
	expect_eq(
		log["rejected"],
		["missing:%d" % MenuResult.RejectionReason.PAGE_NOT_FOUND] as Array[String],
		"发出栈级拒绝通知",
	)
	expect_eq(log["changed"][0], 0, "切页失败不发出变化通知")
	expect_eq(stack.get_depth(), 1, "切页失败不改变深度")
	expect_same(stack.get_active_session(), main_session, "切页失败不改变活动会话")
	expect_true(main_session.set_focus(&"b"), "移动焦点到 b")
	log = _record(stack)
	result = stack.dispatch(MenuIntent.confirm())
	expect_eq(result.kind, MenuResult.Kind.REJECTED, "REPLACE 未注册页面返回 REJECTED")
	expect_eq(result.entry_id, &"missing_panel", "拒绝结果记录未注册的替换页面标识")
	expect_eq(result.reason, MenuResult.RejectionReason.PAGE_NOT_FOUND, "替换原因为页面未找到")
	expect_eq(log["rejected"].size(), 1, "替换失败发出一次栈级拒绝通知")
	expect_eq(stack.get_depth(), 1, "替换失败不改变深度")
	expect_same(stack.get_active_session(), main_session, "替换失败不改变活动会话")
	expect_true(stack.push_page(&"child"), "压入没有注册动作的子页面")
	log = _record(stack)
	result = stack.dispatch(MenuIntent.confirm())
	expect_eq(result.kind, MenuResult.Kind.REJECTED, "缺失动作返回 REJECTED")
	expect_eq(result.entry_id, &"c", "拒绝记录提交条目 c")
	expect_eq(result.reason, MenuResult.RejectionReason.ACTION_NOT_FOUND, "原因动作未找到")
	expect_eq(
		log["rejected"],
		["c:%d" % MenuResult.RejectionReason.ACTION_NOT_FOUND] as Array[String],
		"缺失动作发出栈级拒绝通知",
	)
	expect_eq(log["active"].size(), 0, "缺失动作不切换页面")
	expect_eq(stack.get_depth(), 2, "缺失动作保持当前深度")
	expect_eq(stack.get_active_session().state.page_id, &"child", "活动会话仍为子页面")


## 动作返回非 MenuResult 或返回拒绝结果时，栈透传或拒绝并只通知一次。
func test_invalid_and_rejected_action_results_emit_notifications() -> void:
	var context: MenuContext = _prepare_context()
	expect_true(context.register_page_action(&"main", &"a", _handle_action_invalid), "注册非法返回动作")
	expect_true(context.register_page_action(&"main", &"b", _handle_action_rejected), "注册拒绝动作")
	var stack: MenuStack = MenuStack.new(context)
	expect_true(stack.push_page(&"main"), "压入主页面")
	var main_session: MenuSession = stack.get_active_session()
	var log: Dictionary[String, Variant] = _record(stack)
	var result: MenuResult = stack.dispatch(MenuIntent.confirm())
	expect_eq(result.kind, MenuResult.Kind.REJECTED, "非 MenuResult 返回值被栈转为拒绝")
	expect_eq(result.entry_id, &"a", "拒绝记录提交条目 a")
	expect_eq(
		result.reason,
		MenuResult.RejectionReason.INVALID_ACTION_RESULT,
		"原因为动作返回值无效",
	)
	expect_eq(
		log["rejected"],
		["a:%d" % MenuResult.RejectionReason.INVALID_ACTION_RESULT] as Array[String],
		"非法动作返回值发出一次栈级拒绝通知",
	)
	expect_eq(log["changed"][0], 0, "非法动作返回值不发出变化通知")
	result = stack.dispatch(MenuIntent.move(Vector2i.DOWN))
	expect_eq(result.kind, MenuResult.Kind.FOCUS_MOVED, "移动到第二个条目 b")
	var changed_before: int = log["changed"][0]
	result = stack.dispatch(MenuIntent.confirm())
	expect_eq(result.kind, MenuResult.Kind.REJECTED, "动作可主动返回拒绝结果")
	expect_eq(result.entry_id, &"b", "透传动作拒绝中的条目标识")
	expect_eq(result.reason, MenuResult.RejectionReason.ENTRY_DISABLED, "透传动作拒绝原因")
	expect_eq(log["rejected"].size(), 2, "动作返回拒绝时额外发出一次通知")
	expect_eq(
		log["rejected"][1],
		"b:%d" % MenuResult.RejectionReason.ENTRY_DISABLED,
		"动作拒绝通知包含条目与原因",
	)
	expect_eq(log["changed"][0], changed_before, "动作拒绝不产生额外变化通知")
	expect_same(stack.get_active_session(), main_session, "拒绝后仍停留在原页面")
	expect_eq(main_session.state.focus_id, &"b", "拒绝不改变当前焦点")


## NONE、FOCUS_MOVED 与 SUBMITTED 动作结果只透传，不再次派发已提交条目。
func test_non_transition_action_results_pass_through_without_redispatch() -> void:
	var context: MenuContext = _prepare_context()
	expect_true(
		context.register_page_action(&"main", &"a", _handle_action_focus_result),
		"注册返回 FOCUS_MOVED 的动作",
	)
	expect_true(
		context.register_page_action(&"main", &"b", _handle_action_resubmit),
		"注册返回 SUBMITTED 的动作",
	)
	var stack: MenuStack = MenuStack.new(context)
	expect_true(stack.push_page(&"main"), "压入主页面")
	var main_session: MenuSession = stack.get_active_session()
	var result: MenuResult = stack.dispatch(MenuIntent.confirm())
	expect_eq(result.kind, MenuResult.Kind.FOCUS_MOVED, "FOCUS_MOVED 动作结果原样返回")
	expect_eq(result.from_id, &"a", "保留 action 结果的原焦点")
	expect_eq(result.entry_id, &"b", "保留 action 结果的新焦点")
	expect_eq(main_session.state.focus_id, &"a", "Stack 不改写 action 声明的焦点状态")
	expect_true(main_session.set_focus(&"b"), "程序把焦点设置到 b")
	_action_calls.clear()
	result = stack.dispatch(MenuIntent.confirm())
	expect_eq(result.kind, MenuResult.Kind.SUBMITTED, "SUBMITTED 动作结果原样返回")
	expect_eq(result.entry_id, &"b", "保留 action 返回的提交条目")
	expect_eq(_action_calls, [&"b"] as Array[StringName], "动作只被调用一次，不会再次处理其结果")
	expect_eq(stack.get_depth(), 1, "返回 SUBMITTED 不自动切页")
	expect_eq(main_session.state.focus_id, &"b", "焦点保持为 b")


## 动作内同步再次派发返回 BUSY，外层动作正常结束且栈随后可继续工作。
func test_reentrant_dispatch_returns_busy_and_outer_finishes() -> void:
	var context: MenuContext = _prepare_context()
	expect_true(context.register_page_action(&"main", &"a", _handle_action_reenter_dispatch), "注册重入动作")
	var stack: MenuStack = MenuStack.new(context)
	expect_true(stack.push_page(&"main"), "压入主页面")
	_stack = stack
	var log: Dictionary[String, Variant] = _record(stack)
	var result: MenuResult = stack.dispatch(MenuIntent.confirm())
	expect_eq(result.kind, MenuResult.Kind.NONE, "外层动作正常返回 NONE")
	expect_not_null(_nested_result, "动作内部的嵌套派发返回结果")
	expect_eq(_nested_result.kind, MenuResult.Kind.REJECTED, "嵌套派发被拒绝")
	expect_eq(_nested_result.entry_id, &"a", "BUSY 拒绝记录嵌套派发时的焦点条目 a")
	expect_eq(_nested_result.reason, MenuResult.RejectionReason.BUSY, "嵌套派发原因为 BUSY")
	expect_eq(
		log["rejected"],
		["a:%d" % MenuResult.RejectionReason.BUSY] as Array[String],
		"栈级 BUSY 发出一次拒绝通知",
	)
	expect_eq(log["changed"][0], 0, "BUSY 不改变状态或通知变化")
	expect_eq(stack.get_depth(), 1, "重入失败不改变栈深度")
	expect_eq(_action_calls, [&"a"] as Array[StringName], "外层动作只执行一次")
	result = stack.dispatch(MenuIntent.move(Vector2i.DOWN))
	expect_eq(result.kind, MenuResult.Kind.FOCUS_MOVED, "外层结束后可以正常派发下一次意图")
	expect_eq(stack.get_active_session().state.focus_id, &"b", "后续移动把焦点更新为 b")
	_stack = null
	_nested_result = null


## 派发期间所有公共栈修改接口都被拒绝，避免动作绕过结果协议改变栈。
func test_stack_mutators_are_blocked_while_dispatch_is_processing() -> void:
	var context: MenuContext = _prepare_context()
	expect_true(
		context.register_page_action(&"child", &"c", _handle_action_try_stack_mutations),
		"注册尝试修改栈的动作",
	)
	var stack: MenuStack = MenuStack.new(context)
	expect_true(stack.push_page(&"main"), "压入主页面")
	expect_true(stack.push_page(&"child"), "压入子页面")
	_stack = stack
	var log: Dictionary[String, Variant] = _record(stack)
	var result: MenuResult = stack.dispatch(MenuIntent.confirm())
	expect_eq(result.kind, MenuResult.Kind.NONE, "动作正常返回 NONE")
	expect_eq(_mutation_results.size(), 6, "动作内尝试了六种公共修改")
	expect_false(_mutation_results[0], "处理期间 push_session 返回 false")
	expect_false(_mutation_results[1], "处理期间 push_page 返回 false")
	expect_false(_mutation_results[2], "处理期间 pop 返回 false")
	expect_false(_mutation_results[3], "处理期间 replace_session 返回 false")
	expect_false(_mutation_results[4], "处理期间 replace_page 返回 false")
	expect_false(_mutation_results[5], "处理期间 clear 返回 false")
	expect_eq(stack.get_depth(), 2, "被阻止的修改不改变栈深度")
	expect_eq(stack.get_sessions()[0].state.page_id, &"main", "栈底仍为主页面")
	expect_eq(stack.get_active_session().state.page_id, &"child", "活动会话仍为子页面")
	expect_eq(log["changed"][0], 0, "被阻止的修改不发出通知")
	expect_eq(log["active"].size(), 0, "被阻止的修改不发出活动会话通知")
	expect_true(stack.pop(), "动作结束后外部可以正常弹出")
	expect_eq(stack.get_active_session().state.page_id, &"main", "弹出后恢复正常主页面")
	_stack = null
	_mutation_results.clear()


## 栈只转发活动会话的焦点、变化与拒绝信号，下层会话静默并在恢复后重新转发。
func test_session_signals_are_forwarded_only_while_session_is_active() -> void:
	var context: MenuContext = _prepare_context()
	var stack: MenuStack = MenuStack.new(context)
	expect_true(stack.push_page(&"main"), "压入主页面")
	var main_session: MenuSession = stack.get_active_session()
	main_session.policy.wrap_navigation = true
	var log: Dictionary[String, Variant] = _record(stack)
	var result: MenuResult = stack.dispatch(MenuIntent.move(Vector2i.DOWN))
	expect_eq(result.kind, MenuResult.Kind.FOCUS_MOVED, "活动主页面移动到 b")
	expect_eq(log["focus"], ["a>b"] as Array[String], "转发活动会话的焦点变化")
	expect_eq(log["changed"][0], 1, "转发一次活动会话变化")
	expect_eq(log["order"], ["focus", "changed"] as Array[String], "转发保持先焦点后变化顺序")
	result = stack.dispatch(MenuIntent.move(Vector2i(1, 1)))
	expect_eq(result.kind, MenuResult.Kind.REJECTED, "非法方向被活动会话拒绝")
	expect_eq(
		log["rejected"],
		["b:%d" % MenuResult.RejectionReason.INVALID_DIRECTION] as Array[String],
		"转发活动会话的拒绝通知",
	)
	expect_eq(log["changed"][0], 1, "拒绝不产生变化通知")
	expect_true(stack.push_page(&"child"), "压入子页面")
	var changed_before: int = log["changed"][0]
	var focus_before: int = log["focus"].size()
	var active_before: int = log["active"].size()
	result = main_session.handle_intent(MenuIntent.move(Vector2i.DOWN))
	expect_eq(result.kind, MenuResult.Kind.FOCUS_MOVED, "直接操作挂起的主页面仍会修改其状态")
	expect_eq(main_session.state.focus_id, &"a", "挂起主页面从 b 回绕到 a")
	expect_eq(log["changed"][0], changed_before, "挂起会话变化不会通过栈转发")
	expect_eq(log["focus"].size(), focus_before, "挂起会话焦点变化不会通过栈转发")
	expect_eq(log["active"].size(), active_before, "挂起会话操作不产生活动通知")
	expect_true(stack.pop(), "弹回主页面并重新连接信号")
	changed_before = log["changed"][0]
	focus_before = log["focus"].size()
	result = main_session.handle_intent(MenuIntent.move(Vector2i.DOWN))
	expect_eq(result.kind, MenuResult.Kind.FOCUS_MOVED, "恢复的会话再次直接移动成功")
	expect_eq(log["changed"][0], changed_before + 1, "恢复后再次转发变化通知")
	expect_eq(log["focus"].size(), focus_before + 1, "恢复后再次转发焦点通知")
	expect_eq(log["focus"][focus_before], "a>b", "恢复后的焦点通知内容正确")


## 栈在变化信号回调中仍然处于处理态，重入派发返回 BUSY 且不破坏外层结果。
func test_reentrant_dispatch_from_change_signal_returns_busy() -> void:
	var context: MenuContext = _prepare_context()
	var stack: MenuStack = MenuStack.new(context)
	expect_true(stack.push_page(&"main"), "压入主页面")
	var log: Dictionary[String, Variant] = _record(stack)
	var reentrant_handler: Callable = (
		func() -> void:
			if _nested_result == null:
				_nested_result = stack.dispatch(MenuIntent.confirm())
	)
	stack.changed.connect(reentrant_handler)
	var result: MenuResult = stack.dispatch(MenuIntent.move(Vector2i.DOWN))
	expect_eq(result.kind, MenuResult.Kind.FOCUS_MOVED, "外层移动仍正常返回 FOCUS_MOVED")
	expect_eq(result.entry_id, &"b", "外层结果记录新焦点 b")
	expect_eq(stack.get_active_session().state.focus_id, &"b", "状态焦点已经更新为 b")
	expect_not_null(_nested_result, "变化信号回调中的派发有返回结果")
	expect_eq(_nested_result.kind, MenuResult.Kind.REJECTED, "变化信号回调中的派发被拒绝")
	expect_eq(_nested_result.reason, MenuResult.RejectionReason.BUSY, "拒绝原因为 BUSY")
	expect_eq(_nested_result.entry_id, &"b", "拒绝记录信号发出时的当前焦点 b")
	expect_eq(log["rejected"].size(), 1, "只发出一次 BUSY 拒绝通知")
	expect_eq(
		log["rejected"][0],
		"b:%d" % MenuResult.RejectionReason.BUSY,
		"BUSY 拒绝通知内容正确",
	)
	stack.changed.disconnect(reentrant_handler)
	_nested_result = null


## 创建注册了 main、child、panel 三个页面工厂的上下文。
func _prepare_context() -> MenuContext:
	var context: MenuContext = MenuContext.new()
	context.register_page(&"main", _create_main_session)
	context.register_page(&"child", _create_child_session)
	context.register_page(&"panel", _create_panel_session)
	return context


## 用指定页面标识和条目列表创建默认线性策略的会话。
func _make_session(p_page_id: StringName, p_entry_ids: Array[StringName]) -> MenuSession:
	var entries: Array[MenuEntryState] = []
	for entry_id: StringName in p_entry_ids:
		entries.append(MenuEntryState.new(entry_id))
	return MenuSession.new(MenuState.new(p_page_id, entries))


## 记录工厂参数并创建 main 页面的两个条目。
func _create_main_session(p_context: MenuContext, p_payload: Variant) -> MenuSession:
	_factory_context = p_context
	_factory_payload = p_payload
	return _make_session(&"main", [&"a", &"b"])


## 记录工厂参数并创建 child 页面的单个条目。
func _create_child_session(p_context: MenuContext, p_payload: Variant) -> MenuSession:
	_factory_context = p_context
	_factory_payload = p_payload
	return _make_session(&"child", [&"c"])


## 记录工厂参数并创建 panel 页面的两个条目。
func _create_panel_session(p_context: MenuContext, p_payload: Variant) -> MenuSession:
	_factory_context = p_context
	_factory_payload = p_payload
	return _make_session(&"panel", [&"p1", &"p2"])


## 动作回调：记录收到的参数并返回 NONE。
func _handle_action_capture(p_context: MenuContext, p_entry: MenuEntryState) -> MenuResult:
	_captured_context = p_context
	_captured_entry = p_entry
	_action_calls.append(p_entry.id)
	return MenuResult.none()


## 动作回调：请求压入 child 页面并携带来源条目标识。
func _handle_action_push_child(_p_context: MenuContext, p_entry: MenuEntryState) -> MenuResult:
	_action_calls.append(p_entry.id)
	return MenuResult.push(&"child", {"from": p_entry.id})


## 动作回调：请求用 panel 页面替换当前页面。
func _handle_action_replace_panel(_p_context: MenuContext, p_entry: MenuEntryState) -> MenuResult:
	_action_calls.append(p_entry.id)
	return MenuResult.replace(&"panel", {"from": p_entry.id})


## 动作回调：请求弹出当前页面。
func _handle_action_pop(_p_context: MenuContext, p_entry: MenuEntryState) -> MenuResult:
	_action_calls.append(p_entry.id)
	return MenuResult.pop()


## 动作回调：请求取消当前页面。
func _handle_action_cancel(_p_context: MenuContext, p_entry: MenuEntryState) -> MenuResult:
	_action_calls.append(p_entry.id)
	return MenuResult.cancel_requested()


## 动作回调：返回一个并非菜单结果的字符串。
func _handle_action_invalid(_p_context: MenuContext, _p_entry: MenuEntryState) -> Variant:
	return "not a menu result"


## 动作回调：返回带自定义原因的拒绝结果。
func _handle_action_rejected(_p_context: MenuContext, p_entry: MenuEntryState) -> MenuResult:
	return MenuResult.rejected(p_entry.id, MenuResult.RejectionReason.ENTRY_DISABLED)


## 动作回调：返回不经栈状态同步的 FOCUS_MOVED 结果以验证透传。
func _handle_action_focus_result(_p_context: MenuContext, p_entry: MenuEntryState) -> MenuResult:
	return MenuResult.focus_moved(p_entry.id, &"b")


## 动作回调：再次返回 SUBMITTED，用于证明栈不会递归派发同一提交。
func _handle_action_resubmit(_p_context: MenuContext, p_entry: MenuEntryState) -> MenuResult:
	_action_calls.append(p_entry.id)
	return MenuResult.submitted(p_entry.id)


## 动作回调：请求压入未注册的 missing 页面。
func _handle_action_push_missing(_p_context: MenuContext, _p_entry: MenuEntryState) -> MenuResult:
	return MenuResult.push(&"missing", {"from": &"a"})


## 动作回调：请求替换为未注册的 missing_panel 页面。
func _handle_action_replace_missing(
	_p_context: MenuContext,
	_p_entry: MenuEntryState,
) -> MenuResult:
	return MenuResult.replace(&"missing_panel", {"from": &"b"})


## 动作回调：在动作执行期间尝试再次派发确认并记录结果。
func _handle_action_reenter_dispatch(
	_p_context: MenuContext,
	p_entry: MenuEntryState,
) -> MenuResult:
	_action_calls.append(p_entry.id)
	_nested_result = _stack.dispatch(MenuIntent.confirm())
	return MenuResult.none()


## 动作回调：在派发期间尝试所有公共栈修改并记录各返回值。
func _handle_action_try_stack_mutations(
	_p_context: MenuContext,
	_p_entry: MenuEntryState,
) -> MenuResult:
	var extra: MenuSession = _make_session(&"extra", [&"x"])
	_mutation_results = []
	_mutation_results.append(_stack.push_session(extra))
	_mutation_results.append(_stack.push_page(&"main"))
	_mutation_results.append(_stack.pop())
	_mutation_results.append(_stack.replace_session(extra))
	_mutation_results.append(_stack.replace_page(&"panel"))
	_mutation_results.append(_stack.clear())
	return MenuResult.none()


## 把栈的活动会话、焦点与拒绝通知格式化为可比较的记录。
func _record(p_stack: MenuStack) -> Dictionary[String, Variant]:
	var changed_count: Array[int] = [0]
	var active_log: Array[String] = []
	var focus_log: Array[String] = []
	var rejected_log: Array[String] = []
	var order: Array[String] = []
	p_stack.changed.connect(
		func() -> void:
			changed_count[0] += 1
			order.append("changed")
	)
	p_stack.active_session_changed.connect(
		func(previous_session: MenuSession, current_session: MenuSession) -> void:
			active_log.append("%s>%s" % [_get_label(previous_session), _get_label(current_session)])
			order.append("active")
	)
	p_stack.focus_changed.connect(
		func(previous_id: StringName, current_id: StringName) -> void:
			focus_log.append("%s>%s" % [previous_id, current_id])
			order.append("focus")
	)
	p_stack.action_rejected.connect(
		func(entry_id: StringName, reason: MenuResult.RejectionReason) -> void:
			rejected_log.append("%s:%d" % [entry_id, reason])
			order.append("rejected")
	)
	return {
		"changed": changed_count,
		"active": active_log,
		"focus": focus_log,
		"rejected": rejected_log,
		"order": order,
	}


## 返回会话页面标识，null 会话显示为 <none>。
func _get_label(p_session: MenuSession) -> String:
	if p_session == null:
		return "<none>"
	return String(p_session.state.page_id)
