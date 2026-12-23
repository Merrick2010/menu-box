@tool
@icon("res://addons/menu_box/icons/menu_context.svg")
class_name MenuContext
extends RefCounted


##
## 菜单运行时的依赖与扩展注册中心。
##
## 集中保存页面工厂、条目动作和业务服务，供 [MenuSession] 与 [MenuStack] 使用。[br]
## 注册表只存在于当前实例中，不访问 autoload 或场景节点，也不会自动清空。[br]
## 动作解析先查页面内注册，未命中时再按条目标识回退到全局动作。
##


## 页面标识到页面工厂回调的映射，默认空字典。[br]
## 键为 [method register_page] 接受的非空页面标识，值为有效的 [Callable]。[br]
## 仅由页面注册与注销方法修改，[method create_session] 会按键调用其中的工厂。
var _page_factories: Dictionary[StringName, Callable] = {}

## 全局动作标识到动作回调的映射，默认空字典。[br]
## 键为 [method register_action] 接受的非空动作标识，实际以条目标识作为回退查找键。[br]
## 仅由全局动作注册与注销方法修改。
var _actions: Dictionary[StringName, Callable] = {}

## 页面标识到该页条目动作表的嵌套映射，默认空字典。[br]
## 外层键为页面标识，外层值实际是 [code]Dictionary[StringName, Callable][/code]。[br]
## GDScript 不支持嵌套类型化集合，因此外层值以 [Variant] 保存，访问时再转回内层类型。[br]
## 某页的全部条目动作被注销后，该页对应的内层字典会一并移除。
var _page_actions: Dictionary[StringName, Variant] = {}

## 服务标识到业务服务对象的映射，默认空字典。[br]
## 值可为任意非 [code]null[/code] 的 [Variant]，本类不校验其类型。[br]
## 仅由服务注册与注销方法修改。
var _services: Dictionary[StringName, Variant] = {}


## 注册页面工厂，已有相同页面标识时覆盖旧工厂。[br]
## 注册只检查标识和回调有效性，不检查回调签名或返回类型。[br]
## [param p_page_id] 页面标识，不能为空 [StringName]。[br]
## [param p_factory] 页面工厂回调，须为有效 [Callable]，由 [method create_session] 同步调用。[br]
## 回调接收 [code](p_context: MenuContext, p_payload: Variant)[/code]。[br]
## 示例参数名：[code]p_context[/code] 是当前上下文，[code]p_payload[/code] 是调用方传入的载荷。[br]
## 回调须返回 [MenuSession]，其 [member MenuSession.state] 的页面 id 应与 [param p_page_id] 相同。[br]
## 返回其他值、状态为空的会话或页面不匹配的会话时，[method create_session] 返回 [code]null[/code]。[br]
## 成功返回 [code]true[/code]。标识为空或回调无效时返回 [code]false[/code] 且不修改已有注册。
func register_page(p_page_id: StringName, p_factory: Callable) -> bool:
	if p_page_id.is_empty() or not p_factory.is_valid():
		return false
	_page_factories[p_page_id] = p_factory
	return true


## 注销页面工厂，不影响已创建的会话、已有动作注册或服务。[br]
## [param p_page_id] 要注销的页面标识。[br]
## 存在并移除成功时返回 [code]true[/code]，未注册时返回 [code]false[/code]。
func unregister_page(p_page_id: StringName) -> bool:
	if not _page_factories.has(p_page_id):
		return false
	_page_factories.erase(p_page_id)
	return true


## 判断指定页面是否已注册工厂。[br]
## 只检查是否注册过，不验证工厂回调当前是否仍有效。[br]
## [param p_page_id] 要查询的页面标识，空标识或未注册时返回 [code]false[/code]。
func has_page(p_page_id: StringName) -> bool:
	return _page_factories.has(p_page_id)


## 调用已注册的页面工厂同步创建会话，并把载荷原样传给工厂。[br]
## 每次调用都会重新调用工厂，本方法不缓存会话，是否复用由工厂决定。[br]
## 以下任一情况都返回 [code]null[/code]：页面标识未注册、工厂回调已失效、工厂返回的不是
## [MenuSession]、返回会话的 [member MenuSession.state] 为 [code]null[/code]，
## 或该状态的 [member MenuState.page_id] 与 [param p_page_id] 不匹配。[br]
## [param p_page_id] 已用 [method register_page] 注册的页面标识。[br]
## [param p_payload] 原样传给页面工厂的任意数据，默认 [code]null[/code]，本类不解释也不复制它。[br]
## 成功时返回工厂创建并通过上述校验的 [MenuSession]。
func create_session(p_page_id: StringName, p_payload: Variant = null) -> MenuSession:
	if not _page_factories.has(p_page_id):
		return null
	var factory: Callable = _page_factories[p_page_id]
	if not factory.is_valid():
		return null
	var created: Variant = factory.call(self, p_payload)
	if not created is MenuSession:
		return null
	var session: MenuSession = created
	if session.state == null or session.state.page_id != p_page_id:
		return null
	return session


## 注册全局动作，已有相同动作标识时覆盖旧回调。[br]
## 条目所属页面没有注册同标识的条目动作时，全局动作作为回退被查找。[br]
## [param p_action_id] 全局动作标识，也是回退时匹配的条目标识，不能为空。[br]
## [param p_handler] 动作回调，须为有效 [Callable]，由 [MenuStack] 同步调用。[br]
## 回调接收 [code](p_context: MenuContext, p_entry: MenuEntryState)[/code]。[br]
## 示例参数名：[code]p_context[/code] 是当前上下文，[code]p_entry[/code] 是本次提交的条目。[br]
## 回调须返回 [MenuResult]。[br]
## 其他返回值会使该次提交以 INVALID_ACTION_RESULT 被拒绝。[br]
## 成功返回 [code]true[/code]。标识为空或回调无效时返回 [code]false[/code] 且不修改已有注册。
func register_action(p_action_id: StringName, p_handler: Callable) -> bool:
	if p_action_id.is_empty() or not p_handler.is_valid():
		return false
	_actions[p_action_id] = p_handler
	return true


## 注销全局动作，不影响页面内注册的条目动作。[br]
## [param p_action_id] 要注销的全局动作标识。[br]
## 存在并移除成功时返回 [code]true[/code]，未注册时返回 [code]false[/code]。
func unregister_action(p_action_id: StringName) -> bool:
	if not _actions.has(p_action_id):
		return false
	_actions.erase(p_action_id)
	return true


## 判断指定全局动作是否已注册。[br]
## 只检查是否注册过，不验证动作回调当前是否仍有效。[br]
## [param p_action_id] 要查询的全局动作标识，空标识或未注册时返回 [code]false[/code]。
func has_action(p_action_id: StringName) -> bool:
	return _actions.has(p_action_id)


## 注册页面内的条目动作，同一页面下相同条目标识时覆盖旧回调。[br]
## 同一页面的其他条目动作以及全局动作不受影响。[br]
## [param p_page_id] 所属页面标识，不能为空。[br]
## [param p_entry_id] 页面内的条目标识，不能为空。[br]
## [param p_handler] 条目动作回调，须为有效 [Callable]，由 [MenuStack] 同步调用。[br]
## 回调接收 [code](p_context: MenuContext, p_entry: MenuEntryState)[/code]。[br]
## 示例参数名：[code]p_context[/code] 是当前上下文，[code]p_entry[/code] 是本次提交的条目。[br]
## 回调须返回 [MenuResult]。[br]
## 其他返回值会使该次提交以 INVALID_ACTION_RESULT 被拒绝。[br]
## 成功返回 [code]true[/code]。任一标识为空或回调无效时返回 [code]false[/code] 且不修改已有注册。
func register_page_action(
	p_page_id: StringName,
	p_entry_id: StringName,
	p_handler: Callable,
) -> bool:
	if p_page_id.is_empty() or p_entry_id.is_empty() or not p_handler.is_valid():
		return false
	var actions: Dictionary[StringName, Callable] = {}
	if _page_actions.has(p_page_id):
		actions = _page_actions[p_page_id]
	actions[p_entry_id] = p_handler
	_page_actions[p_page_id] = actions
	return true


## 注销页面内的条目动作。[br]
## 只移除该页面的该条目动作，页面内最后一个动作被移除时同时清除该页面的内层字典。[br]
## [param p_page_id] 所属页面标识。[br]
## [param p_entry_id] 要注销的条目标识。[br]
## 页面或条目没有对应注册时返回 [code]false[/code]，成功移除时返回 [code]true[/code]。
func unregister_page_action(p_page_id: StringName, p_entry_id: StringName) -> bool:
	if not _page_actions.has(p_page_id):
		return false
	var actions: Dictionary[StringName, Callable] = _page_actions[p_page_id]
	if not actions.has(p_entry_id):
		return false
	actions.erase(p_entry_id)
	if actions.is_empty():
		_page_actions.erase(p_page_id)
	return true


## 判断指定页面内是否注册了条目动作。[br]
## 只检查是否注册过，不验证动作回调当前是否仍有效。[br]
## [param p_page_id] 所属页面标识，该页面没有注册任何条目动作时直接返回 [code]false[/code]。[br]
## [param p_entry_id] 要查询的条目标识，两层都命中时返回 [code]true[/code]。
func has_page_action(p_page_id: StringName, p_entry_id: StringName) -> bool:
	if not _page_actions.has(p_page_id):
		return false
	var actions: Dictionary[StringName, Callable] = _page_actions[p_page_id]
	return actions.has(p_entry_id)


## 查找提交条目时应调用的动作回调，未找到时返回空 [Callable]。[br]
## 先查 [param p_page_id] 页内以 [param p_entry_id] 注册的条目动作，
## 没有有效回调时再以 [param p_entry_id] 作为全局动作标识回退查找。[br]
## 已注册但当前失效的回调会被跳过，页内回调失效时仍会尝试全局回调。[br]
## [param p_page_id] 条目所在页面的标识。[br]
## [param p_entry_id] 被提交条目的标识，也是全局回退查找的键。[br]
## 返回有效的动作回调。都没有时返回 [code]Callable()[/code]，可用 [code]is_valid()[/code] 判断。
func resolve_action(p_page_id: StringName, p_entry_id: StringName) -> Callable:
	if _page_actions.has(p_page_id):
		var actions: Dictionary[StringName, Callable] = _page_actions[p_page_id]
		if actions.has(p_entry_id):
			var scoped_handler: Callable = actions[p_entry_id]
			if scoped_handler.is_valid():
				return scoped_handler
	if _actions.has(p_entry_id):
		var global_handler: Callable = _actions[p_entry_id]
		if global_handler.is_valid():
			return global_handler
	return Callable()


## 注册业务服务，已有相同标识时覆盖旧服务。[br]
## 服务可为任意非 [code]null[/code] 的 [Variant]，本类不校验其类型。[br]
## [param p_service_id] 服务标识，不能为空 [StringName]。[br]
## [param p_service] 要保存的服务对象。传 [code]null[/code] 不会注销旧服务，
## 而是返回 [code]false[/code] 并保持原注册不变。[br]
## 成功返回 [code]true[/code]。标识为空或服务为 [code]null[/code] 时返回 [code]false[/code]。
func set_service(p_service_id: StringName, p_service: Variant) -> bool:
	if p_service_id.is_empty() or p_service == null:
		return false
	_services[p_service_id] = p_service
	return true


## 注销业务服务。[br]
## [param p_service_id] 要注销的服务标识。[br]
## 存在并移除成功时返回 [code]true[/code]，未注册时返回 [code]false[/code]。
func unregister_service(p_service_id: StringName) -> bool:
	if not _services.has(p_service_id):
		return false
	_services.erase(p_service_id)
	return true


## 判断指定业务服务是否已注册。[br]
## [param p_service_id] 要查询的服务标识，空标识或未注册时返回 [code]false[/code]。
func has_service(p_service_id: StringName) -> bool:
	return _services.has(p_service_id)


## 读取业务服务。[br]
## [param p_service_id] 要读取的服务标识，未注册或为空标识时返回 [code]null[/code]。[br]
## 返回注册时保存的原对象，不是副本。
func get_service(p_service_id: StringName) -> Variant:
	return _services.get(p_service_id, null)
