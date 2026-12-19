@tool
@icon("res://addons/menu_box/icons/menu_scene_host.svg")
class_name MenuSceneHost
extends Control


##
## 场景式子菜单宿主，用独立场景承载 [MenuStack] 中的子菜单会话。
##
## 所有场景层共用控制器唯一的上下文、会话栈、路由器与业务动作。[br]
## 每个活动子菜单对应一个场景实例和一个会话，父层保留在下方。[br]
## 宿主负责叠加、暂停、输入隔离、隐藏、恢复、复用与释放，
## 不修改菜单条目状态，也不接管业务返回值处理。
##


## 子菜单层成为最上方活动子菜单层时发出，可用于播放进入过渡。
signal layer_activated(page_id: StringName, scene_root: Control, session: MenuSession)

## 子菜单层被新层覆盖、弹出或隐藏时发出，此时场景实例仍然有效。
signal layer_deactivated(page_id: StringName, scene_root: Control, session: MenuSession)

## 不复用的子菜单层即将释放时发出，场景根节点此时仍然有效。
signal layer_released(page_id: StringName, scene_root: Control)


## 可在检查器中配置的场景式子菜单列表。
@export var submenus: Array[MenuSceneRegistration] = []

## 基础菜单所在的整层根节点。[br]
## 留空时使用控制器的根展示器的 view_container。[br]
## 不得是宿主自身、宿主祖先或宿主后代；无效时发出警告并跳过冻结。
@export var base_layer: Control = null


## 当前连接并在其中登记页面的控制器，未连接时为 null。
var controller: MenuController = null

## 是否已经连接到控制器。
var _is_attached: bool = false

## 当前使用的共享菜单上下文。
var _context: MenuContext = null

## 当前使用的共享会话栈。
var _stack: MenuStack = null

## 页面标识到登记信息的映射。
var _registrations: Dictionary[StringName, MenuSceneRegistration] = {}

## 本宿主向上下文登记的页面标识集合。
var _registered_page_ids: Dictionary[StringName, bool] = {}

## 会话到场景层记录的映射，包含活动层与空闲复用层。
var _layers_by_session: Dictionary[MenuSession, MenuSceneLayer] = {}

## 页面标识到空闲可复用场景层的列表，采用后进先出顺序。
var _idle_layers: Dictionary[StringName, Array] = {}

## 当前存活的活动层与空闲层记录。
var _all_layers: Array[MenuSceneLayer] = []

## 控制器的根展示器，由宿主固定到底层非场景会话。
var _root_presenter: MenuPresenter = null

## 连接前根展示器使用的路由器。
var _root_original_router: MenuInputRouter = null

## 根展示器上一次固定到的会话。
var _root_last_target: MenuSession = null

## 根展示器是否已经被宿主固定过。
var _root_has_pinned: bool = false

## 解析得到的基础菜单整层根节点。
var _base_control: Control = null

## 冻结前基础层的节点处理模式。
var _saved_base_mode: Node.ProcessMode = Node.PROCESS_MODE_INHERIT

## 是否已经保存基础层的节点处理模式。
var _has_saved_base_mode: bool = false

## 由宿主创建、仅覆盖宿主区域的鼠标输入拦截层。
var _input_blocker: Control = null

## 是否正在执行分层同步，防止信号回调递归破坏状态。
var _is_syncing: bool = false

## 同步期间是否又收到了同步请求。
var _sync_requested: bool = false


## 单个子菜单场景层及其会话的运行时记录。
class MenuSceneLayer:
	## 登记时使用的子菜单页面标识。
	var page_id: StringName = &""

	## 实例化得到的场景根节点。
	var scene_root: Control = null

	## 场景内声明菜单条目的页面。
	var page: MenuPage = null

	## 本层展示并复用的菜单会话。
	var session: MenuSession = null

	## 本层内所有观察该会话的展示器。
	var presenters: Array[MenuPresenter] = []

	## 会话弹出后是否保留场景实例供下次打开复用。
	var reuse_session: bool = true

	## 进入停用或空闲前场景根节点原本的节点处理模式。
	var original_process_mode: Node.ProcessMode = Node.PROCESS_MODE_INHERIT

	## 是否位于空闲复用池中。
	var is_idle: bool = false

	## 当前是否是最上方的活动场景层。
	var is_top_active: bool = false


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _is_attached:
		_ensure_input_blocker()


func _exit_tree() -> void:
	if _is_attached:
		_teardown(false)


## 连接控制器并登记全部场景式子菜单。[br]
## 同一控制器重复连接返回 true；控制器尚未 setup、页面冲突或登记无效时返回 false。[br]
## 失败时不会留下部分页面登记，也不会改变控制器原有的运行模式。
func attach(p_controller: MenuController) -> bool:
	if p_controller == null:
		push_error("MenuSceneHost 无法连接为 null 的 MenuController。")
		return false
	if _is_attached:
		if controller == p_controller:
			return true
		push_error("MenuSceneHost 已经连接到另一个 MenuController。")
		return false
	if not p_controller.is_setup() or p_controller.context == null or p_controller.stack == null:
		push_error("MenuSceneHost 需要已 setup 的 MenuController。")
		return false
	controller = p_controller
	_context = p_controller.context
	_stack = p_controller.stack
	for authored: MenuSceneRegistration in submenus:
		if authored == null:
			push_error("MenuSceneHost 的 submenus 中存在 null 登记，已取消连接。")
			_rollback_attach()
			return false
		if not _register_page(authored):
			_rollback_attach()
			return false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ensure_input_blocker()
	_root_presenter = controller.presenter
	_root_original_router = controller.router
	_root_last_target = null
	_root_has_pinned = false
	_resolve_base_control()
	_is_attached = true
	if not _stack.active_session_changed.is_connected(_on_active_session_changed):
		_stack.active_session_changed.connect(_on_active_session_changed)
	_sync_layers()
	return true


## 断开控制器连接并释放全部子菜单场景。[br]
## 仍有活动场景式子菜单时拒绝操作并返回 false；未连接或清理完成时返回 true。
func detach() -> bool:
	if not _is_attached:
		return true
	if _has_active_hosted_layer():
		push_error("MenuSceneHost 仍有活动的场景式子菜单，不能 detach。")
		return false
	_teardown(true)
	return true


## 判断宿主当前是否已连接控制器。
func is_attached() -> bool:
	return _is_attached


## 在运行时登记一个场景式子菜单。[br]
## 页面标识为空、场景为空、标识重复或与控制器页面冲突时返回 false。
func register_submenu(
	p_page_id: StringName,
	p_scene: PackedScene,
	p_parent_mode: MenuSceneRegistration.ParentMode = MenuSceneRegistration.ParentMode.FROZEN,
) -> bool:
	if p_page_id.is_empty() or p_scene == null:
		return false
	if _is_attached:
		if _registrations.has(p_page_id) or _context.has_page(p_page_id):
			return false
		var registration: MenuSceneRegistration = MenuSceneRegistration.create(
			p_page_id,
			p_scene,
			p_parent_mode,
		)
		if not _register_page(registration):
			return false
		submenus.append(registration)
		return true
	if _has_authored_page_id(p_page_id):
		return false
	submenus.append(MenuSceneRegistration.create(p_page_id, p_scene, p_parent_mode))
	return true


## 注销一个场景式子菜单，同时释放它的空闲实例。[br]
## 页面仍有活动场景层，或标识没有登记时返回 false。
func unregister_submenu(p_page_id: StringName) -> bool:
	if not _is_attached:
		return _remove_authored_registration(p_page_id)
	var registration: MenuSceneRegistration = _registrations.get(p_page_id) as MenuSceneRegistration
	if registration == null:
		return false
	if _has_active_layer_for_page(p_page_id):
		push_error("MenuSceneHost 无法注销仍有活动场景层的页面 '%s'。" % p_page_id)
		return false
	var layers_to_release: Array[MenuSceneLayer] = []
	for layer: MenuSceneLayer in _all_layers:
		if layer.page_id == p_page_id:
			layers_to_release.append(layer)
	for layer: MenuSceneLayer in layers_to_release:
		_release_layer(layer)
	_context.unregister_page(p_page_id)
	_registrations.erase(p_page_id)
	_registered_page_ids.erase(p_page_id)
	_remove_authored_registration(p_page_id)
	return true


## 返回指定活动或空闲会话对应的子菜单场景根节点。[br]
## 会话不属于宿主或已经释放时返回 null。
func get_layer_root(p_session: MenuSession) -> Control:
	var layer: MenuSceneLayer = _layers_by_session.get(p_session) as MenuSceneLayer
	if layer == null or layer.scene_root == null or not is_instance_valid(layer.scene_root):
		return null
	return layer.scene_root


## 返回指定页面当前仍保留的实例数量，包含活动层与空闲复用层。
func get_layer_count(p_page_id: StringName) -> int:
	var count: int = 0
	for layer: MenuSceneLayer in _all_layers:
		if layer.page_id == p_page_id:
			count += 1
	return count


## 返回宿主内部用于隔离下层鼠标输入的拦截控件。[br]
## 仅最上方活动场景层存在时可见。
func get_input_blocker() -> Control:
	return _input_blocker


## 登记一份已通过字段校验的子菜单信息并创建上下文工厂。
func _register_page(p_registration: MenuSceneRegistration) -> bool:
	var page_id: StringName = p_registration.page_id
	if page_id.is_empty() or p_registration.scene == null:
		push_error("MenuSceneHost 发现缺少页面标识或场景的登记。")
		return false
	if _registrations.has(page_id):
		push_error("MenuSceneHost 发现重复登记页面 '%s'。" % page_id)
		return false
	if _context.has_page(page_id):
		push_error("MenuSceneHost 的页面 '%s' 与控制器已有页面冲突。" % page_id)
		return false
	var factory: Callable = Callable(self, &"_create_submenu_session").bind(page_id)
	if not _context.register_page(page_id, factory):
		return false
	_registrations[page_id] = p_registration
	_registered_page_ids[page_id] = true
	return true


## 回滚连接失败前已经创建的上下文页面登记。
func _rollback_attach() -> void:
	for registered_id: StringName in _registered_page_ids.keys():
		_context.unregister_page(registered_id)
	_registered_page_ids.clear()
	_registrations.clear()
	controller = null
	_context = null
	_stack = null
	_root_presenter = null
	_root_original_router = null
	_base_control = null
	_has_saved_base_mode = false


## 解析并保存基础菜单整层根节点与原始处理模式。
func _resolve_base_control() -> void:
	var candidate: Control = base_layer
	var is_fallback: bool = candidate == null
	if is_fallback and _root_presenter != null:
		candidate = _root_presenter.view_container
	if candidate == null or not is_instance_valid(candidate):
		_base_control = null
		_has_saved_base_mode = false
		return
	if candidate == self or candidate.is_ancestor_of(self) or self.is_ancestor_of(candidate):
		if not is_fallback:
			push_warning("MenuSceneHost.base_layer 不能是宿主自身、其祖先或后代，已跳过冻结。")
		else:
			push_warning("MenuSceneHost 的根展示器容器与宿主重叠，已跳过冻结。")
		_base_control = null
		_has_saved_base_mode = false
		return
	_base_control = candidate
	_saved_base_mode = candidate.process_mode
	_has_saved_base_mode = true


## 断开所有信号、释放场景层、恢复展示器与处理模式并注销宿主页面。
func _teardown(p_restore_presenter: bool) -> void:
	var old_stack: MenuStack = _stack
	var old_context: MenuContext = _context
	_is_attached = false
	if old_stack != null:
		if old_stack.active_session_changed.is_connected(_on_active_session_changed):
			old_stack.active_session_changed.disconnect(_on_active_session_changed)
	var layers: Array = _all_layers.duplicate()
	for entry: Variant in layers:
		var layer: MenuSceneLayer = entry as MenuSceneLayer
		_release_layer(layer)
	_layers_by_session.clear()
	_idle_layers.clear()
	_all_layers.clear()
	_restore_base_control()
	if p_restore_presenter and _root_presenter != null and is_instance_valid(_root_presenter):
		if old_stack != null:
			_root_presenter.bind(old_stack, _root_original_router, _root_presenter.view_container)
		else:
			_root_presenter.unbind()
	if old_context != null:
		for registered_id: StringName in _registered_page_ids.keys():
			old_context.unregister_page(registered_id)
	_registered_page_ids.clear()
	_registrations.clear()
	if _input_blocker != null and is_instance_valid(_input_blocker):
		_input_blocker.queue_free()
	_input_blocker = null
	_is_syncing = false
	_sync_requested = false
	controller = null
	_context = null
	_stack = null
	_root_presenter = null
	_root_original_router = null
	_root_last_target = null
	_root_has_pinned = false
	_base_control = null
	_has_saved_base_mode = false


## 恢复基础层冻结前的处理模式并清空保存状态。
func _restore_base_control() -> void:
	if (
		_has_saved_base_mode
		and _base_control != null
		and is_instance_valid(_base_control)
	):
		_base_control.process_mode = _saved_base_mode
	_has_saved_base_mode = false


## 确保宿主拥有全尺寸、可拦截鼠标的输入层。
func _ensure_input_blocker() -> void:
	if _input_blocker != null and is_instance_valid(_input_blocker):
		return
	var blocker: Control = Control.new()
	blocker.name = "MenuSceneInputBlocker"
	blocker.mouse_filter = Control.MOUSE_FILTER_STOP
	blocker.focus_mode = Control.FOCUS_NONE
	blocker.visible = false
	add_child(blocker)
	blocker.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_input_blocker = blocker


## 返回页面标识是否已经存在于检查器或运行时登记列表中。
func _has_authored_page_id(p_page_id: StringName) -> bool:
	for registration: MenuSceneRegistration in submenus:
		if registration != null and registration.page_id == p_page_id:
			return true
	return false


## 从检查器登记列表中移除指定页面，返回是否找到并移除。
func _remove_authored_registration(p_page_id: StringName) -> bool:
	for index: int in range(submenus.size() - 1, -1, -1):
		var registration: MenuSceneRegistration = submenus[index]
		if registration != null and registration.page_id == p_page_id:
			submenus.remove_at(index)
			return true
	return false


## 判断指定页面是否还有仍在会话栈中的场景层。
func _has_active_layer_for_page(p_page_id: StringName) -> bool:
	for layer: MenuSceneLayer in _all_layers:
		if layer.page_id == p_page_id and not layer.is_idle:
			return true
	return false


## 判断宿主是否还有尚未回到空闲池的场景层。
func _has_active_hosted_layer() -> bool:
	for layer: MenuSceneLayer in _all_layers:
		if not layer.is_idle:
			return true
	return false


## 获取指定会话对应的非空闲场景层。
func _get_active_layer(p_session: MenuSession) -> MenuSceneLayer:
	if p_session == null:
		return null
	var layer: MenuSceneLayer = _layers_by_session.get(p_session) as MenuSceneLayer
	if layer == null or layer.is_idle:
		return null
	return layer


## 菜单栈请求创建场景子菜单会话时调用的页面工厂。[br]
## 优先复用该页面的空闲实例，否则实例化并校验登记的场景。
func _create_submenu_session(
	_p_context: MenuContext,
	p_payload: Variant,
	p_page_id: StringName,
) -> MenuSession:
	if not _is_attached or _context == null or _stack == null:
		return null
	var registration: MenuSceneRegistration = _registrations.get(p_page_id) as MenuSceneRegistration
	if registration == null or registration.scene == null:
		return null
	var reused: MenuSceneLayer = _take_idle_layer(p_page_id)
	if reused != null:
		return reused.session
	var instance: Node = registration.scene.instantiate()
	if instance == null:
		push_error("MenuSceneHost 无法实例化子菜单场景 '%s'。" % p_page_id)
		return null
	if not (instance is Control):
		push_error("MenuSceneHost 的子菜单 '%s' 根节点不是 Control。" % p_page_id)
		instance.free()
		return null
	var root: Control = instance as Control
	var original_mode: Node.ProcessMode = root.process_mode
	root.visible = false
	add_child(root)
	var page: MenuPage = _find_single_page(root)
	if page == null:
		push_error("MenuSceneHost 的子菜单 '%s' 必须恰好包含一个 MenuPage。" % p_page_id)
		_discard_root(root)
		return null
	if page.page_id != p_page_id:
		push_error(
			"MenuSceneHost 的子菜单 '%s' 中 MenuPage.page_id 为 '%s'，两者必须一致。"
			% [p_page_id, page.page_id],
		)
		_discard_root(root)
		return null
	var presenters: Array[MenuPresenter] = []
	_collect_presenters(root, presenters)
	var session: MenuSession = page.create_session(_context, p_payload)
	if session == null:
		_discard_root(root)
		return null
	var layer: MenuSceneLayer = MenuSceneLayer.new()
	layer.page_id = p_page_id
	layer.scene_root = root
	layer.page = page
	layer.session = session
	layer.presenters = presenters
	layer.reuse_session = page.reuse_session
	layer.original_process_mode = original_mode
	layer.is_idle = false
	layer.is_top_active = false
	_all_layers.append(layer)
	_layers_by_session[session] = layer
	for presenter: MenuPresenter in presenters:
		presenter.bind_session(
			_stack,
			session,
			controller.router,
			presenter.view_container,
		)
	return session


## 从指定页面的空闲池取出最近归还的层并恢复为活动记录。
func _take_idle_layer(p_page_id: StringName) -> MenuSceneLayer:
	var pool: Array = _idle_layers.get(p_page_id, [])
	while not pool.is_empty():
		var layer: MenuSceneLayer = pool.pop_back() as MenuSceneLayer
		if layer == null:
			continue
		if layer.scene_root == null or not is_instance_valid(layer.scene_root):
			_release_layer(layer)
			continue
		layer.is_idle = false
		if pool.is_empty():
			_idle_layers.erase(p_page_id)
		return layer
	if _idle_layers.has(p_page_id):
		_idle_layers.erase(p_page_id)
	return null


## 把弹出但保留复用的层隐藏、停用并放回空闲池。
func _put_layer_idle(p_layer: MenuSceneLayer) -> void:
	p_layer.is_idle = true
	p_layer.is_top_active = false
	if p_layer.scene_root != null and is_instance_valid(p_layer.scene_root):
		p_layer.scene_root.visible = false
		p_layer.scene_root.process_mode = Node.PROCESS_MODE_DISABLED
	var pool: Array = _idle_layers.get(p_layer.page_id, [])
	if not pool.has(p_layer):
		pool.append(p_layer)
	_idle_layers[p_layer.page_id] = pool


## 从全部索引移除一个场景层并释放其根节点，必要时发出 layer_released。
func _release_layer(p_layer: MenuSceneLayer) -> void:
	if p_layer == null:
		return
	var mapped: MenuSceneLayer = _layers_by_session.get(p_layer.session) as MenuSceneLayer
	if mapped == p_layer:
		_layers_by_session.erase(p_layer.session)
	var layer_index: int = _all_layers.find(p_layer)
	if layer_index >= 0:
		_all_layers.remove_at(layer_index)
	var pool: Array = _idle_layers.get(p_layer.page_id, [])
	if pool.has(p_layer):
		pool.erase(p_layer)
		if pool.is_empty():
			_idle_layers.erase(p_layer.page_id)
	p_layer.is_top_active = false
	p_layer.is_idle = true
	var root: Control = p_layer.scene_root
	if root != null and is_instance_valid(root):
		root.visible = false
		root.process_mode = Node.PROCESS_MODE_DISABLED
		layer_released.emit(p_layer.page_id, root)
		var parent: Node = root.get_parent()
		if parent != null:
			parent.remove_child(root)
		root.queue_free()


## 立即移除并释放一个校验失败的新场景根节点。
func _discard_root(p_root: Control) -> void:
	if p_root == null or not is_instance_valid(p_root):
		return
	var parent: Node = p_root.get_parent()
	if parent != null:
		parent.remove_child(p_root)
	p_root.free()


## 在子菜单根节点及后代中查找唯一的 MenuPage。
func _find_single_page(p_root: Node) -> MenuPage:
	var found: Array[MenuPage] = []
	_collect_pages(p_root, found)
	if found.size() != 1:
		return null
	return found[0]


## 递归收集节点自身与后代中的 MenuPage。
func _collect_pages(p_node: Node, p_found: Array[MenuPage]) -> void:
	if p_node is MenuPage:
		p_found.append(p_node as MenuPage)
	for child: Node in p_node.get_children():
		_collect_pages(child, p_found)


## 递归收集节点自身与后代中的 MenuPresenter。
func _collect_presenters(p_node: Node, p_found: Array[MenuPresenter]) -> void:
	if p_node is MenuPresenter:
		p_found.append(p_node as MenuPresenter)
	for child: Node in p_node.get_children():
		_collect_presenters(child, p_found)


## 会话栈活动会话变化时重新同步全部场景层。
func _on_active_session_changed(
	_p_previous_session: MenuSession,
	_p_current_session: MenuSession,
) -> void:
	_sync_layers()


## 同步场景层显示、处理模式、输入拦截、空闲回收与根展示器。[br]
## 回调中再次触发的同步会排队到当前同步结束后执行。
func _sync_layers() -> void:
	if not _is_attached or _stack == null:
		return
	if _is_syncing:
		_sync_requested = true
		return
	_is_syncing = true
	while _is_attached and _stack != null:
		_sync_requested = false
		_sync_layers_once()
		if not _sync_requested:
			break
	_is_syncing = false


## 执行一轮完整的场景层状态同步。
func _sync_layers_once() -> void:
	var sessions: Array[MenuSession] = _stack.get_sessions()
	var current_set: Dictionary[MenuSession, bool] = {}
	var active_layers: Array[MenuSceneLayer] = []
	for session: MenuSession in sessions:
		current_set[session] = true
		var active_layer: MenuSceneLayer = _get_active_layer(session)
		if active_layer != null:
			active_layers.append(active_layer)
	var top_hosted: MenuSceneLayer = _get_active_layer(_stack.get_active_session())
	var parent_mode: MenuSceneRegistration.ParentMode = MenuSceneRegistration.ParentMode.FROZEN
	if top_hosted != null:
		var top_registration: MenuSceneRegistration = (
			_registrations.get(top_hosted.page_id) as MenuSceneRegistration
		)
		if top_registration != null:
			parent_mode = top_registration.parent_mode
	var to_deactivate: Array[MenuSceneLayer] = []
	var to_activate: Array[MenuSceneLayer] = []
	for layer: MenuSceneLayer in active_layers:
		var is_top: bool = layer == top_hosted
		if layer.is_top_active and not is_top:
			to_deactivate.append(layer)
		elif not layer.is_top_active and is_top:
			to_activate.append(layer)
		layer.is_top_active = is_top
		if top_hosted == null:
			layer.scene_root.visible = false
			layer.scene_root.process_mode = Node.PROCESS_MODE_DISABLED
		elif is_top:
			layer.scene_root.visible = true
			layer.scene_root.process_mode = layer.original_process_mode
		else:
			layer.scene_root.visible = true
			if parent_mode == MenuSceneRegistration.ParentMode.FROZEN:
				layer.scene_root.process_mode = Node.PROCESS_MODE_DISABLED
			else:
				layer.scene_root.process_mode = layer.original_process_mode
	var to_release: Array[MenuSceneLayer] = []
	var layers: Array = _all_layers.duplicate()
	for entry: Variant in layers:
		var layer: MenuSceneLayer = entry as MenuSceneLayer
		if layer.is_idle or current_set.has(layer.session):
			continue
		if layer.is_top_active:
			layer.is_top_active = false
			to_deactivate.append(layer)
		if layer.reuse_session:
			_put_layer_idle(layer)
		else:
			layer.scene_root.visible = false
			layer.scene_root.process_mode = Node.PROCESS_MODE_DISABLED
			to_release.append(layer)
	_update_base_control(top_hosted, parent_mode)
	_bind_root_presenter()
	_arrange_input_blocker(top_hosted, active_layers)
	for layer: MenuSceneLayer in to_deactivate:
		if is_instance_valid(layer.scene_root):
			layer_deactivated.emit(layer.page_id, layer.scene_root, layer.session)
	for layer: MenuSceneLayer in to_activate:
		if is_instance_valid(layer.scene_root):
			layer_activated.emit(layer.page_id, layer.scene_root, layer.session)
	for layer: MenuSceneLayer in to_release:
		_release_layer(layer)


## 按当前上方场景层的策略冻结或恢复基础菜单整层。
func _update_base_control(
	p_top_hosted: MenuSceneLayer,
	p_parent_mode: MenuSceneRegistration.ParentMode,
) -> void:
	if (
		not _has_saved_base_mode
		or _base_control == null
		or not is_instance_valid(_base_control)
	):
		return
	if (
		p_top_hosted != null
		and p_parent_mode == MenuSceneRegistration.ParentMode.FROZEN
	):
		_base_control.process_mode = Node.PROCESS_MODE_DISABLED
	else:
		_base_control.process_mode = _saved_base_mode


## 让根展示器只展示最上方非场景页面，场景子菜单则由各层自己的展示器呈现。
func _bind_root_presenter() -> void:
	if _root_presenter == null or not is_instance_valid(_root_presenter):
		return
	var target: MenuSession = _resolve_root_session()
	if _root_has_pinned and _root_last_target == target:
		return
	_root_presenter.bind_session(
		_stack,
		target,
		_root_original_router,
		_root_presenter.view_container,
	)
	_root_last_target = target
	_root_has_pinned = true


## 自上而下返回栈中第一个不属于场景宿主的会话；全是场景页或空栈时返回 null。
func _resolve_root_session() -> MenuSession:
	var sessions: Array[MenuSession] = _stack.get_sessions()
	for index: int in range(sessions.size() - 1, -1, -1):
		var session: MenuSession = sessions[index]
		if not _layers_by_session.has(session):
			return session
	return null


## 将活动场景根节点按栈顺序排到宿主上方，并把输入拦截层放在最顶层下方。
func _arrange_input_blocker(
	p_top_hosted: MenuSceneLayer,
	p_active_layers: Array[MenuSceneLayer],
) -> void:
	if _input_blocker == null or not is_instance_valid(_input_blocker):
		return
	if p_top_hosted == null or p_top_hosted.scene_root == null:
		_input_blocker.visible = false
		return
	for layer: MenuSceneLayer in p_active_layers:
		if layer.scene_root.get_parent() == self:
			move_child(layer.scene_root, get_child_count() - 1)
	if p_top_hosted.scene_root.get_parent() == self:
		var blocker_index: int = _input_blocker.get_index()
		var top_index: int = p_top_hosted.scene_root.get_index()
		if blocker_index < top_index:
			top_index -= 1
		move_child(_input_blocker, top_index)
	_input_blocker.visible = true
