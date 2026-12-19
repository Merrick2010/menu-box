extends MenuTestCase


##
## 菜单意图与结果对象测试。
##


## 移动意图只携带方向与对应种类。
func test_move_intent() -> void:
	var intent: MenuIntent = MenuIntent.move(Vector2i.RIGHT)
	expect_eq(intent.kind, MenuIntent.Kind.MOVE, "类型为 MOVE")
	expect_eq(intent.direction, Vector2i.RIGHT, "保存移动方向")
	expect_eq(intent.entry_id, &"", "移动意图不带条目标识")


## 聚焦意图只携带条目标识与对应种类。
func test_focus_intent() -> void:
	var intent: MenuIntent = MenuIntent.focus(&"volume")
	expect_eq(intent.kind, MenuIntent.Kind.FOCUS, "类型为 FOCUS")
	expect_eq(intent.entry_id, &"volume", "保存目标条目标识")
	expect_eq(intent.direction, Vector2i.ZERO, "聚焦意图方向为零")


## 确认与取消意图不携带额外数据。
func test_confirm_and_cancel_intents() -> void:
	var confirm: MenuIntent = MenuIntent.confirm()
	expect_eq(confirm.kind, MenuIntent.Kind.CONFIRM, "类型为 CONFIRM")
	expect_eq(confirm.direction, Vector2i.ZERO, "确认意图方向为零")
	expect_eq(confirm.entry_id, &"", "确认意图不带条目标识")
	var cancel: MenuIntent = MenuIntent.cancel()
	expect_eq(cancel.kind, MenuIntent.Kind.CANCEL, "类型为 CANCEL")
	expect_eq(cancel.direction, Vector2i.ZERO, "取消意图方向为零")
	expect_eq(cancel.entry_id, &"", "取消意图不带条目标识")


## 激活意图携带目标条目标识。
func test_activate_intent() -> void:
	var intent: MenuIntent = MenuIntent.activate(&"save_slot_2")
	expect_eq(intent.kind, MenuIntent.Kind.ACTIVATE, "类型为 ACTIVATE")
	expect_eq(intent.entry_id, &"save_slot_2", "保存被激活的条目标识")
	expect_eq(intent.direction, Vector2i.ZERO, "激活意图方向为零")


## 直接构造意图时保留传入种类并使用默认数据。
func test_intent_constructor() -> void:
	var intent: MenuIntent = MenuIntent.new(MenuIntent.Kind.CANCEL)
	expect_eq(intent.kind, MenuIntent.Kind.CANCEL, "构造参数保存种类")
	expect_eq(intent.direction, Vector2i.ZERO, "未传入时方向为零")
	expect_eq(intent.entry_id, &"", "未传入时条目标识为空")
	var default_intent: MenuIntent = MenuIntent.new()
	expect_eq(default_intent.kind, MenuIntent.Kind.CONFIRM, "默认种类为 CONFIRM")


## 无变化结果的所有字段保持默认值。
func test_none_result() -> void:
	var result: MenuResult = MenuResult.none()
	expect_eq(result.kind, MenuResult.Kind.NONE, "类型为 NONE")
	expect_eq(result.from_id, &"", "无来源条目")
	expect_eq(result.entry_id, &"", "无目标条目")
	expect_eq(result.page_id, &"", "无页面标识")
	expect_null(result.payload, "无负载")
	expect_eq(result.reason, MenuResult.RejectionReason.NONE, "无拒绝原因")


## 焦点移动结果同时记录来源与目标条目。
func test_focus_moved_result() -> void:
	var result: MenuResult = MenuResult.focus_moved(&"first", &"second")
	expect_eq(result.kind, MenuResult.Kind.FOCUS_MOVED, "类型为 FOCUS_MOVED")
	expect_eq(result.from_id, &"first", "保存原焦点标识")
	expect_eq(result.entry_id, &"second", "保存新焦点标识")
	expect_eq(result.reason, MenuResult.RejectionReason.NONE, "移动成功没有拒绝原因")


## 提交结果记录已确认的条目。
func test_submitted_result() -> void:
	var result: MenuResult = MenuResult.submitted(&"new_game")
	expect_eq(result.kind, MenuResult.Kind.SUBMITTED, "类型为 SUBMITTED")
	expect_eq(result.entry_id, &"new_game", "保存被提交的条目标识")
	expect_eq(result.from_id, &"", "提交结果没有来源条目")
	expect_null(result.payload, "提交结果本身不携带负载")


## 拒绝结果记录条目与明确原因。
func test_rejected_result() -> void:
	var result: MenuResult = MenuResult.rejected(
		&"delete",
		MenuResult.RejectionReason.ENTRY_DISABLED,
	)
	expect_eq(result.kind, MenuResult.Kind.REJECTED, "类型为 REJECTED")
	expect_eq(result.entry_id, &"delete", "保存被拒绝的条目标识")
	expect_eq(
		result.reason,
		MenuResult.RejectionReason.ENTRY_DISABLED,
		"保存拒绝原因",
	)
	var no_focus: MenuResult = MenuResult.rejected(&"", MenuResult.RejectionReason.NO_FOCUS)
	expect_eq(no_focus.entry_id, &"", "无焦点拒绝没有条目标识")
	expect_eq(no_focus.reason, MenuResult.RejectionReason.NO_FOCUS, "保存无焦点原因")
	var busy: MenuResult = MenuResult.rejected(&"confirm", MenuResult.RejectionReason.BUSY)
	expect_eq(busy.reason, MenuResult.RejectionReason.BUSY, "可记录会话重入拒绝")
	var missing_action: MenuResult = MenuResult.rejected(
		&"confirm",
		MenuResult.RejectionReason.ACTION_NOT_FOUND,
	)
	expect_eq(
		missing_action.reason,
		MenuResult.RejectionReason.ACTION_NOT_FOUND,
		"可记录业务动作缺失原因",
	)
	var invalid_action: MenuResult = MenuResult.rejected(
		&"confirm",
		MenuResult.RejectionReason.INVALID_ACTION_RESULT,
	)
	expect_eq(
		invalid_action.reason,
		MenuResult.RejectionReason.INVALID_ACTION_RESULT,
		"可记录动作返回值无效原因",
	)


## 返回、弹出结果只携带各自种类。
func test_cancel_and_pop_results() -> void:
	var cancel: MenuResult = MenuResult.cancel_requested()
	expect_eq(cancel.kind, MenuResult.Kind.CANCEL_REQUESTED, "类型为 CANCEL_REQUESTED")
	expect_eq(cancel.entry_id, &"", "返回请求不携带条目标识")
	var pop: MenuResult = MenuResult.pop()
	expect_eq(pop.kind, MenuResult.Kind.POP, "类型为 POP")
	expect_eq(pop.page_id, &"", "弹出结果不指定页面")
	expect_eq(pop.entry_id, &"", "弹出结果不携带条目标识")


## 压栈、替换结果记录目标页面与可选负载。
func test_push_and_replace_results() -> void:
	var push: MenuResult = MenuResult.push(&"settings", {"tab": &"audio"})
	expect_eq(push.kind, MenuResult.Kind.PUSH, "类型为 PUSH")
	expect_eq(push.page_id, &"settings", "保存要压入的页面标识")
	expect_eq(push.payload, {"tab": &"audio"}, "保存传给页面工厂的负载")
	var replace: MenuResult = MenuResult.replace(&"title")
	expect_eq(replace.kind, MenuResult.Kind.REPLACE, "类型为 REPLACE")
	expect_eq(replace.page_id, &"title", "保存要替换成的页面标识")
	expect_null(replace.payload, "未传入负载时保持 null")
	var empty_push: MenuResult = MenuResult.push(&"empty")
	expect_null(empty_push.payload, "未传入负载时压栈结果负载为空")


## 两个结果对象互相独立，不会共享负载字段。
func test_results_are_independent() -> void:
	var first: MenuResult = MenuResult.push(&"first", 1)
	var second: MenuResult = MenuResult.push(&"second", 2)
	second.payload = 3
	expect_eq(first.payload, 1, "修改第二个结果不影响第一个")
	expect_eq(first.page_id, &"first", "第一个结果保留自己的页面标识")
	expect_eq(second.page_id, &"second", "第二个结果保留自己的页面标识")
