extends MenuTestCase


##
## 菜单上下文测试，覆盖页面、动作、服务与会话工厂。
##


## 最近一次页面工厂收到的上下文。
var _factory_context: MenuContext = null

## 最近一次页面工厂收到的载荷。
var _factory_payload: Variant = null


## 注册页面后可以创建无头会话，工厂能收到当前上下文与原始载荷。
func test_page_registration_and_creation() -> void:
	var context: MenuContext = MenuContext.new()
	expect_false(context.has_page(&"main"), "开始没有已注册页面")
	expect_false(context.register_page(&"", _create_main), "空页面标识注册失败")
	expect_false(context.register_page(&"main", Callable()), "无效工厂注册失败")
	expect_true(context.register_page(&"main", _create_main), "有效工厂注册成功")
	expect_true(context.has_page(&"main"), "可查询已注册页面")
	var payload: Dictionary[String, Variant] = {"from": &"title"}
	var session: MenuSession = context.create_session(&"main", payload)
	expect_not_null(session, "已注册页面可创建会话")
	expect_eq(session.state.page_id, &"main", "会话页面标识与注册标识一致")
	expect_eq(session.state.focus_id, &"a", "正常完成会话初始化")
	expect_true(is_same(_factory_context, context), "工厂收到同一个上下文对象")
	expect_true(is_same(_factory_payload, payload), "工厂收到原始载荷对象")
	expect_true(context.register_page(&"other", _create_other), "可共存第二个页面")
	expect_true(context.register_page(&"main", _create_other), "重复注册覆盖旧工厂")
	expect_true(context.has_page(&"main"), "覆盖后页面仍然存在")
	expect_true(context.has_page(&"other"), "覆盖一个页面不影响另一个页面")
	var replaced: MenuSession = context.create_session(&"main")
	expect_eq(replaced.state.focus_id, &"other", "创建时使用覆盖后的新工厂")
	expect_true(context.unregister_page(&"main"), "注销已注册页面成功")
	expect_false(context.has_page(&"main"), "注销后不再存在")
	expect_null(context.create_session(&"main"), "注销后不能创建会话")
	expect_false(context.unregister_page(&"main"), "重复注销返回 false")
	expect_true(context.has_page(&"other"), "注销 main 不影响 other")


## 未注册、返回空值、返回错误类型或页面标识不匹配的工厂均创建失败。
func test_creation_rejects_invalid_factories() -> void:
	var context: MenuContext = MenuContext.new()
	expect_null(context.create_session(&"missing"), "未注册页面返回 null")
	expect_true(
		context.register_page(
			&"null",
			func(_p_context: MenuContext, _p_payload: Variant) -> Variant: return null,
		),
		"可注册返回 Variant 的回调",
	)
	expect_null(context.create_session(&"null"), "工厂返回 null 时创建失败")
	expect_true(
		context.register_page(
			&"integer",
			func(_p_context: MenuContext, _p_payload: Variant) -> Variant: return 42,
		),
		"可注册返回整数的回调",
	)
	expect_null(context.create_session(&"integer"), "工厂返回非 MenuSession 时创建失败")
	expect_true(
		context.register_page(
			&"expected",
			func(_p_context: MenuContext, _p_payload: Variant) -> MenuSession:
				return MenuSession.new(MenuState.new(&"other")),
		),
		"可注册页面标识不匹配的工厂",
	)
	expect_null(context.create_session(&"expected"), "工厂会话页面标识不匹配时创建失败")
	expect_true(
		context.register_page(
			&"blank",
			func(_p_context: MenuContext, _p_payload: Variant) -> MenuSession:
				return MenuSession.new(),
		),
		"可注册返回空页面标识会话的工厂",
	)
	expect_null(context.create_session(&"blank"), "未设置页面标识的会话被拒绝")
	expect_true(context.has_page(&"expected"), "创建失败不会自动注销工厂")


## 全局动作可以注册、覆盖、解析和注销，解析结果能调用约定回调。
func test_global_actions_registration_and_resolution() -> void:
	var context: MenuContext = MenuContext.new()
	expect_false(context.has_action(&"submit"), "开始没有全局动作")
	expect_false(context.register_action(&"", _handle_submit_action), "空动作标识注册失败")
	expect_false(context.register_action(&"submit", Callable()), "无效动作注册失败")
	expect_true(context.register_action(&"submit", _handle_submit_action), "注册全局动作成功")
	expect_true(context.has_action(&"submit"), "可查询已注册全局动作")
	var handler: Callable = context.resolve_action(&"any_page", &"submit")
	expect_true(handler.is_valid(), "任意页面可按条目标识解析全局动作")
	var entry: MenuEntryState = MenuEntryState.new(&"submit")
	var result: MenuResult = handler.call(context, entry)
	expect_eq(result.kind, MenuResult.Kind.SUBMITTED, "回调收到上下文与条目并正常返回")
	expect_eq(result.entry_id, &"submit", "返回结果保留条目提交信息")
	expect_true(context.register_action(&"submit", _handle_none_action), "重复注册覆盖全局动作")
	expect_eq(
		context.resolve_action(&"any_page", &"submit").call(context, entry).kind,
		MenuResult.Kind.NONE,
		"解析到覆盖后的回调",
	)
	expect_true(context.unregister_action(&"submit"), "注销全局动作成功")
	expect_false(context.has_action(&"submit"), "注销后查询为 false")
	expect_false(context.resolve_action(&"any_page", &"submit").is_valid(), "注销后解析无效")
	expect_false(context.unregister_action(&"submit"), "重复注销返回 false")


## 页面动作优先于同名全局动作，注销页面动作后自动回退到全局动作。
func test_page_actions_override_global_and_removal_restores_fallback() -> void:
	var context: MenuContext = MenuContext.new()
	expect_false(context.register_page_action(&"", &"save", _handle_none_action), "空页面标识失败")
	expect_false(context.register_page_action(&"pause", &"", _handle_none_action), "空条目标识失败")
	expect_false(context.register_page_action(&"pause", &"save", Callable()), "无效回调失败")
	expect_true(context.register_action(&"save", _handle_none_action), "先注册全局 save 动作")
	expect_true(context.register_page_action(&"pause", &"save", _handle_submit_action), "注册页面内动作")
	expect_true(context.has_page_action(&"pause", &"save"), "可查询页面内动作")
	expect_false(context.has_page_action(&"main", &"save"), "其它页面没有同名页面动作")
	var entry: MenuEntryState = MenuEntryState.new(&"save")
	expect_eq(
		context.resolve_action(&"pause", &"save").call(context, entry).kind,
		MenuResult.Kind.SUBMITTED,
		"pause 页面解析到页面内动作",
	)
	expect_eq(
		context.resolve_action(&"main", &"save").call(context, entry).kind,
		MenuResult.Kind.NONE,
		"main 页面回退到全局动作",
	)
	expect_true(context.register_page_action(&"pause", &"save", _handle_none_action), "覆盖页面内动作")
	expect_eq(
		context.resolve_action(&"pause", &"save").call(context, entry).kind,
		MenuResult.Kind.NONE,
		"解析到覆盖后的页面动作",
	)
	expect_false(context.unregister_page_action(&"main", &"save"), "注销不存在的页面动作失败")
	expect_false(context.unregister_page_action(&"pause", &"missing"), "注销不存在的条目动作失败")
	expect_true(context.unregister_page_action(&"pause", &"save"), "注销页面动作成功")
	expect_false(context.has_page_action(&"pause", &"save"), "页面动作已移除")
	expect_true(context.has_action(&"save"), "注销页面动作不会删除全局动作")
	expect_true(context.resolve_action(&"pause", &"save").is_valid(), "移除页面动作后仍能解析")
	expect_false(context.unregister_page_action(&"pause", &"save"), "重复注销页面动作失败")


## 业务服务支持任意非空值、覆盖和注销，未注册时读取返回 null。
func test_services_set_get_overwrite_and_remove() -> void:
	var context: MenuContext = MenuContext.new()
	var first: Dictionary[String, Variant] = {"volume": 4}
	var second: Array[int] = [1, 2, 3]
	expect_false(context.has_service(&"audio"), "开始没有音频服务")
	expect_null(context.get_service(&"audio"), "缺失服务返回 null")
	expect_false(context.set_service(&"", first), "空服务标识失败")
	expect_false(context.set_service(&"audio", null), "null 服务失败")
	expect_true(context.set_service(&"audio", first), "注册业务服务成功")
	expect_true(context.has_service(&"audio"), "可查询已注册服务")
	expect_true(is_same(context.get_service(&"audio"), first), "读取到原始服务对象")
	expect_true(context.set_service(&"audio", second), "同标识覆盖服务")
	expect_true(is_same(context.get_service(&"audio"), second), "读取到覆盖后的服务")
	expect_true(context.set_service(&"disabled_audio", false), "falsy 非 null 值仍可作为服务")
	expect_eq(context.get_service(&"disabled_audio"), false, "falsy 服务原样返回")
	expect_true(context.unregister_service(&"audio"), "注销服务成功")
	expect_false(context.has_service(&"audio"), "注销后不存在")
	expect_null(context.get_service(&"audio"), "注销后读取返回 null")
	expect_false(context.unregister_service(&"audio"), "重复注销失败")


## 工厂回调：返回页面标识为 main 的会话并记录收到的参数。
func _create_main(p_context: MenuContext, p_payload: Variant) -> MenuSession:
	_factory_context = p_context
	_factory_payload = p_payload
	var entries: Array[MenuEntryState] = [MenuEntryState.new(&"a")]
	return MenuSession.new(MenuState.new(&"main", entries))


## 工厂回调：返回页面标识为 main 但焦点不同的会话，用于识别覆盖。
func _create_other(_p_context: MenuContext, _p_payload: Variant) -> MenuSession:
	var entries: Array[MenuEntryState] = [MenuEntryState.new(&"other")]
	return MenuSession.new(MenuState.new(&"main", entries))


## 动作回调：返回空操作结果。
func _handle_none_action(_p_context: MenuContext, _p_entry: MenuEntryState) -> MenuResult:
	return MenuResult.none()


## 动作回调：提交当前条目。
func _handle_submit_action(_p_context: MenuContext, p_entry: MenuEntryState) -> MenuResult:
	return MenuResult.submitted(p_entry.id)
