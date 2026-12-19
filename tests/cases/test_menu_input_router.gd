extends MenuTestCase


##
## 菜单输入路由器测试，覆盖事件到意图的转换与派发顺序。
##


## 记录路由器按顺序生成的意图。
var _generated_intents: Array[MenuIntent] = []

## 记录信号和动作回调的先后顺序。
var _event_log: Array[StringName] = []


## 默认动作名与工程 InputMap 一致，且默认启用但没有绑定菜单栈。
func test_defaults_and_project_action_map() -> void:
	var router: MenuInputRouter = MenuInputRouter.new()
	expect_true(router.enabled, "默认启用路由")
	expect_true(router.mouse_input_enabled, "默认允许鼠标操作")
	expect_null(router.stack, "默认未绑定菜单栈")
	expect_eq(router.confirm_action, &"confirm", "默认确认动作")
	expect_eq(router.cancel_action, &"cancel", "默认取消动作")
	expect_eq(router.move_up_action, &"move_up", "默认上移动作")
	expect_eq(router.move_down_action, &"move_down", "默认下移动作")
	expect_eq(router.move_left_action, &"move_left", "默认左移动作")
	expect_eq(router.move_right_action, &"move_right", "默认右移动作")
	var action_names: Array[StringName] = [
		&"confirm",
		&"cancel",
		&"move_up",
		&"move_down",
		&"move_left",
		&"move_right",
	]
	for action_name: StringName in action_names:
		expect_true(InputMap.has_action(action_name), "工程包含输入动作 %s" % action_name)
	router.free()


## 六种动作按下时生成对应意图，并同步驱动菜单栈。[br]
## 释放与无关输入被忽略。
func test_action_events_generate_and_dispatch_all_intents() -> void:
	_generated_intents.clear()
	var router: MenuInputRouter = MenuInputRouter.new()
	var stack: MenuStack = MenuStack.new()
	var session: MenuSession = _create_session(&"main", [&"a", &"b", &"c"])
	expect_true(stack.push_session(session), "测试菜单栈压栈成功")
	router.stack = stack
	router.intent_generated.connect(_on_intent_generated_collect)
	expect_true(router.route_event(_action_event(&"move_down")), "下移动作生成意图")
	expect_eq(session.state.focus_id, &"b", "下移同步驱动会话焦点")
	expect_true(router.route_event(_action_event(&"move_up")), "上移动作生成意图")
	expect_eq(session.state.focus_id, &"a", "上移同步驱动会话焦点")
	expect_true(router.route_event(_action_event(&"move_right")), "右移动作生成意图")
	expect_true(router.route_event(_action_event(&"move_left")), "左移动作生成意图")
	expect_true(router.route_event(_action_event(&"confirm")), "确认动作生成意图")
	expect_true(router.route_event(_action_event(&"cancel")), "取消动作生成意图")
	expect_eq(_generated_intents.size(), 6, "六个动作各生成一个意图")
	expect_eq(_generated_intents[0].kind, MenuIntent.Kind.MOVE, "下移动作生成 MOVE")
	expect_eq(_generated_intents[0].direction, Vector2i.DOWN, "下移方向正确")
	expect_eq(_generated_intents[1].kind, MenuIntent.Kind.MOVE, "上移动作生成 MOVE")
	expect_eq(_generated_intents[1].direction, Vector2i.UP, "上移方向正确")
	expect_eq(_generated_intents[2].kind, MenuIntent.Kind.MOVE, "右移动作生成 MOVE")
	expect_eq(_generated_intents[2].direction, Vector2i.RIGHT, "右移方向正确")
	expect_eq(_generated_intents[3].kind, MenuIntent.Kind.MOVE, "左移动作生成 MOVE")
	expect_eq(_generated_intents[3].direction, Vector2i.LEFT, "左移方向正确")
	expect_eq(_generated_intents[4].kind, MenuIntent.Kind.CONFIRM, "确认动作生成 CONFIRM")
	expect_eq(_generated_intents[5].kind, MenuIntent.Kind.CANCEL, "取消动作生成 CANCEL")
	expect_false(router.route_event(_action_event(&"confirm", false)), "释放动作不生成意图")
	expect_false(router.route_event(_action_event(&"menu")), "未绑定的按下动作不生成意图")
	expect_false(router.route_event(null), "null 事件不生成意图")
	expect_eq(_generated_intents.size(), 6, "忽略的输入不会发出信号")
	expect_eq(stack.get_depth(), 1, "根页面的取消交由所有者，菜单栈保持不变")
	router.free()


## 工程真实按键映射支持按下，回显、释放与无关按键不会生成意图。
func test_project_key_events_respect_press_echo_and_release() -> void:
	_generated_intents.clear()
	var router: MenuInputRouter = MenuInputRouter.new()
	router.intent_generated.connect(_on_intent_generated_collect)
	expect_true(router.route_event(_key_event(KEY_Z, true, false)), "Z 键按下生成确认意图")
	expect_eq(_generated_intents[0].kind, MenuIntent.Kind.CONFIRM, "Z 映射为确认")
	expect_false(router.route_event(_key_event(KEY_Z, true, true)), "按键回显不生成意图")
	expect_false(router.route_event(_key_event(KEY_Z, false, false)), "Z 键释放不生成意图")
	expect_true(router.route_event(_key_event(KEY_DOWN, true, false)), "下方向键生成意图")
	expect_eq(_generated_intents[1].kind, MenuIntent.Kind.MOVE, "方向键映射为 MOVE")
	expect_eq(_generated_intents[1].direction, Vector2i.DOWN, "方向键方向正确")
	expect_true(router.route_event(_key_event(KEY_X, true, false)), "X 键生成取消意图")
	expect_eq(_generated_intents[2].kind, MenuIntent.Kind.CANCEL, "X 映射为取消")
	expect_false(router.route_event(_key_event(KEY_Q, true, false)), "无关按键不生成意图")
	expect_eq(_generated_intents.size(), 3, "仅三次有效按键发出信号")
	router.free()


## 动作名可以按属性重绑，禁用后事件与直接提交的意图都不再路由。
func test_rebind_visible_properties_and_disabled_router() -> void:
	_generated_intents.clear()
	var router: MenuInputRouter = MenuInputRouter.new()
	var stack: MenuStack = MenuStack.new()
	var session: MenuSession = _create_session(&"main", [&"a", &"b"])
	expect_true(stack.push_session(session), "测试菜单栈压栈成功")
	router.stack = stack
	router.confirm_action = &"menu"
	router.move_down_action = &"ui_down"
	router.intent_generated.connect(_on_intent_generated_collect)
	expect_false(router.route_event(_action_event(&"confirm")), "旧确认动作已解绑")
	expect_true(router.route_event(_action_event(&"menu")), "新确认动作生效")
	expect_eq(_generated_intents[0].kind, MenuIntent.Kind.CONFIRM, "重绑后仍生成 CONFIRM")
	expect_false(router.route_event(_action_event(&"move_down")), "旧下移动作已解绑")
	expect_true(router.route_event(_action_event(&"ui_down")), "新下移动作生效")
	expect_eq(session.state.focus_id, &"b", "重绑后的下移同步驱动焦点")
	expect_eq(_generated_intents.size(), 2, "解绑的旧动作不发出信号")
	router.enabled = false
	expect_false(router.route_event(_action_event(&"menu")), "禁用后不处理事件")
	expect_false(router.route_intent(MenuIntent.cancel()), "禁用后不路由直接意图")
	expect_false(router.focus_entry(&"a"), "禁用后不路由悬停聚焦")
	expect_false(router.activate_entry(&"a"), "禁用后不路由点击激活")
	expect_eq(_generated_intents.size(), 2, "禁用期间不发出信号")
	expect_eq(session.state.focus_id, &"b", "禁用期间不改变焦点")
	router.enabled = true
	expect_true(router.focus_entry(&"a"), "启用后悬停聚焦路由成功")
	expect_eq(session.state.focus_id, &"a", "悬停意图同步聚焦目标")
	expect_eq(_generated_intents[2].kind, MenuIntent.Kind.FOCUS, "悬停生成 FOCUS")
	expect_eq(_generated_intents[2].entry_id, &"a", "悬停意图携带条目标识")
	expect_true(router.activate_entry(&"b"), "启用后点击激活路由成功")
	expect_eq(_generated_intents[3].kind, MenuIntent.Kind.ACTIVATE, "点击生成 ACTIVATE")
	expect_eq(_generated_intents[3].entry_id, &"b", "点击意图携带条目标识")
	expect_eq(session.state.focus_id, &"b", "激活同步聚焦目标")
	expect_true(router.route_intent(MenuIntent.cancel()), "直接意图可路由")
	expect_eq(_generated_intents[4].kind, MenuIntent.Kind.CANCEL, "直接取消意图保持类型")
	expect_false(router.route_intent(null), "null 意图不路由")
	expect_eq(stack.get_depth(), 1, "根页面的取消交由所有者，菜单栈保持不变")
	router.free()


## 关闭鼠标只拦截指针入口，键盘、直接意图和运行时恢复都保持可用。
func test_mouse_input_toggle_blocks_pointer_only() -> void:
	_generated_intents.clear()
	var router: MenuInputRouter = MenuInputRouter.new()
	var stack: MenuStack = MenuStack.new()
	var session: MenuSession = _create_session(&"main", [&"a", &"b"])
	expect_true(stack.push_session(session), "测试菜单栈压栈成功")
	router.stack = stack
	router.intent_generated.connect(_on_intent_generated_collect)
	router.mouse_input_enabled = false
	expect_false(router.focus_entry(&"b"), "关闭鼠标后悬停不生成意图")
	expect_false(router.activate_entry(&"b"), "关闭鼠标后点击不生成意图")
	expect_eq(_generated_intents.size(), 0, "被拦截的鼠标操作不发出信号")
	expect_eq(session.state.focus_id, &"a", "被拦截的鼠标操作不改变焦点")
	expect_eq(stack.get_depth(), 1, "被拦截的鼠标操作不改变菜单栈")
	expect_true(router.route_event(_key_event(KEY_DOWN, true, false)), "关闭鼠标后方向键仍可路由")
	expect_eq(session.state.focus_id, &"b", "方向键仍同步移动焦点")
	expect_eq(_generated_intents[0].kind, MenuIntent.Kind.MOVE, "方向键仍生成 MOVE")
	expect_true(router.route_event(_key_event(KEY_Z, true, false)), "关闭鼠标后确认键仍可路由")
	expect_eq(_generated_intents[1].kind, MenuIntent.Kind.CONFIRM, "确认键仍生成 CONFIRM")
	expect_true(router.route_intent(MenuIntent.focus(&"a")), "关闭鼠标后直接意图仍可路由")
	expect_eq(session.state.focus_id, &"a", "直接意图仍同步聚焦目标")
	expect_eq(_generated_intents[2].kind, MenuIntent.Kind.FOCUS, "直接意图仍生成 FOCUS")
	router.mouse_input_enabled = true
	expect_true(router.focus_entry(&"b"), "重新允许鼠标后悬停恢复")
	expect_eq(session.state.focus_id, &"b", "恢复后的悬停正常移动焦点")
	expect_true(router.activate_entry(&"a"), "重新允许鼠标后点击恢复")
	expect_eq(session.state.focus_id, &"a", "恢复后的点击正常聚焦目标")
	router.enabled = false
	router.mouse_input_enabled = true
	expect_false(router.focus_entry(&"b"), "总开关关闭时鼠标悬停仍被拦截")
	expect_false(router.activate_entry(&"b"), "总开关关闭时鼠标点击仍被拦截")
	expect_false(router.route_event(_key_event(KEY_X, true, false)), "总开关关闭时键盘仍被拦截")
	expect_false(router.route_intent(MenuIntent.cancel()), "总开关关闭时直接意图仍被拦截")
	expect_eq(_generated_intents.size(), 5, "总开关关闭期间不发出意图")
	expect_eq(session.state.focus_id, &"a", "总开关关闭期间不改变焦点")
	router.enabled = true
	router.mouse_input_enabled = false
	expect_true(router.route_event(_key_event(KEY_X, true, false)), "总开关恢复后键盘恢复")
	expect_eq(_generated_intents[5].kind, MenuIntent.Kind.CANCEL, "恢复后的取消键生成 CANCEL")
	expect_false(router.focus_entry(&"b"), "总开关恢复不自动打开鼠标开关")
	expect_eq(session.state.focus_id, &"a", "恢复键盘后原焦点保持不变")
	router.free()


## 路由先发出意图信号再交给栈派发。[br]
## 没有绑定栈时仍能单独观察意图。
func test_signal_precedes_dispatch_and_works_without_stack() -> void:
	_event_log.clear()
	var context: MenuContext = MenuContext.new()
	expect_true(context.register_action(&"a", _record_action), "注册测试动作成功")
	var stack: MenuStack = MenuStack.new(context)
	var session: MenuSession = _create_session(&"main", [&"a"])
	expect_true(session.set_focus(&"a"), "显式聚焦动作条目")
	expect_true(stack.push_session(session), "测试菜单栈压栈成功")
	var router: MenuInputRouter = MenuInputRouter.new()
	router.stack = stack
	router.intent_generated.connect(_on_intent_generated_log)
	expect_true(router.route_event(_action_event(&"confirm")), "确认事件路由成功")
	var expected_order: Array[StringName] = [&"intent", &"action"]
	expect_eq(_event_log, expected_order, "先发出意图信号再派发动作")
	router.stack = null
	_event_log.clear()
	expect_true(router.route_event(_action_event(&"cancel")), "无栈时取消仍生成意图")
	expect_true(router.route_intent(MenuIntent.move(Vector2i.UP)), "无栈时直接意图仍生成")
	var expected_intents: Array[StringName] = [&"intent", &"intent"]
	expect_eq(_event_log, expected_intents, "无栈时每次路由只发出一次信号")
	expect_eq(stack.get_depth(), 1, "未绑定栈时由路由器生成的意图不改变栈")
	router.free()


## 创建只含指定条目且默认聚焦首项的测试会话。
func _create_session(p_page_id: StringName, p_entry_ids: Array[StringName]) -> MenuSession:
	var entries: Array[MenuEntryState] = []
	for entry_id: StringName in p_entry_ids:
		entries.append(MenuEntryState.new(entry_id))
	var state: MenuState = MenuState.new(p_page_id, entries)
	return MenuSession.new(state)


## 创建指定动作和按下状态的输入事件动作。
func _action_event(p_action: StringName, p_pressed: bool = true) -> InputEventAction:
	var event: InputEventAction = InputEventAction.new()
	event.action = p_action
	event.pressed = p_pressed
	return event


## 创建指定物理键、按下状态和回显标记的键盘事件。
func _key_event(p_keycode: Key, p_pressed: bool, p_echo: bool) -> InputEventKey:
	var event: InputEventKey = InputEventKey.new()
	event.physical_keycode = p_keycode
	event.pressed = p_pressed
	event.echo = p_echo
	return event


## 收集路由器发出的菜单意图。
func _on_intent_generated_collect(p_intent: MenuIntent) -> void:
	_generated_intents.append(p_intent)


## 记录路由器发出了意图信号。
func _on_intent_generated_log(p_intent: MenuIntent) -> void:
	_event_log.append(&"intent")


## 记录菜单栈已调用测试动作并返回无变化。
func _record_action(p_context: MenuContext, p_entry: MenuEntryState) -> MenuResult:
	_event_log.append(&"action")
	return MenuResult.none()
