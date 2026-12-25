extends MenuTestCase


##
## 菜单展示器测试，覆盖条目视图工厂、焦点显示与拒绝反馈。
##


## 记录自定义工厂收到的条目 id 顺序。
var _factory_calls: Array[StringName] = []

## 记录被拒绝反馈携带的条目标识。
var _feedback_entry_ids: Array[StringName] = []

## 记录被拒绝反馈携带的原因。
var _feedback_reasons: Array[MenuResult.RejectionReason] = []

## 记录动作回调实际收到的条目 id。
var _action_calls: Array[StringName] = []


## 默认视图按条目顺序建立，并正确显示文本、值、可见性、可用性与焦点。
func test_default_views_reflect_state_and_order() -> void:
	var volume: MenuEntryState = _make_entry(
		&"volume",
		&"slider",
		0.75,
		"音量",
		"75%",
	)
	var music: MenuEntryState = _make_entry(
		&"music",
		&"toggle",
		true,
		"音乐",
		"开",
	)
	var hidden: MenuEntryState = _make_entry(&"hidden", &"button", null, "隐藏条目")
	hidden.is_visible = false
	var disabled: MenuEntryState = _make_entry(&"disabled", &"button", null, "禁用条目")
	disabled.is_enabled = false
	var raw: MenuEntryState = MenuEntryState.new(&"raw", &"button", 7)
	raw.metadata[&"value_text"] = ""
	var entries: Array[MenuEntryState] = [volume, music, hidden, disabled, raw]
	var session: MenuSession = _create_session(&"settings", entries)
	expect_true(session.set_focus(&"volume"), "显式聚焦音量条目")
	var stack: MenuStack = MenuStack.new()
	expect_true(stack.push_session(session), "测试菜单栈压栈成功")
	var container: Control = Control.new()
	var presenter: MenuPresenter = MenuPresenter.new()
	var views_needing_free: Array[Control] = []
	presenter.bind(stack, null, container)
	var volume_view: Control = _track_view(presenter.get_view(&"volume"), views_needing_free)
	var music_view: Control = _track_view(presenter.get_view(&"music"), views_needing_free)
	var hidden_view: Control = _track_view(presenter.get_view(&"hidden"), views_needing_free)
	var disabled_view: Control = _track_view(presenter.get_view(&"disabled"), views_needing_free)
	var raw_view: Control = _track_view(presenter.get_view(&"raw"), views_needing_free)
	expect_true(volume_view is MenuEntryViewDefault, "默认工厂返回 MenuEntryViewDefault")
	expect_true(music_view is MenuEntryViewDefault, "第二个条目也使用默认视图")
	expect_true(hidden_view is MenuEntryViewDefault, "隐藏条目仍有受管视图")
	expect_true(disabled_view is MenuEntryViewDefault, "禁用条目仍有受管视图")
	expect_true(raw_view is MenuEntryViewDefault, "无元数据条目仍使用默认视图")
	expect_eq(volume_view.get_label_text(), "音量", "名称文本读取 label 元数据")
	expect_eq(volume_view.get_value_text(), "75%", "值文本读取 value_text 元数据")
	expect_eq(music_view.get_label_text(), "音乐", "第二个条目的名称正确")
	expect_eq(music_view.get_value_text(), "开", "第二个条目的值文本正确")
	expect_eq(hidden_view.get_label_text(), "隐藏条目", "隐藏条目仍有名称文本")
	expect_eq(disabled_view.get_label_text(), "禁用条目", "禁用条目仍有名称文本")
	expect_eq(raw_view.get_label_text(), "raw", "缺少 label 时回退为条目 id 字符串")
	expect_eq(raw_view.get_value_text(), "", "value_text 为空时显示空文本")
	expect_eq(volume_view.get_entry_id(), &"volume", "默认视图记录最近应用的条目标识")
	expect_true(volume_view.visible, "可用且可见条目显示")
	expect_false(hidden_view.visible, "隐藏条目视图不可见")
	expect_true(disabled_view.visible, "禁用条目仍可见")
	expect_false(disabled_view.is_enabled(), "禁用条目视图呈现禁用状态")
	expect_true(volume_view.is_enabled(), "可用条目视图呈现可用状态")
	expect_true(volume_view.is_focused(), "默认焦点视图显示聚焦")
	expect_false(music_view.is_focused(), "非焦点视图不显示聚焦")
	expect_false(hidden_view.is_focused(), "隐藏条目不是焦点")
	var expected_views: Array[Control] = [
		volume_view,
		music_view,
		hidden_view,
		disabled_view,
		raw_view,
	]
	_expect_container_views(container, expected_views, "视图按条目顺序全部挂入容器")
	_cleanup_presenter(presenter, container, views_needing_free)


## 焦点变化只切换焦点外观，不重建同 id 的视图实例。[br]
## 清除焦点也会熄灭旧焦点。
func test_focus_updates_without_rebuilding_views() -> void:
	var entries: Array[MenuEntryState] = [
		_make_entry(&"a", &"button", null, "甲"),
		_make_entry(&"b", &"button", null, "乙"),
	]
	var session: MenuSession = _create_session(&"main", entries)
	var stack: MenuStack = MenuStack.new()
	expect_true(stack.push_session(session), "测试菜单栈压栈成功")
	var container: Control = Control.new()
	var presenter: MenuPresenter = MenuPresenter.new()
	var views_needing_free: Array[Control] = []
	presenter.bind(stack, null, container)
	var a_view: Control = _track_view(presenter.get_view(&"a"), views_needing_free)
	var b_view: Control = _track_view(presenter.get_view(&"b"), views_needing_free)
	expect_true(a_view.is_focused(), "初始聚焦 a")
	expect_false(b_view.is_focused(), "初始不聚焦 b")
	expect_true(session.set_focus(&"b"), "会话焦点切换到 b")
	expect_true(b_view.is_focused(), "b 视图变为聚焦")
	expect_false(a_view.is_focused(), "a 视图取消聚焦")
	expect_same(presenter.get_view(&"a"), a_view, "焦点切换不重建 a 视图")
	expect_same(presenter.get_view(&"b"), b_view, "焦点切换不重建 b 视图")
	var expected_views: Array[Control] = [a_view, b_view]
	_expect_container_views(container, expected_views, "焦点切换不改变视图数量或顺序")
	expect_true(session.set_focus(&""), "允许清除会话焦点")
	expect_false(a_view.is_focused(), "a 保持非焦点")
	expect_false(b_view.is_focused(), "清除焦点后旧焦点 b 熄灭")
	expect_same(stack.get_active_session(), session, "活动会话保持同一实例")
	_cleanup_presenter(presenter, container, views_needing_free)


## 状态变化时保留同 id、同 kind 的视图，并处理移除、重排、kind 变化与清空。
func test_changed_reconciles_views_and_kind_changes() -> void:
	var a: MenuEntryState = _make_entry(&"a", &"button", 25, "音量")
	var b: MenuEntryState = _make_entry(&"b", &"button", null, "乙")
	var c: MenuEntryState = _make_entry(&"c", &"button", null, "丙")
	var entries: Array[MenuEntryState] = [a, b, c]
	var session: MenuSession = _create_session(&"main", entries)
	var stack: MenuStack = MenuStack.new()
	expect_true(stack.push_session(session), "测试菜单栈压栈成功")
	var container: Control = Control.new()
	var presenter: MenuPresenter = MenuPresenter.new()
	var views_needing_free: Array[Control] = []
	presenter.bind(stack, null, container)
	var a_view: Control = _track_view(presenter.get_view(&"a"), views_needing_free)
	var b_view: Control = _track_view(presenter.get_view(&"b"), views_needing_free)
	var c_view: Control = _track_view(presenter.get_view(&"c"), views_needing_free)
	expect_eq(a_view.get_value_text(), "25", "初始值来自 value 的字符串化")
	expect_true(session.remove_entry(&"b"), "从会话移除 b")
	expect_null(presenter.get_view(&"b"), "被移除条目的视图不再受管")
	expect_eq(container.get_child_count(), 2, "容器只剩两个条目视图")
	expect_false(container.get_children().has(b_view), "旧 b 视图立即从容器摘除")
	expect_true(session.set_entry_value(&"a", 50), "更新 a 的值")
	expect_same(presenter.get_view(&"a"), a_view, "仅值变化时保留 a 的视图实例")
	expect_eq(a_view.get_value_text(), "50", "值变化立即刷新 a 的显示文本")
	var d: MenuEntryState = _make_entry(&"d", &"toggle", true, "丁", "开")
	var reordered: Array[MenuEntryState] = [c, d, a]
	expect_true(session.replace_entries(reordered), "整体替换为 c、新 d、a 的顺序")
	var d_view: Control = _track_view(presenter.get_view(&"d"), views_needing_free)
	expect_same(presenter.get_view(&"c"), c_view, "整体替换后复用 c 的视图")
	expect_same(presenter.get_view(&"a"), a_view, "整体替换后复用 a 的视图")
	expect_eq(d_view.get_label_text(), "丁", "新增 d 的视图被创建并应用状态")
	expect_eq(d_view.get_value_text(), "开", "新增 d 的值文本正确")
	var reordered_views: Array[Control] = [c_view, d_view, a_view]
	_expect_container_views(container, reordered_views, "替换后容器顺序与实际条目顺序一致")
	expect_true(a_view.is_focused(), "重排后焦点仍显示在保留的 a 视图")
	a.kind = &"slider"
	expect_true(session.upsert_entry(a), "以已变更 kind 的同一 id 条目触发更新")
	var replaced_a_view: Control = _track_view(presenter.get_view(&"a"), views_needing_free)
	expect_true(replaced_a_view != a_view, "kind 变化时 a 的旧视图被替换")
	expect_false(container.get_children().has(a_view), "旧 a 视图立即从容器摘除")
	expect_eq(replaced_a_view.get_value_text(), "50", "新 a 视图立即承接当前值")
	expect_true(replaced_a_view.is_focused(), "重建后 a 仍保持焦点外观")
	var after_kind_views: Array[Control] = [c_view, d_view, replaced_a_view]
	_expect_container_views(container, after_kind_views, "kind 变化不改变条目顺序")
	expect_true(session.set_entry_value(&"a", 75), "再次更新 a 的值")
	expect_same(presenter.get_view(&"a"), replaced_a_view, "kind 稳定后继续复用新视图")
	expect_eq(replaced_a_view.get_value_text(), "75", "新 a 视图继续响应后续状态变化")
	var empty: Array[MenuEntryState] = []
	expect_true(session.replace_entries(empty), "清空全部条目")
	expect_null(presenter.get_view(&"a"), "清空后不再有 a 视图")
	expect_null(presenter.get_view(&"c"), "清空后不再有 c 视图")
	expect_null(presenter.get_view(&"d"), "清空后不再有 d 视图")
	expect_eq(container.get_child_count(), 0, "清空条目后容器也无视图")
	expect_false(presenter.get_view(&"a") != null, "清空后的所有视图查询均为空")
	_cleanup_presenter(presenter, container, views_needing_free)


## 活动会话切换时清掉旧会话视图，按新会话重建。[br]
## 返回旧会话时重新创建旧条目视图。
func test_active_session_switch_rebuilds_views() -> void:
	var root_a: MenuEntryState = _make_entry(&"a", &"button", null, "根甲")
	var root_b: MenuEntryState = _make_entry(&"b", &"button", null, "根乙")
	var root_entries: Array[MenuEntryState] = [root_a, root_b]
	var root_session: MenuSession = _create_session(&"root", root_entries)
	expect_true(root_session.set_focus(&"b"), "根会话预先把焦点放在 b")
	var stack: MenuStack = MenuStack.new()
	expect_true(stack.push_session(root_session), "根会话入栈")
	var container: Control = Control.new()
	var presenter: MenuPresenter = MenuPresenter.new()
	var views_needing_free: Array[Control] = []
	presenter.bind(stack, null, container)
	var old_root_a_view: Control = _track_view(
		presenter.get_view(&"a"),
		views_needing_free,
	)
	var old_root_b_view: Control = _track_view(
		presenter.get_view(&"b"),
		views_needing_free,
	)
	expect_true(old_root_b_view.is_focused(), "根会话显示 b 的焦点")
	var child_c: MenuEntryState = _make_entry(&"c", &"button", null, "子丙")
	var child_d: MenuEntryState = _make_entry(&"d", &"button", null, "子丁")
	var child_entries: Array[MenuEntryState] = [child_c, child_d]
	var child_session: MenuSession = _create_session(&"child", child_entries)
	expect_true(stack.push_session(child_session), "子会话入栈并成为活动会话")
	expect_null(presenter.get_view(&"a"), "切到子会话后根条目 a 不再受管")
	expect_null(presenter.get_view(&"b"), "切到子会话后根条目 b 不再受管")
	expect_false(container.get_children().has(old_root_a_view), "旧根 a 视图立即摘除")
	expect_false(container.get_children().has(old_root_b_view), "旧根 b 视图立即摘除")
	var child_c_view: Control = _track_view(presenter.get_view(&"c"), views_needing_free)
	var child_d_view: Control = _track_view(presenter.get_view(&"d"), views_needing_free)
	expect_eq(child_c_view.get_label_text(), "子丙", "子会话 c 的视图显示正确文本")
	expect_eq(child_d_view.get_label_text(), "子丁", "子会话 d 的视图显示正确文本")
	expect_true(child_c_view.is_focused(), "子会话默认显示 c 的焦点")
	expect_false(child_d_view.is_focused(), "子会话不显示 d 为焦点")
	var child_views: Array[Control] = [child_c_view, child_d_view]
	_expect_container_views(container, child_views, "子会话只挂子视图且顺序正确")
	expect_true(stack.pop(), "弹出子会话返回根会话")
	expect_null(presenter.get_view(&"c"), "返回根会话后子条目 c 不再受管")
	expect_null(presenter.get_view(&"d"), "返回根会话后子条目 d 不再受管")
	expect_false(container.get_children().has(child_c_view), "子 c 视图立即摘除")
	expect_false(container.get_children().has(child_d_view), "子 d 视图立即摘除")
	var new_root_a_view: Control = _track_view(
		presenter.get_view(&"a"),
		views_needing_free,
	)
	var new_root_b_view: Control = _track_view(
		presenter.get_view(&"b"),
		views_needing_free,
	)
	expect_true(new_root_a_view != old_root_a_view, "返回根会话后重新创建 a 视图")
	expect_true(new_root_b_view != old_root_b_view, "返回根会话后重新创建 b 视图")
	expect_eq(new_root_a_view.get_label_text(), "根甲", "重建的 a 视图恢复根会话文本")
	expect_eq(new_root_b_view.get_label_text(), "根乙", "重建的 b 视图恢复根会话文本")
	expect_false(new_root_a_view.is_focused(), "根会话 a 仍非焦点")
	expect_true(new_root_b_view.is_focused(), "根会话保留的焦点 b 正确显示")
	expect_same(stack.get_active_session(), root_session, "栈回到原根会话实例")
	var new_root_views: Array[Control] = [new_root_a_view, new_root_b_view]
	_expect_container_views(container, new_root_views, "返回根会话后容器恢复根视图顺序")
	_cleanup_presenter(presenter, container, views_needing_free)


## 鼠标悬停与左键按下经路由器驱动焦点、激活和动作，拒绝时发出反馈信号。
func test_pointer_routes_intents_and_feedback() -> void:
	_action_calls.clear()
	_feedback_entry_ids.clear()
	_feedback_reasons.clear()
	var context: MenuContext = MenuContext.new()
	expect_true(context.register_action(&"a", _record_action), "注册 a 的测试动作")
	var entries: Array[MenuEntryState] = [
		_make_entry(&"a", &"button", null, "甲"),
		_make_entry(&"b", &"button", null, "乙"),
	]
	var session: MenuSession = _create_session(&"main", entries)
	var stack: MenuStack = MenuStack.new(context)
	expect_true(stack.push_session(session), "测试菜单栈压栈成功")
	var router: MenuInputRouter = MenuInputRouter.new()
	router.mouse_input_enabled = true
	router.stack = stack
	var container: Control = Control.new()
	var presenter: MenuPresenter = MenuPresenter.new()
	presenter.feedback_requested.connect(_on_feedback_requested)
	var views_needing_free: Array[Control] = []
	presenter.bind(stack, router, container)
	var a_view: Control = _track_view(presenter.get_view(&"a"), views_needing_free)
	var b_view: Control = _track_view(presenter.get_view(&"b"), views_needing_free)
	expect_eq(session.state.focus_id, &"a", "初始焦点在 a")
	b_view.mouse_entered.emit()
	expect_eq(session.state.focus_id, &"b", "悬停 b 后焦点跟随到 b")
	expect_true(b_view.is_focused(), "悬停聚焦后 b 显示焦点外观")
	expect_false(a_view.is_focused(), "悬停聚焦后 a 熄灭")
	expect_true(_action_calls.is_empty(), "仅悬停不激活动作")
	a_view.gui_input.emit(_make_left_click_event(true))
	var expected_calls: Array[StringName] = [&"a"]
	expect_eq(_action_calls, expected_calls, "左键按下 a 通过路由器执行 a 的动作")
	expect_eq(session.state.focus_id, &"a", "点击激活 a 同时聚焦 a")
	expect_true(a_view.is_focused(), "点击聚焦后 a 显示焦点外观")
	expect_false(b_view.is_focused(), "点击聚焦后 b 熄灭")
	b_view.gui_input.emit(_make_mouse_button_event(MOUSE_BUTTON_RIGHT, true))
	b_view.gui_input.emit(_make_left_click_event(false))
	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	b_view.gui_input.emit(motion)
	expect_eq(session.state.focus_id, &"a", "右键、左键释放和移动不改变焦点")
	expect_eq(_action_calls, expected_calls, "非左键按下不触发激活动作")
	expect_true(session.set_entry_enabled(&"b", false), "禁用 b")
	expect_false(b_view.is_enabled(), "禁用状态变化刷新视图可用性")
	_feedback_entry_ids.clear()
	_feedback_reasons.clear()
	b_view.mouse_entered.emit()
	var disabled_ids: Array[StringName] = [&"b"]
	var disabled_reasons: Array[MenuResult.RejectionReason] = [
		MenuResult.RejectionReason.ENTRY_DISABLED,
	]
	expect_eq(_feedback_entry_ids, disabled_ids, "悬停禁用条目被拒绝并报告该 id")
	expect_eq(_feedback_reasons, disabled_reasons, "悬停禁用条目的原因正确")
	expect_eq(session.state.focus_id, &"a", "拒绝悬停不改变原焦点")
	_feedback_entry_ids.clear()
	_feedback_reasons.clear()
	b_view.gui_input.emit(_make_left_click_event(true))
	expect_eq(_feedback_entry_ids, disabled_ids, "点击禁用条目被拒绝并报告该 id")
	expect_eq(_feedback_reasons, disabled_reasons, "点击禁用条目的原因正确")
	expect_eq(_action_calls, expected_calls, "禁用条目点击不会执行动作")
	expect_true(session.set_entry_visible(&"b", false), "隐藏 b")
	expect_false(b_view.visible, "隐藏状态变化刷新视图可见性")
	_feedback_entry_ids.clear()
	_feedback_reasons.clear()
	b_view.mouse_entered.emit()
	b_view.gui_input.emit(_make_left_click_event(true))
	expect_true(_feedback_entry_ids.is_empty(), "不可见视图的悬停和点击被忽略且不报反馈")
	expect_eq(_action_calls, expected_calls, "不可见视图不触发动作")
	expect_eq(session.state.focus_id, &"a", "不可见视图不改变焦点")
	_cleanup_presenter(presenter, container, views_needing_free, router)


## 关闭鼠标后真实视图的悬停和左键不改变菜单，键盘操作与运行时恢复仍正常。
func test_mouse_input_toggle_blocks_view_pointer_but_not_keyboard() -> void:
	_action_calls.clear()
	_feedback_entry_ids.clear()
	_feedback_reasons.clear()
	var context: MenuContext = MenuContext.new()
	expect_true(context.register_action(&"a", _record_action), "注册 a 的测试动作")
	expect_true(context.register_action(&"b", _record_action), "注册 b 的测试动作")
	var entries: Array[MenuEntryState] = [
		_make_entry(&"a", &"button", null, "甲"),
		_make_entry(&"b", &"button", null, "乙"),
	]
	var session: MenuSession = _create_session(&"main", entries)
	var stack: MenuStack = MenuStack.new(context)
	expect_true(stack.push_session(session), "测试菜单栈压栈成功")
	var router: MenuInputRouter = MenuInputRouter.new()
	router.stack = stack
	router.move_down_action = &"move_down"
	router.confirm_action = &"confirm"
	router.mouse_input_enabled = false
	var container: Control = Control.new()
	var presenter: MenuPresenter = MenuPresenter.new()
	presenter.feedback_requested.connect(_on_feedback_requested)
	var views_needing_free: Array[Control] = []
	presenter.bind(stack, router, container)
	var a_view: Control = _track_view(presenter.get_view(&"a"), views_needing_free)
	var b_view: Control = _track_view(presenter.get_view(&"b"), views_needing_free)
	expect_eq(session.state.focus_id, &"a", "初始焦点在 a")
	b_view.mouse_entered.emit()
	a_view.gui_input.emit(_make_left_click_event(true))
	expect_eq(session.state.focus_id, &"a", "关闭鼠标后悬停和点击不改变焦点")
	expect_true(_action_calls.is_empty(), "关闭鼠标后点击当前条目也不执行动作")
	expect_true(_feedback_entry_ids.is_empty(), "关闭鼠标时不产生拒绝反馈")
	expect_eq(stack.get_depth(), 1, "关闭鼠标时菜单栈保持不变")
	expect_true(router.route_event(_make_action_event(&"move_down")), "关闭鼠标后键盘下移仍可路由")
	expect_eq(session.state.focus_id, &"b", "键盘下移仍聚焦 b")
	expect_true(router.route_event(_make_action_event(&"confirm")), "关闭鼠标后键盘确认仍可路由")
	var keyboard_calls: Array[StringName] = [&"b"]
	expect_eq(_action_calls, keyboard_calls, "键盘确认仍执行当前条目的动作")
	expect_true(_feedback_entry_ids.is_empty(), "键盘确认成功不产生拒绝反馈")
	router.mouse_input_enabled = true
	b_view.mouse_entered.emit()
	expect_eq(session.state.focus_id, &"b", "重新启用鼠标后悬停恢复")
	a_view.gui_input.emit(_make_left_click_event(true))
	var pointer_calls: Array[StringName] = [&"b", &"a"]
	expect_eq(_action_calls, pointer_calls, "重新启用鼠标后左键恢复激活")
	expect_eq(session.state.focus_id, &"a", "恢复后的点击同时更新焦点")
	router.mouse_input_enabled = false
	b_view.mouse_entered.emit()
	a_view.gui_input.emit(_make_left_click_event(true))
	expect_eq(session.state.focus_id, &"a", "运行时再次关闭后焦点保持不变")
	expect_eq(_action_calls, pointer_calls, "运行时再次关闭后点击不再执行动作")
	expect_true(_feedback_entry_ids.is_empty(), "运行时再次关闭后不产生拒绝反馈")
	_cleanup_presenter(presenter, container, views_needing_free, router)


## 栈级动作缺失、解绑停止刷新、重新绑定与刷新重建、空栈绑定的边界行为。
func test_stack_feedback_lifecycle_and_refresh() -> void:
	_feedback_entry_ids.clear()
	_feedback_reasons.clear()
	var entries: Array[MenuEntryState] = [
		_make_entry(&"a", &"button", null, "甲"),
		_make_entry(&"b", &"button", null, "乙"),
	]
	var session: MenuSession = _create_session(&"main", entries)
	var stack: MenuStack = MenuStack.new()
	expect_true(stack.push_session(session), "测试菜单栈压栈成功")
	var router: MenuInputRouter = MenuInputRouter.new()
	router.mouse_input_enabled = true
	router.stack = stack
	router.confirm_action = &"confirm"
	var container: Control = Control.new()
	var presenter: MenuPresenter = MenuPresenter.new()
	presenter.feedback_requested.connect(_on_feedback_requested)
	var views_needing_free: Array[Control] = []
	presenter.bind(stack, router, container)
	var original_view: Control = _track_view(
		presenter.get_view(&"a"),
		views_needing_free,
	)
	expect_true(router.route_event(_make_action_event(&"confirm")), "路由器接受确认事件")
	var missing_ids: Array[StringName] = [&"a"]
	var missing_reasons: Array[MenuResult.RejectionReason] = [
		MenuResult.RejectionReason.ACTION_NOT_FOUND,
	]
	expect_eq(_feedback_entry_ids, missing_ids, "未注册动作时反馈携带条目 id")
	expect_eq(_feedback_reasons, missing_reasons, "未注册动作时反馈携带 ACTION_NOT_FOUND")
	presenter.unbind()
	expect_null(presenter.stack, "unbind 清除栈引用")
	expect_null(presenter.router, "unbind 清除路由器引用")
	expect_null(presenter.get_view(&"a"), "unbind 清除受管视图")
	expect_eq(container.get_child_count(), 0, "unbind 从容器摘除全部视图")
	_feedback_entry_ids.clear()
	_feedback_reasons.clear()
	expect_true(router.focus_entry(&"b"), "解绑后路由器仍可独立操作原栈")
	expect_eq(session.state.focus_id, &"b", "路由器使原会话焦点到 b")
	expect_true(_feedback_entry_ids.is_empty(), "解绑后不再转发拒绝反馈")
	expect_null(presenter.get_view(&"b"), "解绑后不再为焦点变化建立视图")
	presenter.bind(stack, router, container)
	var rebound_view: Control = _track_view(
		presenter.get_view(&"b"),
		views_needing_free,
	)
	expect_eq(container.get_child_count(), 2, "重新绑定为当前会话恢复全部视图")
	expect_true(rebound_view.is_focused(), "重新绑定时按当前焦点 b 呈现")
	expect_true(presenter.get_view(&"a") != original_view, "重新绑定时重新创建视图")
	expect_same(presenter.router, router, "重新绑定恢复路由器引用")
	presenter.refresh()
	var refreshed_a: Control = _track_view(
		presenter.get_view(&"a"),
		views_needing_free,
	)
	var refreshed_b: Control = _track_view(
		presenter.get_view(&"b"),
		views_needing_free,
	)
	expect_true(refreshed_a != original_view, "refresh 重建 a 视图")
	expect_true(refreshed_b != rebound_view, "refresh 重建 b 视图")
	expect_true(refreshed_b.is_focused(), "refresh 后 b 仍显示焦点")
	expect_eq(container.get_child_count(), 2, "refresh 后容器视图数量不变")
	presenter.bind(null, null, container)
	expect_null(presenter.stack, "bind(null) 清空栈引用")
	expect_null(presenter.get_view(&"a"), "bind(null) 清理受管视图")
	expect_eq(container.get_child_count(), 0, "bind(null) 清空容器中的视图")
	presenter.refresh()
	expect_eq(container.get_child_count(), 0, "空绑定刷新保持无视图")
	_cleanup_presenter(presenter, container, views_needing_free, router)


## 自定义工厂只在新视图需要时调用，返回非 Control 时回退，kind 变化与刷新会重建。
func test_factory_fallback_rebuild_and_null_router_guards() -> void:
	_factory_calls.clear()
	var entries: Array[MenuEntryState] = [
		MenuEntryState.new(&"a", &"button", 1),
		MenuEntryState.new(&"b", &"button", 2),
	]
	var session: MenuSession = _create_session(&"main", entries)
	expect_true(session.set_focus(&"a"), "显式聚焦 a")
	var stack: MenuStack = MenuStack.new()
	expect_true(stack.push_session(session), "测试菜单栈压栈成功")
	var container: Control = Control.new()
	var presenter: MenuPresenter = MenuPresenter.new()
	presenter.entry_view_factory = _create_from_factory
	var views_needing_free: Array[Control] = []
	presenter.bind(stack, null, container)
	var a_view: Control = _track_view(presenter.get_view(&"a"), views_needing_free)
	var b_view: Control = _track_view(presenter.get_view(&"b"), views_needing_free)
	var initial_calls: Array[StringName] = [&"a", &"b"]
	expect_eq(_factory_calls, initial_calls, "初次绑定按条目顺序调用工厂")
	expect_true(a_view.has_meta(&"from_presenter_test_factory"), "a 使用工厂返回的自定义视图")
	expect_false(b_view.has_meta(&"from_presenter_test_factory"), "工厂返回 null 时 b 回退默认视图")
	expect_true(b_view is MenuEntryViewDefault, "回退视图是 MenuEntryViewDefault")
	expect_eq(a_view.get_value_text(), "1", "自定义视图仍收到 apply_state 刷新")
	expect_eq(b_view.get_value_text(), "2", "回退视图同样显示条目值")
	expect_true(session.set_entry_value(&"a", 11), "更新 a 的值触发 changed")
	expect_eq(_factory_calls.size(), 2, "仅值更新不重新调用工厂")
	expect_same(presenter.get_view(&"a"), a_view, "仅值更新保留自定义视图")
	expect_eq(a_view.get_value_text(), "11", "自定义视图显示更新后的值")
	var entry_a: MenuEntryState = session.get_entry(&"a")
	entry_a.kind = &"slider"
	expect_true(session.upsert_entry(entry_a), "改变 a 的 kind 并触发 changed")
	var rebuilt_a: Control = _track_view(presenter.get_view(&"a"), views_needing_free)
	expect_true(rebuilt_a != a_view, "kind 变化重新调用工厂创建 a 视图")
	expect_eq(_factory_calls.size(), 3, "kind 变化只额外调用一次工厂")
	expect_eq(_factory_calls[2], &"a", "额外工厂调用对应 a")
	expect_same(presenter.get_view(&"b"), b_view, "kind 未变的 b 视图保持复用")
	expect_true(rebuilt_a.has_meta(&"from_presenter_test_factory"), "重建的 a 仍是工厂视图")
	expect_eq(rebuilt_a.get_value_text(), "11", "重建视图获得当前值")
	b_view.mouse_entered.emit()
	var left_click: InputEventMouseButton = _make_left_click_event(true)
	rebuilt_a.gui_input.emit(left_click)
	expect_eq(session.state.focus_id, &"a", "未绑定路由器时悬停和点击不改变焦点")
	expect_eq(container.get_child_count(), 2, "未绑定路由器时视图仍正常存在")
	presenter.refresh()
	var refreshed_a: Control = _track_view(presenter.get_view(&"a"), views_needing_free)
	var refreshed_b: Control = _track_view(presenter.get_view(&"b"), views_needing_free)
	expect_eq(_factory_calls.size(), 5, "refresh 为两个条目再次调用工厂")
	expect_true(refreshed_a != rebuilt_a, "refresh 重建工厂 a 视图")
	expect_true(refreshed_b != b_view, "refresh 重建工厂 b 视图")
	expect_true(refreshed_a.is_focused(), "refresh 保留 a 的焦点外观")
	expect_eq(refreshed_b.get_value_text(), "2", "refresh 保留 b 的当前值")
	presenter.entry_view_factory = Callable()
	presenter.refresh()
	var default_a: Control = _track_view(presenter.get_view(&"a"), views_needing_free)
	var default_b: Control = _track_view(presenter.get_view(&"b"), views_needing_free)
	expect_eq(_factory_calls.size(), 5, "无效工厂不会使调用次数增加")
	expect_false(default_a.has_meta(&"from_presenter_test_factory"), "无效工厂后 a 使用默认视图")
	expect_false(default_b.has_meta(&"from_presenter_test_factory"), "无效工厂后 b 使用默认视图")
	expect_true(default_a is MenuEntryViewDefault, "无效工厂后的 a 是默认 MenuEntryViewDefault")
	expect_eq(default_a.get_label_text(), "a", "默认视图对无元数据条目回退 id")
	expect_eq(default_b.get_value_text(), "2", "无效工厂重建后仍应用最新状态")
	var expected_views: Array[Control] = [default_a, default_b]
	_expect_container_views(container, expected_views, "多次重建后容器顺序保持条目顺序")
	_cleanup_presenter(presenter, container, views_needing_free)


## 固定的空闲会话直接刷新文本与焦点，且不会混入栈顶活动层或受其变化影响。
func test_pinned_idle_session_refreshes_views_and_focus() -> void:
	var active_entries: Array[MenuEntryState] = [_make_entry(&"active", &"button", 1, "活动层")]
	var active_session: MenuSession = _create_session(&"active", active_entries)
	var stack: MenuStack = MenuStack.new()
	expect_true(stack.push_session(active_session), "测试菜单栈压入活动会话")
	var idle_entries: Array[MenuEntryState] = [
		_make_entry(&"weapon", &"button", 1, "武器"),
		_make_entry(&"armor", &"button", 2, "护甲"),
	]
	var idle_session: MenuSession = _create_session(&"equipment", idle_entries)
	expect_true(idle_session.set_focus(&"weapon"), "空闲会话初始聚焦武器")
	var container: Control = Control.new()
	var presenter: MenuPresenter = MenuPresenter.new()
	var views_needing_free: Array[Control] = []
	presenter.bind_session(stack, idle_session, null, container)
	var weapon_view: Control = _track_view(presenter.get_view(&"weapon"), views_needing_free)
	var armor_view: Control = _track_view(presenter.get_view(&"armor"), views_needing_free)
	expect_true(presenter.is_pinned_to(idle_session), "展示器记录固定目标")
	expect_same(presenter.get_presented_session(), idle_session, "固定目标不是栈顶也作为呈现来源")
	expect_true(stack.get_active_session() != idle_session, "固定会话保持空闲而非栈顶")
	expect_true(weapon_view.is_focused(), "空闲会话的初始焦点显示在武器视图")
	expect_false(armor_view.is_focused(), "非焦点护甲视图不显示聚焦")
	expect_true(idle_session.set_entry_value(&"weapon", 11), "空闲会话修改条目值")
	expect_eq(weapon_view.get_value_text(), "11", "暂停层视图直接显示新值")
	expect_same(presenter.get_view(&"weapon"), weapon_view, "文本更新保留原视图实例")
	expect_true(idle_session.set_focus(&"armor"), "空闲会话切换焦点")
	expect_false(weapon_view.is_focused(), "旧武器焦点外观立即熄灭")
	expect_true(armor_view.is_focused(), "新护甲焦点外观立即点亮")
	expect_true(active_session.set_entry_value(&"active", 21), "栈顶活动会话独立修改")
	expect_eq(weapon_view.get_value_text(), "11", "活动层变化不污染固定层文本")
	var expected_views: Array[Control] = [weapon_view, armor_view]
	_expect_container_views(container, expected_views, "固定层仅呈现自己的条目")
	_cleanup_presenter(presenter, container, views_needing_free)


## 重新绑定会断开旧固定会话并跟随新目标，解绑后两个会话的变化都不再驱动展示器。
func test_pinned_rebind_and_unbind_disconnect_old_session() -> void:
	var active_entries: Array[MenuEntryState] = [_make_entry(&"active", &"button", 0, "活动层")]
	var active_session: MenuSession = _create_session(&"active", active_entries)
	var stack: MenuStack = MenuStack.new()
	expect_true(stack.push_session(active_session), "测试菜单栈压入活动会话")
	var first_entries: Array[MenuEntryState] = [_make_entry(&"slot", &"button", 1, "槽位")]
	var first_session: MenuSession = _create_session(&"first", first_entries)
	var second_entries: Array[MenuEntryState] = [_make_entry(&"slot", &"button", 2, "槽位")]
	var second_session: MenuSession = _create_session(&"second", second_entries)
	var container: Control = Control.new()
	var presenter: MenuPresenter = MenuPresenter.new()
	var views_needing_free: Array[Control] = []
	presenter.bind_session(stack, first_session, null, container)
	var first_view: Control = _track_view(presenter.get_view(&"slot"), views_needing_free)
	var state_listener: Callable = Callable(presenter, &"_on_pinned_session_changed")
	var focus_listener: Callable = Callable(presenter, &"_on_pinned_session_focus_changed")
	expect_eq(first_view.get_value_text(), "1", "首次绑定显示第一层的值")
	expect_true(first_session.changed.is_connected(state_listener), "首次绑定监听第一层变化")
	expect_true(first_session.focus_changed.is_connected(focus_listener), "首次绑定监听第一层焦点")
	presenter.bind_session(stack, second_session, null, container)
	var second_view: Control = _track_view(presenter.get_view(&"slot"), views_needing_free)
	expect_eq(second_view.get_value_text(), "2", "重新固定后显示第二层的值")
	expect_false(first_session.changed.is_connected(state_listener), "重新固定断开第一层状态监听")
	expect_false(first_session.focus_changed.is_connected(focus_listener), "重新固定断开第一层焦点监听")
	expect_true(second_session.changed.is_connected(state_listener), "重新固定监听第二层状态")
	expect_true(second_session.focus_changed.is_connected(focus_listener), "重新固定监听第二层焦点")
	expect_true(first_session.set_entry_value(&"slot", 10), "已解绑的第一层仍可自行更新")
	expect_eq(second_view.get_value_text(), "2", "第一层的更新不影响当前固定视图")
	expect_true(second_session.set_entry_value(&"slot", 20), "当前第二层更新触发刷新")
	expect_eq(second_view.get_value_text(), "20", "重新固定后跟随第二层的新值")
	presenter.unbind()
	expect_false(second_session.changed.is_connected(state_listener), "解绑断开第二层状态监听")
	expect_false(second_session.focus_changed.is_connected(focus_listener), "解绑断开第二层焦点监听")
	expect_true(second_session.set_entry_value(&"slot", 30), "解绑后第二层仍可自行更新")
	expect_true(first_session.set_focus(&""), "解绑后第一层仍可切换焦点")
	expect_eq(presenter.get_view(&"slot"), null, "解绑释放视图映射且不因旧会话通知重建")
	_cleanup_presenter(presenter, container, views_needing_free)


## 创建带名称与可选值文本的测试条目。
func _make_entry(
	p_id: StringName,
	p_kind: StringName,
	p_value: Variant,
	p_label: String,
	p_value_text: Variant = null,
) -> MenuEntryState:
	var entry: MenuEntryState = MenuEntryState.new(p_id, p_kind, p_value)
	entry.metadata[&"label"] = p_label
	if p_value_text != null:
		entry.metadata[&"value_text"] = p_value_text
	return entry


## 创建具有独立状态和默认策略的测试会话。
func _create_session(
	p_page_id: StringName,
	p_entries: Array[MenuEntryState],
) -> MenuSession:
	var state: MenuState = MenuState.new(p_page_id, p_entries)
	return MenuSession.new(state)


## 把受管视图加入需要最终同步释放的列表，并断言其存在。
func _track_view(p_view: Control, p_views: Array[Control]) -> Control:
	expect_not_null(p_view, "受管视图应当存在")
	if p_view != null:
		p_views.append(p_view)
	return p_view


## 断言容器直接子节点依次等于期望视图。
func _expect_container_views(
	p_container: Control,
	p_expected: Array[Control],
	p_message: String,
) -> void:
	expect_eq(p_container.get_child_count(), p_expected.size(), p_message)
	for index: int in range(p_expected.size()):
		expect_same(p_container.get_child(index), p_expected[index], "%s[%d]" % [p_message, index])


## 释放测试展示器，并同步释放其当前及已被摘除的视图，避免无头测试遗留节点。
func _cleanup_presenter(
	p_presenter: MenuPresenter,
	p_container: Control,
	p_views: Array[Control],
	p_router: MenuInputRouter = null,
) -> void:
	for child: Node in p_container.get_children():
		if child is Control:
			p_views.append(child as Control)
	p_presenter.unbind()
	for view: Control in p_views:
		if is_instance_valid(view):
			view.free()
	p_presenter.free()
	p_container.free()
	if p_router != null:
		p_router.free()


## 工厂替身：a 返回带标记的默认视图，b 故意返回 null 以测试非 Control 回退。
func _create_from_factory(p_entry: MenuEntryState) -> Control:
	_factory_calls.append(p_entry.id)
	if p_entry.id == &"a":
		var view: MenuEntryViewDefault = MenuEntryViewDefault.new()
		view.set_meta(&"from_presenter_test_factory", true)
		return view
	return null


## 创建指定按键、是否按下的鼠标按钮事件。
func _make_mouse_button_event(p_button: MouseButton, p_pressed: bool) -> InputEventMouseButton:
	var event: InputEventMouseButton = InputEventMouseButton.new()
	event.button_index = p_button
	event.pressed = p_pressed
	return event


## 创建左键按下或释放事件。
func _make_left_click_event(p_pressed: bool) -> InputEventMouseButton:
	return _make_mouse_button_event(MOUSE_BUTTON_LEFT, p_pressed)


## 创建按下状态的 InputEventAction。
func _make_action_event(p_action: StringName) -> InputEventAction:
	var event: InputEventAction = InputEventAction.new()
	event.action = p_action
	event.pressed = true
	return event


## 收集展示器发出的拒绝反馈。
func _on_feedback_requested(
	p_entry_id: StringName,
	p_reason: MenuResult.RejectionReason,
) -> void:
	_feedback_entry_ids.append(p_entry_id)
	_feedback_reasons.append(p_reason)


## 记录栈调用测试动作时传入的条目 id，并返回无变化结果。
func _record_action(_p_context: MenuContext, p_entry: MenuEntryState) -> MenuResult:
	_action_calls.append(p_entry.id)
	return MenuResult.none()
