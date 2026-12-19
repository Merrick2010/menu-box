@tool
@icon("res://addons/menu_box/icons/menu_context.svg")
class_name MenuContext
extends RefCounted


##
## 菜单运行时的依赖与扩展注册中心。
##
## 集中保存页面工厂、条目动作回调以及业务服务，使会话和栈不直接访问 autoload。[br]
## 页面工厂签名为 `(context: MenuContext, payload: Variant) -> MenuSession`。[br]
## 条目动作签名为 `(context: MenuContext, entry: MenuEntryState) -> MenuResult`。
##


## 页面标识到页面工厂回调的映射。
var _page_factories: Dictionary[StringName, Callable] = {}

## 全局动作标识到动作回调的映射。
var _actions: Dictionary[StringName, Callable] = {}

## 页面标识到页面内条目标识动作回调的映射。[br]
## GDScript 不支持嵌套类型化集合，内层值在访问时转换为 Dictionary[StringName, Callable]。
var _page_actions: Dictionary[StringName, Variant] = {}

## 服务标识到业务服务对象的映射。
var _services: Dictionary[StringName, Variant] = {}


## 注册页面工厂，已有相同页面标识时覆盖旧工厂。[br]
## 页面标识为空或回调无效时返回 false。
func register_page(p_page_id: StringName, p_factory: Callable) -> bool:
	if p_page_id.is_empty() or not p_factory.is_valid():
		return false
	_page_factories[p_page_id] = p_factory
	return true


## 注销页面工厂，页面未注册时返回 false。
func unregister_page(p_page_id: StringName) -> bool:
	if not _page_factories.has(p_page_id):
		return false
	_page_factories.erase(p_page_id)
	return true


## 判断指定页面是否已注册工厂。
func has_page(p_page_id: StringName) -> bool:
	return _page_factories.has(p_page_id)


## 按页面标识创建会话并传入载荷，失败时返回 null。[br]
## 工厂未注册、回调无效、返回对象不是 [MenuSession] 或页面标识不匹配时均会失败。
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


## 注册全局动作回调，已有相同动作标识时覆盖旧回调。[br]
## 动作标识为空或回调无效时返回 false。
func register_action(p_action_id: StringName, p_handler: Callable) -> bool:
	if p_action_id.is_empty() or not p_handler.is_valid():
		return false
	_actions[p_action_id] = p_handler
	return true


## 注销全局动作回调，动作未注册时返回 false。
func unregister_action(p_action_id: StringName) -> bool:
	if not _actions.has(p_action_id):
		return false
	_actions.erase(p_action_id)
	return true


## 判断指定全局动作是否已注册。
func has_action(p_action_id: StringName) -> bool:
	return _actions.has(p_action_id)


## 注册页面内的条目动作回调，已有相同页面与条目时覆盖旧回调。[br]
## 页面标识、条目标识为空或回调无效时返回 false。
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


## 注销页面内的条目动作回调，未注册时返回 false。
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


## 判断指定页面内是否注册了条目动作。
func has_page_action(p_page_id: StringName, p_entry_id: StringName) -> bool:
	if not _page_actions.has(p_page_id):
		return false
	var actions: Dictionary[StringName, Callable] = _page_actions[p_page_id]
	return actions.has(p_entry_id)


## 查找提交条目对应的动作回调，未找到时返回无效回调。[br]
## 先查找页面内注册的条目动作，再以条目标识作为全局动作标识回退查找。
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
## 服务标识为空或服务为 null 时返回 false。
func set_service(p_service_id: StringName, p_service: Variant) -> bool:
	if p_service_id.is_empty() or p_service == null:
		return false
	_services[p_service_id] = p_service
	return true


## 注销业务服务，服务未注册时返回 false。
func unregister_service(p_service_id: StringName) -> bool:
	if not _services.has(p_service_id):
		return false
	_services.erase(p_service_id)
	return true


## 判断指定业务服务是否已注册。
func has_service(p_service_id: StringName) -> bool:
	return _services.has(p_service_id)


## 读取业务服务，未注册时返回 null。
func get_service(p_service_id: StringName) -> Variant:
	return _services.get(p_service_id, null)
