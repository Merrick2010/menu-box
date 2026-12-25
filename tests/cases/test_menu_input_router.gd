extends MenuTestCase


##
## 菜单输入路由器测试，覆盖事件到意图的转换与派发顺序。
##


## 记录路由器按顺序生成的意图。
var _generated_intents: Array[MenuIntent] = []

## 记录信号和动作回调的先后顺序。
var _event_log: Array[StringName] = []


## 六个动作名与直接按键默认为空，路由默认启用但没有绑定菜单栈。[br]
## 演示工程仍保留供场景显式引用的输入动作。
func test_defaults_are_empty_and_project_action_map_remains_available() -> void:
	var router: MenuInputRouter = MenuInputRouter.new()
	expect_true(router.enabled, "默认启用路由")
	expect_false(router.mouse_input_enabled, "默认关闭鼠标操作")
	expect_null(router.stack, "默认未绑定菜单栈")
	expect_eq(router.confirm_action, &"", "确认动作名默认为空")
	expect_eq(router.cancel_action, &"", "取消动作名默认为空")
	expect_eq(router.move_up_action, &"", "上移动作名默认为空")
	expect_eq(router.move_down_action, &"", "下移动作名默认为空")
	expect_eq(router.move_left_action, &"", "左移动作名默认为空")
	expect_eq(router.move_right_action, &"", "右移动作名默认为空")
	expect_eq(router.confirm_key, KEY_NONE, "确认直接按键默认为空")
	expect_eq(router.cancel_key, KEY_NONE, "取消直接按键默认为空")
	expect_eq(router.move_up_key, KEY_NONE, "上移直接按键默认为空")
	expect_eq(router.move_down_key, KEY_NONE, "下移直接按键默认为空")
	expect_eq(router.move_left_key, KEY_NONE, "左移直接按键默认为空")
	expect_eq(router.move_right_key, KEY_NONE, "右移直接按键默认为空")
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


## 默认空绑定不会回退到演示工程的输入动作，也不会隐式绑定直接按键。
func test_empty_defaults_do_not_fallback_to_project_actions() -> void:
	_generated_intents.clear()
	var router: MenuInputRouter = MenuInputRouter.new()
	router.intent_generated.connect(_on_intent_generated)
	var action_names: Array[StringName] = [
		&"confirm",
		&"cancel",
		&"move_up",
		&"move_down",
		&"move_left",
		&"move_right",
	]
	for action_name: StringName in action_names:
		expect_false(router.route_event(_make_action_event(action_name)), "默认不响应工程动作 %s" % action_name)
	var builtin_actions: Array[StringName] = [
		&"ui_accept",
		&"ui_cancel",
		&"ui_up",
		&"ui_down",
		&"ui_left",
		&"ui_right",
	]
	for action_name: StringName in builtin_actions:
		expect_false(router.route_event(_make_action_event(action_name)), "默认不响应内置动作 %s" % action_name)
	expect_false(router.route_event(_make_key_event(KEY_Z, true, false)), "默认不响应工程的物理 Z 映射")
	expect_false(router.route_event(_make_key_event(KEY_DOWN, true, false)), "默认不响应工程的物理方向键映射")
	expect_true(_generated_intents.is_empty(), "空绑定不生成任何意图")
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
	_bind_project_actions(router)
	router.intent_generated.connect(_on_intent_generated)
	expect_true(router.route_event(_make_action_event(&"move_down")), "下移动作生成意图")
	expect_eq(session.state.focus_id, &"b", "下移同步驱动会话焦点")
	expect_true(router.route_event(_make_action_event(&"move_up")), "上移动作生成意图")
	expect_eq(session.state.focus_id, &"a", "上移同步驱动会话焦点")
	expect_true(router.route_event(_make_action_event(&"move_right")), "右移动作生成意图")
	expect_true(router.route_event(_make_action_event(&"move_left")), "左移动作生成意图")
	expect_true(router.route_event(_make_action_event(&"confirm")), "确认动作生成意图")
	expect_true(router.route_event(_make_action_event(&"cancel")), "取消动作生成意图")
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
	expect_false(router.route_event(_make_action_event(&"confirm", false)), "释放动作不生成意图")
	expect_false(router.route_event(_make_action_event(&"menu")), "未绑定的按下动作不生成意图")
	expect_false(router.route_event(null), "null 事件不生成意图")
	expect_eq(_generated_intents.size(), 6, "忽略的输入不会发出信号")
	expect_eq(stack.get_depth(), 1, "根页面的取消交由所有者，菜单栈保持不变")
	router.free()


## 工程真实按键映射支持按下，回显、释放与无关按键不会生成意图。
func test_project_key_events_respect_press_echo_and_release() -> void:
	_generated_intents.clear()
	var router: MenuInputRouter = MenuInputRouter.new()
	_bind_project_actions(router)
	router.intent_generated.connect(_on_intent_generated)
	expect_true(router.route_event(_make_key_event(KEY_Z, true, false)), "Z 键按下生成确认意图")
	expect_eq(_generated_intents[0].kind, MenuIntent.Kind.CONFIRM, "Z 映射为确认")
	expect_false(router.route_event(_make_key_event(KEY_Z, true, true)), "按键回显不生成意图")
	expect_false(router.route_event(_make_key_event(KEY_Z, false, false)), "Z 键释放不生成意图")
	expect_true(router.route_event(_make_key_event(KEY_DOWN, true, false)), "下方向键生成意图")
	expect_eq(_generated_intents[1].kind, MenuIntent.Kind.MOVE, "方向键映射为 MOVE")
	expect_eq(_generated_intents[1].direction, Vector2i.DOWN, "方向键方向正确")
	expect_true(router.route_event(_make_key_event(KEY_X, true, false)), "X 键生成取消意图")
	expect_eq(_generated_intents[2].kind, MenuIntent.Kind.CANCEL, "X 映射为取消")
	expect_false(router.route_event(_make_key_event(KEY_Q, true, false)), "无关按键不生成意图")
	expect_eq(_generated_intents.size(), 3, "仅三次有效按键发出信号")
	router.free()


## 动作名可以按属性重绑，禁用后事件与直接提交的意图都不再路由。
func test_rebind_visible_properties_and_disabled_router() -> void:
	_generated_intents.clear()
	var router: MenuInputRouter = MenuInputRouter.new()
	router.mouse_input_enabled = true
	var stack: MenuStack = MenuStack.new()
	var session: MenuSession = _create_session(&"main", [&"a", &"b"])
	expect_true(stack.push_session(session), "测试菜单栈压栈成功")
	router.stack = stack
	router.confirm_action = &"menu"
	router.move_down_action = &"ui_down"
	router.intent_generated.connect(_on_intent_generated)
	expect_false(router.route_event(_make_action_event(&"confirm")), "旧确认动作已解绑")
	expect_true(router.route_event(_make_action_event(&"menu")), "新确认动作生效")
	expect_eq(_generated_intents[0].kind, MenuIntent.Kind.CONFIRM, "重绑后仍生成 CONFIRM")
	expect_false(router.route_event(_make_action_event(&"move_down")), "旧下移动作已解绑")
	expect_true(router.route_event(_make_action_event(&"ui_down")), "新下移动作生效")
	expect_eq(session.state.focus_id, &"b", "重绑后的下移同步驱动焦点")
	expect_eq(_generated_intents.size(), 2, "解绑的旧动作不发出信号")
	router.enabled = false
	expect_false(router.route_event(_make_action_event(&"menu")), "禁用后不处理事件")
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
	router.mouse_input_enabled = true
	var stack: MenuStack = MenuStack.new()
	var session: MenuSession = _create_session(&"main", [&"a", &"b"])
	expect_true(stack.push_session(session), "测试菜单栈压栈成功")
	router.stack = stack
	_bind_project_actions(router)
	router.intent_generated.connect(_on_intent_generated)
	router.mouse_input_enabled = false
	expect_false(router.focus_entry(&"b"), "关闭鼠标后悬停不生成意图")
	expect_false(router.activate_entry(&"b"), "关闭鼠标后点击不生成意图")
	expect_eq(_generated_intents.size(), 0, "被拦截的鼠标操作不发出信号")
	expect_eq(session.state.focus_id, &"a", "被拦截的鼠标操作不改变焦点")
	expect_eq(stack.get_depth(), 1, "被拦截的鼠标操作不改变菜单栈")
	expect_true(router.route_event(_make_key_event(KEY_DOWN, true, false)), "关闭鼠标后方向键仍可路由")
	expect_eq(session.state.focus_id, &"b", "方向键仍同步移动焦点")
	expect_eq(_generated_intents[0].kind, MenuIntent.Kind.MOVE, "方向键仍生成 MOVE")
	expect_true(router.route_event(_make_key_event(KEY_Z, true, false)), "关闭鼠标后确认键仍可路由")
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
	expect_false(router.route_event(_make_key_event(KEY_X, true, false)), "总开关关闭时键盘仍被拦截")
	expect_false(router.route_intent(MenuIntent.cancel()), "总开关关闭时直接意图仍被拦截")
	expect_eq(_generated_intents.size(), 5, "总开关关闭期间不发出意图")
	expect_eq(session.state.focus_id, &"a", "总开关关闭期间不改变焦点")
	router.enabled = true
	router.mouse_input_enabled = false
	expect_true(router.route_event(_make_key_event(KEY_X, true, false)), "总开关恢复后键盘恢复")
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
	router.confirm_action = &"confirm"
	router.cancel_action = &"cancel"
	router.intent_generated.connect(_on_intent_generated)
	expect_true(router.route_event(_make_action_event(&"confirm")), "确认事件路由成功")
	var expected_order: Array[StringName] = [&"intent", &"action"]
	expect_eq(_event_log, expected_order, "先发出意图信号再派发动作")
	router.stack = null
	_event_log.clear()
	expect_true(router.route_event(_make_action_event(&"cancel")), "无栈时取消仍生成意图")
	expect_true(router.route_intent(MenuIntent.move(Vector2i.UP)), "无栈时直接意图仍生成")
	var expected_intents: Array[StringName] = [&"intent", &"intent"]
	expect_eq(_event_log, expected_intents, "无栈时每次路由只发出一次信号")
	expect_eq(stack.get_depth(), 1, "未绑定栈时由路由器生成的意图不改变栈")
	router.free()


## 只配置直接按键即可驱动六种逻辑意图，忽略释放、回显、错误键和设备键位。
func test_direct_keys_generate_all_six_intents() -> void:
	_generated_intents.clear()
	var router: MenuInputRouter = MenuInputRouter.new()
	router.confirm_key = KEY_ENTER
	router.cancel_key = KEY_ESCAPE
	router.move_up_key = KEY_W
	router.move_down_key = KEY_S
	router.move_left_key = KEY_A
	router.move_right_key = KEY_D
	router.intent_generated.connect(_on_intent_generated)
	expect_true(router.route_event(_make_logical_key_event(KEY_W)), "W 直接触发上移")
	expect_eq(_generated_intents[0].kind, MenuIntent.Kind.MOVE, "W 生成 MOVE")
	expect_eq(_generated_intents[0].direction, Vector2i.UP, "W 方向为上")
	expect_true(router.route_event(_make_logical_key_event(KEY_S)), "S 直接触发下移")
	expect_eq(_generated_intents[1].direction, Vector2i.DOWN, "S 方向为下")
	expect_true(router.route_event(_make_logical_key_event(KEY_A)), "A 直接触发左移")
	expect_eq(_generated_intents[2].direction, Vector2i.LEFT, "A 方向为左")
	expect_true(router.route_event(_make_logical_key_event(KEY_D)), "D 直接触发右移")
	expect_eq(_generated_intents[3].direction, Vector2i.RIGHT, "D 方向为右")
	expect_true(router.route_event(_make_logical_key_event(KEY_ENTER)), "Enter 直接触发确认")
	expect_eq(_generated_intents[4].kind, MenuIntent.Kind.CONFIRM, "Enter 生成 CONFIRM")
	expect_true(router.route_event(_make_logical_key_event(KEY_ESCAPE)), "Esc 直接触发取消")
	expect_eq(_generated_intents[5].kind, MenuIntent.Kind.CANCEL, "Esc 生成 CANCEL")
	var shifted_left: InputEventKey = _make_logical_key_event(KEY_A, KEY_Q)
	shifted_left.shift_pressed = true
	expect_true(router.route_event(shifted_left), "逻辑键不受物理键位和 Shift 修饰影响")
	expect_eq(_generated_intents[6].kind, MenuIntent.Kind.MOVE, "Shift+A 仍生成 MOVE")
	expect_eq(_generated_intents[6].direction, Vector2i.LEFT, "Shift+A 仍映射左移")
	expect_false(router.route_event(_make_logical_key_event(KEY_K)), "未绑定的逻辑键不响应")
	expect_false(
		router.route_event(_make_logical_key_event(KEY_ENTER, KEY_ENTER, false)),
		"直接按键释放不响应",
	)
	expect_false(
		router.route_event(_make_logical_key_event(KEY_ENTER, KEY_ENTER, true, true)),
		"直接按键回显不响应",
	)
	expect_false(router.route_event(_make_key_event(KEY_ENTER, true, false)), "只设置物理键码不匹配直接按键")
	expect_false(router.route_event(_make_action_event(&"ui_accept")), "只配置按键时不处理动作事件")
	expect_eq(_generated_intents.size(), 7, "仅七次直接按键按下生成意图")
	router.free()


## 一个逻辑动作的动作名与直接按键可同时配置，分别或共同命中也只路由一次。
func test_action_name_and_direct_key_can_work_together() -> void:
	_generated_intents.clear()
	var router: MenuInputRouter = MenuInputRouter.new()
	router.confirm_action = &"confirm"
	router.confirm_key = KEY_Z
	router.intent_generated.connect(_on_intent_generated)
	expect_true(router.route_event(_make_key_event(KEY_Z, true, false)), "仅命中工程动作名的物理键可确认")
	expect_eq(_generated_intents.size(), 1, "动作名命中生成一个意图")
	expect_eq(_generated_intents[0].kind, MenuIntent.Kind.CONFIRM, "动作名命中生成 CONFIRM")
	expect_true(router.route_event(_make_logical_key_event(KEY_Z)), "仅命中直接按键的逻辑键可确认")
	expect_eq(_generated_intents.size(), 2, "直接按键命中生成一个意图")
	var both: InputEventKey = _make_logical_key_event(KEY_Z, KEY_Z)
	expect_true(router.route_event(both), "同时命中动作名和直接按键仍可确认")
	expect_eq(_generated_intents.size(), 3, "两个槽位同时命中只路由一次")
	expect_eq(_generated_intents[2].kind, MenuIntent.Kind.CONFIRM, "双槽位命中生成 CONFIRM")
	router.confirm_action = &""
	expect_true(router.route_event(both), "清空动作名后直接按键仍有效")
	expect_eq(_generated_intents.size(), 4, "直接按键独立命中再发一个意图")
	expect_false(router.route_event(_make_action_event(&"ui_accept")), "直接按键不转换其他动作事件")
	expect_eq(_generated_intents.size(), 4, "被忽略的动作事件不发出意图")
	router.free()


## 多个逻辑动作绑定同一事件时始终按确认、取消和四向的固定顺序选择首个。
func test_conflicting_bindings_follow_logical_priority() -> void:
	_generated_intents.clear()
	var router: MenuInputRouter = MenuInputRouter.new()
	router.confirm_key = KEY_K
	router.cancel_key = KEY_K
	router.move_up_key = KEY_K
	router.move_down_key = KEY_K
	router.move_left_key = KEY_K
	router.move_right_key = KEY_K
	router.intent_generated.connect(_on_intent_generated)
	var key_k: InputEventKey = _make_logical_key_event(KEY_K)
	expect_true(router.route_event(key_k), "共同绑定的按键生成首个意图")
	expect_eq(_generated_intents.size(), 1, "多动作共同命中只产生一个意图")
	expect_eq(_generated_intents[0].kind, MenuIntent.Kind.CONFIRM, "确认优先于其他逻辑动作")
	router.confirm_key = KEY_NONE
	expect_true(router.route_event(key_k), "移除确认后按键仍可路由")
	expect_eq(_generated_intents[1].kind, MenuIntent.Kind.CANCEL, "取消次优先")
	router.cancel_key = KEY_NONE
	expect_true(router.route_event(key_k), "移除取消后按键仍可路由")
	expect_eq(_generated_intents[2].direction, Vector2i.UP, "上移优先于下、左、右")
	router.move_up_key = KEY_NONE
	expect_true(router.route_event(key_k), "移除上移后按键仍可路由")
	expect_eq(_generated_intents[3].direction, Vector2i.DOWN, "下移优先于左、右")
	router.move_down_key = KEY_NONE
	expect_true(router.route_event(key_k), "移除下移后按键仍可路由")
	expect_eq(_generated_intents[4].direction, Vector2i.LEFT, "左移优先于右移")
	router.move_left_key = KEY_NONE
	expect_true(router.route_event(key_k), "最后只剩右移仍可路由")
	expect_eq(_generated_intents[5].direction, Vector2i.RIGHT, "右移为最后匹配的逻辑动作")
	router.move_right_key = KEY_NONE
	expect_false(router.route_event(key_k), "全部槽位清空后按键不再路由")
	expect_eq(_generated_intents.size(), 6, "优先级验证不产生重复意图")
	router.confirm_key = KEY_Z
	router.move_down_action = &"confirm"
	var z_event: InputEventKey = _make_logical_key_event(KEY_Z, KEY_Z)
	expect_true(router.route_event(z_event), "确认直接按键与更后的动作名同时命中")
	expect_eq(_generated_intents.size(), 7, "跨槽位冲突也只路由一次")
	expect_eq(_generated_intents[6].kind, MenuIntent.Kind.CONFIRM, "确认直接按键优先于下移动作名")
	router.confirm_key = KEY_NONE
	expect_true(router.route_event(z_event), "移除较早的确认按键后下移动作名生效")
	expect_eq(_generated_intents.size(), 8, "剩余的下移动作名生成一个意图")
	expect_eq(_generated_intents[7].kind, MenuIntent.Kind.MOVE, "动作名命中下移逻辑动作")
	expect_eq(_generated_intents[7].direction, Vector2i.DOWN, "动作名命中的方向为下")
	router.free()


## 未注册动作名不报错，清空与改绑即时生效，两个总开关独立控制各入口。
func test_unknown_action_names_and_runtime_binding_updates() -> void:
	_generated_intents.clear()
	var router: MenuInputRouter = MenuInputRouter.new()
	router.intent_generated.connect(_on_intent_generated)
	var unknown: StringName = &"menu_missing_binding_for_test"
	expect_false(InputMap.has_action(unknown), "测试动作名尚未注册")
	router.confirm_action = unknown
	expect_false(router.route_event(_make_action_event(unknown)), "不存在的动作名不命中")
	expect_false(router.route_event(_make_action_event(&"confirm")), "其他动作名不能替代不存在的绑定")
	expect_eq(_generated_intents.size(), 0, "未注册动作名不产生意图")
	router.confirm_action = &"confirm"
	expect_true(router.route_event(_make_action_event(&"confirm")), "改绑到已注册动作名立即生效")
	expect_eq(_generated_intents[0].kind, MenuIntent.Kind.CONFIRM, "改绑的动作名生成 CONFIRM")
	router.confirm_action = &""
	expect_false(router.route_event(_make_action_event(&"confirm")), "清空动作名立即解除对应匹配")
	router.confirm_action = &"confirm"
	router.confirm_key = KEY_F1
	expect_true(router.route_event(_make_logical_key_event(KEY_F1)), "新配置的直接按键立即生效")
	expect_eq(_generated_intents[1].kind, MenuIntent.Kind.CONFIRM, "直接按键生成 CONFIRM")
	router.confirm_key = KEY_F2
	expect_false(router.route_event(_make_logical_key_event(KEY_F1)), "改绑后旧直接按键失效")
	expect_true(router.route_event(_make_logical_key_event(KEY_F2)), "改绑后新直接按键生效")
	expect_eq(_generated_intents.size(), 3, "仅新直接按键追加一个意图")
	router.mouse_input_enabled = false
	expect_true(router.route_event(_make_logical_key_event(KEY_F2)), "关闭鼠标不拦截直接按键")
	expect_eq(_generated_intents.size(), 4, "关闭鼠标时直接按键仍发出意图")
	router.enabled = false
	expect_false(router.route_event(_make_logical_key_event(KEY_F2)), "总开关关闭时直接按键被拦截")
	expect_false(router.route_event(_make_action_event(&"confirm")), "总开关关闭时动作名也被拦截")
	expect_eq(_generated_intents.size(), 4, "总开关关闭期间不发出意图")
	router.enabled = true
	router.mouse_input_enabled = true
	router.confirm_key = KEY_NONE
	expect_false(router.route_event(_make_logical_key_event(KEY_F2)), "清空直接按键立即解除对应匹配")
	expect_true(router.route_event(_make_action_event(&"confirm")), "清空按键不影响已配置的动作名")
	expect_eq(_generated_intents.size(), 5, "保留的动作名仍可生成意图")
	router.confirm_action = &""
	expect_false(router.route_event(_make_action_event(&"confirm")), "动作名与按键都清空后不再命中键盘")
	expect_false(router.route_event(_make_logical_key_event(KEY_F2)), "两槽位清空后旧直接按键也不命中")
	expect_true(router.focus_entry(&"pointer_entry"), "键盘绑定为空不影响鼠标悬停入口")
	expect_eq(_generated_intents.size(), 6, "悬停入口仍生成一个 FOCUS 意图")
	expect_eq(_generated_intents[5].kind, MenuIntent.Kind.FOCUS, "空键盘绑定下生成 FOCUS")
	expect_eq(_generated_intents[5].entry_id, &"pointer_entry", "悬停意图保留目标条目")
	router.free()


## 创建只含指定条目且默认聚焦首项的测试会话。
func _create_session(p_page_id: StringName, p_entry_ids: Array[StringName]) -> MenuSession:
	var entries: Array[MenuEntryState] = []
	for entry_id: StringName in p_entry_ids:
		entries.append(MenuEntryState.new(entry_id))
	var state: MenuState = MenuState.new(p_page_id, entries)
	return MenuSession.new(state)


## 显式绑定演示工程提供的六个输入动作，保持原有集成行为可被单独验证。
func _bind_project_actions(p_router: MenuInputRouter) -> void:
	p_router.confirm_action = &"confirm"
	p_router.cancel_action = &"cancel"
	p_router.move_up_action = &"move_up"
	p_router.move_down_action = &"move_down"
	p_router.move_left_action = &"move_left"
	p_router.move_right_action = &"move_right"


## 创建指定动作和按下状态的输入事件动作。
func _make_action_event(p_action: StringName, p_pressed: bool = true) -> InputEventAction:
	var event: InputEventAction = InputEventAction.new()
	event.action = p_action
	event.pressed = p_pressed
	return event


## 创建带逻辑键码及可选物理键码、按下状态和回显标记的键盘事件。[br]
## 物理键码省略时为零，便于验证只匹配逻辑键码的直接按键。
func _make_logical_key_event(
	p_keycode: Key,
	p_physical_keycode: Key = KEY_NONE,
	p_pressed: bool = true,
	p_echo: bool = false,
) -> InputEventKey:
	var event: InputEventKey = InputEventKey.new()
	event.keycode = p_keycode
	event.physical_keycode = p_physical_keycode
	event.pressed = p_pressed
	event.echo = p_echo
	return event


## 创建指定物理键、按下状态和回显标记的键盘事件。
func _make_key_event(p_keycode: Key, p_pressed: bool, p_echo: bool) -> InputEventKey:
	var event: InputEventKey = InputEventKey.new()
	event.physical_keycode = p_keycode
	event.pressed = p_pressed
	event.echo = p_echo
	return event


## 收集路由器发出的菜单意图，并记录意图信号先于栈派发到达。
func _on_intent_generated(p_intent: MenuIntent) -> void:
	_generated_intents.append(p_intent)
	_event_log.append(&"intent")


## 记录菜单栈已调用测试动作并返回无变化。
func _record_action(p_context: MenuContext, p_entry: MenuEntryState) -> MenuResult:
	_event_log.append(&"action")
	return MenuResult.none()


## 路由开关只在值实际改变时通知展示器，重复赋值不产生多余同步。
func test_pointer_and_enabled_setters_emit_only_on_change() -> void:
	var router: MenuInputRouter = MenuInputRouter.new()
	var pointer_values: Array[bool] = []
	var enabled_values: Array[bool] = []
	router.mouse_input_toggled.connect(func(p_enabled: bool) -> void: pointer_values.append(p_enabled))
	router.enabled_toggled.connect(func(p_enabled: bool) -> void: enabled_values.append(p_enabled))
	router.mouse_input_enabled = false
	router.enabled = true
	expect_true(pointer_values.is_empty(), "默认值重复赋值不发鼠标信号")
	expect_true(enabled_values.is_empty(), "默认值重复赋值不发启用信号")
	router.mouse_input_enabled = true
	router.mouse_input_enabled = true
	router.mouse_input_enabled = false
	expect_eq(pointer_values, [true, false] as Array[bool], "鼠标开关按实际变化依次通知")
	router.enabled = false
	router.enabled = false
	router.enabled = true
	expect_eq(enabled_values, [false, true] as Array[bool], "启用开关按实际变化依次通知")
	router.free()
